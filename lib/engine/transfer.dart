import '../core/request_hints.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../data/models.dart';
import 'errors.dart';
import 'probe.dart';
import 'segments.dart';

/// Size of the write buffer per connection (NFR-3: ≥ 64 KB, never per byte).
const _writeChunk = 256 * 1024;
const _readTimeout = Duration(seconds: 15);

/// How many bytes a connection writes before it forces them to storage
/// (fsync) and lets them count as saved. Progress written to the database
/// never runs ahead of what survives a power cut or a reboot.
const _syncEvery = 8 * 1024 * 1024;

/// …or after this long, so a slow link doesn't leave minutes unsaved.
const _syncAfter = Duration(seconds: 5);

/// Moves the bytes of one item from the network into its partial file.
///
/// A transfer is single-use: create one per run, call [run], and call
/// [cancel] to pause or cancel. The engine owns state changes, persistence,
/// and retries; the transfer only reports what happened.
/// What the engine needs from a running download: the Dart HTTP
/// [Transfer], or a [SiteTransfer] driven by yt-dlp.
abstract interface class ActiveTransfer {
  Future<void> run();
  void cancel();
  int get downloaded;
  int get parts;
  int get activeConnections;
  List<Segment> get segments;

  /// What is safe to persist: bytes that were forced to storage. After a
  /// crash or reboot the download resumes from here, never from bytes that
  /// only reached the OS cache.
  int get durableBytes;
  List<Segment> get durableSegments;

  /// Completes once [run] has returned or thrown, after [cancel] too: by
  /// then every connection has forced its bytes to storage, so
  /// [durableSegments] holds all of them.
  Future<void> get stopped;
}

/// The If-Range validator for [item]: a strong ETag, else Last-Modified.
/// A weak ETag (`W/"…"`) never matches If-Range (RFC 9110 §13.1.5), so
/// sending one makes the server answer 200 and restart every resume.
String? ifRangeValidator(Item item) {
  final etag = item.etag;
  if (etag != null && etag.isNotEmpty && !etag.startsWith('W/')) return etag;
  final modified = item.lastModified;
  if (modified != null && modified.isNotEmpty) return modified;
  return null;
}

/// Side file that remembers how many bytes of a one-connection download
/// were forced to storage.
String syncMarkPath(String partialPath) => '$partialPath.sync';

class Transfer implements ActiveTransfer {
  Transfer({
    required this.item,
    required List<Segment> segments,
    required this.parts,
    this.clientFactory = defaultHttpClient,
    this.onSegmentsReplaced,
    this.onServerLimited,
  }) : segments = [...segments] {
    for (final s in this.segments) {
      _durable[s] = s.downloaded;
    }
  }

  final Item item;
  @override
  final int parts;
  final HttpClientFactory clientFactory;

  /// Called when the segment list is created or rebuilt, so the engine can
  /// persist it (FR-51).
  final Future<void> Function(List<Segment>)? onSegmentsReplaced;

  /// Called when the server pushed back and parts were reduced (FR-50).
  final void Function(int newLimit)? onServerLimited;

  /// Live segments. Their `downloaded` only grows after bytes are written,
  /// so persisting them at any moment is safe (NFR-11).
  @override
  List<Segment> segments;

  final _clients = <HttpClient>[];

  /// Per segment: bytes forced to storage. Keyed by the live object, since
  /// work stealing and re-plans give segments new database ids.
  final _durable = Map<Segment, int>.identity();
  int? _durableSingle;
  bool _cancelled = false;
  final _stopped = Completer<void>();
  int _activeWorkers = 0;
  int _limit = 1;

  @override
  int get activeConnections => _activeWorkers;
  bool get segmented => segments.isNotEmpty;

  /// Bytes on disk so far.
  @override
  int get downloaded => segmented
      ? segments.fold(0, (sum, s) => sum + s.downloaded)
      : item.downloadedBytes;

  @override
  int get durableBytes => segmented
      ? segments.fold(0, (sum, s) => sum + (_durable[s] ?? 0))
      : (_durableSingle ?? item.downloadedBytes);

  @override
  List<Segment> get durableSegments => [
    for (final s in segments)
      Segment(
        id: s.id,
        itemId: s.itemId,
        start: s.start,
        end: s.end,
        downloaded: _durable[s] ?? 0,
      ),
  ];

  /// Saves a new segment list with only the durable progress, then copies
  /// the new database ids back to the live segments.
  Future<void> _persistPlan() async {
    final live = [...segments];
    final copies = [
      for (final s in live)
        Segment(
          itemId: s.itemId,
          start: s.start,
          end: s.end,
          downloaded: _durable[s] ?? 0,
        ),
    ];
    await onSegmentsReplaced?.call(copies);
    for (var i = 0; i < live.length; i++) {
      live[i].id = copies[i].id;
    }
  }

  @override
  Future<void> get stopped => _stopped.future;

  @override
  void cancel() {
    _cancelled = true;
    for (final c in _clients) {
      c.close(force: true);
    }
  }

  HttpClient _newClient() {
    final c = clientFactory();
    _clients.add(c);
    return c;
  }

  @override
  Future<void> run() async {
    try {
      await _run();
    } finally {
      if (!_stopped.isCompleted) _stopped.complete();
    }
  }

  Future<void> _run() async {
    final file = File(item.partialPath!);
    await file.parent.create(recursive: true);
    final total = item.totalBytes;
    final canSegment =
        item.acceptRanges &&
        total != null &&
        total >= minSegmentedSize &&
        parts > 1;
    try {
      if (canSegment || segments.isNotEmpty && item.acceptRanges) {
        await _runSegmented(file);
      } else {
        segments = [];
        await _runSingle(file);
      }
    } on RangeIgnoredException {
      // FR-51: a part got 200 instead of 206, so the server ignores ranges or
      // the file changed. Restart the whole file over one connection.
      if (_cancelled) throw TransferCancelled();
      item.restarted = true;
      item.downloadedBytes = 0;
      _durableSingle = 0;
      segments = [];
      await onSegmentsReplaced?.call(segments);
      await file.writeAsBytes(const [], flush: true);
      await _writeSyncMark(file, 0);
      await _runSingle(file, allowRange: false);
    } catch (e) {
      if (_cancelled) throw TransferCancelled();
      rethrow;
    }
    if (_cancelled) throw TransferCancelled();
    // FR-31 integrity check.
    final length = await file.length();
    final expected = item.totalBytes;
    if (expected != null && length < expected) {
      // The connection ended early. Transient: the retry resumes from here.
      item.downloadedBytes = length;
      throw DownloadException(
        ErrorCode.timeout,
        'Connection closed early: $length of $expected bytes',
      );
    }
    if (expected != null && length != expected) {
      throw DownloadException(
        ErrorCode.writeFailed,
        'Size mismatch: wrote $length of $expected bytes',
      );
    }
    item.downloadedBytes = length;
    try {
      final mark = File(syncMarkPath(file.path));
      if (await mark.exists()) await mark.delete();
    } catch (_) {}
  }

  // ---- sync marks ----------------------------------------------------------

  Future<void> _writeSyncMark(File file, int bytes) async {
    try {
      await File(syncMarkPath(file.path)).writeAsString('$bytes', flush: true);
    } catch (_) {}
  }

  /// Bytes of [file] known to be on storage: the sync mark when there is
  /// one. A mark that can't be read (torn by a crash) keeps 8 MB back.
  Future<int> _syncedPrefix(File file, int claimed) async {
    final mark = File(syncMarkPath(file.path));
    if (!await mark.exists()) return claimed;
    try {
      final n = int.parse((await mark.readAsString()).trim());
      return n < claimed ? n : claimed;
    } catch (_) {
      final back = claimed - _syncEvery;
      return back < 0 ? 0 : back;
    }
  }

  /// A full (200) answer starts the file over: take its size and
  /// validators, or the old ones would fail the size check and make every
  /// later resume restart again.
  void _adoptFullResponse(HttpClientResponse response) {
    final length = response.contentLength;
    item.totalBytes = length >= 0 ? length : null;
    // Without new validators the old ones must go too: they would make
    // every later If-Range fail.
    item.etag = response.headers.value(HttpHeaders.etagHeader);
    item.lastModified = response.headers.value(HttpHeaders.lastModifiedHeader);
    final ranges = response.headers.value(HttpHeaders.acceptRangesHeader);
    if (ranges != null) {
      item.acceptRanges = ranges.toLowerCase().contains('bytes');
    }
  }

  // ---- single connection -------------------------------------------------

  Future<void> _runSingle(File file, {bool allowRange = true}) async {
    final url = item.finalUrl ?? item.url;
    var start = 0;
    // Resume is tried even when the probe saw no Accept-Ranges header:
    // many servers honour ranges without saying so. A 200 answer just
    // restarts the file, as before.
    if (allowRange && item.downloadedBytes > 0 && await file.exists()) {
      start = await file.length();
      if (start > item.downloadedBytes) start = item.downloadedBytes;
      start = await _syncedPrefix(file, start);
    }
    _durableSingle = start;
    final client = _newClient();
    _activeWorkers = 1;
    try {
      final response = await _get(client, url, start: start, end: null);
      final status = response.statusCode;
      if (status == 416 && start > 0) {
        await response.drain<void>().catchError((_) {});
        if (item.totalBytes != null && start == item.totalBytes) {
          return; // FR-22: already complete.
        }
        // The file on the server is now shorter than what we have: it
        // changed. Start over.
        throw RangeIgnoredException();
      }
      if (status >= 400) {
        await response.drain<void>().catchError((_) {});
        throw errorForStatus(
          status,
          resumed: item.downloadedBytes > 0,
          retryAfter: response.headers.value('retry-after'),
          url: url,
        );
      }
      if (status == 200) {
        // FR-22: the server ignored Range (or the file changed): restart.
        if (start > 0 || !allowRange) {
          item.restarted = true;
          _adoptFullResponse(response);
        }
        start = 0;
        _durableSingle = 0;
      } else if (status == 206) {
        item.acceptRanges = true;
        if (item.totalBytes == null) {
          final range = response.headers.value(HttpHeaders.contentRangeHeader);
          final slash = range?.lastIndexOf('/') ?? -1;
          final total = slash >= 0
              ? int.tryParse(range!.substring(slash + 1))
              : null;
          if (total != null) item.totalBytes = total;
        }
      }
      if (item.totalBytes == null && response.contentLength >= 0) {
        item.totalBytes = start + response.contentLength;
      }
      final raf = await file.open(
        mode: start == 0 ? FileMode.write : FileMode.append,
      );
      try {
        if (start > 0) await raf.truncate(start);
        await raf.setPosition(start);
        item.downloadedBytes = start;
        await _writeSyncMark(file, start);
        await _pump(
          response,
          raf,
          (n) => item.downloadedBytes += n,
          limit: null,
          onSynced: () async {
            _durableSingle = item.downloadedBytes;
            await _writeSyncMark(file, item.downloadedBytes);
          },
        );
      } finally {
        await raf.close();
      }
    } finally {
      _activeWorkers = 0;
    }
  }

  // ---- segmented ---------------------------------------------------------

  Future<void> _runSegmented(File file) async {
    final total = item.totalBytes!;
    if (segments.isEmpty) {
      // Bytes an earlier one-connection run already saved stay (they used
      // to be fetched again).
      var done = 0;
      if (item.downloadedBytes > 0 && await file.exists()) {
        done = await file.length();
        if (done > item.downloadedBytes) done = item.downloadedBytes;
        done = await _syncedPrefix(file, done);
        if (done < minPartBytes) done = 0;
      }
      segments = planSegments(
        itemId: item.id ?? 0,
        total: total,
        parts: parts,
        done: done,
      );
      for (final s in segments) {
        _durable[s] = s.downloaded;
      }
      await _persistPlan();
      if (!await file.exists()) await file.create(recursive: true);
      try {
        final mark = File(syncMarkPath(file.path));
        if (await mark.exists()) await mark.delete();
      } catch (_) {}
    }
    _limit = parts;
    final busy = <Segment>{};
    final errors = <Object>[];
    final completer = Completer<void>();

    Future<void> worker() async {
      _activeWorkers++;
      try {
        final client = _newClient();
        final raf = await file.open(mode: FileMode.append);
        try {
          while (!_cancelled && errors.isEmpty) {
            if (_activeWorkers > _limit) return; // FR-50: shed connections
            Segment? seg;
            for (final s in segments) {
              if (!s.done && !busy.contains(s)) {
                seg = s;
                break;
              }
            }
            if (seg == null) {
              seg = stealWork(segments, busy: busy);
              if (seg == null) return;
              _durable[seg] = 0;
              segments.add(seg);
              segments.sort((a, b) => a.start.compareTo(b.start));
              await _persistPlan();
            }
            busy.add(seg);
            try {
              await _fetchSegment(client, raf, seg);
            } on DownloadException catch (e) {
              final pushBack =
                  e.httpStatus == 429 ||
                  e.httpStatus == 503 ||
                  e.httpStatus == 403;
              if (pushBack && _activeWorkers > 1) {
                _limit = (_activeWorkers ~/ 2).clamp(1, parts);
                onServerLimited?.call(_limit);
                return; // this worker stops; its segment goes back to the pool
              }
              rethrow;
            } finally {
              busy.remove(seg);
            }
          }
        } finally {
          await raf.close();
        }
      } catch (e) {
        if (!_cancelled) errors.add(e);
        for (final c in _clients) {
          c.close(force: true);
        }
      } finally {
        _activeWorkers--;
        if (_activeWorkers == 0 && !completer.isCompleted) completer.complete();
      }
    }

    for (var i = 0; i < parts; i++) {
      unawaited(worker());
    }
    await completer.future;
    if (_cancelled) throw TransferCancelled();
    if (errors.isNotEmpty) {
      final first = errors.firstWhere(
        (e) => e is RangeIgnoredException,
        orElse: () => errors.first,
      );
      if (first is RangeIgnoredException) throw first;
      throw errorForException(first);
    }
    if (segments.any((s) => !s.done)) {
      // Workers stopped early (push-back down to one that then finished its
      // own part): run again with what's left.
      await _runSegmented(file);
    }
  }

  Future<void> _fetchSegment(
    HttpClient client,
    RandomAccessFile raf,
    Segment seg,
  ) async {
    final url = item.finalUrl ?? item.url;
    final response = await _get(client, url, start: seg.nextByte, end: seg.end);
    final status = response.statusCode;
    if (status == 200) {
      // Don't drain: the body is the whole file. Closing the client (the
      // worker does on any error) drops the connection at once.
      unawaited(response.drain<void>().catchError((_) {}));
      client.close(force: true);
      throw RangeIgnoredException();
    }
    if (status == 416) {
      await response.drain<void>().catchError((_) {});
      if (seg.done) return;
      // A range inside the old size is now out of bounds: the file on the
      // server changed. Start over (FR-51).
      throw RangeIgnoredException();
    }
    if (status != 206) {
      await response.drain<void>().catchError((_) {});
      throw errorForStatus(
        status,
        resumed: item.downloadedBytes > 0,
        retryAfter: response.headers.value('retry-after'),
        url: url,
      );
    }
    await raf.setPosition(seg.nextByte);
    final before = seg.downloaded;
    await _pump(
      response,
      raf,
      (n) => seg.downloaded += n,
      limit: () => seg.remaining,
      onSynced: () async => _durable[seg] = seg.downloaded,
    );
    if (!_cancelled && seg.downloaded == before && !seg.done) {
      throw DownloadException(
        ErrorCode.timeout,
        'Part ${seg.start}-${seg.end} returned no data',
      );
    }
  }

  // ---- shared ------------------------------------------------------------

  Future<HttpClientResponse> _get(
    HttpClient client,
    String url, {
    required int start,
    required int? end,
  }) async {
    final request = await client.getUrl(Uri.parse(url)).timeout(_readTimeout);
    request.followRedirects = true;
    request.maxRedirects = 10;
    final referer = RequestHints.refererFor(url);
    if (referer != null) {
      request.headers.set(HttpHeaders.refererHeader, referer);
      request.headers.set(
        HttpHeaders.userAgentHeader,
        RequestHints.agentFor(url),
      );
    }
    final cookies = RequestHints.cookiesFor(url);
    if (cookies != null) request.headers.set(HttpHeaders.cookieHeader, cookies);
    if (start > 0 || end != null) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-${end ?? ''}');
      final validator = ifRangeValidator(item);
      if (validator != null) {
        request.headers.set(HttpHeaders.ifRangeHeader, validator);
      }
    }
    return request.close().timeout(_readTimeout);
  }

  /// Copies the response into [raf] through a buffer. [onWritten] runs only
  /// after bytes are on disk. [limit] returns how many bytes this part may
  /// still take; the stream is cut there.
  ///
  /// Every [_syncEvery] bytes, and once at the end, the file is forced to
  /// storage and [onSynced] runs: only then do the bytes count as saved.
  Future<void> _pump(
    HttpClientResponse response,
    RandomAccessFile raf,
    void Function(int) onWritten, {
    required int Function()? limit,
    required Future<void> Function() onSynced,
  }) async {
    final buffer = BytesBuilder(copy: false);
    final stream = response.timeout(_readTimeout);
    var unsynced = 0;
    var lastSync = DateTime.now();
    Future<void> sync() async {
      if (unsynced == 0) return;
      unsynced = 0;
      lastSync = DateTime.now();
      await raf.flush();
      await onSynced();
    }

    try {
      await _pumpLoop(stream, raf, buffer, onWritten, limit, (n) async {
        unsynced += n;
        if (unsynced >= _syncEvery ||
            DateTime.now().difference(lastSync) >= _syncAfter) {
          await sync();
        }
      });
    } finally {
      // Also on errors and cancels: what was written is kept.
      try {
        await sync();
      } catch (_) {}
    }
  }

  Future<void> _pumpLoop(
    Stream<List<int>> stream,
    RandomAccessFile raf,
    BytesBuilder buffer,
    void Function(int) onWritten,
    int Function()? limit,
    Future<void> Function(int) afterWrite,
  ) async {
    await for (final chunk in stream) {
      if (_cancelled) break;
      var data = chunk;
      if (limit != null) {
        final left = limit() - buffer.length;
        if (left <= 0) break;
        if (data.length > left) {
          data = Uint8List.sublistView(Uint8List.fromList(data), 0, left);
        }
      }
      buffer.add(data);
      if (buffer.length >= _writeChunk) {
        final bytes = buffer.takeBytes();
        await raf.writeFrom(bytes);
        onWritten(bytes.length);
        await afterWrite(bytes.length);
      }
      if (limit != null && limit() - buffer.length <= 0) break;
    }
    if (buffer.isNotEmpty) {
      final bytes = buffer.takeBytes();
      await raf.writeFrom(bytes);
      onWritten(bytes.length);
      await afterWrite(bytes.length);
    }
  }
}

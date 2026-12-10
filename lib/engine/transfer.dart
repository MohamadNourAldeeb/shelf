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
}

class Transfer implements ActiveTransfer {
  Transfer({
    required this.item,
    required List<Segment> segments,
    required this.parts,
    this.clientFactory = defaultHttpClient,
    this.onSegmentsReplaced,
    this.onServerLimited,
  }) : segments = [...segments];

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
  bool _cancelled = false;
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
      segments = [];
      await onSegmentsReplaced?.call(segments);
      await file.writeAsBytes(const [], flush: true);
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
  }

  // ---- single connection -------------------------------------------------

  Future<void> _runSingle(File file, {bool allowRange = true}) async {
    final url = item.finalUrl ?? item.url;
    var start = 0;
    if (allowRange &&
        item.acceptRanges &&
        item.downloadedBytes > 0 &&
        await file.exists()) {
      start = await file.length();
      if (start > item.downloadedBytes) start = item.downloadedBytes;
    }
    final client = _newClient();
    _activeWorkers = 1;
    try {
      final response = await _get(client, url, start: start, end: null);
      final status = response.statusCode;
      if (status == 416 &&
          item.totalBytes != null &&
          start == item.totalBytes) {
        await response.drain<void>().catchError((_) {});
        return; // FR-22: already complete.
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
      if (start > 0 && status == 200) {
        // FR-22: the server ignored Range (or the file changed): restart.
        item.restarted = true;
        start = 0;
      }
      if (item.totalBytes == null && response.contentLength >= 0) {
        item.totalBytes = start + response.contentLength;
      }
      final raf = await file.open(
        mode: start == 0 ? FileMode.write : FileMode.append,
      );
      try {
        await raf.setPosition(start);
        item.downloadedBytes = start;
        await _pump(
          response,
          raf,
          (n) => item.downloadedBytes += n,
          limit: null,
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
      segments = planSegments(itemId: item.id ?? 0, total: total, parts: parts);
      await onSegmentsReplaced?.call(segments);
      if (!await file.exists()) await file.create(recursive: true);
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
              segments.add(seg);
              segments.sort((a, b) => a.start.compareTo(b.start));
              await onSegmentsReplaced?.call(segments);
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
      await response.drain<void>().catchError((_) {});
      throw RangeIgnoredException();
    }
    if (status == 416) {
      await response.drain<void>().catchError((_) {});
      if (seg.done) return;
    }
    if (status >= 400 || status != 206) {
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
      request.headers.set(HttpHeaders.userAgentHeader, RequestHints.userAgent);
    }
    if (start > 0 || end != null) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-${end ?? ''}');
      final validator = item.etag ?? item.lastModified;
      if (validator != null) {
        request.headers.set(HttpHeaders.ifRangeHeader, validator);
      }
    }
    return request.close().timeout(_readTimeout);
  }

  /// Copies the response into [raf] through a buffer. [onWritten] runs only
  /// after bytes are on disk. [limit] returns how many bytes this part may
  /// still take; the stream is cut there.
  Future<void> _pump(
    HttpClientResponse response,
    RandomAccessFile raf,
    void Function(int) onWritten, {
    required int Function()? limit,
  }) async {
    final buffer = BytesBuilder(copy: false);
    final stream = response.timeout(_readTimeout);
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
      }
      if (limit != null && limit() - buffer.length <= 0) break;
    }
    if (buffer.isNotEmpty) {
      final bytes = buffer.takeBytes();
      await raf.writeFrom(bytes);
      onWritten(bytes.length);
    }
  }
}

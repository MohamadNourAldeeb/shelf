
// Resume edge cases: files that change on the server, weak ETags, servers
// that honour ranges without saying so, 416, expired signed links, and
// switching from one connection to several.

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/data/settings.dart';
import 'package:shelf/engine/download_engine.dart';
import 'package:shelf/engine/segments.dart';
import 'package:shelf/engine/transfer.dart';
import 'package:sqflite/sqflite.dart';

import 'helpers.dart';

Uint8List _bytes(int size, int seed) {
  final rnd = Random(seed);
  return Uint8List.fromList(List.generate(size, (_) => rnd.nextInt(256)));
}

/// A server whose file, validators and link can change between requests.
class ResumeServer {
  ResumeServer._(this._server, this.body);

  final HttpServer _server;
  Uint8List body;
  String? etag = '"v1"';
  String? lastModified = 'Mon, 14 Dec 2026 10:00:00 GMT';
  bool advertiseRanges = true;

  /// The signed link `/signed?t=N` only works for the current token.
  int token = 1;

  int rangeRequests = 0;
  int partialAnswers = 0;
  int fullAnswers = 0;
  final rangeStarts = <int>[];
  int chunk = 32 * 1024;
  Duration delay = Duration.zero;

  static Future<ResumeServer> start({int size = 8 * 1000 * 1000}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final rs = ResumeServer._(server, _bytes(size, 1));
    server.listen(rs._handle);
    return rs;
  }

  String get url => 'http://127.0.0.1:${_server.port}/file.mp4';
  String get goUrl => 'http://127.0.0.1:${_server.port}/go.mp4';

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    if (req.uri.path == '/go.mp4') {
      res.statusCode = 302;
      res.headers.set('location', '/signed.mp4?t=$token');
      await res.close();
      return;
    }
    if (req.uri.path == '/signed.mp4' &&
        req.uri.queryParameters['t'] != '$token') {
      res.statusCode = 403;
      await res.close();
      return;
    }
    res.headers.set('content-type', 'video/mp4');
    if (etag != null) res.headers.set('etag', etag!);
    if (lastModified != null) res.headers.set('last-modified', lastModified!);
    if (advertiseRanges) res.headers.set('accept-ranges', 'bytes');
    var start = 0;
    var end = body.length - 1;
    final range = req.headers.value('range');
    final ifRange = req.headers.value('if-range');
    // RFC 9110: If-Range needs a strong validator that matches exactly.
    final rangeValid =
        ifRange == null ||
        (!ifRange.startsWith('W/') && (ifRange == etag || ifRange == lastModified));
    if (range != null && rangeValid) {
      rangeRequests++;
      final m = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(range)!;
      start = int.parse(m.group(1)!);
      rangeStarts.add(start);
      if (m.group(2)!.isNotEmpty) end = min(int.parse(m.group(2)!), end);
      if (start >= body.length) {
        res.statusCode = 416;
        res.headers.set('content-range', 'bytes */${body.length}');
        await res.close();
        return;
      }
      res.statusCode = 206;
      res.headers.set('content-range', 'bytes $start-$end/${body.length}');
      partialAnswers++;
    } else if (req.method != 'HEAD') {
      fullAnswers++;
    }
    res.contentLength = end - start + 1;
    if (req.method == 'HEAD') {
      await res.close();
      return;
    }
    try {
      for (var i = start; i <= end; i += chunk) {
        final piece = body.sublist(i, min(i + chunk, end + 1));
        res.add(piece);
        await res.flush(); // throws once the client has gone
        if (delay > Duration.zero) await Future<void>.delayed(delay);
      }
      await res.close();
    } catch (_) {}
  }
}

void main() {
  late ResumeServer server;
  late Directory tmp;
  late Database db;
  late DownloadEngine engine;

  Future<Item> waitFor(DownloadEngine e) async {
    final ev = await e.events
        .firstWhere((e) => e is ItemCompleted || e is ItemFailed)
        .timeout(const Duration(seconds: 40));
    return switch (ev) {
      ItemCompleted(:final item) => item,
      ItemFailed(:final item) => item,
      _ => throw StateError(''),
    };
  }

  Future<Item> addAndPause(String url, {int parts = 1}) async {
    final check = await engine.check(url) as AddReady;
    final item = await engine.add(check, parts: parts);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await engine.pause(item.id!);
    final paused = engine.queue.firstWhere((i) => i.id == item.id);
    expect(paused.state, DownloadState.paused);
    expect(paused.downloadedBytes, greaterThan(0));
    expect(paused.downloadedBytes, lessThan(server.body.length));
    return paused;
  }

  Future<Item> resumeToEnd(Item item) async {
    server.delay = Duration.zero;
    final done = waitFor(engine);
    await engine.resume(item.id!);
    final finished = await done;
    expect(
      finished.state,
      DownloadState.completed,
      reason: finished.errorDetail,
    );
    expect(await File(finished.mediaRef!).readAsBytes(), server.body);
    return finished;
  }

  setUp(() async {
    server = await ResumeServer.start();
    server
      ..delay = const Duration(milliseconds: 20)
      ..chunk = 32 * 1024;
    tmp = await Directory.systemTemp.createTemp('shelf_resume');
    db = await openShelfDatabase(path: '${tmp.path}/t.db');
    engine = DownloadEngine(
      repo: ItemRepository(db),
      settings: await Settings.load(db),
      bridge: FakeBridge(tmp),
    );
    await engine.init();
  });

  tearDown(() async {
    engine.dispose();
    await db.close();
    await server.close();
    await tmp.delete(recursive: true);
  });

  test('weak ETag: If-Range uses Last-Modified, resume keeps the bytes', () async {
    server.etag = 'W/"weak"';
    final item = await addAndPause(server.url);
    final full = server.fullAnswers;
    final finished = await resumeToEnd(item);
    expect(finished.restarted, isFalse);
    expect(server.fullAnswers, full, reason: 'no restart from zero');
  });

  test('weak ETag only, no Last-Modified: no If-Range, still resumes', () async {
    server
      ..etag = 'W/"weak"'
      ..lastModified = null;
    final item = await addAndPause(server.url, parts: 2);
    final finished = await resumeToEnd(item);
    expect(finished.restarted, isFalse);
  });

  test('file changed while paused: restarts once, then resumes normally', () async {
    final item = await addAndPause(server.url, parts: 2);
    // New file, new size, new validators.
    server
      ..body = _bytes(6 * 1000 * 1000, 2)
      ..etag = '"v2"'
      ..lastModified = 'Tue, 15 Dec 2026 10:00:00 GMT';

    // Resume slowly so it can be paused again after the restart.
    final done = waitFor(engine);
    await engine.resume(item.id!);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await engine.pause(item.id!);
    final again = engine.queue.firstWhere((i) => i.id == item.id);
    expect(again.restarted, isTrue);
    expect(again.totalBytes, server.body.length);
    expect(again.etag, '"v2"');
    final fullBefore = server.fullAnswers;
    final partialBefore = server.partialAnswers;

    server.delay = Duration.zero;
    await engine.resume(item.id!);
    final finished = await done;
    expect(finished.state, DownloadState.completed, reason: finished.errorDetail);
    expect(await File(finished.mediaRef!).readAsBytes(), server.body);
    expect(server.fullAnswers, fullBefore, reason: 'second resume must not restart');
    expect(server.partialAnswers, greaterThan(partialBefore));
  });

  test('ranges honoured but not advertised: resume is still tried', () async {
    server.advertiseRanges = false;
    final item = await addAndPause(server.url);
    expect(item.acceptRanges, isFalse);
    final full = server.fullAnswers;
    final finished = await resumeToEnd(item);
    expect(finished.restarted, isFalse);
    expect(server.fullAnswers, full);
  });

  test('416 on resume (file got shorter) starts over instead of failing', () async {
    final item = await addAndPause(server.url, parts: 1);
    server
      ..body = _bytes(item.downloadedBytes ~/ 2, 3)
      ..etag = null
      ..lastModified = null;
    await resumeToEnd(item);
  });

  test('expired signed link: fresh link from the original, bytes kept', () async {
    final item = await addAndPause(server.goUrl, parts: 2);
    expect(item.finalUrl, contains('t=1'));
    server.token = 2; // the old signed link now answers 403
    final full = server.fullAnswers;
    final finished = await resumeToEnd(item);
    expect(finished.restarted, isFalse);
    expect(server.fullAnswers, full);
  });

  test('one connection, then more parts: bytes already saved are kept', () async {
    final item = await addAndPause(server.url, parts: 1);
    final had = item.downloadedBytes;
    await engine.setParts(item.id!, 4);
    server.rangeStarts.clear();
    await resumeToEnd(item);
    // Only the rest is fetched: no range starts inside the saved prefix.
    expect(server.rangeStarts, isNotEmpty);
    expect(server.rangeStarts.every((s) => s >= had), isTrue);
  });

  test('a stale sync mark limits how much of the file is trusted', () async {
    final item = await addAndPause(server.url, parts: 1);
    final mark = File(syncMarkPath(item.partialPath!));
    expect(await mark.exists(), isTrue);
    expect(int.parse(await mark.readAsString()), item.downloadedBytes);
    // Pretend a crash left only 1 MB forced to storage.
    await mark.writeAsString('1000000');
    server.rangeStarts.clear();
    await resumeToEnd(item);
    expect(server.rangeStarts.first, 1000000);
    expect(await mark.exists(), isFalse);
  });

  test('planSegments keeps a finished prefix and splits the rest', () {
    final s = planSegments(itemId: 1, total: 10000000, parts: 3, done: 4000000);
    expect(s.first.done, isTrue);
    expect(s.first.end, 3999999);
    expect(s.length, 4);
    expect(s[1].start, 4000000);
    expect(s.last.end, 9999999);
    for (var i = 1; i < s.length; i++) {
      expect(s[i].start, s[i - 1].end + 1);
    }
  });
}

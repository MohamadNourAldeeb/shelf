import 'package:shelf/platform/platform_bridge.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/data/settings.dart';
import 'package:shelf/engine/download_engine.dart';
import 'package:shelf/engine/errors.dart';
import 'package:shelf/engine/probe.dart';
import 'package:shelf/core/request_hints.dart';
import 'package:shelf/overlay/overlay.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

import 'helpers.dart';

void main() {
  late TestServer server;
  late Directory tmp;
  late Database db;
  late DownloadEngine engine;
  late FakeBridge bridge;

  Future<DownloadEngine> newEngine() async {
    final settings = await Settings.load(db);
    final e = DownloadEngine(
      repo: ItemRepository(db),
      settings: settings,
      bridge: bridge,
    );
    await e.init();
    return e;
  }

  Future<Item> waitFor(
    Stream<EngineEvent> events, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final e = await events
        .firstWhere((e) => e is ItemCompleted || e is ItemFailed)
        .timeout(timeout);
    return switch (e) {
      ItemCompleted(:final item) => item,
      ItemFailed(:final item) => item,
      _ => throw StateError(''),
    };
  }

  setUp(() async {
    server = await TestServer.start();
    tmp = await Directory.systemTemp.createTemp('shelf_test');
    db = await openShelfDatabase(path: '${tmp.path}/t.db');
    bridge = FakeBridge(tmp);
    engine = await newEngine();
  });

  tearDown(() async {
    engine.dispose();
    await db.close();
    await server.close();
    await tmp.delete(recursive: true);
  });

  test('probe accepts media and reads size, ranges, name', () async {
    final r = await probeUrl(server.url);
    expect(r.kind, MediaKind.video);
    expect(r.totalBytes, server.body.length);
    expect(r.acceptRanges, isTrue);
    expect(r.title, 'file');
    expect(r.extension, 'mp4');
    expect(r.canSegment, isTrue);
  });

  test('probe rejects a web page with NOT_MEDIA', () async {
    expect(
      () => probeUrl(server.pageUrl),
      throwsA(
        isA<DownloadException>().having(
          (e) => e.code,
          'code',
          ErrorCode.notMedia,
        ),
      ),
    );
  });

  test('probe takes a rar file as a regular file (0.4.0)', () async {
    server.contentType = 'application/vnd.rar';
    final r = await probeUrl(server.url.replaceFirst('file.mp4', 'pack.rar'));
    expect(r.kind, MediaKind.file);
    expect(r.extension, 'rar');
    expect(r.title, 'pack');
  });

  test(
    'probe takes a picture; a page stays NOT_MEDIA even when asked as a file',
    () async {
      server.contentType = 'image/png';
      final r = await probeUrl(
        server.url.replaceFirst('file.mp4', 'photo.png'),
      );
      expect(r.kind, MediaKind.image);
      expect(r.extension, 'png');
      RequestHints.allowAnyFile(server.pageUrl);
      expect(
        () => probeUrl(server.pageUrl),
        throwsA(
          isA<DownloadException>().having(
            (e) => e.code,
            'code',
            ErrorCode.notMedia,
          ),
        ),
      );
    },
  );

  test('schema v2 to v3 keeps items and their segments', () async {
    final path = '${tmp.path}/old.db';
    final old = await ffi.databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: (d, _) async {
          for (final sql in [...schemaV1, ...schemaV2]) {
            await d.execute(sql);
          }
        },
      ),
    );
    final id = await old.insert('items', {
      'url': 'http://x/a.mp4',
      'normalized_url': 'http://x/a.mp4',
      'title': 'a',
      'title_norm': 'a',
      'extension': 'mp4', //
      'kind': 'video', 'state': 'paused', 'created_at': 1, 'queue_order': 1.0,
    });
    await old.insert('segments', {
      'item_id': id,
      'start_byte': 0,
      'end_byte': 99,
      'downloaded': 50,
    });
    await old.close();

    final db3 = await openShelfDatabase(path: path);
    expect((await db3.query('items')).single['title'], 'a');
    expect((await db3.query('segments')).single['downloaded'], 50);
    // The new kinds are accepted, and deleting an item still clears its parts.
    await db3.insert('items', {
      'url': 'http://x/b.rar',
      'normalized_url': 'http://x/b.rar',
      'title': 'b',
      'title_norm': 'b',
      'extension': 'rar', //
      'kind': 'file', 'state': 'queued', 'created_at': 2, 'queue_order': 2.0,
    });
    await db3.delete('items', where: 'id = ?', whereArgs: [id]);
    expect(await db3.query('segments'), isEmpty);
    await db3.close();
  });

  test('segmented download in 4 parts produces an identical file', () async {
    final check = await engine.check(server.url) as AddReady;
    final events = engine.events;
    final done = waitFor(events);
    await engine.add(check, parts: 4);
    final item = await done;
    expect(item.state, DownloadState.completed);
    expect(await File(item.mediaRef!).readAsBytes(), server.body);
    expect(server.rangeRequests, greaterThanOrEqualTo(4));
  });

  test('single connection when the server has no range support', () async {
    server.supportRanges = false;
    final check = await engine.check(server.url) as AddReady;
    expect(check.probe.canSegment, isFalse);
    final done = waitFor(engine.events);
    await engine.add(check);
    final item = await done;
    expect(await File(item.mediaRef!).readAsBytes(), server.body);
  });

  test('pause keeps partial data and resume continues with Range', () async {
    server
      ..delay = const Duration(milliseconds: 20)
      ..chunk = 32 * 1024;
    final check = await engine.check(server.url) as AddReady;
    final item = await engine.add(check, parts: 2);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    await engine.pause(item.id!);
    final paused = engine.queue.firstWhere((i) => i.id == item.id);
    expect(paused.state, DownloadState.paused);
    expect(paused.downloadedBytes, greaterThan(0));
    final segments = await ItemRepository(db).segments(item.id!);
    expect(segments.length, greaterThanOrEqualTo(2));
    final before = server.rangeRequests;

    server.delay = Duration.zero;
    final done = waitFor(engine.events);
    await engine.resume(item.id!);
    final finished = await done;
    expect(finished.state, DownloadState.completed);
    expect(await File(finished.mediaRef!).readAsBytes(), server.body);
    expect(server.rangeRequests, greaterThan(before));
  });

  test('queue survives an engine restart (process death)', () async {
    server
      ..delay = const Duration(milliseconds: 20)
      ..chunk = 32 * 1024;
    final check = await engine.check(server.url) as AddReady;
    final item = await engine.add(check, parts: 4);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    engine.dispose(); // simulate the process dying: no pause, no cleanup
    await Future<void>.delayed(const Duration(milliseconds: 300));

    server.delay = Duration.zero;
    engine = await newEngine();
    expect(engine.queue.single.id, item.id);
    final finished = await waitFor(engine.events);
    expect(await File(finished.mediaRef!).readAsBytes(), server.body);
  });

  test('server push-back halves the parts instead of failing', () async {
    server
      ..maxParallel = 2
      ..delay = const Duration(milliseconds: 5);
    final check = await engine.check(server.url) as AddReady;
    final done = waitFor(engine.events);
    final item = await engine.add(check, parts: 8);
    final finished = await done;
    expect(
      finished.state,
      DownloadState.completed,
      reason: finished.errorDetail,
    );
    expect(await File(finished.mediaRef!).readAsBytes(), server.body);
    final row = await ItemRepository(db).byId(item.id!);
    expect(row!.partsLimit, isNotNull);
  });

  test('404 fails permanently with NOT_FOUND and stays in the queue', () async {
    final check = await engine.check(server.url) as AddReady;
    server
      ..failNext = 100
      ..failStatus = 404;
    final done = waitFor(engine.events);
    await engine.add(check, parts: 1);
    final item = await done;
    expect(item.state, DownloadState.failed);
    expect(item.errorCode, ErrorCode.notFound);
    expect(engine.queue.any((i) => i.id == item.id), isTrue);
  });

  test('duplicate URL in queue is reported, not added twice', () async {
    server.delay = const Duration(milliseconds: 50);
    final check = await engine.check(server.url) as AddReady;
    await engine.add(check);
    expect(await engine.check('${server.url}#frag'), isA<AddAlreadyQueued>());
    await engine.cancel(engine.queue.single.id!);
    expect(engine.queue, isEmpty);
  });

  test('offline adds wait for the network and probe later', () async {
    bridge.status = const NetworkStatus(online: false, metered: false);
    bridge.network.add(bridge.status);
    await Future<void>.delayed(Duration.zero);
    final check = await engine.check(server.url);
    expect(check, isA<AddOffline>());
    final item = await engine.addOffline(server.url);
    expect(item.state, DownloadState.waitingForNetwork);
    final done = waitFor(engine.events);
    bridge.status = const NetworkStatus(online: true, metered: false);
    bridge.network.add(bridge.status);
    final finished = await done;
    expect(finished.state, DownloadState.completed);
    expect(finished.probed, isTrue);
  });

  test('overlay adds land in the main engine and download', () async {
    final settings = await Settings.load(db);
    final adder = OverlayAdder(
      repo: ItemRepository(db),
      settings: settings,
      bridge: bridge,
    );
    await adder.init();
    final check = await adder.check(server.url);
    expect(check, isA<AddReady>());
    final done = waitFor(engine.events);
    await adder.add(check as AddReady);
    final item = await done;
    expect(item.state, DownloadState.completed);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/data/settings.dart';
import 'package:shelf/engine/download_engine.dart';
import 'package:shelf/engine/playlist.dart';
import 'package:shelf/engine/schedule.dart';
import 'package:shelf/extractor/site.dart';
import 'package:shelf/platform/platform_bridge.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

import 'helpers.dart';

/// One video that has 480p at most (the playlist asks for 720p).
String _video480() => jsonEncode({
  'id': 'v1',
  'title': 'Episode',
  'duration': 120,
  'extractor_key': 'Youtube',
  'formats': [
    {
      'format_id': '140',
      'ext': 'm4a',
      'vcodec': 'none',
      'acodec': 'mp4a.40.2',
      'abr': 128,
      'filesize': 1000000,
    },
    {
      'format_id': '135',
      'ext': 'mp4',
      'vcodec': 'avc1.4d401e',
      'acodec': 'none',
      'height': 480,
      'filesize': 4000000,
    },
    {
      'format_id': '134',
      'ext': 'mp4',
      'vcodec': 'avc1.4d401e',
      'acodec': 'none',
      'height': 360,
      'filesize': 2000000,
    },
  ],
});

String _flat({int n = 3, bool channel = false}) => jsonEncode({
  '_type': 'playlist',
  'title': channel ? 'Cosmos AR - Videos' : 'وثائقيات الفضاء',
  'channel': 'Cosmos AR',
  'playlist_count': n,
  'entries': [
    for (var i = 1; i <= n; i++)
      {
        '_type': 'url',
        'ie_key': 'Youtube',
        'id': 'id$i'.padRight(11, 'x'),
        'url': 'https://www.youtube.com/watch?v=id$i',
        'title': 'الحلقة $i',
        'duration': 60 * i,
        'thumbnails': [
          {'url': 'http://127.0.0.1:9/vi/id$i/default.jpg', 'width': 120},
          {'url': 'http://127.0.0.1:9/vi/id$i/mqdefault.jpg', 'width': 320},
        ],
        if (channel) 'timestamp': 1700000000 + i,
      },
    {'_type': 'url', 'id': 'gone1234567', 'title': '[Deleted video]'},
  ],
});

void main() {
  group('schedule rules', () {
    ScheduleContext ctx({
      required DateTime now,
      bool charging = true,
      bool metered = false,
      bool chargingOnly = true,
      bool wifiOnly = false,
    }) => ScheduleContext(
      now: now,
      charging: charging,
      metered: metered,
      nightFrom: 60,
      nightTo: 420,
      chargingOnly: chargingOnly,
      wifiOnly: wifiOnly,
    );

    test('night window wraps midnight', () {
      expect(inWindow(30, 23 * 60, 6 * 60), isTrue);
      expect(inWindow(23 * 60 + 30, 23 * 60, 6 * 60), isTrue);
      expect(inWindow(12 * 60, 23 * 60, 6 * 60), isFalse);
      expect(inWindow(90, 60, 420), isTrue);
      expect(inWindow(420, 60, 420), isFalse);
    });

    test('night: waits for the window, then for the charger', () {
      final day = ctx(now: DateTime(2026, 12, 15, 14));
      expect(triggerReached(scheduleNight, day), isFalse);
      expect(nightStart(day), DateTime(2026, 12, 16, 1));
      final night = ctx(now: DateTime(2026, 12, 16, 2), charging: false);
      expect(triggerReached(scheduleNight, night), isTrue);
      expect(conditionsHold('go:night', night), isFalse);
      expect(conditionsHold('go:night', ctx(now: night.now)), isTrue);
    });

    test('a set time fires at that time; Wi-Fi only holds on mobile data', () {
      final at = DateTime(2026, 12, 16, 3, 30);
      final s = scheduleAt(at);
      expect(scheduledTime(s), at);
      expect(
        triggerReached(s, ctx(now: DateTime(2026, 12, 16, 3, 29))),
        isFalse,
      );
      expect(triggerReached(s, ctx(now: at)), isTrue);
      expect(
        conditionsHold('go:at', ctx(now: at, metered: true, wifiOnly: true)),
        isFalse,
      );
      // The charger rule is for night downloads only.
      expect(conditionsHold('go:at', ctx(now: at, charging: false)), isTrue);
    });

    test('next wake: earliest time, charger and Wi-Fi waits', () {
      Item item(String s) => Item(
        url: 'u',
        normalizedUrl: 'u',
        title: 't',
        extension: 'mp4',
        kind: MediaKind.video,
        state: DownloadState.queued,
        createdAt: DateTime(2026),
        queueOrder: 1,
        schedule: s,
      );
      final c = ctx(now: DateTime(2026, 12, 15, 20), charging: false);
      final w = nextWake([
        item(scheduleAt(DateTime(2026, 12, 16, 3))),
        item(scheduleNight),
        item(scheduleCharge),
      ], c);
      expect(w.at, DateTime(2026, 12, 16, 1));
      expect(w.charging, isTrue);
      expect(w.unmetered, isFalse);
    });

    test('next time of day rolls to tomorrow', () {
      expect(
        nextTimeOfDay(DateTime(2026, 12, 15, 2, 0), 120),
        DateTime(2026, 12, 16, 2, 0),
      );
      expect(
        nextTimeOfDay(DateTime(2026, 12, 15, 1, 59), 120),
        DateTime(2026, 12, 15, 2, 0),
      );
    });
  });

  group('playlist helpers', () {
    test('recognises playlists and channels, not videos in a list', () {
      expect(isListUrl('https://www.youtube.com/playlist?list=PL123'), isTrue);
      expect(isListUrl('https://m.youtube.com/@cosmos'), isTrue);
      expect(isListUrl('https://www.youtube.com/channel/UC123/videos'), isTrue);
      expect(
        isListUrl('https://www.youtube.com/watch?v=abc&list=PL1'),
        isFalse,
      );
      expect(isListUrl('https://youtu.be/abc'), isFalse);
      expect(isListUrl('https://soundcloud.com/a/sets/b'), isTrue);
    });

    test('a channel link becomes its videos tab', () {
      expect(
        channelVideosUrl('https://m.youtube.com/@cosmos'),
        'https://www.youtube.com/@cosmos/videos',
      );
      expect(
        channelVideosUrl('https://www.youtube.com/channel/UC1/streams?x=1'),
        'https://www.youtube.com/channel/UC1/streams',
      );
    });

    test('parses the flat listing and skips deleted videos', () {
      final info = parsePlaylist(
        _flat(),
        url: 'https://www.youtube.com/playlist?list=PL1',
        isChannel: false,
      );
      expect(info.title, 'وثائقيات الفضاء');
      expect(info.channel, 'Cosmos AR');
      expect(info.entries, hasLength(3));
      expect(info.entries.first.durationMs, 60000);
      expect(info.entries.first.thumbUrl, endsWith('mqdefault.jpg'));
      final ch = parsePlaylist(_flat(channel: true), url: 'x', isChannel: true);
      expect(ch.title, 'Cosmos AR');
      expect(ch.entries.first.date, isNotNull);
    });

    test('one selector for every video, with the closest lower quality', () {
      expect(
        selectorFor(height: 720, audioOnly: false, canMerge: true),
        contains('height<=720'),
      );
      expect(
        selectorHeight(
          selectorFor(height: 480, audioOnly: false, canMerge: false),
        ),
        480,
      );
      expect(selectorFor(audioOnly: true, canMerge: true), startsWith('ba'));
      expect(
        numberedTitle('ولادة النجوم', 0, 24, numbered: true),
        '01 - ولادة النجوم',
      );
      expect(numberedTitle('x', 4, 120, numbered: true), '005 - x');
      expect(estimateBytes(3600000, 720), 1400 * 1000 * 1000);
    });
  });

  group('engine', () {
    late Directory tmp;
    late Database db;
    late DownloadEngine engine;
    late FakeBridge bridge;
    late Settings settings;
    late TestServer server;

    setUp(() async {
      server = await TestServer.start(size: 200 * 1000);
      tmp = await Directory.systemTemp.createTemp('shelf_sched');
      db = await openShelfDatabase(path: '${tmp.path}/t.db');
      bridge = FakeBridge(tmp);
      settings = await Settings.load(db);
      engine = DownloadEngine(
        repo: ItemRepository(db),
        settings: settings,
        bridge: bridge,
      );
      await engine.init();
    });

    tearDown(() async {
      engine.dispose();
      await db.close();
      await server.close();
      await tmp.delete(recursive: true);
    });

    Future<Item> done() async {
      final e = await engine.events
          .firstWhere((e) => e is ItemCompleted || e is ItemFailed)
          .timeout(const Duration(seconds: 20));
      if (e is ItemFailed) fail('${e.item.errorCode} ${e.item.errorDetail}');
      return (e as ItemCompleted).item;
    }

    test('a scheduled download waits, then «ابدأ الآن» starts it', () async {
      final check = await engine.check(server.url) as AddReady;
      final later = DateTime.now().add(const Duration(hours: 5));
      final item = await engine.add(check, schedule: scheduleAt(later));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(item.state, DownloadState.queued);
      expect(engine.isHeld(item), isTrue);
      expect(engine.scheduled, [item]);
      expect(bridge.lastWake?.at, scheduledTime(item.schedule));
      final finished = done();
      await engine.startNow(item.id!);
      expect((await finished).id, item.id);
    });

    test('«عند وصل الشاحن» starts when the charger is connected', () async {
      bridge.charging = false;
      engine.dispose();
      engine = DownloadEngine(
        repo: ItemRepository(db),
        settings: settings,
        bridge: bridge,
      );
      await engine.init();
      final check = await engine.check(server.url) as AddReady;
      final item = await engine.add(check, schedule: scheduleCharge);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(engine.holdOf(item), HoldReason.charger);
      expect(bridge.lastWake?.charging, isTrue);
      final finished = done();
      bridge.chargingEvents.add(true);
      expect((await finished).id, item.id);
    });

    test('the daily cap holds downloads until overridden', () async {
      settings.capMb = 1;
      settings.capOn = true;
      await settings.saveUsage(dayKey(DateTime.now()), 2 * 1000 * 1000);
      engine.dispose();
      engine = DownloadEngine(
        repo: ItemRepository(db),
        settings: settings,
        bridge: bridge,
      );
      await engine.init();
      expect(engine.capReached, isTrue);
      final check = await engine.check(server.url) as AddReady;
      final item = await engine.add(check);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(item.state, DownloadState.queued);
      final finished = done();
      engine.overrideCap();
      expect((await finished).id, item.id);
      expect(engine.capReached, isFalse);
    });

    test(
      'a playlist is listed, added with one quality and downloaded',
      () async {
        SiteExtractor.resetSession();
        bridge
          ..siteJson = _video480()
          ..playlistJson = _flat();
        final url = 'https://www.youtube.com/playlist?list=PL1';
        final check = await engine.check(url);
        expect(check, isA<AddList>());
        final info = (check as AddList).info;
        final g = DownloadGroup(
          url: url,
          title: info.title,
          channel: info.channel,
          isChannel: false,
          audioOnly: false,
          height: 720,
          folder: true,
          numbered: true,
          total: 2,
          createdAt: DateTime.now(),
        );
        var completed = 0;
        final all = engine.events
            .where((e) => e is ItemCompleted)
            .take(2)
            .toList();
        final added = await engine.addGroup(g, info.entries.take(2).toList());
        expect(engine.activeGroups.single.id, added.id);
        final items = (await all.timeout(const Duration(seconds: 20)))
            .cast<ItemCompleted>()
            .map((e) => e.item)
            .toList()
          ..sort((a, b) => a.title.compareTo(b.title));
        completed = items.length;
        expect(completed, 2);
        expect(items.first.title, startsWith('01 - '));
        // 720p was missing: the closest one was used and noted.
        expect(fallbackNote(items.first.note), (720, 480));
        expect(bridge.lastSiteFormat, contains('height<=480'));
        // Into «YouTube/<list name>».
        expect(bridge.lastPlatform, contains('وثائقيات الفضاء'));
        expect(engine.groupStats(added.id!).done, 2);
      },
    );
  });

  test('schema v3 to v4 adds the schedule and playlist columns', () async {
    final tmp = await Directory.systemTemp.createTemp('shelf_v4');
    final path = '${tmp.path}/old.db';
    final old = await ffi.databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (d, _) async {
          for (final sql in [...schemaV1, ...schemaV2, ...schemaV3]) {
            await d.execute(sql);
          }
        },
      ),
    );
    await old.insert('items', {
      'url': 'http://x/a.mp4',
      'normalized_url': 'http://x/a.mp4',
      'title': 'a',
      'title_norm': 'a',
      'extension': 'mp4',
      'kind': 'video',
      'state': 'queued',
      'created_at': 1,
      'queue_order': 1.0,
    });
    await old.close();
    final db = await openShelfDatabase(path: path);
    final repo = ItemRepository(db);
    final item = (await repo.queue()).single;
    expect(item.schedule, isNull);
    item.schedule = scheduleNight;
    await repo.update(item);
    expect((await repo.queue()).single.schedule, scheduleNight);
    expect(await repo.groups(), isEmpty);
    await db.close();
    await tmp.delete(recursive: true);
  });

  test('NetworkStatus: weak under 1.5 Mbit/s', () {
    expect(
      const NetworkStatus(online: true, metered: true, downKbps: 900).weak,
      isTrue,
    );
    expect(const NetworkStatus(online: true, metered: false).weak, isFalse);
  });
}

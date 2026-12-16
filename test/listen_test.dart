import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/data/settings.dart';
import 'package:shelf/listen/listen.dart';

import 'helpers.dart';

void main() {
  test('search answers from NewPipe and yt-dlp both parse', () {
    final pipe = jsonEncode({
      'shelf_search': [
        {
          'id': 'abcdefghijk',
          'title': 'Song',
          'channel': 'Ch',
          'duration': 231,
          'url': 'x',
        },
        {'id': 'bad', 'title': 'skip me'},
      ],
    });
    final a = parseSearch(pipe);
    expect(a, hasLength(1));
    expect(a.first.seconds, 231);
    expect(a.first.url, 'https://www.youtube.com/watch?v=abcdefghijk');

    final ytdlp = jsonEncode({
      '_type': 'playlist',
      'entries': [
        {
          'id': 'zyxwvutsrqp',
          'title': 'Talk',
          'uploader': 'Pod',
          'duration': 3600.0,
        },
      ],
    });
    final b = parseSearch(ytdlp);
    expect(b.single.channel, 'Pod');
    expect(b.single.seconds, 3600);
  });

  test('picks an m4a sound-only stream before others', () {
    final json = jsonEncode({
      'formats': [
        {
          'url': 'https://a/webm',
          'ext': 'webm',
          'vcodec': 'none',
          'acodec': 'opus',
          'abr': 160,
        },
        {
          'url': 'https://a/m4a',
          'ext': 'm4a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'abr': 128,
          'http_headers': {'User-Agent': 'UA', 'Accept': '*/*'},
        },
        {
          'url': 'https://a/hls',
          'ext': 'm4a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'abr': 256,
          'protocol': 'm3u8_native',
        },
        {
          'url': 'https://a/mp4',
          'ext': 'mp4',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 360,
        },
      ],
    });
    final s = pickAudioStream(json);
    expect(s.url, 'https://a/m4a');
    expect(s.headers, {'User-Agent': 'UA'});
  });

  test('falls back to a muxed stream', () {
    final json = jsonEncode({
      'formats': [
        {
          'url': 'https://a/720',
          'ext': 'mp4',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 720,
        },
        {
          'url': 'https://a/360',
          'ext': 'mp4',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 360,
        },
      ],
    });
    expect(pickAudioStream(json).url, 'https://a/360');
  });

  test('plays the original sound track, not a dubbed one', () {
    final json = jsonEncode({
      'formats': [
        {
          'url': 'https://a/dubbed-en',
          'ext': 'm4a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'abr': 160,
          'language': 'en',
          'language_preference': -1,
        },
        {
          'url': 'https://a/original-ar',
          'ext': 'm4a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'abr': 128,
          'language': 'ar',
          'language_preference': 10,
        },
        {
          'url': 'https://a/described-ar',
          'ext': 'm4a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'abr': 192,
          'language': 'ar',
          'language_preference': -10,
        },
      ],
    });
    expect(pickAudioStream(json).url, 'https://a/original-ar');
  });

  test('video ids from links', () {
    expect(videoIdOf('https://youtu.be/abcdefghijk?si=1'), 'abcdefghijk');
    expect(
      videoIdOf('https://m.youtube.com/watch?feature=x&v=abcdefghijk'),
      'abcdefghijk',
    );
    expect(
      videoIdOf('https://www.youtube.com/shorts/abcdefghijk'),
      'abcdefghijk',
    );
    expect(videoIdOf('fairuz'), isNull);
  });

  test('video pick: muxed only, 720p MP4 first, no manifests', () {
    final json = jsonEncode({
      'http_headers': {'User-Agent': 'UA', 'Accept': 'x'},
      'formats': [
        {
          'url': 'https://a/a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'ext': 'm4a',
        },
        {
          'url': 'https://a/1080',
          'vcodec': 'avc1',
          'acodec': 'none',
          'height': 1080,
          'ext': 'mp4',
        },
        {
          'url': 'https://a/360',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 360,
          'ext': 'mp4',
        },
        {
          'url': 'https://a/720w',
          'vcodec': 'vp9',
          'acodec': 'opus',
          'height': 720,
          'ext': 'webm',
        },
        {
          'url': 'https://a/720',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 720,
          'ext': 'mp4',
        },
        {
          'url': 'https://a/hls',
          'vcodec': 'avc1',
          'acodec': 'mp4a',
          'height': 1080,
          'ext': 'mp4',
          'protocol': 'm3u8_native',
        },
      ],
    });
    final v = pickVideoStream(json);
    expect(v.url, 'https://a/720');
    expect(v.headers, {'User-Agent': 'UA'});
    expect(
      () => pickVideoStream(jsonEncode({'formats': []})),
      throwsFormatException,
    );
  });

  test('suggestions from the quick answer, without the song itself', () {
    final json = jsonEncode({
      'id': 'aaaaaaaaaaa',
      'shelf_related': [
        {
          'id': 'aaaaaaaaaaa',
          'title': 'self',
          'channel': 'c',
          'duration': 60,
          'url': 'https://www.youtube.com/watch?v=aaaaaaaaaaa',
        },
        {
          'id': 'bbbbbbbbbbb',
          'title': 'next',
          'channel': 'c',
          'duration': 200,
          'url': 'https://www.youtube.com/watch?v=bbbbbbbbbbb',
        },
        {
          'id': 'bbbbbbbbbbb',
          'title': 'dup',
          'channel': 'c',
          'duration': 200,
          'url': 'https://www.youtube.com/watch?v=bbbbbbbbbbb',
        },
      ],
    });
    final r = parseRelated(json, except: 'aaaaaaaaaaa');
    expect(r.map((x) => x.title), ['next']);
    expect(parseRelated('{}'), isEmpty);
    expect(parseRelated('not json'), isEmpty);
  });

  test('more results: NewPipe page token, else yt-dlp asks for more', () async {
    final tmp = await Directory.systemTemp.createTemp('shelf_more');
    final db = await openShelfDatabase(path: '${tmp.path}/s.db');
    final bridge = FakeBridge(tmp);
    final listen = ListenService(
      bridge: bridge,
      settings: await Settings.load(db),
    );
    Map<String, Object?> e(String id) => {
      'id': id,
      'title': 't$id',
      'channel': 'c',
      'url': 'https://www.youtube.com/watch?v=$id',
    };
    // NewPipe: the token goes back, repeats are dropped.
    bridge.searchJson = jsonEncode({
      'shelf_search': [e('aaaaaaaaaaa'), e('bbbbbbbbbbb')],
      'shelf_next': '{"url":"u"}',
    });
    final first = await listen.searchPage('q');
    expect(first.next, '{"url":"u"}');
    expect(first.more, isTrue);
    bridge.searchMoreJson = jsonEncode({
      'shelf_search': [e('bbbbbbbbbbb'), e('ccccccccccc')],
    });
    final more = await listen.searchMore('q', first.results, next: first.next);
    expect(bridge.lastSearchNext, '{"url":"u"}');
    expect(more.results.map((r) => r.id), ['ccccccccccc']);
    expect(more.more, isFalse); // no next token: the end
    // yt-dlp: no token, so ask for the first have + 20 and keep the new ones.
    bridge.searchJson = jsonEncode({
      'entries': [e('aaaaaaaaaaa')],
    });
    final y = await listen.searchPage('q');
    expect(y.next, isNull);
    bridge.searchMoreJson = jsonEncode({
      'entries': [e('aaaaaaaaaaa'), e('ddddddddddd')],
    });
    final ym = await listen.searchMore('q', y.results);
    expect(bridge.lastSearchCount, 21);
    expect(ym.results.map((r) => r.id), ['ddddddddddd']);
    expect(ym.more, isTrue);
    await db.close();
  });

  test(
    'a song already in the library plays from the phone, no internet',
    () async {
      final tmp = await Directory.systemTemp.createTemp('shelf_saved');
      final db = await openShelfDatabase(path: '${tmp.path}/s.db');
      final bridge = FakeBridge(tmp); // siteInfo throws: offline
      final repo = ItemRepository(db);
      final listen = ListenService(
        bridge: bridge,
        settings: await Settings.load(db),
      )..findSaved = (url, id) => repo.findSaved(url, youtubeId: id);
      final file = File('${tmp.path}/song.m4a')..writeAsBytesSync([1, 2, 3]);
      await repo.insert(
        Item(
          url: 'https://youtu.be/abcdefghijk?si=x',
          normalizedUrl: 'https://youtu.be/abcdefghijk',
          title: 'Saved song',
          extension: 'm4a',
          kind: MediaKind.audio,
          state: DownloadState.completed,
          createdAt: DateTime.now(),
          queueOrder: 0,
          mediaRef: file.path,
          artist: 'Singer',
        ),
      );
      final song = const ListenResult(
        id: 'abcdefghijk',
        title: '',
        channel: '',
        url: 'https://www.youtube.com/watch?v=abcdefghijk',
      ).toItem();
      final got = await listen.resolve(song);
      expect(got.url, file.path);
      expect(song.title, 'Saved song');
      expect(listen.playingSaved, contains('abcdefghijk'));
      // A song that is not saved still needs the internet.
      final other = const ListenResult(
        id: 'zzzzzzzzzzz',
        title: 't',
        channel: 'c',
        url: 'https://www.youtube.com/watch?v=zzzzzzzzzzz',
      ).toItem();
      await expectLater(listen.resolve(other), throwsA(anything));
      // A file that was deleted from the phone is not used.
      file.deleteSync();
      await expectLater(listen.resolve(song), throwsA(anything));
      await db.close();
    },
  );

  test('a slow library look never holds a song up', () async {
    final tmp = await Directory.systemTemp.createTemp('shelf_slow');
    final db = await openShelfDatabase(path: '${tmp.path}/s.db');
    final bridge = FakeBridge(tmp)
      ..siteJson = jsonEncode({
        'formats': [
          {
            'url': 'https://a/m4a',
            'ext': 'm4a',
            'vcodec': 'none',
            'acodec': 'mp4a',
            'abr': 128,
          },
        ],
      });
    final never = Completer<Item?>();
    final listen =
        ListenService(bridge: bridge, settings: await Settings.load(db))
          ..savedLookupLimit = const Duration(milliseconds: 50)
          ..findSaved = (url, id) => never.future;
    final song = const ListenResult(
      id: 'abcdefghijk',
      title: 't',
      channel: 'c',
      url: 'https://www.youtube.com/watch?v=abcdefghijk',
    ).toItem();
    final got = await listen.resolve(song).timeout(const Duration(seconds: 5));
    expect(got.url, 'https://a/m4a');
    // A failing look streams too.
    listen.findSaved = (url, id) async => throw StateError('db');
    expect((await listen.resolve(song)).url, 'https://a/m4a');
    // Let the «recent» write finish before closing.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await db.close();
  });

  test('fallback sound: the small picture-and-sound stream', () async {
    final tmp = await Directory.systemTemp.createTemp('shelf_fb');
    final db = await openShelfDatabase(path: '${tmp.path}/s.db');
    final bridge = FakeBridge(tmp)
      ..siteJson = jsonEncode({
        'formats': [
          {
            'url': 'https://a/m4a',
            'ext': 'm4a',
            'vcodec': 'none',
            'acodec': 'mp4a',
            'abr': 128,
          },
          {
            'url': 'https://a/18',
            'ext': 'mp4',
            'height': 360,
            'vcodec': 'avc1',
            'acodec': 'mp4a',
          },
          {
            'url': 'https://a/22',
            'ext': 'mp4',
            'height': 720,
            'vcodec': 'avc1',
            'acodec': 'mp4a',
          },
        ],
      });
    final listen = ListenService(
      bridge: bridge,
      settings: await Settings.load(db),
    );
    final song = const ListenResult(
      id: 'abcdefghijk',
      title: 't',
      channel: 'c',
      url: 'https://www.youtube.com/watch?v=abcdefghijk',
    ).toItem();
    expect((await listen.fallbackAudio(song))?.url, 'https://a/18');
    bridge.siteJson = jsonEncode({
      'formats': [
        {
          'url': 'https://b/m4a',
          'ext': 'm4a',
          'vcodec': 'none',
          'acodec': 'mp4a',
          'abr': 128,
        },
      ],
    });
    final other = const ListenResult(
      id: 'bbbbbbbbbbb',
      title: 't',
      channel: 'c',
      url: 'https://www.youtube.com/watch?v=bbbbbbbbbbb',
    ).toItem();
    expect(await listen.fallbackAudio(other), isNull);
    await db.close();
  });
}

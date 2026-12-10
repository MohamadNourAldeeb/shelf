import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/data/settings.dart';
import 'package:shelf/engine/download_engine.dart';
import 'package:shelf/engine/errors.dart';
import 'package:shelf/extractor/site.dart';
import 'package:shelf/platform/platform_bridge.dart';

import 'helpers.dart';

/// A trimmed yt-dlp -J answer for a YouTube video.
String youtubeJson() => jsonEncode({
  'id': 'abc',
  'title': 'أغنية حلوة',
  'duration': 200,
  'extractor_key': 'Youtube',
  'formats': [
    {
      'format_id': '140',
      'ext': 'm4a',
      'vcodec': 'none',
      'acodec': 'mp4a.40.2',
      'abr': 129.5,
      'filesize': 3200000,
    },
    {
      'format_id': '251',
      'ext': 'webm',
      'vcodec': 'none',
      'acodec': 'opus',
      'abr': 140,
      'filesize': 3400000,
    },
    {
      'format_id': '18',
      'ext': 'mp4',
      'vcodec': 'avc1.42001E',
      'acodec': 'mp4a.40.2',
      'height': 360,
      'tbr': 500,
    },
    {
      'format_id': '136',
      'ext': 'mp4',
      'vcodec': 'avc1.4d401f',
      'acodec': 'none',
      'height': 720,
      'filesize': 20000000,
    },
    {
      'format_id': '137',
      'ext': 'mp4',
      'vcodec': 'avc1.640028',
      'acodec': 'none',
      'height': 1080,
      'filesize': 40000000,
    },
    {
      'format_id': '313',
      'ext': 'webm',
      'vcodec': 'vp9',
      'acodec': 'none',
      'height': 2160,
      'filesize': 300000000,
    },
  ],
});

void main() {
  test('yt-dlp JSON becomes qualities plus audio only', () {
    final x = parseSiteInfo(
      youtubeJson(),
      canMerge: true,
      pageUrl: 'https://youtu.be/abc',
    );
    expect(x.title, 'أغنية حلوة');
    expect(x.durationMs, 200000);
    final videos = x.formats.where((f) => f.kind == MediaKind.video).toList();
    expect(videos.map((f) => f.height), [2160, 1080, 720, 360]);
    // 1080p = video 40 MB + m4a audio 3.2 MB
    expect(videos[1].totalBytes, 43200000);
    expect(videos[1].id, contains('height<=1080'));
    final audio = x.formats.last;
    expect(audio.kind, MediaKind.audio);
    expect(audio.extension, 'm4a');
    expect(audio.bitrateKbps, 130);
  });

  test('without ffmpeg only single-file qualities are offered', () {
    final x = parseSiteInfo(
      youtubeJson(),
      canMerge: false,
      pageUrl: 'https://youtu.be/abc',
    );
    expect(
      x.formats.where((f) => f.kind == MediaKind.video).map((f) => f.height),
      [360],
    );
    expect(x.formats.first.id, 'b[height<=360]/b');
  });

  test('yt-dlp errors map to friendly codes', () {
    expect(
      siteError('ERROR: [youtube] abc: Private video. Sign in').code,
      ErrorCode.forbidden,
    );
    expect(
      siteError('ERROR: [youtube] abc: Video unavailable').code,
      ErrorCode.notFound,
    );
    expect(
      siteError('ERROR: Unsupported URL: https://example.com').code,
      ErrorCode.notMedia,
    );
    expect(siteError('ERROR: something odd').code, ErrorCode.siteFailed);
  });

  test('known sites skip the probe', () {
    expect(
      SiteExtractor.isKnownSite(Uri.parse('https://m.youtube.com/watch?v=1')),
      isTrue,
    );
    expect(
      SiteExtractor.isKnownSite(Uri.parse('https://www.instagram.com/reel/x')),
      isTrue,
    );
    expect(
      SiteExtractor.isKnownSite(Uri.parse('https://notyoutube.com/x')),
      isFalse,
    );
  });

  test('a YouTube link is added with the chosen quality and downloads through yt-dlp', () async {
    final tmp = await Directory.systemTemp.createTemp('shelf_site');
    final db = await openShelfDatabase(path: '${tmp.path}/s.db');
    final bridge = FakeBridge(tmp)..siteJson = youtubeJson();
    final settings = await Settings.load(db);
    final engine = DownloadEngine(
      repo: ItemRepository(db),
      settings: settings,
      bridge: bridge,
    );
    await engine.init();

    final check = await engine.check('https://www.youtube.com/watch?v=abc');
    expect(check, isA<AddSite>());
    final site = check as AddSite;
    final audio = site.extraction.formats.last;
    final done = engine.events.firstWhere(
      (e) => e is ItemCompleted || e is ItemFailed,
    );
    await engine.addSite(site, audio);
    final e = await done.timeout(const Duration(seconds: 10));
    if (e is ItemFailed) fail('${e.item.errorCode} ${e.item.errorDetail}');
    final item = (e as ItemCompleted).item;
    expect(item.isSite, isTrue);
    expect(item.kind, MediaKind.audio);
    expect(item.totalBytes, 5000);
    expect(bridge.lastSiteFormat, audio.id);
    expect(await File(item.mediaRef!).exists(), isTrue);

    engine.dispose();
    await db.close();
    await tmp.delete(recursive: true);
  });

  test('a site failure updates yt-dlp once and retries', () async {
    final tmp = await Directory.systemTemp.createTemp('shelf_site2');
    final bridge = _FlakyBridge(tmp);
    SiteExtractor.resetSession();
    final x = await SiteExtractor(bridge)
        .extract(Uri.parse('https://youtu.be/abc'));
    expect(x.title, 'أغنية حلوة');
    expect(bridge.siteUpdates, 1);
    await tmp.delete(recursive: true);
  });
}

/// Fails like an outdated yt-dlp until updated.
class _FlakyBridge extends FakeBridge {
  _FlakyBridge(super.outDir) {
    siteJson = youtubeJson();
  }

  @override
  Future<String> siteInfo(String url, {bool full = false}) async {
    if (siteUpdates == 0) {
      throw SiteEngineException(
        'ERROR: [youtube] abc: Requested format is not available',
      );
    }
    return super.siteInfo(url);
  }
}

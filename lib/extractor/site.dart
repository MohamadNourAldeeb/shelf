import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../data/models.dart';
import '../engine/errors.dart';
import '../platform/platform_bridge.dart';
import 'extractor.dart';

/// Site links (YouTube, Facebook, Instagram, TikTok, X, SoundCloud, …)
/// through yt-dlp (requirements Phase 2, US-20…US-23). yt-dlp resolves the
/// page and also does the download, because site streams expire, are split
/// into separate video and audio, and need site-specific handling.
class SiteExtractor implements Extractor {
  SiteExtractor(this.bridge);
  final PlatformBridge bridge;

  /// Hosts sent straight to yt-dlp, skipping the direct-media probe. Any
  /// other web page is also tried with yt-dlp after the probe says it isn't
  /// a media file.
  static const knownHosts = [
    'youtube.com',
    'youtu.be',
    'facebook.com',
    'fb.watch',
    'instagram.com',
    'tiktok.com',
    'twitter.com',
    'x.com',
    'soundcloud.com',
    'vimeo.com',
    'dailymotion.com',
    'twitch.tv',
    'reddit.com',
    'threads.net',
    'pinterest.com',
    'snapchat.com',
    'telegram.org',
    't.me',
  ];

  static bool isKnownSite(Uri uri) {
    final host = uri.host.toLowerCase();
    return knownHosts.any((h) => host == h || host.endsWith('.$h'));
  }

  @override
  bool canHandle(Uri uri) => uri.scheme == 'http' || uri.scheme == 'https';

  /// One automatic engine update per app session, after a failure.
  static bool _updatedThisSession = false;

  @override
  Future<Extraction> extract(Uri uri) async {
    try {
      return await _extract(uri);
    } on DownloadException catch (e) {
      // Sites change and break old yt-dlp versions: update once, then retry.
      final worthUpdating =
          e.code == ErrorCode.siteFailed ||
          e.code == ErrorCode.notFound ||
          (e.code == ErrorCode.notMedia && isKnownSite(uri)) ||
          e.code == ErrorCode.forbidden;
      if (!worthUpdating || _updatedThisSession) rethrow;
      _updatedThisSession = true;
      var updated = false;
      try {
        updated = await bridge.siteEngineUpdate() == SiteUpdate.updated;
      } catch (_) {}
      if (!updated) rethrow;
      return _extract(uri);
    }
  }

  Future<Extraction> _extract(Uri uri) async {
    final String json;
    try {
      json = await bridge.siteInfo(uri.toString());
    } on SiteEngineException catch (e) {
      throw siteError(e.message);
    }
    final merge = await bridge.siteCanMerge();
    try {
      final x = await Isolate.run(
        () => parseSiteInfo(json, canMerge: merge, pageUrl: uri.toString()),
      );
      final single =
          !json.contains('"_type": "playlist"') &&
          !json.contains('"_type":"playlist"');
      return Extraction(
        title: x.title,
        formats: x.formats,
        thumbnailUrl: x.thumbnailUrl,
        durationMs: x.durationMs,
        sourceSite: x.sourceSite,
        infoJson: single ? json : null,
      );
    } on FormatException catch (e) {
      throw DownloadException(ErrorCode.siteFailed, 'bad yt-dlp JSON: $e');
    }
  }

  /// Keeps yt-dlp current on its own (George, 0.4.1: no button): at start
  /// and every few hours while open, once a day at most. On a computer
  /// without it, the first run fetches it.
  static Future<void> autoUpdate(
    PlatformBridge bridge, {
    required DateTime? lastCheck,
    required void Function(DateTime) saveCheck,
  }) async {
    try {
      final have = await bridge.siteEngineAvailable();
      if (!have && !bridge.isDesktop) return;
      if (have) await bridge.siteWarmUp();
      if (have &&
          lastCheck != null &&
          DateTime.now().difference(lastCheck) < const Duration(days: 1)) {
        return;
      }
      final r = await bridge.siteEngineUpdate();
      if (r == SiteUpdate.updated) _updatedThisSession = true;
      saveCheck(DateTime.now());
    } catch (_) {
      // Offline or GitHub unreachable: try again next start.
    }
  }

  @visibleForTesting
  static void resetSession() => _updatedThisSession = false;
}

/// Maps yt-dlp's stderr to one of our error codes.
DownloadException siteError(String stderr) {
  final s = stderr.toLowerCase();
  final lines = stderr.trim().split('\n');
  final detail =
      lines.where((l) => l.contains('ERROR')).lastOrNull ??
      lines.take(6).join('\n');
  ErrorCode code;
  if (s.contains('not a bot') || s.contains('confirm you')) {
    code = ErrorCode.botCheck;
  } else if (s.contains('unsupported url') ||
      s.contains('no video formats') ||
      s.contains('no media found')) {
    code = ErrorCode.notMedia;
  } else if (s.contains('private') ||
      s.contains('sign in') ||
      s.contains('log in') ||
      s.contains('login') ||
      s.contains('age') && s.contains('confirm') ||
      s.contains('members-only') ||
      s.contains('http error 403')) {
    code = ErrorCode.forbidden;
  } else if (s.contains('unavailable') ||
      s.contains('removed') ||
      s.contains('does not exist') ||
      s.contains('http error 404')) {
    code = ErrorCode.notFound;
  } else if (s.contains('timed out') || s.contains('timeout')) {
    code = ErrorCode.timeout;
  } else if (s.contains('errno') ||
      s.contains('getaddrinfo') ||
      s.contains('network is unreachable') ||
      s.contains('connection reset') ||
      s.contains('failed to resolve')) {
    code = ErrorCode.noNetwork;
  } else if (s.contains('no space left')) {
    code = ErrorCode.storageFull;
  } else if (s.contains('http error 429') || s.contains('http error 5')) {
    code = ErrorCode.serverError;
  } else {
    code = ErrorCode.siteFailed;
  }
  return DownloadException(code, detail);
}

/// Turns yt-dlp's JSON into the few choices the add sheet shows: one per
/// video height (best first) and "audio only". Pure; runs in an isolate.
Extraction parseSiteInfo(
  String json, {
  required bool canMerge,
  required String pageUrl,
}) {
  final decoded = jsonDecode(json);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('not an object');
  }
  var info = decoded;
  // A playlist link: take the first entry (playlists are a later feature).
  if (info['_type'] == 'playlist' &&
      info['entries'] is List &&
      (info['entries'] as List).isNotEmpty) {
    info = Map<String, dynamic>.from((info['entries'] as List).first as Map);
  }
  final title = (info['title'] as String?)?.trim();
  final durationSec = (info['duration'] as num?)?.toDouble();
  final rawFormats = [
    for (final f in (info['formats'] as List? ?? const []))
      Map<String, dynamic>.from(f as Map),
  ];
  // Some extractors (single-file sites) put the one format at top level.
  if (rawFormats.isEmpty && info['url'] != null) rawFormats.add(info);

  bool hasVideo(Map f) => f['vcodec'] != null && f['vcodec'] != 'none';
  bool hasAudio(Map f) => f['acodec'] != null && f['acodec'] != 'none';
  // Unknown codecs (common on Instagram/Facebook): treat as both.
  bool unknownCodecs(Map f) => f['vcodec'] == null && f['acodec'] == null;
  int? size(Map f) {
    final s = (f['filesize'] as num?) ?? (f['filesize_approx'] as num?);
    if (s != null) return s.toInt();
    final tbr = (f['tbr'] as num?)?.toDouble();
    if (tbr != null && durationSec != null) {
      return (tbr * 125 * durationSec).round();
    }
    return null;
  }

  final videoOnly = rawFormats
      .where((f) => hasVideo(f) && !hasAudio(f))
      .toList();
  final progressive = rawFormats
      .where((f) => (hasVideo(f) && hasAudio(f)) || unknownCodecs(f))
      .toList();
  final audioOnly = rawFormats
      .where((f) => hasAudio(f) && !hasVideo(f))
      .toList();

  Map<String, dynamic>? bestAudio() {
    if (audioOnly.isEmpty) return null;
    final m4a = audioOnly.where((f) => f['ext'] == 'm4a').toList();
    final pool = m4a.isNotEmpty ? m4a : audioOnly;
    // The original sound track first (YouTube may add dubbed ones).
    int lang(Map f) => (f['language_preference'] as num?)?.toInt() ?? 0;
    pool.sort((a, b) {
      final l = lang(b).compareTo(lang(a));
      if (l != 0) return l;
      return ((b['abr'] ?? b['tbr'] ?? 0) as num).compareTo(
        (a['abr'] ?? a['tbr'] ?? 0) as num,
      );
    });
    return pool.first;
  }

  final audio = bestAudio();
  final formats = <MediaFormat>[];

  final heights = <int>{
    for (final f in [
      ...(canMerge ? videoOnly : const <Map<String, dynamic>>[]),
      ...progressive,
    ])
      if (f['height'] is num && (f['height'] as num) >= 140)
        (f['height'] as num).toInt(),
  }.toList()..sort((a, b) => b.compareTo(a));
  // Keep common steps so the list stays short: 2160, 1440, 1080, 720, 480, 360, 240.
  const steps = [2160, 1440, 1080, 720, 480, 360, 240, 144];
  final picked = <int>[];
  for (final step in steps) {
    final h = heights.where((h) => h <= step && h > step * 0.6).firstOrNull;
    if (h != null && !picked.contains(h)) picked.add(h);
  }

  for (final h in picked.take(6)) {
    // Prefer H.264 + AAC in MP4 so every player can open it.
    final candidates = [
      ...videoOnly.where((f) => f['height'] == h && canMerge),
      ...progressive.where((f) => f['height'] == h),
    ];
    candidates.sort((a, b) {
      int score(Map f) =>
          (f['vcodec']?.toString().startsWith('avc') ?? false) ? 1 : 0;
      final s = score(b).compareTo(score(a));
      return s != 0
          ? s
          : ((b['tbr'] ?? 0) as num).compareTo((a['tbr'] ?? 0) as num);
    });
    final v = candidates.firstOrNull;
    int? total;
    if (v != null) {
      final vs = size(v);
      final as = hasAudio(v) ? 0 : (audio == null ? null : size(audio));
      total = vs == null || as == null ? null : vs + as;
    }
    final selector = canMerge
        ? 'bv*[height<=$h][vcodec^=avc]+ba[ext=m4a]/bv*[height<=$h]+ba/b[height<=$h]/b'
        : 'b[height<=$h]/b';
    formats.add(
      MediaFormat(
        id: selector,
        kind: MediaKind.video,
        extension: canMerge ? 'mp4' : ((v?['ext'] as String?) ?? 'mp4'),
        url: pageUrl,
        totalBytes: total,
        label: '${h}p',
        height: h,
      ),
    );
  }

  // No heights reported (some Instagram/Facebook/X posts): one "best" choice.
  if (formats.isEmpty &&
      (videoOnly.isNotEmpty ||
          progressive.any(
            (f) => !hasAudio(f) || hasVideo(f) || unknownCodecs(f),
          ))) {
    final best = [...progressive]
      ..sort(
        (a, b) => ((b['tbr'] ?? 0) as num).compareTo((a['tbr'] ?? 0) as num),
      );
    formats.add(
      MediaFormat(
        id: canMerge ? 'bv*+ba/b' : 'b',
        kind: MediaKind.video,
        extension: canMerge
            ? 'mp4'
            : ((best.firstOrNull?['ext'] as String?) ?? 'mp4'),
        url: pageUrl,
        totalBytes: best.isEmpty ? null : size(best.first),
      ),
    );
  }

  if (audio != null) {
    final abr = (audio['abr'] as num?) ?? (audio['tbr'] as num?);
    formats.add(
      MediaFormat(
        id: 'ba[ext=m4a]/ba/b',
        kind: MediaKind.audio,
        extension: (audio['ext'] as String?) ?? 'm4a',
        url: pageUrl,
        totalBytes: size(audio),
        bitrateKbps: abr?.round(),
      ),
    );
  } else if (formats.isNotEmpty && canMerge) {
    // Only muxed streams: extract the audio with ffmpeg.
    formats.add(
      MediaFormat(
        id: 'x:b',
        kind: MediaKind.audio,
        extension: 'm4a',
        url: pageUrl,
      ),
    );
  }

  if (formats.isEmpty) throw const FormatException('no formats');

  return Extraction(
    title: (title == null || title.isEmpty) ? 'video' : title,
    formats: formats,
    thumbnailUrl: info['thumbnail'] as String?,
    durationMs: durationSec == null ? null : (durationSec * 1000).round(),
    sourceSite:
        (info['extractor_key'] as String?) ?? (info['extractor'] as String?),
  );
}

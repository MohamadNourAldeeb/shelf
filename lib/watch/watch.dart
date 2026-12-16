import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../data/settings.dart';
import '../listen/listen.dart';
import '../platform/platform_bridge.dart';

/// «شاهد»: YouTube on Home without downloading, in every quality (George,
/// 0.4.6). Above 360p YouTube sends picture and sound as two files, so on
/// Android a small DASH description (MPD) that names both is written to the
/// cache and ExoPlayer (inside video_player) plays them together. ExoPlayer
/// needs the byte ranges of each file's header and seek index; NewPipe and
/// yt-dlp don't hand them over, so the first bytes of each file are read
/// once ([probeRanges]).

/// One choice in the quality sheet.
@immutable
class WatchQuality {
  const WatchQuality({
    required this.height,
    required this.video,
    this.audio,
    this.fps,
  });

  final int height;
  final int? fps;

  /// yt-dlp-shaped format maps. [audio] is null for a picture-and-sound file.
  final Map<String, dynamic> video;
  final Map<String, dynamic>? audio;

  bool get muxed => audio == null;

  String get label =>
      fps != null && fps! > 30 ? '${height}p$fps' : '${height}p';

  /// The "HD"/"4K" tag in the sheet.
  String? get badge => height >= 2160
      ? '4K'
      : height >= 1440
      ? 'QHD'
      : height >= 720
      ? 'HD'
      : null;
}

bool _isVideo(Map f) => (f['vcodec'] ?? 'none') != 'none';
bool _isAudio(Map f) => (f['acodec'] ?? 'none') != 'none';
String _codec(Map f, String key) => '${f[key] ?? ''}'.toLowerCase();

/// Every height the video comes in, best first. [split] allows picture-only
/// streams joined with the best sound (Android); without it only files with
/// both are offered (Windows' player can't join two streams).
List<WatchQuality> watchQualities(String json, {required bool split}) {
  final root = jsonDecode(json) as Map<String, dynamic>;
  final formats = (root['formats'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .where((f) => (f['url'] as String? ?? '').startsWith('http'))
      .where((f) {
        final p = f['protocol'] as String? ?? 'https';
        return p == 'https' || p == 'http';
      })
      .toList();

  // The original sound track (never a dubbed one), m4a first.
  final sounds = formats.where((f) => _isAudio(f) && !_isVideo(f)).toList()
    ..sort((a, b) {
      final l = languagePreference(b).compareTo(languagePreference(a));
      if (l != 0) return l;
      final am = a['ext'] == 'm4a' ? 1 : 0;
      final bm = b['ext'] == 'm4a' ? 1 : 0;
      if (am != bm) return bm - am;
      num r(Map f) => (f['abr'] as num?) ?? (f['tbr'] as num?) ?? 0;
      return r(b).compareTo(r(a));
    });
  final sound = sounds.firstOrNull;
  final duration = (root['duration'] as num?) ?? 0;
  final canSplit = split && sound != null && duration > 0;

  // H.264 plays on every phone in hardware; VP9 is the only choice above
  // 1080p on most videos; AV1 last (many phones lack a decoder).
  int codecRank(Map f) {
    final v = _codec(f, 'vcodec');
    if (v.startsWith('avc')) return 3;
    if (v.startsWith('vp9') || v.startsWith('vp09')) return 2;
    if (v.startsWith('av01')) return 0;
    return 1;
  }

  final best = <int, WatchQuality>{};
  final rank = <int, int>{};
  for (final f in formats.where(_isVideo)) {
    final h = (f['height'] as num?)?.toInt();
    if (h == null || h < 140) continue;
    final both = _isAudio(f);
    if (!both && !canSplit) continue;
    final fps = (f['fps'] as num?)?.round();
    // Split streams beat a muxed file of the same height (better picture).
    final score =
        (both ? 0 : 1000) +
        codecRank(f) * 100 +
        (fps ?? 30) +
        (((f['tbr'] as num?) ?? 0) / 100000).clamp(0, 9).toInt();
    if ((rank[h] ?? -1) >= score) continue;
    rank[h] = score;
    best[h] = WatchQuality(
      height: h,
      fps: fps,
      video: f,
      audio: both ? null : sound,
    );
  }
  final list = best.values.toList()
    ..sort((a, b) => b.height.compareTo(a.height));
  return list;
}

/// The quality to start with: the last one picked, else 1080p, or the
/// nearest below it.
WatchQuality pickQuality(List<WatchQuality> list, int? wanted) {
  final target = wanted ?? 1080;
  return list.firstWhere((q) => q.height <= target, orElse: () => list.last);
}

/// Header (init) and seek index (sidx / Cues) byte ranges of a DASH file.
typedef DashRanges = ({int initEnd, int indexStart, int indexEnd});

/// Reads the first bytes of [url] and finds where the header and the seek
/// index are. MP4: `moov` then `sidx`. WebM: Tracks then Cues.
Future<DashRanges> probeRanges(
  String url, {
  Map<String, String>? headers,
}) async {
  final bytes = await _head(url, 0, 65535, headers);
  final r = parseDashRanges(bytes);
  if (r == null) throw const FormatException('no index');
  return r;
}

@visibleForTesting
DashRanges? parseDashRanges(Uint8List b) {
  if (b.length < 8) return null;
  // EBML magic: WebM.
  if (b[0] == 0x1A && b[1] == 0x45 && b[2] == 0xDF && b[3] == 0xA3) {
    return _webm(b);
  }
  return _mp4(b);
}

DashRanges? _mp4(Uint8List b) {
  final d = ByteData.sublistView(b);
  var pos = 0;
  int? moovEnd;
  while (pos + 8 <= b.length) {
    var size = d.getUint32(pos);
    final type = String.fromCharCodes(b.sublist(pos + 4, pos + 8));
    var header = 8;
    if (size == 1) {
      if (pos + 16 > b.length) return null;
      size = d.getUint64(pos + 8);
      header = 16;
    }
    if (size < header) return null;
    if (type == 'moov') moovEnd = pos + size - 1;
    if (type == 'sidx') {
      if (moovEnd == null) return null;
      return (initEnd: moovEnd, indexStart: pos, indexEnd: pos + size - 1);
    }
    if (type == 'moof' || type == 'mdat') return null;
    pos += size;
  }
  return null;
}

DashRanges? _webm(Uint8List b) {
  var pos = 0;
  // An EBML element id keeps its length marker; a size drops it.
  (int, int)? vint(int at, {required bool keepMarker}) {
    if (at >= b.length) return null;
    final first = b[at];
    var len = 1;
    var mask = 0x80;
    while (len <= 8 && first & mask == 0) {
      len++;
      mask >>= 1;
    }
    if (len > 8 || at + len > b.length) return null;
    var v = keepMarker ? first : first & (mask - 1);
    for (var i = 1; i < len; i++) {
      v = (v << 8) | b[at + i];
    }
    return (v, len);
  }

  int? firstChild;
  while (pos < b.length) {
    final id = vint(pos, keepMarker: true);
    if (id == null) return null;
    final size = vint(pos + id.$2, keepMarker: false);
    if (size == null) return null;
    final data = pos + id.$2 + size.$2;
    if (id.$1 == 0x18538067) {
      // Segment: walk its children.
      firstChild = data;
      break;
    }
    pos = data + size.$1;
  }
  if (firstChild == null) return null;
  pos = firstChild;
  while (pos < b.length) {
    final id = vint(pos, keepMarker: true);
    if (id == null) return null;
    final size = vint(pos + id.$2, keepMarker: false);
    if (size == null) return null;
    final end = pos + id.$2 + size.$2 + size.$1;
    if (id.$1 == 0x1C53BB6B) {
      return (initEnd: pos - 1, indexStart: pos, indexEnd: end - 1);
    }
    if (id.$1 == 0x1F43B675) return null; // a Cluster before any Cues
    pos = end;
  }
  return null;
}

Future<Uint8List> _head(
  String url,
  int from,
  int to,
  Map<String, String>? headers,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-$to');
    req.headers.set(HttpHeaders.userAgentHeader, _ua);
    headers?.forEach(req.headers.set);
    final res = await req.close().timeout(const Duration(seconds: 15));
    if (res.statusCode != 206 && res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode}');
    }
    final out = BytesBuilder(copy: false);
    await for (final chunk in res) {
      out.add(chunk);
      if (out.length > to - from) break;
    }
    return out.takeBytes();
  } finally {
    client.close(force: true);
  }
}

const _ua =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0';

String _xml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// The DASH description of picture streams and one sound stream. With
/// several pictures ExoPlayer moves between them by connection speed
/// («تلقائي»); they must share a codec family.
@visibleForTesting
String buildMpd({
  required double seconds,
  required List<(Map<String, dynamic>, DashRanges)> videos,
  required Map<String, dynamic> audio,
  required DashRanges audioRanges,
}) {
  final vWebm = videos.first.$1['ext'] == 'webm';
  final aWebm = audio['ext'] == 'webm';
  var ac = '${audio['acodec'] ?? ''}';
  if (ac.isEmpty || ac == 'm4a' || ac == 'mp4a' || ac == 'webm') {
    ac = aWebm ? 'opus' : 'mp4a.40.2';
  }
  int bw(Map f, int fallback) =>
      (((f['tbr'] as num?) ?? (f['abr'] as num?) ?? fallback) * 1000).round();
  String rep(
    String id,
    String codecs,
    int bandwidth,
    String extra,
    String url,
    DashRanges r,
  ) =>
      '<Representation id="$id" codecs="${_xml(codecs)}" '
      'bandwidth="$bandwidth"$extra>'
      '<BaseURL>${_xml(url)}</BaseURL>'
      '<SegmentBase indexRange="${r.indexStart}-${r.indexEnd}">'
      '<Initialization range="0-${r.initEnd}"/></SegmentBase>'
      '</Representation>';
  final reps = StringBuffer();
  var i = 0;
  for (final (video, ranges) in videos) {
    var vc = '${video['vcodec'] ?? ''}';
    if (!vc.contains('.') && !vc.startsWith('vp')) {
      vc = vWebm ? 'vp9' : 'avc1.640028';
    }
    final h = (video['height'] as num).toInt();
    final w = (video['width'] as num?)?.toInt() ?? (h * 16 / 9).round();
    final fps = (video['fps'] as num?)?.round();
    reps.write(
      rep(
        'v${i++}',
        vc,
        bw(video, 2000),
        ' width="$w" height="$h"${fps != null ? ' frameRate="$fps"' : ''}',
        video['url'] as String,
        ranges,
      ),
    );
  }
  return '<?xml version="1.0" encoding="UTF-8"?>'
      '<MPD xmlns="urn:mpeg:dash:schema:mpd:2011" '
      'profiles="urn:mpeg:dash:profile:isoff-on-demand:2011" type="static" '
      'mediaPresentationDuration="PT${seconds.toStringAsFixed(3)}S" '
      'minBufferTime="PT1.5S"><Period>'
      '<AdaptationSet contentType="video" '
      'mimeType="video/${vWebm ? 'webm' : 'mp4'}" subsegmentAlignment="true">'
      '$reps'
      '</AdaptationSet>'
      '<AdaptationSet contentType="audio" '
      'mimeType="audio/${aWebm ? 'webm' : 'mp4'}" subsegmentAlignment="true">'
      '${rep('a', ac, bw(audio, 128), '', audio['url'] as String, audioRanges)}'
      '</AdaptationSet></Period></MPD>';
}

/// Rough size of an hour of [q] (picture and sound), for the quality sheet.
int? bytesPerHour(WatchQuality q) {
  num? rate(Map? f) =>
      f == null ? 0 : ((f['tbr'] as num?) ?? (f['abr'] as num?));
  final v = rate(q.video);
  final a = rate(q.audio);
  if (v == null || v == 0) return null;
  return ((v + (a ?? 0)) * 1000 / 8 * 3600).round();
}

String _family(Map f) {
  final v = '${f['vcodec'] ?? ''}'.toLowerCase();
  if (v.startsWith('avc')) return 'avc';
  if (v.startsWith('vp')) return 'vp9';
  if (v.startsWith('av01')) return 'av1';
  return v;
}

/// What the video player opens: a stream address, or a DASH file.
typedef WatchSource = ({String url, bool dash, Map<String, String> headers});

/// Resolves links and keeps the answers for a while (stream links expire
/// after some hours; 20 minutes is well inside that).
class WatchService {
  WatchService(this.bridge);
  final PlatformBridge bridge;

  final _info = <String, (Future<String>, DateTime)>{};

  Future<String> info(String url) {
    final hit = _info[url];
    if (hit != null &&
        DateTime.now().difference(hit.$2) < const Duration(minutes: 20)) {
      return hit.$1;
    }
    final f = bridge.siteInfo(url);
    if (_info.length > 12) _info.clear();
    _info[url] = (f, DateTime.now());
    f.catchError((Object _) {
      if (_info[url]?.$1 == f) _info.remove(url);
      return '';
    });
    return f;
  }

  /// yt-dlp's full answer, when the quick one (Android's NewPipe) has
  /// nothing to watch.
  Future<String> fullInfo(String url) => bridge.siteInfo(url, full: true);

  /// First page of a search.
  Future<WatchPage> search(String query) async {
    final json = await bridge.siteSearch(query);
    final list = parseWatchSearch(json);
    return WatchPage(list, next: parseNext(json), more: list.isNotEmpty);
  }

  /// The next page: NewPipe's token, else yt-dlp for `have + 20` again.
  Future<WatchPage> more(
    String query,
    List<WatchEntry> have, {
    String? next,
  }) async {
    if (have.length >= 200) return const WatchPage([], more: false);
    final json = next != null
        ? await bridge.siteSearch(query, next: next)
        : await bridge.siteSearch(query, count: have.length + 20);
    final seen = {for (final e in have) e.r.id};
    final fresh = [
      for (final e in parseWatchSearch(json))
        if (seen.add(e.r.id)) e,
    ];
    final token = parseNext(json);
    return WatchPage(
      fresh,
      next: token,
      more: fresh.isNotEmpty && (next == null || token != null),
    );
  }

  final _ranges = <String, DashRanges>{};

  Future<DashRanges> _rangesOf(Map<String, dynamic> f) async {
    final url = f['url'] as String;
    final hit = _ranges[url];
    if (hit != null) return hit;
    final r = await probeRanges(url);
    if (_ranges.length > 40) _ranges.clear();
    return _ranges[url] = r;
  }

  int _seq = 0;

  /// The player source for [q], or «تلقائي» when [q] is null (every
  /// split height of the main codec, ExoPlayer picks by speed). A split one
  /// becomes an MPD file in the temporary folder.
  Future<WatchSource> source(
    WatchQuality? q,
    String json, {
    List<WatchQuality> all = const [],
  }) async {
    if (q != null && q.muxed) {
      return (
        url: q.video['url'] as String,
        dash: false,
        headers: const <String, String>{},
      );
    }
    final List<WatchQuality> pics;
    if (q != null) {
      pics = [q];
    } else {
      final split = all.where((x) => !x.muxed).toList();
      if (split.isEmpty) throw const FormatException('nothing split');
      final main = _family(
        split
            .firstWhere((x) => x.height <= 1080, orElse: () => split.last)
            .video,
      );
      pics = split.where((x) => _family(x.video) == main).toList();
    }
    final root = jsonDecode(json) as Map<String, dynamic>;
    final seconds = ((root['duration'] as num?) ?? 0).toDouble();
    final audio = pics.first.audio!;
    final ranges = await Future.wait([
      for (final p in pics)
        _rangesOf(p.video).then<DashRanges?>((r) => r, onError: (_) => null),
    ]);
    final ar = await _rangesOf(audio);
    final videos = [
      for (var i = 0; i < pics.length; i++)
        if (ranges[i] != null) (pics[i].video, ranges[i]!),
    ];
    if (videos.isEmpty) throw const FormatException('no index');
    final mpd = buildMpd(
      seconds: seconds,
      videos: videos,
      audio: audio,
      audioRanges: ar,
    );
    final dir = Directory(
      '${(await getTemporaryDirectory()).path}/shelf-watch',
    );
    await dir.create(recursive: true);
    // A new name each time: ExoPlayer may cache by address.
    final file = File(
      '${dir.path}/w${DateTime.now().millisecondsSinceEpoch}-${_seq++}.mpd',
    );
    try {
      for (final e in dir.listSync()) {
        if (e is File &&
            DateTime.now().difference(e.statSync().modified) >
                const Duration(hours: 6)) {
          e.deleteSync();
        }
      }
    } catch (_) {}
    await file.writeAsString(mpd);
    return (
      url: Uri.file(file.path).toString(),
      dash: true,
      headers: const <String, String>{},
    );
  }
}

/// A search row with what the results page shows besides the title.
@immutable
class WatchEntry {
  const WatchEntry(this.r, {this.views, this.uploaded});
  final ListenResult r;
  final int? views;
  final DateTime? uploaded;
}

/// Parses [PlatformBridge.siteSearch]'s answer with view counts and dates
/// (NewPipe: `view_count`, `timestamp`; yt-dlp's flat search: `view_count`).
List<WatchEntry> parseWatchSearch(String json) {
  final root = jsonDecode(json);
  if (root is! Map) return const [];
  final list = (root['shelf_search'] ?? root['entries']) as List? ?? const [];
  final out = <WatchEntry>[];
  for (final e in list) {
    if (e is! Map) continue;
    final r = ListenResult.fromJson(Map<String, Object?>.from(e));
    if (r == null || out.any((x) => x.r.id == r.id)) continue;
    final v = e['view_count'];
    final t = e['timestamp'];
    out.add(
      WatchEntry(
        r,
        views: v is num && v >= 0 ? v.toInt() : null,
        uploaded: t is num && t > 0
            ? DateTime.fromMillisecondsSinceEpoch(t.toInt() * 1000)
            : null,
      ),
    );
  }
  return out;
}

/// One page of [WatchEntry]s.
class WatchPage {
  const WatchPage(this.entries, {this.next, this.more = true});
  final List<WatchEntry> entries;
  final String? next;
  final bool more;
}

/// A watched video, for «متابعة المشاهدة».
@immutable
class WatchedVideo {
  const WatchedVideo(this.r, {this.positionMs = 0, this.maxHeight});
  final ListenResult r;
  final int positionMs;
  final int? maxHeight;

  /// What is left, or null when unknown or done.
  Duration? get left {
    final s = r.seconds;
    if (s == null || positionMs <= 0) return null;
    final rest = Duration(seconds: s) - Duration(milliseconds: positionMs);
    return rest.inSeconds > 20 ? rest : null;
  }

  double get progress => r.seconds == null || r.seconds == 0
      ? 0
      : (positionMs / 1000 / r.seconds!).clamp(0.0, 1.0);

  Map<String, Object?> toJson() => {
    ...r.toJson(),
    'pos': positionMs,
    'maxh': maxHeight,
  };

  static WatchedVideo? fromJson(Map<String, Object?> m) {
    final r = ListenResult.fromJson(m);
    if (r == null) return null;
    final p = m['pos'];
    final h = m['maxh'];
    return WatchedVideo(
      r,
      positionMs: p is num ? p.toInt() : 0,
      maxHeight: h is num ? h.toInt() : null,
    );
  }
}

/// History, recent searches and the default quality, in settings.
class WatchStore {
  WatchStore(this.settings);
  final Settings settings;

  static const _history = 'watchRecent';
  static const _searches = 'watchSearches';
  static const _quality = 'watchQuality';

  /// `null` = «تلقائي».
  int? get quality {
    final raw = settings.raw(_quality);
    if (raw == null) return 1080;
    return int.tryParse(raw);
  }

  set quality(int? h) => settings.setRaw(_quality, h == null ? 'auto' : '$h');

  List<WatchedVideo> get history {
    try {
      final raw = settings.raw(_history);
      if (raw == null) return const [];
      return [
        for (final e in jsonDecode(raw) as List)
          if (e is Map) ?WatchedVideo.fromJson(Map<String, Object?>.from(e)),
      ];
    } catch (_) {
      return const [];
    }
  }

  void save(WatchedVideo v) {
    final old = history.where((x) => x.r.id == v.r.id).firstOrNull;
    final keep = WatchedVideo(
      v.r.title.isEmpty && old != null ? old.r : v.r,
      positionMs: v.positionMs,
      maxHeight: v.maxHeight ?? old?.maxHeight,
    );
    final list = [keep, ...history.where((x) => x.r.id != v.r.id)].take(20);
    settings.setRaw(_history, jsonEncode([for (final x in list) x.toJson()]));
  }

  void clearHistory() => settings.setRaw(_history, '[]');

  List<String> get searches {
    try {
      final raw = settings.raw(_searches);
      if (raw == null) return const [];
      return [for (final e in jsonDecode(raw) as List) '$e'];
    } catch (_) {
      return const [];
    }
  }

  void addSearch(String q) {
    final list = [q, ...searches.where((x) => x != q)].take(3).toList();
    settings.setRaw(_searches, jsonEncode(list));
  }
}

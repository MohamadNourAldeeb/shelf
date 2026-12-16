/// Whole playlists and channels (0.5, design "Playlist"): link detection,
/// yt-dlp's flat listing, one quality for every video, and size estimates.
library;

import 'dart:convert';

import '../core/save_folders.dart';
import '../core/urls.dart';
import '../data/models.dart';

/// How much of a channel to take.
enum ChannelScope { latest50, lastMonth, all }

class PlaylistEntry {
  PlaylistEntry({
    required this.id,
    required this.url,
    required this.title,
    this.durationMs,
    this.thumbUrl,
    this.date,
  });
  final String id;
  final String url;
  final String title;
  final int? durationMs;
  final String? thumbUrl;

  /// Upload date when yt-dlp knows it (approximate on YouTube channels).
  final DateTime? date;
}

class PlaylistInfo {
  PlaylistInfo({
    required this.url,
    required this.title,
    required this.channel,
    required this.isChannel,
    required this.entries,
    this.count,
    this.thumbUrl,
  });
  final String url;
  final String title;
  final String? channel;
  final bool isChannel;
  final List<PlaylistEntry> entries;

  /// The list's own count (may be more than [entries] for a channel).
  final int? count;
  final String? thumbUrl;

  int get totalMs => entries.fold(0, (s, e) => s + (e.durationMs ?? 0));
}

bool _isYoutube(Uri u) {
  final h = u.host.toLowerCase();
  return h == 'youtube.com' || h.endsWith('.youtube.com');
}

/// A playlist page (not a video that happens to be in one).
bool isPlaylistUrl(Uri u) {
  if (_isYoutube(u)) {
    return u.path == '/playlist' && u.queryParameters['list'] != null;
  }
  final h = u.host.toLowerCase();
  if (h == 'soundcloud.com' || h.endsWith('.soundcloud.com')) {
    return u.pathSegments.length >= 3 && u.pathSegments[1] == 'sets';
  }
  return false;
}

/// A YouTube channel: /@name, /channel/ID, /c/name, /user/name, with or
/// without a tab.
bool isChannelUrl(Uri u) {
  if (!_isYoutube(u)) return false;
  final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
  if (seg.isEmpty) return false;
  if (seg.first.startsWith('@')) return true;
  return const {'channel', 'c', 'user'}.contains(seg.first) && seg.length >= 2;
}

bool isListUrl(String url) {
  final u = Uri.tryParse(url);
  return u != null && (isPlaylistUrl(u) || isChannelUrl(u));
}

/// A channel's videos tab: what "the whole channel" means here.
String channelVideosUrl(String url) {
  final u = Uri.parse(url);
  final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
  final base = seg.first.startsWith('@') ? 1 : 2;
  final head = seg.take(base).toList();
  final tab = seg.length > base ? seg[base] : null;
  const keep = {'videos', 'shorts', 'streams'};
  return u
      .replace(
        host: 'www.youtube.com',
        pathSegments: [...head, keep.contains(tab) ? tab! : 'videos'],
        query: '',
      )
      .toString()
      .replaceAll(RegExp(r'\?$'), '');
}

/// Parses `yt-dlp -J --flat-playlist`. Throws FormatException.
PlaylistInfo parsePlaylist(
  String json, {
  required String url,
  required bool isChannel,
}) {
  final decoded = jsonDecode(json);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('not an object');
  }
  final raw = decoded['entries'];
  if (raw is! List) throw const FormatException('no entries');
  final entries = <PlaylistEntry>[];
  final seen = <String>{};
  for (final e in raw) {
    if (e is! Map) continue;
    // A channel's home lists its tabs as playlists: callers ask for the
    // videos tab, so these are skipped.
    if (e['_type'] == 'playlist') continue;
    final id = '${e['id'] ?? ''}';
    if (id.isEmpty || !seen.add(id)) continue;
    var link = e['url'] as String? ?? e['webpage_url'] as String?;
    if (link == null || !link.startsWith('http')) {
      link = 'https://www.youtube.com/watch?v=$id';
    }
    final title = (e['title'] as String?)?.trim();
    // Deleted and private videos show up with placeholder titles.
    if (title == '[Deleted video]' || title == '[Private video]') continue;
    entries.add(
      PlaylistEntry(
        id: id,
        url: link,
        title: (title == null || title.isEmpty) ? id : title,
        durationMs: (e['duration'] as num?) == null
            ? null
            : ((e['duration'] as num) * 1000).round(),
        thumbUrl: _thumb(e),
        date: _date(e),
      ),
    );
  }
  var title = (decoded['title'] as String?)?.trim() ?? '';
  // "Name - Videos" for a channel tab.
  title = title.replaceFirst(RegExp(r' - (Videos|Shorts|Live)$'), '');
  final channel =
      (decoded['channel'] as String?) ??
      (decoded['uploader'] as String?) ??
      (isChannel ? title : null);
  return PlaylistInfo(
    url: url,
    title: title.isEmpty ? (channel ?? 'playlist') : title,
    channel: channel,
    isChannel: isChannel,
    entries: entries,
    count: (decoded['playlist_count'] as num?)?.toInt(),
    thumbUrl: _thumb(decoded) ?? entries.firstOrNull?.thumbUrl,
  );
}

String? _thumb(Map e) {
  final list = e['thumbnails'];
  if (list is List && list.isNotEmpty) {
    // A middle size: big enough for a row, small enough to load fast.
    final sized = [
      for (final t in list)
        if (t is Map && t['url'] is String) t,
    ];
    sized.sort(
      (a, b) =>
          ((a['width'] as num?) ?? 0).compareTo((b['width'] as num?) ?? 0),
    );
    final mid = sized.where((t) => ((t['width'] as num?) ?? 0) >= 300);
    return ((mid.isNotEmpty ? mid.first : sized.lastOrNull)?['url'] as String?);
  }
  final t = e['thumbnail'];
  if (t is String) return t;
  final id = e['id'];
  if (id is String && id.length == 11) {
    return 'https://i.ytimg.com/vi/$id/mqdefault.jpg';
  }
  return null;
}

DateTime? _date(Map e) {
  final ts = e['timestamp'] ?? e['release_timestamp'];
  if (ts is num) return DateTime.fromMillisecondsSinceEpoch(ts.toInt() * 1000);
  final d = e['upload_date'];
  if (d is String && d.length == 8) {
    return DateTime.tryParse(
      '${d.substring(0, 4)}-${d.substring(4, 6)}-${d.substring(6)}',
    );
  }
  return null;
}

/// Entries from the last 30 days. Entries without a date are kept: yt-dlp
/// may not know it, and a missing video is worse than an extra one.
List<PlaylistEntry> lastMonth(List<PlaylistEntry> all, DateTime now) {
  final from = now.subtract(const Duration(days: 30));
  return [
    for (final e in all)
      if (e.date == null || e.date!.isAfter(from)) e,
  ];
}

/// One yt-dlp selector for every video: the chosen height or the closest
/// one under it (design note «تُختار أقرب دقة إليها»). Null height = best.
String selectorFor({
  int? height,
  required bool audioOnly,
  required bool canMerge,
}) {
  if (audioOnly) return 'ba[ext=m4a]/ba/b';
  if (height == null) {
    return canMerge ? 'bv*[vcodec^=avc]+ba[ext=m4a]/bv*+ba/b' : 'b';
  }
  return canMerge
      ? 'bv*[height<=$height][vcodec^=avc]+ba[ext=m4a]/bv*[height<=$height]+ba/b[height<=$height]/b'
      : 'b[height<=$height]/b';
}

/// The height a group selector asks for, or null for "best".
int? selectorHeight(String? selector) {
  final m = RegExp(r'height<=(\d+)').firstMatch(selector ?? '');
  return m == null ? null : int.parse(m.group(1)!);
}

/// Rough data per hour of video by height (YouTube H.264 + AAC), the same
/// numbers the data saver shows. Used for "≈ size" before anything is read.
int bytesPerHour(int? height, {bool audioOnly = false}) {
  if (audioOnly) return 58 * 1000 * 1000; // 128 kbps
  return switch (height) {
    null => 2600 * 1000 * 1000,
    >= 2160 => 7000 * 1000 * 1000,
    >= 1440 => 4500 * 1000 * 1000,
    >= 1080 => 2600 * 1000 * 1000,
    >= 720 => 1400 * 1000 * 1000,
    >= 480 => 600 * 1000 * 1000,
    >= 360 => 350 * 1000 * 1000,
    _ => 200 * 1000 * 1000,
  };
}

int estimateBytes(int? durationMs, int? height, {bool audioOnly = false}) {
  // Unknown length: count it as ten minutes.
  final ms = durationMs ?? 10 * 60 * 1000;
  return (bytesPerHour(height, audioOnly: audioOnly) * ms / 3600000).round();
}

/// "01 - title" when numbering is on; the width grows with the count.
String numberedTitle(
  String title,
  int index,
  int count, {
  required bool numbered,
}) {
  final clean = sanitizeBaseName(title);
  if (!numbered) return clean;
  final width = count.toString().length < 2 ? 2 : count.toString().length;
  return '${(index + 1).toString().padLeft(width, '0')} - $clean';
}

/// The folder a group's files go to: «المكتبة › list name».
String? groupFolder(DownloadGroup g, {required bool perPlatform}) {
  if (!g.folder) return perPlatform ? platformFolder(g.url) : null;
  final name = safeFolderName(g.title);
  final platform = perPlatform ? platformFolder(g.url) : null;
  return platform == null ? name : '$platform/$name';
}

/// Builds the queued items for the picked entries (shared by the app's
/// engine and the Android overlay). They are read one by one when their
/// turn comes, so adding 50 videos is instant.
List<Item> buildGroupItems(
  DownloadGroup g,
  List<PlaylistEntry> picked, {
  required String selector,
  required bool canMerge,
  required double firstOrder,
  String? schedule,
}) {
  final now = DateTime.now();
  return [
    for (final (i, e) in picked.indexed)
      Item(
        url: e.url,
        normalizedUrl: normalizeUrl(e.url),
        title: () {
          final t = numberedTitle(
            e.title,
            i,
            picked.length,
            numbered: g.numbered,
          );
          return t.isEmpty ? e.id : t;
        }(),
        extension: g.audioOnly ? 'm4a' : 'mp4',
        mime: g.audioOnly ? 'audio/mp4' : 'video/mp4',
        kind: g.audioOnly ? MediaKind.audio : MediaKind.video,
        state: DownloadState.queued,
        totalBytes: null,
        partsRequested: 1,
        createdAt: now,
        queueOrder: firstOrder + i,
        durationMs: e.durationMs,
        extractor: 'ytdlp',
        formatId: selector,
        thumbUrl: e.thumbUrl,
        probed: false,
        groupId: g.id,
        schedule: schedule,
      ),
  ];
}

/// `fallback:WANTED:GOT` in [Item.note].
(int, int)? fallbackNote(String? note) {
  final m = RegExp(r'^fallback:(\d+):(\d+)$').firstMatch(note ?? '');
  return m == null ? null : (int.parse(m.group(1)!), int.parse(m.group(2)!));
}

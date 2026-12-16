import 'dart:convert';

/// «تنزيل قائمة أو قناة» (0.5.7): finding a playlist or a channel from
/// inside Shelf, and a video link that belongs to a playlist.

/// One search result: a playlist or a channel.
class ListHit {
  const ListHit({
    required this.channel,
    required this.title,
    required this.url,
    this.owner = '',
    this.videos,
    this.subscribers,
    this.thumb,
  });

  /// true: a channel; false: a playlist.
  final bool channel;
  final String title;
  final String url;

  /// A playlist's channel.
  final String owner;
  final int? videos;
  final int? subscribers;
  final String? thumb;
}

/// YouTube's results page filtered to playlists or channels, which yt-dlp
/// reads like a playlist (desktop, and Android when NewPipe can't).
String listSearchUrl(String query, {required bool channels}) =>
    Uri.https('www.youtube.com', '/results', {
      'search_query': query,
      // YouTube's own "Type: Channel" / "Type: Playlist" filters.
      'sp': channels ? 'EgIQAg==' : 'EgIQAw==',
    }).toString();

/// Parses NewPipe's or yt-dlp's answer. yt-dlp's search page can mix in
/// videos; only the asked kind is kept.
List<ListHit> parseListSearch(String json, {required bool channels}) {
  final Object? root;
  try {
    root = jsonDecode(json);
  } catch (_) {
    return const [];
  }
  if (root is! Map) return const [];
  final out = <ListHit>[];
  for (final e in root['entries'] as List? ?? const []) {
    if (e is! Map) continue;
    final url = '${e['url'] ?? e['webpage_url'] ?? ''}'.trim();
    final u = Uri.tryParse(url);
    if (u == null || !u.hasScheme) continue;
    final isChannel = _isChannelHit(e, u);
    final isPlaylist = !isChannel && _isPlaylistHit(e, u);
    if (channels ? !isChannel : !isPlaylist) continue;
    if (out.any((h) => h.url == url)) continue;
    final title = '${e['title'] ?? e['channel'] ?? ''}'.trim();
    if (title.isEmpty) continue;
    out.add(
      ListHit(
        channel: isChannel,
        title: title,
        url: url,
        owner: '${e['channel'] ?? e['uploader'] ?? ''}'.trim(),
        videos: _int(e['playlist_count'] ?? e['video_count']),
        subscribers: _int(e['channel_follower_count']),
        thumb: _thumb(e),
      ),
    );
  }
  return out;
}

bool _isChannelHit(Map e, Uri u) {
  if (e['_type'] == 'channel') return true;
  final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
  if (seg.isEmpty) return false;
  return seg.first.startsWith('@') ||
      (const {'channel', 'c', 'user'}.contains(seg.first) && seg.length >= 2);
}

bool _isPlaylistHit(Map e, Uri u) =>
    e['_type'] == 'playlist' ||
    (u.path == '/playlist' && u.queryParameters['list'] != null);

int? _int(Object? v) => v is num && v >= 0 ? v.toInt() : null;

String? _thumb(Map e) {
  final t = e['thumbnail'];
  if (t is String && t.isNotEmpty) return _https(t);
  final list = e['thumbnails'];
  if (list is List && list.isNotEmpty) {
    final last = list.last;
    if (last is Map && last['url'] is String) return _https(last['url']);
  }
  return null;
}

String _https(String url) => url.startsWith('//') ? 'https:$url' : url;

/// A YouTube video link opened from a playlist (`watch?v=…&list=…`): the
/// playlist's own link, or null. YouTube's mixes (RD…) and the person's
/// private lists (WL, LL) can't be read as a whole.
String? playlistOfVideo(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null) return null;
  final h = u.host.toLowerCase();
  final yt =
      h == 'youtu.be' || h == 'youtube.com' || h.endsWith('.youtube.com');
  if (!yt) return null;
  if (u.path == '/playlist') return null;
  final id = u.queryParameters['list'];
  if (id == null || id.length < 10) return null;
  if (id.startsWith('RD') || id == 'WL' || id == 'LL') return null;
  return 'https://www.youtube.com/playlist?list=$id';
}

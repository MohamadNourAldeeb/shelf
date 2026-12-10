import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/settings.dart';
import '../platform/platform_bridge.dart';

/// One YouTube video in the Listen tab.
@immutable
class ListenResult {
  const ListenResult({
    required this.id,
    required this.title,
    required this.channel,
    required this.url,
    this.seconds,
  });

  final String id;
  final String title;
  final String channel;
  final String url;
  final int? seconds;

  String get thumb => 'https://i.ytimg.com/vi/$id/hqdefault.jpg';

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'channel': channel,
    'url': url,
    'duration': seconds,
  };

  static ListenResult? fromJson(Map<String, Object?> m) {
    final id = m['id'] as String?;
    if (id == null || !RegExp(r'^[\w-]{11}$').hasMatch(id)) return null;
    final d = m['duration'];
    return ListenResult(
      id: id,
      title: (m['title'] as String? ?? '').trim(),
      channel: ((m['channel'] ?? m['uploader']) as String? ?? '').trim(),
      url: 'https://www.youtube.com/watch?v=$id',
      seconds: d is num && d > 0 ? d.round() : null,
    );
  }

  /// A transient player item that streams this video's sound.
  Item toItem() => Item(
    url: url,
    normalizedUrl: url,
    title: title.isEmpty ? url : title,
    extension: 'm4a',
    kind: MediaKind.audio,
    state: DownloadState.completed,
    createdAt: DateTime.now(),
    queueOrder: 0,
    durationMs: seconds == null ? null : seconds! * 1000,
    thumbUrl: thumb,
    artist: channel,
    stream: true,
  );

  static ListenResult fromItem(Item item) {
    final id = videoIdOf(item.url) ?? '';
    return ListenResult(
      id: id,
      title: item.title,
      channel: item.artist ?? '',
      url: item.url,
      seconds: item.durationMs == null ? null : item.durationMs! ~/ 1000,
    );
  }
}

/// The 11-character video id of a YouTube link, or null.
String? videoIdOf(String text) {
  final t = text.trim();
  for (final re in [
    RegExp(r'(?:youtube\.com|youtube-nocookie\.com)/.*[?&]v=([\w-]{11})'),
    RegExp(r'youtu\.be/([\w-]{11})'),
    RegExp(r'youtube\.com/(?:shorts|live|embed)/([\w-]{11})'),
  ]) {
    final m = re.firstMatch(t);
    if (m != null) return m.group(1);
  }
  return null;
}

/// Parses either answer of [PlatformBridge.siteSearch].
List<ListenResult> parseSearch(String json) {
  final root = jsonDecode(json);
  if (root is! Map) return const [];
  final list = (root['shelf_search'] ?? root['entries']) as List? ?? const [];
  final out = <ListenResult>[];
  for (final e in list) {
    if (e is! Map) continue;
    final r = ListenResult.fromJson(Map<String, Object?>.from(e));
    if (r != null && out.every((x) => x.id != r.id)) out.add(r);
  }
  return out;
}

/// Picks the address to stream from `yt-dlp -J` (or NewPipe's) answer: the
/// best sound-only stream, m4a first since every player reads it.
({String url, Map<String, String> headers, String ext}) pickAudioStream(
  String json,
) {
  final root = jsonDecode(json) as Map<String, dynamic>;
  // Streams made of pieces (HLS/DASH manifests) need more than a URL.
  final formats = _playable(root);
  bool audioOnly(Map<String, dynamic> f) =>
      (f['vcodec'] ?? 'none') == 'none' && (f['acodec'] ?? 'none') != 'none';
  num rate(Map<String, dynamic> f) =>
      (f['abr'] as num?) ?? (f['tbr'] as num?) ?? 0;
  final audio = formats.where(audioOnly).toList()
    ..sort((a, b) {
      final am = a['ext'] == 'm4a' ? 1 : 0;
      final bm = b['ext'] == 'm4a' ? 1 : 0;
      if (am != bm) return bm - am;
      return rate(b).compareTo(rate(a));
    });
  // No sound-only stream: a muxed one plays as sound too.
  final muxed =
      formats
          .where(
            (f) =>
                (f['vcodec'] ?? 'none') != 'none' &&
                (f['acodec'] ?? 'none') != 'none',
          )
          .toList()
        ..sort(
          (a, b) => ((a['height'] as num?) ?? 0).compareTo(
            (b['height'] as num?) ?? 0,
          ),
        );
  final pick = audio.isNotEmpty
      ? audio.first
      : (muxed.isNotEmpty ? muxed.first : null);
  if (pick == null) throw const FormatException('no playable stream');
  return _streamOf(root, pick);
}

/// The picture-and-sound stream for watching (the صوت | فيديو switch): one
/// file with both, as sharp as 720p allows, MP4 first. Split DASH streams
/// would need a muxer, so they are left out.
({String url, Map<String, String> headers, String ext}) pickVideoStream(
  String json,
) {
  final root = jsonDecode(json) as Map<String, dynamic>;
  final muxed = _playable(root)
      .where(
        (f) =>
            (f['vcodec'] ?? 'none') != 'none' &&
            (f['acodec'] ?? 'none') != 'none',
      )
      .toList();
  if (muxed.isEmpty) throw const FormatException('no video stream');
  int h(Map<String, dynamic> f) => ((f['height'] as num?) ?? 0).toInt();
  int score(Map<String, dynamic> f) {
    final height = h(f);
    // Up to 720p the sharper the better; past it, smaller wins (data).
    final fit = height <= 720 ? height : 720 - (height - 720);
    return fit * 2 + (f['ext'] == 'mp4' ? 1 : 0);
  }

  muxed.sort((a, b) => score(b).compareTo(score(a)));
  return _streamOf(root, muxed.first);
}

List<Map<String, dynamic>> _playable(Map<String, dynamic> root) =>
    (root['formats'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((f) => (f['url'] as String? ?? '').startsWith('http'))
        .where((f) {
          final proto = f['protocol'] as String? ?? 'https';
          return proto == 'https' || proto == 'http';
        })
        .toList();

({String url, Map<String, String> headers, String ext}) _streamOf(
  Map<String, dynamic> root,
  Map<String, dynamic> pick,
) {
  final headers = <String, String>{};
  final h = pick['http_headers'] ?? root['http_headers'];
  if (h is Map) {
    for (final e in h.entries) {
      final k = '${e.key}';
      // Only what the server checks; the player sets the rest.
      if (k == 'User-Agent' ||
          k == 'Referer' ||
          k == 'Origin' ||
          k == 'Cookie') {
        headers[k] = '${e.value}';
      }
    }
  }
  return (url: pick['url'] as String, headers: headers, ext: '${pick['ext']}');
}

/// Search, resolve and the "listened lately" list.
class ListenService extends ChangeNotifier {
  ListenService({required this.bridge, required this.settings});

  final PlatformBridge bridge;
  final Settings settings;

  static const _recentKey = 'listenRecent';
  static const maxRecent = 12;

  Future<List<ListenResult>> search(String query) async =>
      parseSearch(await bridge.siteSearch(query));

  /// For [PlayerController.resolveStream].
  // The last answers, so flipping between sound and picture is quick.
  // Stream links expire after some hours; 20 minutes is well inside that.
  final _info = <String, (String, DateTime)>{};

  Future<String> _infoFor(String url) async {
    final hit = _info[url];
    if (hit != null &&
        DateTime.now().difference(hit.$2) < const Duration(minutes: 20)) {
      return hit.$1;
    }
    final json = await bridge.siteInfo(url);
    if (_info.length > 16) _info.clear();
    _info[url] = (json, DateTime.now());
    return json;
  }

  /// The picture stream for the video player.
  Future<({String url, Map<String, String> headers})> resolveVideo(
    Item item,
  ) async {
    final s = pickVideoStream(await _infoFor(item.url));
    return (url: s.url, headers: s.headers);
  }

  Future<({String url, Map<String, String> headers})> resolve(Item item) async {
    final json = await _infoFor(item.url);
    final s = pickAudioStream(json);
    // A pasted link starts with no name: take it from the answer.
    if (item.title == item.url || (item.artist ?? '').isEmpty) {
      try {
        final root = jsonDecode(json) as Map<String, dynamic>;
        final t = (root['title'] as String? ?? '').trim();
        if (item.title == item.url && t.isNotEmpty) item.title = t;
        final a = ((root['channel'] ?? root['uploader']) as String? ?? '')
            .trim();
        if (a.isNotEmpty) item.artist = a;
        final d = root['duration'];
        if (item.durationMs == null && d is num) {
          item.durationMs = (d * 1000).round();
        }
      } catch (_) {}
    }
    remember(ListenResult.fromItem(item));
    return (url: s.url, headers: s.headers);
  }

  List<ListenResult> get recent {
    final raw = settings.raw(_recentKey);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          if (e is Map) ?ListenResult.fromJson(Map<String, Object?>.from(e)),
      ];
    } catch (_) {
      return const [];
    }
  }

  void remember(ListenResult r) {
    if (r.id.isEmpty) return;
    final list = [r, ...recent.where((x) => x.id != r.id)].take(maxRecent);
    settings.setRaw(_recentKey, jsonEncode([for (final x in list) x.toJson()]));
    notifyListeners();
  }

  void clearRecent() {
    settings.setRaw(_recentKey, '[]');
    notifyListeners();
  }
}

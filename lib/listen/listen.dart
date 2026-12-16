import 'dart:async';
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

/// NewPipe's next page from a [PlatformBridge.siteSearch] answer, if any.
String? parseNext(String json) {
  final root = jsonDecode(json);
  if (root is! Map) return null;
  final next = root['shelf_next'];
  return next is String && next.isNotEmpty ? next : null;
}

/// One page of results, and how to ask for the next.
class SearchPage {
  const SearchPage(this.results, {this.next, this.more = true});
  final List<ListenResult> results;

  /// NewPipe's page token; null when yt-dlp answered.
  final String? next;

  /// False when the source said there is nothing more.
  final bool more;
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
/// best sound-only stream, m4a first since every player reads it. A video
/// with several sound tracks (YouTube's auto-dubbing) plays its original
/// one, never a dubbed or described one.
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
      final lang = languagePreference(b).compareTo(languagePreference(a));
      if (lang != 0) return lang;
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
  String json, {
  int maxHeight = 720,
}) {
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
    // The data saver (0.5) lowers that ceiling.
    final fit = height <= maxHeight ? height : maxHeight - (height - maxHeight);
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

/// YouTube's related videos in a siteInfo answer (Android's NewPipe adds
/// them as `shelf_related`; yt-dlp has none).
List<ListenResult> parseRelated(String json, {String? except}) {
  try {
    final root = jsonDecode(json);
    if (root is! Map) return const [];
    final out = <ListenResult>[];
    for (final e in root['shelf_related'] as List? ?? const []) {
      if (e is! Map) continue;
      final r = ListenResult.fromJson(Map<String, Object?>.from(e));
      if (r != null && r.id != except && out.every((x) => x.id != r.id)) {
        out.add(r);
      }
    }
    return out;
  } catch (_) {
    return const [];
  }
}

/// Search, resolve and the "listened lately" list.
class ListenService extends ChangeNotifier {
  ListenService({required this.bridge, required this.settings});

  final PlatformBridge bridge;
  final Settings settings;

  /// A finished download of this link, if any (set by Services): played
  /// from the phone, with no internet (George).
  Future<Item?> Function(String url, String? youtubeId)? findSaved;

  /// How long the library look may take before the song streams instead.
  Duration savedLookupLimit = const Duration(seconds: 2);

  /// Ids of videos playing from the library now, for the player's label.
  final playingSaved = <String>{};

  /// The highest picture height to stream (0.5: the data saver lowers it).
  int Function() maxVideoHeight = () => 720;

  static const _recentKey = 'listenRecent';
  static const maxRecent = 12;

  Future<List<ListenResult>> search(String query) async =>
      (await searchPage(query)).results;

  /// The first page, with what [searchMore] needs.
  Future<SearchPage> searchPage(String query) async {
    final json = await bridge.siteSearch(query);
    final results = parseSearch(json);
    return SearchPage(results, next: parseNext(json), more: results.isNotEmpty);
  }

  /// Hard stop for the endless list; yt-dlp asks again from the top.
  static const maxResults = 200;

  /// The page after [have] (0.4.5): NewPipe's [next] token, else yt-dlp for
  /// the first `have + 20` again. Only new ids come back.
  Future<SearchPage> searchMore(
    String query,
    List<ListenResult> have, {
    String? next,
  }) async {
    if (have.length >= maxResults) return const SearchPage([], more: false);
    final json = next != null
        ? await bridge.siteSearch(query, next: next)
        : await bridge.siteSearch(query, count: have.length + 20);
    final seen = {for (final r in have) r.id};
    final fresh = [
      for (final r in parseSearch(json))
        if (seen.add(r.id)) r,
    ];
    final token = parseNext(json);
    return SearchPage(
      fresh,
      next: token,
      more: fresh.isNotEmpty && (next == null || token != null),
    );
  }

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

  /// The picture-and-sound stream, small, for when YouTube won't give the
  /// sound-only one: the audio player plays its sound (George, 0.5.8).
  Future<({String url, Map<String, String> headers})?> fallbackAudio(
    Item item,
  ) async {
    try {
      final s = pickVideoStream(await _infoFor(item.url), maxHeight: 360);
      return (url: s.url, headers: s.headers);
    } on FormatException {
      return null;
    }
  }

  /// The picture stream for the video player. Android's quick answer may
  /// have no picture-and-sound stream; yt-dlp's full one is asked then.
  Future<({String url, Map<String, String> headers})> resolveVideo(
    Item item,
  ) async {
    try {
      final s = pickVideoStream(
        await _infoFor(item.url),
        maxHeight: maxVideoHeight(),
      );
      return (url: s.url, headers: s.headers);
    } on FormatException {
      final s = pickVideoStream(
        await _fullInfoFor(item.url),
        maxHeight: maxVideoHeight(),
      );
      return (url: s.url, headers: s.headers);
    }
  }

  // yt-dlp's full answers (slow on phones: many seconds), kept like [_info]
  // and shared while one is on its way, so a tap never waits for a second.
  final _full = <String, (Future<String>, DateTime)>{};

  Future<String> _fullInfoFor(String url) {
    final hit = _full[url];
    if (hit != null &&
        DateTime.now().difference(hit.$2) < const Duration(minutes: 20)) {
      return hit.$1;
    }
    final f = bridge.siteInfo(url, full: true);
    if (_full.length > 8) _full.clear();
    _full[url] = (f, DateTime.now());
    // A failed answer is not kept: the next tap asks again.
    f.catchError((Object _) {
      if (_full[url]?.$1 == f) _full.remove(url);
      return '';
    });
    return f;
  }

  /// The player with the «صوت | فيديو» switch is on screen: get the video
  /// ready now, so tapping «فيديو» opens it at once. Only when the quick
  /// answer has no picture-and-sound stream, since that one needs yt-dlp's
  /// full answer (the slow part, George 0.4.x).
  Future<void> prepareVideo(Item item) async {
    try {
      final json = await _infoFor(item.url);
      try {
        pickVideoStream(json);
        return;
      } on FormatException {
        await _fullInfoFor(item.url);
      }
    } catch (_) {}
  }

  // ---- suggestions and autoplay (0.4.2) ----------------------------------

  /// YouTube's suggestions for the song playing now.
  final related = ValueNotifier<List<ListenResult>>(const []);
  String? _relatedFor;

  /// Played in this run, so autoplay never loops back.
  final _played = <String>{};

  static const _autoplayKey = 'listenAutoplay';

  /// After a song, play a suggestion. On unless turned off.
  bool get autoplay => settings.raw(_autoplayKey) != '0';
  set autoplay(bool on) {
    settings.setRaw(_autoplayKey, on ? '1' : '0');
    notifyListeners();
  }

  /// For [PlayerController.streamNext]: the first suggestion not heard yet.
  Item? nextFor(Item current) {
    final id = videoIdOf(current.url);
    if (id == null || _relatedFor != id) return null;
    for (final r in related.value) {
      if (!_played.contains(r.id)) return r.toItem();
    }
    return null;
  }

  Future<void> _loadRelated(String id, String json, Item item) async {
    if (_relatedFor != id) {
      _relatedFor = id;
      related.value = const [];
    }
    var list = parseRelated(json, except: id);
    if (list.isEmpty) {
      // yt-dlp gives no suggestions: search for more of the same instead.
      try {
        final q = [
          item.artist ?? '',
          item.title,
        ].where((x) => x.trim().isNotEmpty).join(' ');
        list = (await search(q)).where((r) => r.id != id).toList();
      } catch (_) {}
    }
    if (_relatedFor == id) related.value = list;
  }

  Future<({String url, Map<String, String> headers})> resolve(Item item) async {
    final saved = await _savedCopy(item);
    if (saved != null) return saved;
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
    final id = videoIdOf(item.url);
    if (id != null) {
      _played.add(id);
      if (_relatedFor != id || related.value.isEmpty) {
        unawaited(_loadRelated(id, json, item));
      }
    }
    return (url: s.url, headers: s.headers);
  }

  /// Already in the library: the file on the phone, same player, same
  /// «التالي» (George: no download again, works with no internet).
  Future<({String url, Map<String, String> headers})?> _savedCopy(
    Item item,
  ) async {
    final find = findSaved;
    if (find == null) return null;
    final id = videoIdOf(item.url);
    Item? local;
    try {
      // Never holds the song up: a slow look (a busy database or file
      // check) just streams it as before (George: songs stuck loading).
      local = await () async {
        final hit = await find(item.url, id);
        if (hit == null || !await bridge.exists(hit.mediaRef!)) return null;
        return hit;
      }().timeout(savedLookupLimit);
    } catch (_) {
      return null;
    }
    if (local == null) return null;
    if (item.title == item.url || item.title.isEmpty) item.title = local.title;
    if ((item.artist ?? '').isEmpty) item.artist = local.artist;
    item.durationMs ??= local.durationMs;
    remember(ListenResult.fromItem(item));
    if (id != null) {
      _played.add(id);
      playingSaved.add(id);
      notifyListeners();
      // Suggestions still come when there is internet; quietly otherwise.
      if (_relatedFor != id || related.value.isEmpty) {
        unawaited(() async {
          try {
            await _loadRelated(id, await _infoFor(item.url), item);
          } catch (_) {}
        }());
      }
    }
    return (url: local.mediaRef!, headers: const <String, String>{});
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

/// How much a stream's sound track is wanted, on yt-dlp's scale: 10 for the
/// original track, 5 for the default, -1 for a dubbed one, -10 for audio
/// description. Unknown counts as 0, so single-track videos are unaffected.
int languagePreference(Map<String, dynamic> f) =>
    (f['language_preference'] as num?)?.toInt() ?? 0;

import 'dart:convert';

import '../data/settings.dart';

/// Links caught in the in-app browser often only answer when the request
/// says which page it came from (the Referer). This remembers that page for
/// each caught link, so the probe, the download and yt-dlp can send it.
/// Kept in the settings table, so a resumed download still has it.
class RequestHints {
  RequestHints._();

  static const _max = 80;
  static final Map<String, String> _referers = {};
  static Settings? _settings;

  /// A phone browser's name: some sites refuse anything else.
  static const userAgent =
      'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  static void load(Settings settings) {
    _settings = settings;
    _referers.clear();
    try {
      final saved = jsonDecode(settings.requestHints) as Map<String, dynamic>;
      for (final e in saved.entries) {
        if (e.value is String) _referers[e.key] = e.value as String;
      }
    } catch (_) {}
  }

  static void remember(String url, String referer) {
    if (url == referer || !referer.startsWith('http')) return;
    _referers.remove(url);
    _referers[url] = referer;
    while (_referers.length > _max) {
      _referers.remove(_referers.keys.first);
    }
    _settings?.requestHints = jsonEncode(_referers);
  }

  static String? refererFor(String url) => _referers[url];

  // The browser's cookies and user agent for a caught link (memory only:
  // the browser is private, its cookies go when the app restarts).
  static final Map<String, String> _cookies = {};
  static final Map<String, String> _agents = {};

  static void rememberBrowser(String url, {String? cookies, String? agent}) {
    if (cookies != null && cookies.isNotEmpty) _cookies[url] = cookies;
    if (agent != null && agent.isNotEmpty) _agents[url] = agent;
    while (_cookies.length > _max) {
      _cookies.remove(_cookies.keys.first);
    }
    while (_agents.length > _max) {
      _agents.remove(_agents.keys.first);
    }
  }

  static String? cookiesFor(String url) => _cookies[url];

  /// The browser's own agent when it caught the link, else a phone's.
  static String agentFor(String url) => _agents[url] ?? userAgent;

  static final Set<String> _anyFile = {};

  /// The user asked for this exact link as a file (long press in the
  /// browser), so the probe takes any type except a web page.
  static void allowAnyFile(String url) => _anyFile.add(url);

  static bool anyFileAllowed(String url) => _anyFile.contains(url);
}

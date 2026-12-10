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

  static final Set<String> _anyFile = {};

  /// The user asked for this exact link as a file (long press in the
  /// browser), so the probe takes any type except a web page.
  static void allowAnyFile(String url) => _anyFile.add(url);

  static bool anyFileAllowed(String url) => _anyFile.contains(url);
}

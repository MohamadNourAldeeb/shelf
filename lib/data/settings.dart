import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'item_repository.dart';

enum NetworkPolicy { any, unmeteredOnly }

enum DefaultFormat { ask, video, audioOnly }

enum AppLanguage { system, ar, en }

/// FR-45 settings, stored on-device in the `settings` table.
class Settings extends ChangeNotifier {
  Settings._(this._db, this._values);

  final Database _db;
  final Map<String, String> _values;

  static Future<Settings> load(Database db) async {
    final rows = await db.query('settings');
    return Settings._(db, {
      for (final r in rows) r['key'] as String: r['value'] as String,
    });
  }

  String? _get(String key) => _values[key];

  Future<void> _set(String key, Object value) async {
    _values[key] = value.toString();
    notifyListeners();
    await _db.insert('settings', {
      'key': key,
      'value': value.toString(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  T _enum<T extends Enum>(List<T> values, String key, T fallback) =>
      values.asNameMap()[_get(key)] ?? fallback;

  NetworkPolicy get networkPolicy =>
      _enum(NetworkPolicy.values, 'network', NetworkPolicy.any);
  set networkPolicy(NetworkPolicy v) => _set('network', v.name);

  bool get askLargeOnMetered => _get('askLarge') != 'false';
  set askLargeOnMetered(bool v) => _set('askLarge', v);

  int get maxConcurrent => int.tryParse(_get('concurrent') ?? '') ?? 2;
  set maxConcurrent(int v) => _set('concurrent', v.clamp(1, 3));

  int get defaultParts => int.tryParse(_get('parts') ?? '') ?? 4;
  set defaultParts(int v) => _set('parts', v);

  ThemeMode get themeMode => _enum(ThemeMode.values, 'theme', ThemeMode.system);
  set themeMode(ThemeMode v) => _set('theme', v.name);

  AppLanguage get language =>
      _enum(AppLanguage.values, 'language', AppLanguage.system);
  set language(AppLanguage v) => _set('language', v.name);

  DefaultFormat get defaultFormat =>
      _enum(DefaultFormat.values, 'format', DefaultFormat.ask);
  set defaultFormat(DefaultFormat v) => _set('format', v.name);

  /// The folder the person chose for finished files; null = the default places.
  /// Android: a folder name under Download. Windows: a full path.
  String? get saveRoot {
    final v = _get('saveRoot');
    return v == null || v.isEmpty ? null : v;
  }

  set saveRoot(String? v) => _set('saveRoot', v ?? '');

  /// One folder per platform (YouTube, Instagram...) for video and audio.
  bool get perPlatform => _get('perPlatform') != 'false';
  set perPlatform(bool v) => _set('perPlatform', v);

  /// Free-form values for features that keep their own format (JSON).
  String? raw(String key) => _get(key);
  void setRaw(String key, String value) => _set(key, value);

  /// First-run tours already shown, by screen (0.4.1).
  bool tourSeen(String id) => _get('tour.$id') == 'true';
  void markTourSeen(String id) => _set('tour.$id', true);

  /// "Show the tours again": every screen explains itself once more.
  Future<void> resetTours() async {
    final keys = _values.keys.where((k) => k.startsWith('tour.')).toList();
    for (final k in keys) {
      _values.remove(k);
    }
    notifyListeners();
    await _db.delete('settings', where: "key LIKE 'tour.%'");
  }

  LibrarySort get librarySort =>
      _enum(LibrarySort.values, 'sort', LibrarySort.dateAdded);
  set librarySort(LibrarySort v) => _set('sort', v.name);

  /// Last clipboard clip we already offered (FR-5), by timestamp or text hash.
  String? get lastOfferedClip => _get('lastClip');
  set lastOfferedClip(String? v) => _set('lastClip', v ?? '');

  bool get notificationBannerDismissed => _get('notifBanner') == 'true';
  set notificationBannerDismissed(bool v) => _set('notifBanner', v);

  /// Windows close behaviour: null = ask.
  bool? get minimizeOnClose => switch (_get('closeMin')) {
    'true' => true,
    'false' => false,
    _ => null,
  };
  set minimizeOnClose(bool? v) => _set('closeMin', v?.toString() ?? '');

  /// App lock with device biometrics or PIN (George's request).
  bool get appLock => _get('lock') == 'true';
  set appLock(bool v) => _set('lock', v);

  /// Last time yt-dlp was checked for updates (auto, every 3 days).
  DateTime? get siteEngineChecked =>
      int.tryParse(_get('siteChecked') ?? '') == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(int.parse(_get('siteChecked')!));
  set siteEngineChecked(DateTime? v) =>
      _set('siteChecked', v?.millisecondsSinceEpoch.toString() ?? '');

  /// S8: the three first-launch steps were shown (or skipped).
  bool get onboarded => _get('onboarded') == 'true';
  set onboarded(bool v) => _set('onboarded', v);

  /// Referers for links caught in the in-app browser (see RequestHints).
  String get requestHints => _get('hints') ?? '{}';
  set requestHints(String v) => _set('hints', v);

  /// Desktop sidebar open (true) or collapsed to icons.
  bool get sidebarOpen => _get('sidebar') != 'false';
  set sidebarOpen(bool v) => _set('sidebar', v);

  /// FR-5b: floating bubble over other apps (Android, off by default).
  bool get bubble => _get('bubble') == 'true';
  set bubble(bool v) => _set('bubble', v);

  /// Seconds in the background before the lock returns: 0, 60 (default) or 300.
  int get lockAfterSeconds => int.tryParse(_get('lockAfter') ?? '') ?? 60;
  set lockAfterSeconds(int v) => _set('lockAfter', v);

  double get playbackSpeed => double.tryParse(_get('speed') ?? '') ?? 1.0;
  set playbackSpeed(double v) => _set('speed', v);
}

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'item_repository.dart';

enum NetworkPolicy { any, unmeteredOnly }

enum DefaultFormat { ask, video, audioOnly }

enum AppLanguage { system, ar, en }

/// When deferred downloads start (0.5): inside the night window, or at one
/// time of day.
enum DeferMode { night, time }

/// When the data saver lowers the quality (0.5).
enum SaverMode { auto, mobileOnly, always }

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

  /// The in-app browser's ad blocker (on by default, George).
  bool get adBlock => _get('adBlock') != 'false';
  set adBlock(bool v) => _set('adBlock', v);

  /// FR-5b: floating bubble over other apps (Android, off by default).
  bool get bubble => _get('bubble') == 'true';
  set bubble(bool v) => _set('bubble', v);

  /// Seconds in the background before the lock returns: 0, 60 (default) or 300.
  int get lockAfterSeconds => int.tryParse(_get('lockAfter') ?? '') ?? 60;
  set lockAfterSeconds(int v) => _set('lockAfter', v);

  /// Desktop: a typed proxy ('' = use Windows' own, see NetProxy).
  String get proxy => _get('proxy') ?? '';
  set proxy(String v) => _set('proxy', v.trim());

  // ---- download scheduling (0.5) ------------------------------------------

  DeferMode get deferMode =>
      _enum(DeferMode.values, 'schedMode', DeferMode.night);
  set deferMode(DeferMode v) => _set('schedMode', v.name);

  /// The night window, in minutes after midnight. Default 1:00 to 7:00.
  int get nightFrom => int.tryParse(_get('schedFrom') ?? '') ?? 60;
  set nightFrom(int v) => _set('schedFrom', v % 1440);
  int get nightTo => int.tryParse(_get('schedTo') ?? '') ?? 420;
  set nightTo(int v) => _set('schedTo', v % 1440);

  /// "At a set time": minutes after midnight. Default 2:00.
  int get deferAt => int.tryParse(_get('schedAt') ?? '') ?? 120;
  set deferAt(int v) => _set('schedAt', v % 1440);

  /// Scheduled downloads run only while charging (on by default, design).
  bool get schedCharging => _get('schedCharge') != 'false';
  set schedCharging(bool v) => _set('schedCharge', v);

  /// Scheduled downloads run only on Wi-Fi (unmetered).
  bool get schedWifi => _get('schedWifi') == 'true';
  set schedWifi(bool v) => _set('schedWifi', v);

  /// Daily data cap for all downloads; 0 = no cap.
  bool get capOn => _get('capOn') == 'true';
  set capOn(bool v) => _set('capOn', v);
  int get capMb => int.tryParse(_get('capMb') ?? '') ?? 2000;
  set capMb(int v) => _set('capMb', v);
  int? get capBytes => capOn && capMb > 0 ? capMb * 1000 * 1000 : null;

  /// Bytes downloaded today ([usageDay] is yyyy-mm-dd). Written without
  /// telling listeners: it changes every second.
  String get usageDay => _get('usageDay') ?? '';
  int get usageBytes => int.tryParse(_get('usageBytes') ?? '') ?? 0;
  Future<void> saveUsage(String day, int bytes) async {
    _values['usageDay'] = day;
    _values['usageBytes'] = '$bytes';
    await _db.insert('settings', {
      'key': 'usageDay',
      'value': day,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _db.insert('settings', {
      'key': 'usageBytes',
      'value': '$bytes',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// "Override the cap" was pressed on this day (yyyy-mm-dd).
  String get capOverrideDay => _get('capOverride') ?? '';
  set capOverrideDay(String v) => _set('capOverride', v);

  /// The exact-alarm permission was asked for once already.
  bool get exactAlarmAsked => _get('exactAsked') == 'true';
  set exactAlarmAsked(bool v) => _set('exactAsked', v);

  // ---- data saver (0.5) ---------------------------------------------------

  bool get saverOn => _get('saver') == 'true';
  set saverOn(bool v) => _set('saver', v);

  SaverMode get saverMode =>
      _enum(SaverMode.values, 'saverMode', SaverMode.auto);
  set saverMode(SaverMode v) => _set('saverMode', v.name);

  /// The highest video height while saving: 360, 480 (default) or 720.
  int get saverHeight => int.tryParse(_get('saverHeight') ?? '') ?? 480;
  set saverHeight(int v) => _set('saverHeight', v);

  /// Smaller thumbnails in search and results.
  bool get saverThumbs => _get('saverThumbs') != 'false';
  set saverThumbs(bool v) => _set('saverThumbs', v);

  /// Bytes saved this month ([saverMonth] is yyyy-mm).
  String get saverMonth => _get('saverMonth') ?? '';
  int get saverBytes => int.tryParse(_get('saverBytes') ?? '') ?? 0;
  void addSaved(String month, int bytes) {
    final base = saverMonth == month ? saverBytes : 0;
    if (saverMonth != month) _set('saverMonth', month);
    _set('saverBytes', base + bytes);
  }

  double get playbackSpeed => double.tryParse(_get('speed') ?? '') ?? 1.0;
  set playbackSpeed(double v) => _set('speed', v);

  // ---- widgets (C47) ------------------------------------------------------

  /// Android: the «حديث اليوم» home-screen widget is offered (on by default).
  bool get hadithWidget => _get('hadithWidget') != 'false';
  set hadithWidget(bool v) => _set('hadithWidget', v);

  /// Windows desktop widgets: «حديث اليوم» and «يُشغَّل الآن» (off until
  /// turned on from Settings or the tray), kept above other windows, and the
  /// player's small size.
  bool get deskHadith => _get('deskHadith') == 'true';
  set deskHadith(bool v) => _set('deskHadith', v);
  bool get deskPlayer => _get('deskPlayer') == 'true';
  set deskPlayer(bool v) => _set('deskPlayer', v);
  bool get deskPinned => _get('deskPinned') == 'true';
  set deskPinned(bool v) => _set('deskPinned', v);
  bool get deskPlayerMini => _get('deskMini') == 'true';
  set deskPlayerMini(bool v) => _set('deskMini', v);

  /// Where a desktop widget was left ("x,y" in screen pixels).
  (int, int)? deskPosition(String widget) {
    final parts = (_get('deskPos.$widget') ?? '').split(',');
    if (parts.length != 2) return null;
    final x = int.tryParse(parts[0]), y = int.tryParse(parts[1]);
    return x == null || y == null ? null : (x, y);
  }

  void setDeskPosition(String widget, int x, int y) =>
      _set('deskPos.$widget', '$x,$y');
}

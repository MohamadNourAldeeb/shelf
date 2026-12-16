// window_manager 0.7 keeps the 0.5 API under legacy.dart; we use it until the
// native API (nativeapi) settles. Tracked in docs/DECISIONS.md.
// ignore_for_file: deprecated_member_use

import '../engine/list_search.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:local_notifier/local_notifier.dart';
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/legacy.dart';

import '../core/save_folders.dart';
import '../core/urls.dart';
import '../data/models.dart';
import '../data/playlists.dart';
import 'platform_bridge.dart';
import 'power_windows.dart';
import 'site_engine_desktop.dart';

/// Windows (and, untested, Linux/macOS) implementation (section 3A).
///
/// Files go to the user's Music\Shelf, Videos\Shelf, Pictures\Shelf and
/// Downloads\Shelf. Partial data is a
/// `.part` file next to the final file, renamed on completion.
class DesktopBridge implements PlatformBridge {
  final _shared = StreamController<String>.broadcast();
  final _actions = StreamController<({String action, int? id})>.broadcast();
  String? _musicDir;
  String? _videoDir;
  String? _imageDir;
  String? _fileDir;

  @override
  bool get isDesktop => true;

  @override
  Future<void> init() async {
    _musicDir = p.join(await _knownFolder('My Music', 'Music'), 'Shelf');
    _videoDir = p.join(await _knownFolder('My Video', 'Videos'), 'Shelf');
    _imageDir = p.join(await _knownFolder('My Pictures', 'Pictures'), 'Shelf');
    // Downloads has no friendly registry name, only its known-folder GUID.
    _fileDir = p.join(
      await _knownFolder('{374DE290-123F-4565-9164-39C4925E467B}', 'Downloads'),
      'Shelf',
    );
  }

  /// Reads the real location of a Known Folder from the registry, so
  /// OneDrive-redirected folders work, and falls back to %USERPROFILE%.
  Future<String> _knownFolder(String registryName, String fallback) async {
    final home =
        Platform.environment['USERPROFILE'] ??
        Platform.environment['HOME'] ??
        '.';
    if (Platform.isWindows) {
      try {
        final r = await Process.run('reg', [
          'query',
          r'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders',
          '/v',
          registryName,
        ]);
        final line = (r.stdout as String)
            .split('\n')
            .firstWhere((l) => l.contains('REG_'), orElse: () => '');
        final match = RegExp(r'REG_(?:EXPAND_)?SZ\s+(.+)$')
            .firstMatch(line.trim());
        if (match != null) {
          return match
              .group(1)!
              .trim()
              .replaceAllMapped(
                RegExp(r'%([^%]+)%'),
                (m) => Platform.environment[m.group(1)!] ?? m.group(0)!,
              );
        }
      } catch (_) {}
    }
    return p.join(home, fallback);
  }

  String _dirFor(MediaKind kind) => switch (kind) {
    MediaKind.audio => _musicDir!,
    MediaKind.video => _videoDir!,
    MediaKind.image => _imageDir!,
    MediaKind.file => _fileDir!,
  };

  /// Default: Videos\Shelf\YouTube, Music\Shelf\YouTube, Pictures\Shelf,
  /// Downloads\Shelf. Custom: `<root>`\Videos\YouTube, `<root>`\Audio\YouTube...
  String saveDirFor(MediaKind kind, {String? root, String? platform}) {
    final sub = kind == MediaKind.video || kind == MediaKind.audio
        ? platform
        : null;
    final base = root == null || root.isEmpty
        ? _dirFor(kind)
        : p.join(root, customKindFolders[kind.name]!);
    if (sub == null) return base;
    // "YouTube/<playlist>" (0.5): one safe folder per part.
    return p.joinAll([
      base,
      for (final part in sub.split('/'))
        if (part.trim().isNotEmpty) safeFolderName(part),
    ]);
  }

  @override
  Future<Directory> partialsDir() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'partials'),
  );

  @override
  Future<String> partialPathFor(
    String fileName,
    MediaKind kind,
    int itemId,
  ) async {
    final dir = _dirFor(kind);
    await Directory(dir).create(recursive: true);
    return p.join(dir, '$fileName.$itemId.part');
  }

  @override
  Future<String> publish({
    required String partialPath,
    required String fileName,
    required String mime,
    required MediaKind kind,
    String? root,
    String? platform,
  }) async {
    final dir = saveDirFor(kind, root: root, platform: platform);
    await Directory(dir).create(recursive: true);
    var (base, ext) = splitExtension(fileName);
    var target = p.join(dir, fileName);
    var n = 1;
    while (await File(target).exists()) {
      target = p.join(dir, '$base ($n)${ext.isEmpty ? '' : '.$ext'}');
      n++;
    }
    try {
      await File(partialPath).rename(target);
    } on FileSystemException {
      // Another drive: copy, then remove the part.
      await File(partialPath).copy(target);
      await File(partialPath).delete();
    }
    return target;
  }

  @override
  Future<bool> exists(String mediaRef) => File(mediaRef).exists();

  @override
  Future<void> deleteMedia(String mediaRef) async {
    final f = File(mediaRef);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<String> rename(String mediaRef, String newFileName) async {
    final target = p.join(p.dirname(mediaRef), newFileName);
    if (target == mediaRef) return mediaRef;
    if (await File(target).exists()) throw NameTakenException();
    await File(mediaRef).rename(target);
    return target;
  }

  @override
  Future<bool> openExternally(String mediaRef, String mime) async {
    try {
      if (Platform.isWindows) {
        await Process.start('explorer.exe', [mediaRef]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [mediaRef]);
      } else {
        await Process.start('xdg-open', [mediaRef]);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> share(List<({String ref, String mime})> files) async {}

  @override
  Future<bool> shareText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  }

  @override
  Future<void> showInFolder(String mediaRef) async {
    if (Platform.isWindows) {
      await Process.start('explorer.exe', ['/select,', mediaRef]);
    } else if (Platform.isMacOS) {
      await Process.start('open', ['-R', mediaRef]);
    } else {
      await Process.start('xdg-open', [p.dirname(mediaRef)]);
    }
  }

  @override
  Future<int?> freeBytes() async {
    if (!Platform.isWindows) return null;
    try {
      final drive = p.rootPrefix(_videoDir!).replaceAll('\\', '');
      final r = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        '(Get-PSDrive -Name ${drive.replaceAll(':', '')}).Free',
      ]);
      return int.tryParse((r.stdout as String).trim());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int?> durationMs(String mediaRef) async => null; // read by the player on first play

  /// ffmpeg (the one yt-dlp uses): copy the sound as it is, else make AAC.
  @override
  Future<({String path, String ext, int bytes, int? durationMs})?> extractAudio(
    String mediaRef,
    String outBase,
  ) async {
    final ffmpeg = await _siteEngine.ffmpeg();
    if (ffmpeg == null) return null;
    final out = '$outBase.m4a';
    for (final codec in [
      ['-c:a', 'copy'],
      ['-c:a', 'aac', '-b:a', '192k'],
    ]) {
      final r = await Process.run(ffmpeg, [
        '-y',
        '-i',
        mediaRef,
        '-vn',
        ...codec,
        out,
      ]);
      if (r.exitCode == 0 && await File(out).exists()) {
        return (
          path: out,
          ext: 'm4a',
          bytes: await File(out).length(),
          durationMs: null,
        );
      }
    }
    return null;
  }

  @override
  String playableUri(String mediaRef) =>
      mediaRef.startsWith('http') ? mediaRef : Uri.file(mediaRef).toString();

  static const _songExts = {
    'mp3',
    'm4a',
    'aac',
    'wav',
    'flac',
    'ogg',
    'opus',
    'wma',
    'amr',
  };

  /// The user's Music folder (Windows: %USERPROFILE%\\Music), the parent
  /// of رف's own Music\\Shelf.
  Directory? get _userMusicDir {
    final shelf = _musicDir;
    final String path;
    if (shelf != null) {
      path = p.dirname(shelf);
    } else {
      final home =
          Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
      if (home == null) return null;
      path = p.join(home, 'Music');
    }
    final d = Directory(path);
    return d.existsSync() ? d : null;
  }

  @override
  Future<bool> deviceAudioAllowed() async => true;

  @override
  Future<bool> requestDeviceAudio() async => true;

  @override
  Future<List<DeviceSong>> deviceSongs() async {
    final dir = _userMusicDir;
    if (dir == null) return const [];
    final out = <DeviceSong>[];
    try {
      await for (final e in dir.list(recursive: true, followLinks: false)) {
        if (e is! File) continue;
        final ext = p.extension(e.path).replaceFirst('.', '').toLowerCase();
        if (!_songExts.contains(ext)) continue;
        final rel = p.relative(e.path, from: dir.path);
        // رف's own downloads are already in the Library.
        if (_musicDir != null && p.isWithin(_musicDir!, e.path)) continue;
        if (p.split(rel).first.toLowerCase() == 'shelf') continue;
        final parent = p.basename(p.dirname(e.path));
        int? size;
        try {
          size = e.lengthSync();
        } catch (_) {}
        out.add(
          DeviceSong(
            uri: e.path,
            title: p.basenameWithoutExtension(e.path),
            folder: parent,
            bytes: size,
          ),
        );
        if (out.length >= 5000) break;
      }
    } catch (_) {}
    return out;
  }

  // Desktop has no reliable change notification without native code; we
  // report online and let failed connections fall back to retries.
  @override
  Stream<NetworkStatus> get networkChanges => const Stream.empty();

  @override
  Future<NetworkStatus> currentNetwork() async {
    try {
      final r = await InternetAddress.lookup('example.com')
          .timeout(const Duration(seconds: 3));
      return NetworkStatus(online: r.isNotEmpty, metered: false);
    } catch (_) {
      return const NetworkStatus(online: false, metered: false);
    }
  }

  @override
  Stream<String> get sharedText => _shared.stream;

  /// Called by the window's drop target and Ctrl+V handler.
  void pushText(String text) => _shared.add(text);

  @override
  Future<({bool hasUrl, String? clipId})> clipboardHint() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final url = data?.text == null ? null : extractFirstUrl(data!.text!);
    return (hasUrl: url != null, clipId: url);
  }

  @override
  Future<bool> usesArabicDigits(String languageCode) async {
    if (!Platform.isWindows || languageCode != 'ar') return false;
    try {
      // "Native digits" substitution setting: 2 = always native.
      final r = await Process.run('reg', [
        'query',
        r'HKCU\Control Panel\International',
        '/v',
        'NumShape',
      ]);
      return (r.stdout as String).contains(RegExp(r'NumShape\s+REG_SZ\s+2'));
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> updateActiveDownloads(
    List<ActiveDownload> active,
    NotificationStrings strings,
  ) async {
    if (!Platform.isWindows) return;
    // Taskbar button progress (section 3A, must).
    final running = active
        .where((a) => a.state == DownloadState.running)
        .toList();
    if (running.isEmpty) {
      await windowManager.setProgressBar(-1);
      return;
    }
    var done = 0, total = 0;
    for (final a in running) {
      if (a.total == null) continue;
      done += a.downloaded;
      total += a.total!;
    }
    await windowManager.setProgressBar(total == 0 ? 0 : done / total);
  }

  // Windows toasts need native code (or an extra package); in this first
  // build completion and failure show in-app, and on the taskbar.
  @override
  Future<void> notifyCompleted({
    required int id,
    required String name,
    required String detail,
    required String ref,
    required String mime,
    required NotificationStrings strings,
  }) async {
    if (!Platform.isWindows) return;
    final toast = LocalNotification(
      identifier: 'done-$id',
      title: strings.values['completedTitle'] ?? '',
      body: '$name\n$detail',
      actions: [
        LocalNotificationAction(text: strings.values['open'] ?? 'Open'),
        LocalNotificationAction(
          text: strings.values['showInFolder'] ?? 'Show in folder',
        ),
      ],
    );
    toast.onClick = _showWindow;
    toast.onClickAction = (i) =>
        i == 0 ? openExternally(ref, mime) : showInFolder(ref);
    await toast.show();
  }

  @override
  Future<void> notifyFailed({
    required int id,
    required String name,
    required String message,
    required NotificationStrings strings,
  }) async {
    if (!Platform.isWindows) return;
    final toast = LocalNotification(
      identifier: 'failed-$id',
      title: strings.values['failedTitle'] ?? '',
      body: '$name\n$message',
      actions: [
        LocalNotificationAction(text: strings.values['retry'] ?? 'Retry'),
      ],
    );
    toast.onClick = _showWindow;
    toast.onClickAction = (_) => _actions.add((action: 'retry', id: id));
    await toast.show();
  }

  Future<void> _showWindow() async {
    await windowManager.show();
    await windowManager.focus();
  }

  @override
  Future<bool> requestNotificationPermission() async => true;

  final _siteEngine = DesktopSiteEngine();

  @override
  Future<bool> siteEngineAvailable() async => await _siteEngine.ytdlp() != null;
  @override
  Future<bool> siteCanMerge() async => await _siteEngine.ffmpeg() != null;
  @override
  Future<String> siteInfo(String url, {bool full = false}) =>
      _siteEngine.info(url);
  @override
  Future<String> siteSearch(String query, {String? next, int count = 20}) =>
      _siteEngine.search(query, count: count);
  @override
  Future<String> siteDownload({
    required int id,
    required String url,
    required String format,
    required String dir,
    required bool merge,
    String? infoJsonPath,
  }) => _siteEngine.download(
    id: id,
    url: url,
    format: format,
    dir: dir,
    merge: merge,
    infoJsonPath: infoJsonPath,
  );
  @override
  Stream<SiteProgress> get siteProgress => _siteEngine.progress;
  @override
  Future<void> siteCancel(int id) => _siteEngine.cancel(id);
  @override
  Future<SiteUpdate> siteEngineUpdate() => _siteEngine.update();
  @override
  Future<String?> siteEngineVersion() => _siteEngine.version();
  @override
  Future<void> siteWarmUp() async {}
  @override
  Future<String?> lastCrash() async => null;
  @override
  Future<void> clearCrash() async {}

  @override
  Stream<void> get queueChanged => const Stream.empty();
  @override
  Future<void> notifyQueueChanged() async {}
  @override
  Future<({String? text, String source})> overlayIntent() async =>
      (text: null, source: 'none');
  @override
  Future<void> finishOverlay() async {}
  @override
  Future<bool> canDrawOverlays() async => false;
  @override
  Future<void> requestOverlayPermission() async {}
  @override
  Future<void> setBubble(bool enabled) async {}
  @override
  Future<void> requestAddTile() async {}
  @override
  Future<bool> linkCatcherOn() async => false;
  @override
  Future<void> openLinkCatcherSettings() async {}

  @override
  Future<void> setSecureWindow(bool secure) async {}
  @override
  Future<void> setBrightness(double? value) async {}
  @override
  Future<double?> currentBrightness() async => null;

  @override
  Stream<({String action, int? id})> get notificationActions => _actions.stream;

  // ---- scheduled downloads (0.5) -----------------------------------------

  @override
  Future<bool> isCharging() async => windowsOnPower();

  /// Checked once a minute: Windows has no event Dart can hear cheaply.
  @override
  Stream<bool> get chargingChanges => _chargingPoll ??= Stream<bool>.periodic(
    const Duration(minutes: 1),
    (_) => windowsOnPower(),
  ).distinct().asBroadcastStream();
  Stream<bool>? _chargingPoll;

  @override
  Future<void> scheduleWake({
    DateTime? at,
    bool charging = false,
    bool unmetered = false,
    bool resume = false,
  }) async {}

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<void> requestExactAlarm() async {}

  @override
  Future<String> sitePlaylist(String url, {int? limit, bool dates = false}) =>
      _siteEngine.playlist(url, limit: limit, dates: dates);

  @override
  Future<String> siteListSearch(String query, {required bool channels}) =>
      _siteEngine.playlist(listSearchUrl(query, channels: channels), limit: 20);
}

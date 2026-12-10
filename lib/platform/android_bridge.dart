import '../core/request_hints.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/models.dart';
import 'platform_bridge.dart';

/// Android implementation. The Kotlin side lives in
/// `android/app/src/main/kotlin/app/shelf/shelf/` (ShelfBridge.kt,
/// DownloadService.kt).
class AndroidBridge implements PlatformBridge {
  static const _channel = MethodChannel('app.shelf/bridge');
  static const _networkEvents = EventChannel('app.shelf/network');

  final _shared = StreamController<String>.broadcast();
  final _actions = StreamController<({String action, int? id})>.broadcast();
  Stream<NetworkStatus>? _network;

  @override
  bool get isDesktop => false;

  /// [overlay]: the overlay engine doesn't take the launch's shared text.
  AndroidBridge({this.overlay = false});
  final bool overlay;

  @override
  Future<void> init() async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'sharedText':
          _shared.add(call.arguments as String);
        case 'queueChanged':
          _queueChanged.add(null);
        case 'siteProgress':
          final a = Map<String, Object?>.from(call.arguments as Map);
          _siteProgress.add((
            id: a['id'] as int,
            fraction: (a['progress'] as num).toDouble() / 100,
            etaSeconds: (a['eta'] as num?)?.toInt(),
          ));
        case 'notificationAction':
          final args = Map<String, Object?>.from(call.arguments as Map);
          _actions.add((
            action: args['action'] as String,
            id: args['id'] as int?,
          ));
      }
      return null;
    });
    // The text that launched the app, if any (share sheet, FR-2).
    if (overlay) return;
    final initial = await _channel.invokeMethod<String>(
      'takeInitialSharedText',
    );
    if (initial != null) scheduleMicrotask(() => _shared.add(initial));
  }

  @override
  Future<Directory> partialsDir() async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'partials'),
    );
    await dir.create(recursive: true);
    return dir;
  }

  @override
  Future<String> partialPathFor(
    String fileName,
    MediaKind kind,
    int itemId,
  ) async => p.join((await partialsDir()).path, '$itemId.part');

  @override
  Future<String> publish({
    required String partialPath,
    required String fileName,
    required String mime,
    required MediaKind kind,
    String? root,
    String? platform,
  }) async {
    final uri = await _channel.invokeMethod<String>('publish', {
      'path': partialPath,
      'name': fileName,
      'mime': mime,
      'kind': kind.name,
      'root': root,
      'platform': platform,
    });
    return uri!;
  }

  @override
  Future<bool> exists(String mediaRef) async =>
      await _channel.invokeMethod<bool>('exists', {'uri': mediaRef}) ?? false;

  @override
  Future<void> deleteMedia(String mediaRef) =>
      _channel.invokeMethod('delete', {'uri': mediaRef});

  @override
  Future<String> rename(String mediaRef, String newFileName) async {
    await _channel.invokeMethod('rename', {
      'uri': mediaRef,
      'name': newFileName,
    });
    return mediaRef; // MediaStore keeps the same URI
  }

  @override
  Future<bool> openExternally(String mediaRef, String mime) async =>
      await _channel.invokeMethod<bool>('open', {
        'uri': mediaRef,
        'mime': mime,
      }) ??
      false;

  @override
  Future<void> share(List<({String ref, String mime})> files) =>
      _channel.invokeMethod('share', {
        'uris': [for (final f in files) f.ref],
        'mimes': [for (final f in files) f.mime],
      });

  @override
  Future<void> showInFolder(String mediaRef) async {}

  @override
  Future<int?> freeBytes() => _channel.invokeMethod<int>('freeBytes');

  @override
  Future<int?> durationMs(String mediaRef) =>
      _channel.invokeMethod<int>('duration', {'uri': mediaRef});

  @override
  Future<({String path, String ext, int bytes, int? durationMs})?> extractAudio(
    String mediaRef,
    String outBase,
  ) async {
    try {
      final m = Map<String, Object?>.from(
        await _channel.invokeMethod<Map>('extractAudio', {
              'uri': mediaRef,
              'out': outBase,
            }) ??
            const {},
      );
      final d = (m['durationMs'] as num?)?.toInt();
      return (
        path: m['path'] as String,
        ext: m['ext'] as String,
        bytes: (m['bytes'] as num).toInt(),
        durationMs: d == null || d < 0 ? null : d,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  String playableUri(String mediaRef) => mediaRef;

  @override
  Stream<NetworkStatus> get networkChanges =>
      _network ??= _networkEvents.receiveBroadcastStream().map((e) {
        final m = Map<String, Object?>.from(e as Map);
        return NetworkStatus(
          online: m['online'] == true,
          metered: m['metered'] == true,
        );
      });

  @override
  Future<NetworkStatus> currentNetwork() async {
    final m = Map<String, Object?>.from(
      await _channel.invokeMethod<Map>('network') ?? const {},
    );
    return NetworkStatus(
      online: m['online'] != false,
      metered: m['metered'] == true,
    );
  }

  @override
  Stream<String> get sharedText => _shared.stream;

  @override
  Future<({bool hasUrl, String? clipId})> clipboardHint() async {
    try {
      final m = Map<String, Object?>.from(
        await _channel.invokeMethod<Map>('clipboardHint') ?? const {},
      );
      return (hasUrl: m['hasUrl'] == true, clipId: m['clipId'] as String?);
    } on PlatformException {
      // A clipboard the system can't describe yet: just don't offer.
      return (hasUrl: false, clipId: null);
    }
  }

  @override
  Future<bool> usesArabicDigits(String languageCode) async =>
      await _channel.invokeMethod<bool>('arabicDigits', {
        'lang': languageCode,
      }) ??
      (languageCode == 'ar');

  @override
  Future<void> updateActiveDownloads(
    List<ActiveDownload> active,
    NotificationStrings strings,
  ) => _channel.invokeMethod('updateActive', {
    'items': [for (final a in active) a.toMap()],
    'strings': strings.values,
  });

  @override
  Future<void> notifyCompleted({
    required int id,
    required String name,
    required String detail,
    required String ref,
    required String mime,
    required NotificationStrings strings,
  }) => _channel.invokeMethod('notifyCompleted', {
    'id': id,
    'name': name,
    'detail': detail,
    'uri': ref,
    'mime': mime,
    'strings': strings.values,
  });

  @override
  Future<void> notifyFailed({
    required int id,
    required String name,
    required String message,
    required NotificationStrings strings,
  }) => _channel.invokeMethod('notifyFailed', {
    'id': id,
    'name': name,
    'message': message,
    'strings': strings.values,
  });

  @override
  Future<bool> requestNotificationPermission() async =>
      await _channel.invokeMethod<bool>('requestNotifications') ?? true;

  final _queueChanged = StreamController<void>.broadcast();
  final _siteProgress = StreamController<SiteProgress>.broadcast();

  // ---- yt-dlp (youtubedl-android, ShelfBridge "site*" methods) ----------

  Future<T> _site<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') throw SiteCancelled();
      throw SiteEngineException(e.message ?? e.code);
    }
  }

  @override
  Future<bool> siteEngineAvailable() async => true;

  @override
  Future<bool> siteCanMerge() async => true;

  @override
  Future<String> siteInfo(String url, {bool full = false}) => _site(
    () async => (await _channel.invokeMethod<String>('siteInfo', {
      'url': url,
      'full': full,
      'referer': RequestHints.refererFor(url),
    }))!,
  );

  @override
  Future<String> siteSearch(String query, {String? next, int count = 20}) =>
      _site(
        () async => (await _channel.invokeMethod<String>('siteSearch', {
          'query': query,
          'next': ?next,
          'count': count,
        }))!,
      );

  @override
  Future<String> siteDownload({
    required int id,
    required String url,
    required String format,
    required String dir,
    required bool merge,
    String? infoJsonPath,
  }) => _site(
    () async => (await _channel.invokeMethod<String>('siteDownload', {
      'id': id,
      'url': url,
      'format': format,
      'dir': dir,
      'merge': merge,
      'infoJson': infoJsonPath,
      'referer': RequestHints.refererFor(url),
    }))!,
  );

  @override
  Stream<SiteProgress> get siteProgress => _siteProgress.stream;

  @override
  Future<void> siteCancel(int id) =>
      _channel.invokeMethod('siteCancel', {'id': id});

  @override
  Future<SiteUpdate> siteEngineUpdate() => _site(() async {
    final r = await _channel.invokeMethod<String>('siteUpdate');
    return r == 'updated' ? SiteUpdate.updated : SiteUpdate.upToDate;
  });

  @override
  Future<String?> lastCrash() => _channel.invokeMethod<String>('lastCrash');

  @override
  Future<void> clearCrash() => _channel.invokeMethod('clearCrash');

  @override
  Future<void> siteWarmUp() => _site(() => _channel.invokeMethod('siteWarmUp'));

  @override
  Future<String?> siteEngineVersion() =>
      _site(() => _channel.invokeMethod<String>('siteVersion'));

  @override
  Stream<void> get queueChanged => _queueChanged.stream;

  @override
  Future<void> notifyQueueChanged() => _channel.invokeMethod('queueChanged');

  @override
  Future<({String? text, String source})> overlayIntent() async {
    final m = Map<String, Object?>.from(
      await _channel.invokeMethod<Map>('overlayIntent') ?? const {},
    );
    return (
      text: m['text'] as String?,
      source: (m['source'] as String?) ?? 'share',
    );
  }

  @override
  Future<void> finishOverlay() => _channel.invokeMethod('finishOverlay');

  /// From the overlay: opens رف with [url] in its browser tab.
  Future<void> openInShelfBrowser(String url) =>
      _channel.invokeMethod('openInShelfBrowser', {'url': url});

  @override
  Future<bool> canDrawOverlays() async =>
      await _channel.invokeMethod<bool>('canDrawOverlays') ?? false;

  @override
  Future<void> requestOverlayPermission() =>
      _channel.invokeMethod('requestOverlayPermission');

  @override
  Future<void> setBubble(bool enabled) =>
      _channel.invokeMethod('setBubble', {'enabled': enabled});

  @override
  Future<void> requestAddTile() => _channel.invokeMethod('requestAddTile');

  @override
  Future<bool> linkCatcherOn() async =>
      await _channel.invokeMethod<bool>('linkCatcherOn') ?? false;

  @override
  Future<void> openLinkCatcherSettings() =>
      _channel.invokeMethod('openLinkCatcherSettings');

  @override
  Future<void> setSecureWindow(bool secure) =>
      _channel.invokeMethod('setSecure', {'secure': secure});

  @override
  Future<void> setBrightness(double? value) =>
      _channel.invokeMethod('setBrightness', {'value': value});

  @override
  Future<double?> currentBrightness() =>
      _channel.invokeMethod<double>('currentBrightness');

  @override
  Stream<({String action, int? id})> get notificationActions => _actions.stream;
}

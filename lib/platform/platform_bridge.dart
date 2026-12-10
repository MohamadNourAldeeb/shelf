import 'dart:async';
import 'dart:io';

import '../data/models.dart';
import 'android_bridge.dart';
import 'desktop_bridge.dart';

/// Network as the engine sees it (FR-25, NFR-4).
class NetworkStatus {
  const NetworkStatus({required this.online, required this.metered});
  final bool online;
  final bool metered;

  static const unknownOnline = NetworkStatus(online: true, metered: false);

  @override
  bool operator ==(Object other) =>
      other is NetworkStatus &&
      other.online == online &&
      other.metered == metered;
  @override
  int get hashCode => Object.hash(online, metered);
}

/// One line per running download for the notification / taskbar.
class ActiveDownload {
  const ActiveDownload({
    required this.id,
    required this.name,
    required this.state,
    required this.fraction,
    required this.downloaded,
    required this.total,
    required this.speed,
    required this.parts,
    required this.statusText,
  });
  final int id;
  final String name;
  final DownloadState state;
  final double? fraction;
  final int downloaded;
  final int? total;
  final double speed;
  final int parts;

  /// Already formatted in the app language, e.g. "62% · 12.4 of 27 MB · 1.2 MB/s".
  final String statusText;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'state': state.name,
    'fraction': fraction,
    'downloaded': downloaded,
    'total': total,
    'speed': speed,
    'parts': parts,
    'text': statusText,
  };
}

/// Localised strings the native side needs for notifications.
class NotificationStrings {
  const NotificationStrings(this.values);
  final Map<String, String> values;
}

/// yt-dlp failed; [message] is its stderr.
class SiteEngineException implements Exception {
  SiteEngineException(this.message);
  final String message;
  @override
  String toString() => 'yt-dlp: $message';
}

class SiteCancelled implements Exception {}

typedef SiteProgress = ({int id, double fraction, int? etaSeconds});

enum SiteUpdate { updated, upToDate }

/// Thrown by rename when a file with the new name already exists.
class NameTakenException implements Exception {}

/// Everything the Flutter code needs from the OS. One implementation per
/// platform; the download engine and UI only talk to this interface.
abstract class PlatformBridge {
  static PlatformBridge create() =>
      Platform.isAndroid ? AndroidBridge() : DesktopBridge();

  bool get isDesktop;

  Future<void> init();

  /// Directory for in-progress data. Android: app-private. Desktop: unused
  /// (partials sit next to the final file), but still returned for temp work.
  Future<Directory> partialsDir();

  /// Where the partial file for [fileName] goes.
  Future<String> partialPathFor(String fileName, MediaKind kind, int itemId);

  /// Moves a finished partial into its final place (D5, section 3A) and
  /// returns the media reference (content URI on Android, path on desktop).
  /// [root] is the folder the person chose (null = the default places).
  /// [platform] is the per-platform folder for video and audio, if wanted.
  Future<String> publish({
    required String partialPath,
    required String fileName,
    required String mime,
    required MediaKind kind,
    String? root,
    String? platform,
  });

  Future<bool> exists(String mediaRef);
  Future<void> deleteMedia(String mediaRef);

  /// Renames the file; returns the new media reference.
  Future<String> rename(String mediaRef, String newFileName);

  /// Opens in the default app. Returns false when no app can handle it (FR-40).
  Future<bool> openExternally(String mediaRef, String mime);

  /// Android share sheet (FR-41). No-op on desktop.
  Future<void> share(List<({String ref, String mime})> files);

  /// Windows "Show in folder". No-op on Android.
  Future<void> showInFolder(String mediaRef);

  /// Free bytes where finished files go, or null when unknown.
  Future<int?> freeBytes();

  /// Media duration in ms, read by the OS, or null.
  Future<int?> durationMs(String mediaRef);

  /// Copies the sound of a video into `outBase.<ext>` (0.4.0). Null when the
  /// device cannot (no audio track, an unknown codec, no ffmpeg on desktop).
  Future<({String path, String ext, int bytes, int? durationMs})?> extractAudio(
    String mediaRef,
    String outBase,
  );

  /// URI/path just_audio can play.
  String playableUri(String mediaRef);

  Stream<NetworkStatus> get networkChanges;
  Future<NetworkStatus> currentNetwork();

  /// Text shared into the app (FR-2), including the one that launched it.
  Stream<String> get sharedText;

  /// True when the clipboard probably holds a URL. Android: classification
  /// only, without reading it (FR-5). Desktop: reads the text.
  Future<({bool hasUrl, String? clipId})> clipboardHint();

  /// OS numbering system: true for Arabic-Indic digits (D7).
  Future<bool> usesArabicDigits(String languageCode);

  /// Foreground service + notifications on Android, taskbar progress on
  /// Windows. Called at most once per second.
  Future<void> updateActiveDownloads(
    List<ActiveDownload> active,
    NotificationStrings strings,
  );
  Future<void> notifyCompleted({
    required int id,
    required String name,
    required String detail,
    required String ref,
    required String mime,
    required NotificationStrings strings,
  });
  Future<void> notifyFailed({
    required int id,
    required String name,
    required String message,
    required NotificationStrings strings,
  });

  /// Asks for POST_NOTIFICATIONS (API 33+). Returns whether it's granted.
  Future<bool> requestNotificationPermission();

  /// App lock on: hide the window from the recents thumbnail (Android
  /// FLAG_SECURE) and keep notification names private (design §6B).
  Future<void> setSecureWindow(bool secure);

  /// Screen brightness for this window only (video player swipe), 0..1.
  /// Null gives it back to the system. Android only.
  Future<void> setBrightness(double? value);
  Future<double?> currentBrightness();

  /// Another engine (the Android overlay) added items to the database.
  Stream<void> get queueChanged;

  /// Called by the overlay after it adds an item: starts the main engine
  /// if needed and tells it to reload the queue.
  Future<void> notifyQueueChanged();

  /// Android overlay: what opened it (shared text, or tile/bubble), and
  /// closing it. Desktop: unused.
  Future<({String? text, String source})> overlayIntent();
  Future<void> finishOverlay();

  /// Floating bubble (FR-5b) and Quick Settings tile (FR-5a), Android only.
  Future<bool> canDrawOverlays();
  Future<void> requestOverlayPermission();
  Future<void> setBubble(bool enabled);
  Future<void> requestAddTile();

  /// Optional link catcher for the bubble (Android accessibility service):
  /// whether it is on, and opening the system page where it is turned on.
  Future<bool> linkCatcherOn();
  Future<void> openLinkCatcherSettings();

  // ---- site links (YouTube, Facebook, Instagram, …) via yt-dlp ----------

  /// Whether yt-dlp can run here (bundled on Android; yt-dlp.exe found or
  /// downloaded on Windows).
  Future<bool> siteEngineAvailable();

  /// Whether ffmpeg is available to merge separate video and audio streams.
  Future<bool> siteCanMerge();

  /// yt-dlp's JSON for [url] (`-J --no-playlist`). Throws [SiteEngineException].
  ///
  /// [full] skips Android's fast NewPipe path and asks yt-dlp itself.
  Future<String> siteInfo(String url, {bool full = false});

  /// YouTube search for the Listen tab: JSON, either
  /// `{"shelf_search":[...], "shelf_next": page}` (NewPipe) or yt-dlp's flat
  /// playlist. For more (0.4.5): pass NewPipe's [next] page back, or ask
  /// yt-dlp for the first [count] again.
  Future<String> siteSearch(String query, {String? next, int count = 20});

  /// Downloads [url] with format selector [format] into [dir] and returns
  /// the finished file's path. Progress arrives on [siteProgress]. Throws
  /// [SiteEngineException], or [SiteCancelled] after [siteCancel].
  Future<String> siteDownload({
    required int id,
    required String url,
    required String format,
    required String dir,
    required bool merge,
    String? infoJsonPath,
  });

  Stream<SiteProgress> get siteProgress;
  Future<void> siteCancel(int id);

  /// Updates yt-dlp to the latest release (sites change often). Throws
  /// [SiteEngineException] with the reason when it fails.
  Future<SiteUpdate> siteEngineUpdate();

  /// Prepares the engine in the background (Android unpacks Python once).
  Future<void> siteWarmUp();
  Future<String?> siteEngineVersion();

  /// The last native crash report (Android), for Settings → copy.
  Future<String?> lastCrash();
  Future<void> clearCrash();

  /// Notification actions (pause, cancel, retry, pause all, open) coming back.
  Stream<({String action, int? id})> get notificationActions;
}

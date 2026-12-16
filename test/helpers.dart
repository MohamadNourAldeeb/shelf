import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:shelf/data/models.dart';
import 'package:shelf/data/playlists.dart';
import 'package:shelf/platform/platform_bridge.dart';

/// A tiny media server for engine tests. Serves [body] at /file.mp4 with
/// optional Range support, throttling, and failure injection.
class TestServer {
  TestServer._(this._server, this.body);

  final HttpServer _server;
  final Uint8List body;
  bool supportRanges = true;
  String contentType = 'video/mp4';
  int requests = 0;
  int rangeRequests = 0;

  /// Return 503 for ranged requests beyond this many concurrent ones.
  int? maxParallel;
  int _inFlight = 0;

  /// Bytes per chunk and delay between chunks, to make transfers slow enough
  /// to pause mid-way.
  int chunk = 64 * 1024;
  Duration delay = Duration.zero;

  /// When set, the next N responses fail with this status.
  int failNext = 0;
  int failStatus = 500;

  static Future<TestServer> start({int size = 10 * 1000 * 1000}) async {
    final rnd = Random(42);
    final body = Uint8List.fromList(
      List.generate(size, (_) => rnd.nextInt(256)),
    );
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final ts = TestServer._(server, body);
    server.listen(ts._handle);
    return ts;
  }

  String get url => 'http://127.0.0.1:${_server.port}/file.mp4';
  String get pageUrl => 'http://127.0.0.1:${_server.port}/page';

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest req) async {
    requests++;
    final res = req.response;
    if (req.uri.path == '/page') {
      res.headers.contentType = ContentType.html;
      res.write('<html></html>');
      await res.close();
      return;
    }
    if (failNext > 0) {
      failNext--;
      res.statusCode = failStatus;
      await res.close();
      return;
    }
    res.headers.set('content-type', contentType);
    res.headers.set('etag', '"v1"');
    if (supportRanges) res.headers.set('accept-ranges', 'bytes');
    final range = req.headers.value('range');
    var start = 0;
    var end = body.length - 1;
    if (range != null && supportRanges) {
      rangeRequests++;
      if (maxParallel != null && _inFlight >= maxParallel!) {
        res.statusCode = 503;
        await res.close();
        return;
      }
      final m = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(range)!;
      start = int.parse(m.group(1)!);
      if (m.group(2)!.isNotEmpty) end = int.parse(m.group(2)!);
      if (start >= body.length) {
        res.statusCode = 416;
        await res.close();
        return;
      }
      res.statusCode = 206;
      res.headers.set('content-range', 'bytes $start-$end/${body.length}');
    }
    res.contentLength = end - start + 1;
    if (req.method == 'HEAD') {
      await res.close();
      return;
    }
    _inFlight++;
    try {
      for (var i = start; i <= end; i += chunk) {
        res.add(body.sublist(i, min(i + chunk, end + 1)));
        if (delay > Duration.zero) {
          await res.flush();
          await Future<void>.delayed(delay);
        }
      }
      await res.close();
    } catch (_) {
      // client went away
    } finally {
      _inFlight--;
    }
  }
}

/// In-memory bridge: "publishing" moves the partial into [outDir].
class FakeBridge implements PlatformBridge {
  FakeBridge(this.outDir);

  final Directory outDir;
  final network = StreamController<NetworkStatus>.broadcast();
  NetworkStatus status = const NetworkStatus(online: true, metered: false);

  @override
  bool get isDesktop => true;
  @override
  Future<void> init() async {}
  @override
  Future<Directory> partialsDir() async =>
      Directory(p.join(outDir.path, 'partials'))..createSync(recursive: true);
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
    lastPlatform = platform;
    final target = p.join(outDir.path, fileName);
    await File(partialPath).rename(target);
    return target;
  }

  @override
  Future<bool> exists(String mediaRef) => File(mediaRef).exists();
  @override
  Future<void> deleteMedia(String mediaRef) => File(mediaRef).delete();
  @override
  Future<String> rename(String mediaRef, String newFileName) async => mediaRef;
  @override
  Future<bool> openExternally(String mediaRef, String mime) async => true;
  @override
  Future<void> share(List<({String ref, String mime})> files) async {}

  @override
  Future<bool> shareText(String text) async => false;
  @override
  Future<void> showInFolder(String mediaRef) async {}
  @override
  Future<int?> freeBytes() async => null;
  @override
  Future<bool> deviceAudioAllowed() async => true;
  @override
  Future<bool> requestDeviceAudio() async => true;
  List<DeviceSong> deviceSongList = const [];
  @override
  Future<List<DeviceSong>> deviceSongs() async => deviceSongList;
  @override
  Future<int?> durationMs(String mediaRef) async => null;
  @override
  Future<({String path, String ext, int bytes, int? durationMs})?> extractAudio(
    String mediaRef,
    String outBase,
  ) async => null;
  @override
  String playableUri(String mediaRef) => mediaRef;
  @override
  Stream<NetworkStatus> get networkChanges => network.stream;
  @override
  Future<NetworkStatus> currentNetwork() async => status;
  @override
  Stream<String> get sharedText => const Stream.empty();
  @override
  Future<({bool hasUrl, String? clipId})> clipboardHint() async =>
      (hasUrl: false, clipId: null);
  @override
  Future<bool> usesArabicDigits(String languageCode) async => false;
  @override
  Future<void> updateActiveDownloads(
    List<ActiveDownload> active,
    NotificationStrings strings,
  ) async {}
  @override
  Future<void> notifyCompleted({
    required int id,
    required String name,
    required String detail,
    required String ref,
    required String mime,
    required NotificationStrings strings,
  }) async {}
  @override
  Future<void> notifyFailed({
    required int id,
    required String name,
    required String message,
    required NotificationStrings strings,
  }) async {}
  @override
  Future<bool> requestNotificationPermission() async => true;

  /// Fake yt-dlp: [siteJson] answers siteInfo; siteDownload writes a file.
  String? siteJson;
  final siteProgressCtl = StreamController<SiteProgress>.broadcast();
  @override
  Future<bool> siteEngineAvailable() async => siteJson != null;
  @override
  Future<bool> siteCanMerge() async => true;

  /// Fake search answer for the Listen tab.
  String? searchJson;

  /// Fake "more" answer; the last call's arguments.
  String? searchMoreJson;
  String? lastSearchNext;
  int lastSearchCount = 0;
  String? lastSearchQuery;
  @override
  Future<String> siteSearch(
    String query, {
    String? next,
    int count = 20,
  }) async {
    lastSearchNext = next;
    lastSearchCount = count;
    lastSearchQuery = query;
    if (count > 20 || next != null) {
      return searchMoreJson ?? (throw SiteEngineException('ERROR: offline'));
    }
    return searchJson ?? (throw SiteEngineException('ERROR: offline'));
  }

  @override
  Future<String> siteInfo(String url, {bool full = false}) async =>
      siteJson ?? (throw SiteEngineException('ERROR: Unsupported URL'));
  @override
  Future<String> siteDownload({
    required int id,
    required String url,
    required String format,
    required String dir,
    required bool merge,
    String? infoJsonPath,
  }) async {
    siteProgressCtl.add((id: id, fraction: 0.5, etaSeconds: 1));
    final f = File(p.join(dir, 'abc.mp4'));
    await f.writeAsBytes(List.filled(5000, 7));
    lastSiteFormat = format;
    lastInfoJsonPath = infoJsonPath;
    return f.path;
  }

  String? lastSiteFormat;
  @override
  Stream<SiteProgress> get siteProgress => siteProgressCtl.stream;
  @override
  Future<void> siteCancel(int id) async {}
  int siteUpdates = 0;
  @override
  Future<SiteUpdate> siteEngineUpdate() async {
    siteUpdates++;
    return SiteUpdate.updated;
  }

  @override
  Future<void> siteWarmUp() async {}
  @override
  Future<String?> lastCrash() async => null;
  @override
  Future<void> clearCrash() async {}
  String? lastInfoJsonPath;
  @override
  Future<String?> siteEngineVersion() async => '2026.11.01';

  final queue = StreamController<void>.broadcast();
  @override
  Stream<void> get queueChanged => queue.stream;
  @override
  Future<void> notifyQueueChanged() async => queue.add(null);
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
  Stream<({String action, int? id})> get notificationActions =>
      const Stream.empty();

  // Scheduled downloads (0.5).
  bool charging = true;
  final chargingEvents = StreamController<bool>.broadcast();
  ({DateTime? at, bool charging, bool unmetered})? lastWake;
  String playlistJson = '{"entries": []}';
  String? lastPlatform;
  @override
  Future<bool> isCharging() async => charging;
  @override
  Stream<bool> get chargingChanges => chargingEvents.stream;
  @override
  Future<void> scheduleWake({
    DateTime? at,
    bool charging = false,
    bool unmetered = false,
    bool resume = false,
  }) async => lastWake = (at: at, charging: charging, unmetered: unmetered);
  @override
  Future<bool> canScheduleExact() async => true;
  @override
  Future<void> requestExactAlarm() async {}
  @override
  Future<String> sitePlaylist(
    String url, {
    int? limit,
    bool dates = false,
  }) async => playlistJson;
  String listSearchJson = '{"entries": []}';
  @override
  Future<String> siteListSearch(String query, {required bool channels}) async =>
      listSearchJson;
}

import 'dart:async';
import 'dart:io';

import '../data/models.dart';
import '../extractor/site.dart';
import '../platform/platform_bridge.dart';
import 'errors.dart';
import 'transfer.dart';

/// A site download run by yt-dlp. yt-dlp keeps its own `.part` files in
/// [dir], so pause (which stops the process) and resume continue where it
/// stopped. Progress comes as a fraction; bytes are estimated from the size
/// shown at add time.
class SiteTransfer implements ActiveTransfer {
  SiteTransfer({required this.item, required this.bridge, required this.dir});

  final Item item;
  final PlatformBridge bridge;
  final String dir;
  bool _cancelled = false;
  double _fraction = 0;
  StreamSubscription<SiteProgress>? _sub;

  /// Path of the finished file, after [run].
  String? resultPath;

  @override
  int get parts => 1;

  @override
  int get activeConnections => _cancelled ? 0 : 1;

  @override
  List<Segment> get segments => const [];

  /// yt-dlp and the fast engine keep their own resume state on disk.
  @override
  int get durableBytes => downloaded;

  @override
  List<Segment> get durableSegments => const [];

  final _stopped = Completer<void>();

  @override
  Future<void> get stopped => _stopped.future;

  @override
  int get downloaded {
    final total = item.totalBytes;
    if (total == null) return item.downloadedBytes;
    final now = (total * _fraction).round();
    return now > item.downloadedBytes ? now : item.downloadedBytes;
  }

  double get fraction => _fraction;

  @override
  void cancel() {
    _cancelled = true;
    unawaited(bridge.siteCancel(item.id!));
  }

  @override
  Future<void> run() async {
    try {
      await _run();
    } finally {
      if (!_stopped.isCompleted) _stopped.complete();
    }
  }

  Future<void> _run() async {
    await Directory(dir).create(recursive: true);
    _sub = bridge.siteProgress.where((p) => p.id == item.id).listen((p) {
      if (p.fraction >= 0) _fraction = p.fraction.clamp(0, 1);
    });
    try {
      final format = item.formatId ?? 'b';
      final merge = format.contains('+') || format.startsWith('x:');
      // The page read at add time, if still fresh: stream links expire
      // after a few hours, so older answers are read again.
      final info = File(siteInfoPath(dir));
      final fresh =
          await info.exists() &&
          DateTime.now().difference(await info.lastModified()) <
              const Duration(hours: 3);
      try {
        resultPath = await bridge.siteDownload(
          id: item.id!,
          url: item.url,
          format: format,
          dir: dir,
          merge: merge,
          infoJsonPath: fresh ? info.path : null,
        );
      } on SiteEngineException {
        if (!fresh || _cancelled) rethrow;
        // Saved answer no longer works: read the page again.
        await info.delete();
        resultPath = await bridge.siteDownload(
          id: item.id!,
          url: item.url,
          format: format,
          dir: dir,
          merge: merge,
        );
      }
      if (_cancelled) throw TransferCancelled();
      _fraction = 1;
    } on SiteCancelled {
      throw TransferCancelled();
    } on SiteEngineException catch (e) {
      if (_cancelled) throw TransferCancelled();
      throw siteError(e.message);
    } finally {
      await _sub?.cancel();
    }
  }
}

String siteDirFor(String partialsDir, int id) =>
    '$partialsDir${Platform.pathSeparator}site-$id';
String siteInfoPath(String dir) => '$dir${Platform.pathSeparator}info.json';

/// Saves the add-time yt-dlp answer next to the download.
Future<void> saveSiteInfo(
  PlatformBridge bridge,
  Item item,
  String? json,
) async {
  if (json == null) return;
  try {
    final dir = Directory(
      siteDirFor((await bridge.partialsDir()).path, item.id!),
    );
    await dir.create(recursive: true);
    await File(siteInfoPath(dir.path)).writeAsString(json);
  } catch (_) {}
}

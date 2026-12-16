import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import '../engine/schedule.dart' show monthKey;
import '../platform/platform_bridge.dart';

/// Why the data saver is on right now.
enum SaverWhy { weak, cellular, always }

/// Data saver (0.5, design "DataSaver"): lowers the video quality on a weak
/// connection or mobile data, for watching and downloading, and keeps a
/// count of what that saved this month.
class DataSaver extends ChangeNotifier {
  DataSaver({required this.settings, required this.bridge});

  final Settings settings;
  final PlatformBridge bridge;
  NetworkStatus network = NetworkStatus.unknownOnline;
  StreamSubscription<NetworkStatus>? _sub;
  bool _started = false;

  /// Starts listening to the network once (lazily, on first use).
  void ensureStarted() {
    if (_started) return;
    _started = true;
    settings.addListener(notifyListeners);
    unawaited(() async {
      try {
        network = await bridge.currentNetwork();
        notifyListeners();
      } catch (_) {}
      try {
        _sub = bridge.networkChanges.listen((n) {
          if (n == network) return;
          network = n;
          notifyListeners();
        }, onError: (_) {});
      } catch (_) {}
    }());
  }

  @override
  void dispose() {
    _sub?.cancel();
    if (_started) settings.removeListener(notifyListeners);
    super.dispose();
  }

  /// Null when the saver is not lowering anything now.
  SaverWhy? get why {
    ensureStarted();
    if (!settings.saverOn) return null;
    final n = network;
    return switch (settings.saverMode) {
      SaverMode.always => SaverWhy.always,
      SaverMode.mobileOnly => n.cellular ? SaverWhy.cellular : null,
      SaverMode.auto =>
        n.weak
            ? SaverWhy.weak
            : (n.cellular || n.metered ? SaverWhy.cellular : null),
    };
  }

  bool get active => why != null;

  int get maxHeight => settings.saverHeight;

  /// The height to use for [wanted] (null = best): capped while active.
  int? cap(int? wanted) {
    if (!active) return wanted;
    return wanted == null || wanted > maxHeight ? maxHeight : wanted;
  }

  /// Smaller YouTube thumbnails while saving (design «صور مصغّرة أخف»).
  String thumb(String url) {
    if (!active || !settings.saverThumbs) return url;
    return url.replaceFirstMapped(
      RegExp(r'/(maxresdefault|sddefault|hqdefault|hq720)(\.jpg|\.webp)'),
      (m) => '/mqdefault${m.group(2)}',
    );
  }

  /// Adds what a lower quality saved to "saved this month".
  void recordSaved(int bytes) {
    if (bytes <= 0) return;
    settings.addSaved(monthKey(DateTime.now()), bytes);
  }

  int get savedThisMonth =>
      settings.saverMonth == monthKey(DateTime.now()) ? settings.saverBytes : 0;
}

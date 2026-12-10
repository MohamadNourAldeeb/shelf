import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../data/item_repository.dart';
import '../data/settings.dart';
import '../engine/download_engine.dart';
import '../listen/listen.dart';
import '../platform/platform_bridge.dart';
import '../player/player_controller.dart';
import 'library_controller.dart';

/// Everything the UI needs, created once in main().
class Services {
  Services({
    required this.repo,
    required this.settings,
    required this.bridge,
    required this.adder,
    this.overlay = false,
  });

  /// True in the Android overlay engine (share sheet over other apps).
  final bool overlay;

  /// The full app: the engine is the adder.
  factory Services.app({
    required ItemRepository repo,
    required Settings settings,
    required PlatformBridge bridge,
    required DownloadEngine engine,
    required PlayerController player,
    required LibraryController library,
  }) {
    final s =
        Services(repo: repo, settings: settings, bridge: bridge, adder: engine)
          ..engine = engine
          ..player = player
          ..library = library;
    player.resolveStream = s.listen.resolve;
    return s;
  }

  final ItemRepository repo;
  final Settings settings;
  final PlatformBridge bridge;

  /// The add sheet's backend: the engine in the app, OverlayAdder in the
  /// Android overlay.
  final Adder adder;

  // Not set in the Android overlay engine, which only adds links.
  late final DownloadEngine engine;
  late final PlayerController player;
  late final LibraryController library;

  /// The Listen tab: YouTube search and streaming (0.4.1).
  late final ListenService listen = ListenService(
    bridge: bridge,
    settings: settings,
  );

  /// Replaced when the language or the OS digit setting changes.
  ShelfFormat format = ShelfFormat(arabicUnits: true, arabicDigits: true);
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final Services services;

  static Services of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ServicesScope>()!.services;

  @override
  bool updateShouldNotify(ServicesScope oldWidget) =>
      oldWidget.services != services;
}

extension ServicesX on BuildContext {
  Services get services => ServicesScope.of(this);
  ShelfFormat get fmt => ServicesScope.of(this).format;
}

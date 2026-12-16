import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import 'data_saver.dart';
import '../data/item_repository.dart';
import '../data/settings.dart';
import '../engine/download_engine.dart';
import '../listen/listen.dart';
import '../platform/platform_bridge.dart';
import '../player/player_controller.dart';
import 'library_controller.dart';
import 'device_music.dart';
import 'playlist_controller.dart';
import '../data/playlists.dart';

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
    // A deleted file leaves its playlists (the rows cascade away).
    // Playlists show item titles and lengths, so they follow the Library.
    // With no playlists yet there is nothing to update.
    library.addListener(() {
      if (s.playlists.lists.isNotEmpty) s.playlists.refresh();
    });
    player.resolveStream = s.listen.resolve;
    player.fallbackStream = s.listen.fallbackAudio;
    player.streamNext = s.listen.nextFor;
    player.streamAutoplay = () => s.listen.autoplay;
    // "Replace" in the duplicate prompt: the old copy goes once the new one
    // is safely downloaded, so a failed download never loses the file.
    engine.events.listen((e) async {
      if (e is! ItemCompleted || e.item.id == null) return;
      final old = takeReplaced(settings, e.item.id!);
      if (old == null) return;
      final item = await repo.byId(old);
      if (item != null && item.mediaRef != null) {
        try {
          await library.delete([item], alsoFile: true);
        } catch (_) {}
      }
    });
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
  late final ListenService listen =
      ListenService(bridge: bridge, settings: settings)
        ..maxVideoHeight = (() => saver.cap(720) ?? 720)
        ..findSaved = (url, id) => repo.findSaved(url, youtubeId: id);

  /// «قوائمي» (0.5.8): the user's own playlists.
  late final PlaylistController playlists = PlaylistController(
    PlaylistRepository(repo.db),
  )..refresh();

  /// «أغاني على جهازك» (0.5.8): songs already on the device.
  late final DeviceMusic device = DeviceMusic(bridge);

  /// Data saver (0.5): lower quality on a weak connection or mobile data.
  late final DataSaver saver = DataSaver(settings: settings, bridge: bridge);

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

const _replaceKey = 'replaceOnDone';

Map<String, dynamic> _replaceMap(Settings settings) {
  try {
    return Map<String, dynamic>.from(
      jsonDecode(settings.raw(_replaceKey) ?? '{}') as Map,
    );
  } catch (_) {
    return {};
  }
}

/// When download [newId] completes, delete item [oldId] and its file.
void replaceWhenDone(Settings settings, int newId, int oldId) {
  final m = _replaceMap(settings)..['$newId'] = oldId;
  settings.setRaw(_replaceKey, jsonEncode(m));
}

int? takeReplaced(Settings settings, int newId) {
  final m = _replaceMap(settings);
  final old = m.remove('$newId');
  if (old == null) return null;
  settings.setRaw(_replaceKey, jsonEncode(m));
  return old is int ? old : int.tryParse('$old');
}

// window_manager 0.7 keeps the 0.5 API under legacy.dart; we use it until the
// native API (nativeapi) settles. Tracked in docs/DECISIONS.md.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'core/request_hints.dart';

import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart';

import 'app/app.dart';
import 'app/library_controller.dart';
import 'app/services.dart';
import 'core/error_log.dart';
import 'data/database.dart';
import 'data/item_repository.dart';
import 'data/settings.dart';
import 'engine/cover_art.dart';
import 'engine/download_engine.dart';

import 'package:path_provider/path_provider.dart';

import 'extractor/site.dart';
import 'overlay/overlay.dart';
import 'platform/desktop_shell.dart';
import 'platform/platform_bridge.dart';
import 'player/player_controller.dart';

/// Shown in the problem report.
const appBuild = '0.4.0+13';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ErrorLog.install(appBuild);

  if (Platform.isWindows) {
    JustAudioMediaKit.ensureInitialized(windows: true);
    await DesktopShell.setupNotifications();
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        size: Size(1200, 780),
        minimumSize: Size(480, 600),
        center: true,
        title: 'Shelf',
        titleBarStyle: TitleBarStyle.hidden,
      ),
      () async {
        await windowManager.show();
        await windowManager.focus();
      },
    );
  }

  final db = await openShelfDatabase();
  final settings = await Settings.load(db);
  RequestHints.load(settings);
  Covers.root = (await getApplicationSupportDirectory()).path;
  final repo = ItemRepository(db);
  final bridge = PlatformBridge.create();
  await bridge.init();
  await bridge.setSecureWindow(settings.appLock);

  final engine = DownloadEngine(repo: repo, settings: settings, bridge: bridge);
  final library = LibraryController(
    repo: repo,
    settings: settings,
    bridge: bridge,
    engine: engine,
  );
  final player = PlayerController(
    repo: repo,
    bridge: bridge,
    settings: settings,
  );

  final services = Services.app(
    repo: repo,
    settings: settings,
    bridge: bridge,
    engine: engine,
    player: player,
    library: library,
  );

  await engine.init();
  await library.refresh();
  if (settings.bubble) unawaited(bridge.setBubble(true));
  unawaited(
    SiteExtractor.autoUpdate(
      bridge,
      lastCheck: settings.siteEngineChecked,
      saveCheck: (t) => settings.siteEngineChecked = t,
    ),
  );
  unawaited(player.init());

  runApp(ShelfApp(services: services));
}

/// Android: entry point of OverlayActivity's engine (the add sheet over
/// other apps).
@pragma('vm:entry-point')
Future<void> overlayMain() => runOverlay();

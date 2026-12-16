// window_manager 0.7 keeps the 0.5 API under legacy.dart; we use it until the
// native API (nativeapi) settles. Tracked in docs/DECISIONS.md.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'core/request_hints.dart';
import 'desktop_widgets/widget_app.dart';

import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart';

import 'app/app.dart';
import 'app/library_controller.dart';
import 'app/services.dart';
import 'core/error_log.dart';
import 'core/net_proxy.dart';
import 'data/database.dart';
import 'data/item_repository.dart';
import 'data/settings.dart';
import 'engine/cover_art.dart';
import 'engine/download_engine.dart';

import 'package:path_provider/path_provider.dart';

import 'extractor/site.dart';
import 'overlay/overlay.dart';
import 'platform/desktop_bridge.dart';
import 'platform/desktop_shell.dart';
import 'platform/single_instance.dart';
import 'platform/site_engine_desktop.dart';
import 'platform/platform_bridge.dart';
import 'player/player_controller.dart';

/// Shown in the problem report.
const appBuild = '0.4.5+18';

Future<void> main(List<String> args) async {
  // Windows: `--widget hadith|player` is one desktop widget, started by the
  // open Shelf (desktop_widgets/widget_hub.dart), not a second app.
  if (await runDesktopWidget(args)) return;

  WidgetsFlutterBinding.ensureInitialized();
  await ErrorLog.install(appBuild);

  // Windows: one Shelf only. A second launch (or the browser extension's
  // `--add <link>`) hands its link to the open window and leaves.
  final launchLink = SingleInstance.linkFrom(args);
  // The extension may send YouTube cookies for the bot check: keep them
  // before handing over, the running Shelf reads the same file.
  final cookies = SingleInstance.cookiesFrom(args);
  if (Platform.isWindows && cookies != null) {
    await DesktopSiteEngine.saveCookies(cookies);
  }
  if (Platform.isWindows && await SingleInstance.forward(launchLink)) {
    exit(0);
  }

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
  // Windows: Dart's HttpClient ignores the system proxy; route everything
  // (downloads, yt-dlp, the player) through it ourselves.
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await NetProxy.init(manual: settings.proxy);
  }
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
  // yt-dlp updates itself: now, then a look every 6 hours (once a day at most).
  Future<void> keepSiteEngineCurrent() => SiteExtractor.autoUpdate(
    bridge,
    lastCheck: settings.siteEngineChecked,
    saveCheck: (t) => settings.siteEngineChecked = t,
  );
  unawaited(keepSiteEngineCurrent());
  Timer.periodic(const Duration(hours: 6), (_) => keepSiteEngineCurrent());
  unawaited(player.init());

  runApp(ShelfApp(services: services));

  if (Platform.isWindows && bridge is DesktopBridge) {
    void take(String link) {
      unawaited(DesktopShell.showWindow());
      if (link.isNotEmpty) bridge.pushText(link);
    }

    await SingleInstance.serve(take);
    unawaited(SingleInstance.registerBrowserBridge());
    if (launchLink != null) {
      // Opened by the extension: wait for the shell to listen first.
      Timer(const Duration(milliseconds: 1500), () => take(launchLink));
    }
  }
}

/// Android: entry point of OverlayActivity's engine (the add sheet over
/// other apps).
@pragma('vm:entry-point')
Future<void> overlayMain() => runOverlay();

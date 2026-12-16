import 'dart:async';

import '../core/request_hints.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app.dart';
import '../app/services.dart';
import '../core/urls.dart';
import '../data/database.dart';
import '../data/item_repository.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../engine/download_engine.dart';
import '../engine/playlist.dart';
import '../engine/site_transfer.dart';
import '../extractor/extractor.dart';
import '../extractor/site.dart';
import '../platform/android_bridge.dart';
import '../platform/platform_bridge.dart';
import '../ui/add/add_sheet.dart';

/// Android overlay engine (FR-2, FR-5a, FR-5b): the add sheet drawn over
/// whatever app the user is in, opened by a share, the Quick Settings tile
/// or the floating bubble. It only adds links; the main engine downloads.
/// Called by overlayMain() in main.dart (entry points must live there).
Future<void> runOverlay() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await openShelfDatabase();
  final settings = await Settings.load(db);
  RequestHints.load(settings);
  final repo = ItemRepository(db);
  final bridge = AndroidBridge(overlay: true);
  await bridge.init();
  final adder = OverlayAdder(repo: repo, settings: settings, bridge: bridge);
  await adder.init();
  final services = Services(
    repo: repo,
    settings: settings,
    bridge: bridge,
    adder: adder,
    overlay: true,
  );
  runApp(ShelfApp(services: services, home: const OverlayRoot()));
}

/// Adds to the shared database, then wakes the main engine to pick it up.
class OverlayAdder implements Adder {
  OverlayAdder({
    required this.repo,
    required this.settings,
    required this.bridge,
  });

  final ItemRepository repo;
  final Settings settings;
  final PlatformBridge bridge;
  NetworkStatus _network = const NetworkStatus(online: true, metered: false);

  Future<void> init() async => _network = await bridge.currentNetwork();

  @override
  NetworkStatus get network => _network;

  @override
  Future<AddCheck> check(String url) => checkUrl(
    url,
    repo: repo,
    online: _network.online,
    site: SiteExtractor(bridge),
  );

  @override
  Future<Item> addSite(
    AddSite site,
    MediaFormat format, {
    String? title,
    String? schedule,
  }) async {
    final item = buildSiteItem(
      site,
      format,
      settings: settings,
      order: 0,
      title: title,
      schedule: schedule,
    );
    item.queueOrder = await repo.nextQueueOrder();
    await repo.insert(item);
    await saveSiteInfo(bridge, item, site.extraction.infoJson);
    await bridge.notifyQueueChanged();
    return item;
  }

  @override
  Future<Item> add(
    AddReady ready, {
    int? parts,
    String? title,
    String? schedule,
  }) => _insert(
    buildQueuedItem(
      ready,
      settings: settings,
      order: 0,
      parts: parts,
      title: title,
      schedule: schedule,
    ),
  );

  @override
  Future<PlaylistInfo> readList(String url, {ChannelScope? scope}) =>
      readPlaylist(bridge, url, scope: scope);

  @override
  Future<DownloadGroup> addGroup(
    DownloadGroup group,
    List<PlaylistEntry> picked, {
    String? schedule,
  }) async {
    final (g, _) = await insertGroup(
      repo,
      bridge,
      group,
      picked,
      schedule: schedule,
    );
    await bridge.notifyQueueChanged();
    return g;
  }

  @override
  Future<Item> addOffline(String url) =>
      _insert(buildOfflineItem(url, settings: settings, order: 0));

  Future<Item> _insert(Item item) async {
    item.queueOrder = await repo.nextQueueOrder();
    await repo.insert(item);
    await bridge.notifyQueueChanged();
    return item;
  }
}

/// Transparent root: opens the sheet at once and closes the activity when
/// the sheet goes away.
class OverlayRoot extends StatefulWidget {
  const OverlayRoot({super.key});

  @override
  State<OverlayRoot> createState() => _OverlayRootState();
}

class _OverlayRootState extends State<OverlayRoot> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    final bridge = context.services.bridge;
    final intent = await bridge.overlayIntent();
    if (!mounted) return;
    var text = intent.text;
    if (intent.source == 'copied') {
      // Opened by the link catcher right after "Copy link" in another app.
      // The clipboard is readable only once this window has focus, so try
      // a few times; if no link was copied, leave without showing anything.
      for (var i = 0; i < 8 && text == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        try {
          final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
          if (clip != null && extractFirstUrl(clip) != null) text = clip;
        } catch (_) {}
      }
      if (text == null) {
        await bridge.finishOverlay();
        return;
      }
      if (!mounted) return;
    }
    await showAddSheet(context, text == null ? null : extractFirstUrl(text));
    await bridge.finishOverlay();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: Colors.transparent,
    body: SizedBox.expand(),
  );
}

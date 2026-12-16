// window_manager 0.7 keeps the 0.5 API under legacy.dart; we use it until the
// native API (nativeapi) settles. Tracked in docs/DECISIONS.md.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;
import 'dart:io';

import 'package:animations/animations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart';

import '../app/services.dart';
import '../browser/browser_session.dart';
import '../core/theme/background.dart';
import '../core/theme/tokens.dart';
import '../core/urls.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../platform/desktop_shell.dart';
import '../desktop_widgets/widget_hub.dart';
import 'add/add_sheet.dart';
import 'browser/browser_screen.dart';
import 'home/home_screen.dart';
import 'library/library_screen.dart';
import 'player/player_screen.dart';
import 'player/video_screen.dart';
import 'settings/settings_screen.dart';
import 'widgets/common.dart';
import 'widgets/fx.dart';
import 'widgets/tour.dart';
import 'listen/listen_screen.dart';

/// Three destinations (X1) with a width-dependent navigation (§10.1):
/// bottom bar < 600, rail 600–1039, sidebar ≥ 1040.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WindowListener {
  int index = 0;
  final _home = GlobalKey<HomeScreenState>();
  final _library = GlobalKey<LibraryScreenState>();
  StreamSubscription<String>? _shareSub;
  StreamSubscription<({String action, int? id})>? _actionSub;
  bool _rtl = true;

  bool _wired = false;
  DesktopShell? _desktop;
  DesktopWidgets? _widgets;
  StreamSubscription<bool>? _playingSub;
  String? _trayLang;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l = S.of(context);
    if (_desktop != null && _trayLang != l.localeName) {
      _trayLang = l.localeName;
      unawaited(_desktop!.setLabels(_trayLabels(l)));
    }
    if (_wired) return;
    _wired = true;
    final s = context.services;
    _shareSub = s.bridge.sharedText.listen(_onShared);
    BrowserSession.instance.openRequest.addListener(_onBrowseRequest);
    BrowserSession.instance.pageFull.addListener(_onPageFull);
    _actionSub = s.bridge.notificationActions.listen(_onAction);
    // Ask for the notification permission up front (Android 13+), so the
    // "downloading" notification is there from the first download.
    if (Platform.isAndroid && s.settings.onboarded) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(s.bridge.requestNotificationPermission()),
      );
    }
    if (Platform.isWindows) {
      windowManager.addListener(this);
      windowManager.setPreventClose(true);
      // C47: «حديث اليوم» and «يُشغَّل الآن» on the Windows desktop.
      final w = _widgets = DesktopWidgets(
        settings: s.settings,
        player: s.player,
        onOpenPlayer: () async {
          await DesktopShell.showWindow();
          if (mounted && context.isCompact) openPlayer(context);
        },
      );
      final d = _desktop = DesktopShell(
        onAddLink: _quickAdd,
        onPauseAll: s.engine.pauseAll,
        onResumeAll: s.engine.resumeAll,
        onQuit: _quit,
        onPlayPause: s.player.toggle,
        onNext: s.player.next,
        onPrevious: s.player.previous,
        widgets: w,
      );
      _trayLang = l.localeName;
      unawaited(d.init(_trayLabels(l)));
      unawaited(w.start());
      w.changed.addListener(() => unawaited(d.refreshMenu()));
      _playingSub = s.player.player.playingStream.listen(d.setPlaying);
    }
  }

  TrayLabels _trayLabels(S l) => (
    open: l.trayOpen,
    addLink: l.trayAddLink,
    pauseAll: l.pauseAll,
    resumeAll: l.resumeAll,
    quit: l.trayQuit,
    tooltip: 'رفّ · Shelf',
    deskHadith: l.localeName == 'ar'
        ? 'ودجت «حديث اليوم»'
        : 'Hadith of the day widget',
    deskPlayer: l.localeName == 'ar'
        ? 'ودجت «يُشغَّل الآن»'
        : 'Now playing widget',
    deskPinned: l.localeName == 'ar'
        ? 'تثبيت فوق النوافذ'
        : 'Keep widgets on top',
  );

  /// Tray item or Ctrl+Alt+D from anywhere: bring the window up with an
  /// empty link field (design D1).
  Future<void> _quickAdd() async {
    await DesktopShell.showWindow();
    if (!mounted) return;
    setState(() => index = 0);
    final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!mounted) return;
    final url = clip == null ? null : extractFirstUrl(clip);
    await showAddSheet(context, url);
  }

  Future<void> _quit() async {
    await context.services.engine.pauseAll();
    await _widgets?.dispose();
    await _desktop?.dispose();
    await windowManager.destroy();
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    BrowserSession.instance.openRequest.removeListener(_onBrowseRequest);
    BrowserSession.instance.pageFull.removeListener(_onPageFull);
    _actionSub?.cancel();
    _playingSub?.cancel();
    if (Platform.isWindows) windowManager.removeListener(this);
    super.dispose();
  }

  /// FR-2: shared text → first URL → add sheet.
  void _onShared(String text) {
    // The share sheet's "open in Shelf browser".
    if (text.startsWith(browseScheme)) {
      _openBrowser(text.substring(browseScheme.length));
      return;
    }
    if (text.startsWith('shelf-play:')) {
      unawaited(_playDownloaded(int.tryParse(text.substring(11)) ?? -1));
      return;
    }
    if (text.startsWith('shelf-file:')) {
      unawaited(_playOutside(text.substring(11)));
      return;
    }
    final url = extractFirstUrl(text);
    if (!mounted) return;
    if (url == null) {
      showSnack(context, S.of(context).noLinkShared);
      return;
    }
    setState(() => index = 0);
    showAddSheet(context, url);
  }

  /// A finished download's notification was tapped: play it here.
  Future<void> _playDownloaded(int id) async {
    final s = context.services;
    final item = await s.repo.byId(id);
    if (!mounted || item == null || item.mediaRef == null) return;
    await _play(item);
  }

  /// "Open with" رف from the gallery or a file manager: "mime|uri". The
  /// file is not in the library, so nothing is saved for it.
  Future<void> _playOutside(String payload) async {
    final bar = payload.indexOf('|');
    if (bar < 0) return;
    final mime = payload.substring(0, bar);
    final uri = payload.substring(bar + 1);
    final name = Uri.decodeComponent(
      Uri.tryParse(uri)?.pathSegments.lastOrNull ?? '',
    ).split('/').last;
    final (base, ext) = splitExtension(name);
    final item = Item(
      url: uri,
      normalizedUrl: uri,
      title: base.isEmpty ? S.of(context).navPlayer : base,
      extension: ext,
      mime: mime,
      kind: mime.startsWith('audio/') ? MediaKind.audio : MediaKind.video,
      state: DownloadState.completed,
      mediaRef: uri,
      createdAt: DateTime.now(),
      queueOrder: 0,
    );
    await _play(item);
  }

  Future<void> _play(Item item) async {
    final s = context.services;
    if (item.kind == MediaKind.audio) {
      await s.player.play(item, [item]);
      if (mounted && context.isCompact) openPlayer(context);
    } else if (item.kind == MediaKind.video) {
      if (mounted) await openVideo(context, item);
    }
  }

  void _onAction(({String action, int? id}) a) {
    final engine = context.services.engine;
    switch (a.action) {
      case 'pause':
        engine.pause(a.id!);
      case 'cancel':
        engine.cancel(a.id!);
      case 'retry':
        engine.retry(a.id!);
      case 'pauseAll':
        engine.pauseAll();
      case 'resumeAll':
        engine.resumeAll();
      // Home-screen widgets (ShelfWidgets.kt).
      case 'resume':
        engine.resume(a.id!);
      case 'playPause':
        final p = context.services.player;
        p.player.playing ? p.pause() : p.player.play();
      case 'next':
        context.services.player.next();
      case 'open':
        setState(() => index = 0);
    }
  }

  /// S10: closing with active downloads (Windows).
  @override
  Future<void> onWindowClose() async {
    final s = context.services;
    final active = s.engine.queue.any(
      (i) =>
          i.state == DownloadState.running || i.state == DownloadState.queued,
    );
    if (!active && s.settings.minimizeOnClose != true) {
      await _quit();
      return;
    }
    final remembered = s.settings.minimizeOnClose;
    bool? minimize = remembered;
    if (minimize == null) {
      var remember = false;
      minimize = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setState) {
            final l = S.of(ctx);
            return AlertDialog(
              title: Text(l.closeTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.closeBody),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: remember,
                    title: Text(l.rememberChoice),
                    onChanged: (v) => setState(() => remember = v ?? false),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.closeQuit),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.closeMinimize),
                ),
              ],
            );
          },
        ),
      );
      if (minimize == null) return;
      if (remember) s.settings.minimizeOnClose = minimize;
    }
    if (minimize) {
      // To the tray; downloads keep going.
      await windowManager.hide();
    } else {
      await _quit();
    }
  }

  void _go(int i) {
    if (i == index) return;
    _rtl = Directionality.of(context) == TextDirection.rtl;
    setState(() => index = i);
  }

  /// A tap on a page's button. Tapping the browser while in it brings its
  /// start page back (George).
  void _tapDest(int i) {
    if (i == index && i == 3) {
      unawaited(BrowserSession.instance.home());
      return;
    }
    _go(i);
  }

  /// The in-app browser needs Android's web view.
  bool get _hasBrowser => Platform.isAndroid || Platform.isWindows;

  void _openBrowser(String url) {
    if (!_hasBrowser) return;
    BrowserSession.instance.openRequest.value = url;
    _go(3);
  }

  void _onPageFull() {
    if (mounted) setState(() {});
  }

  void _onBrowseRequest() {
    // Asked from the add sheet ("open in Shelf browser") while on another tab.
    if (BrowserSession.instance.openRequest.value != null &&
        index != 3 &&
        mounted) {
      _go(3);
    }
  }

  // Settings is a page of its own on every size now (design "Listen tab").
  void _openSettings() => _go(2);

  void _addFromAnywhere() {
    _go(0);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _home.currentState?.focusField(),
    );
  }

  Future<void> _pasteShortcut() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final url = data?.text == null ? null : extractFirstUrl(data!.text!);
    if (url != null && mounted) {
      _go(0);
      await showAddSheet(context, url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final compact = context.isCompact;
    final expanded = context.isExpanded;
    // Settings lives in the header on phones, so the bottom bar has 2 tabs.
    final pages = [
      HomeScreen(
        key: _home,
        onOpenLibrary: () => _go(1),
        onOpenSettings: _openSettings,
      ),
      LibraryScreen(
        key: _library,
        onGoHome: _addFromAnywhere,
        onOpenSettings: _openSettings,
      ),
      const SettingsScreen(standalone: false),
      // Index 3: the in-app browser (phones, Android).
      // Index 3: the in-app browser (Android, Windows).
      if (_hasBrowser)
        BrowserScreen(onExit: () => _go(0))
      else
        const SizedBox(),
      // Index 4: Listen, YouTube without downloading (0.4.1).
      ListenScreen(onOpenLibrary: () => _go(1)),
    ];
    final current = index >= pages.length ? 0 : index;

    Widget body = PageTransitionSwitcher(
      duration: context.motion(Tok.medium),
      reverse: _rtl,
      transitionBuilder: (child, a, b) => context.reduceMotion
          ? FadeTransition(opacity: a, child: child)
          : SharedAxisTransition(
              animation: a,
              secondaryAnimation: b,
              transitionType: compact
                  ? SharedAxisTransitionType.horizontal
                  : SharedAxisTransitionType.vertical,
              fillColor: Colors.transparent,
              child: child,
            ),
      child: KeyedSubtree(key: ValueKey(current), child: pages[current]),
    );

    // The browser's own full screen (George): only the page, no bars, mini
    // player or sidebar. The tree keeps its shape so the page stays alive.
    final pageFull = current == 3 && BrowserSession.instance.pageFull.value;

    // Phones: every page runs down behind the bottom bar, through the band
    // where the centre button rises, like the browser (George, 0.5.7). The
    // page's MediaQuery bottom padding is then the bar's height, and each
    // page pads the end of its scroll by it. With the mini player showing the
    // page stops above the player, so that padding is taken away.
    final pageBody = body;
    // The browser keeps its own reckoning of the bar (browser_screen.dart).
    if (compact && !pageFull && current != 3) {
      body = Builder(
        builder: (context) => ListenableBuilder(
          listenable: context.services.player,
          builder: (context, _) => context.services.player.current == null
              ? pageBody
              : MediaQuery.removePadding(
                  context: context,
                  removeBottom: true,
                  child: pageBody,
                ),
        ),
      );
    }

    body = Column(
      children: [
        Expanded(child: body),
        if (pageFull)
          const SizedBox.shrink()
        else if (compact)
          // Every page runs behind the bottom bar's raised band (see
          // extendBody below); the mini player must still sit above it.
          Builder(
            builder: (context) => ListenableBuilder(
              listenable: context.services.player,
              builder: (context, _) => Padding(
                padding: EdgeInsets.only(
                  bottom: context.services.player.current == null
                      ? 0
                      : math.max(
                          0,
                          MediaQuery.paddingOf(context).bottom - kNavBarLift,
                        ),
                ),
                child: const MiniPlayer(),
              ),
            ),
          )
        else
          const MiniPlayer(),
        if (!compact) const SizedBox(height: 8),
      ],
    );

    Widget scaffold;
    if (compact) {
      scaffold = Scaffold(
        // Every page reaches down to the bar, through the band where the
        // centre button rises, instead of leaving it empty (George).
        extendBody: true,
        body: body,
        bottomNavigationBar: pageFull
            ? null
            : _BottomBar(
                index: current,
                onTap: _tapDest,
                onAdd: _addFromAnywhere,
                browser: _hasBrowser,
              ),
      );
    } else {
      // (icon, label, page, shortcut). Settings stays last: the sidebar pins
      // it to the bottom.
      final destinations = <(IconData, String, int, String)>[
        (Icons.home_rounded, l.navHome, 0, 'Ctrl+1'),
        (Icons.video_library_rounded, l.navLibrary, 1, 'Ctrl+2'),
        (Icons.headphones_rounded, l.navListen, 4, 'Ctrl+3'),
        if (_hasBrowser) (Icons.public_rounded, l.navBrowser, 3, 'Ctrl+T'),
        (Icons.tune_rounded, l.navSettings, 2, 'Ctrl+,'),
      ];
      final railIndex = destinations.indexWhere((d) => d.$3 == current);
      final nav = expanded
          ? _Sidebar(
              index: current,
              onTap: _tapDest,
              destinations: destinations,
              onAdd: _addFromAnywhere,
            )
          : NavigationRail(
              backgroundColor: context.colors.hero,
              selectedIndex: railIndex < 0 ? 0 : railIndex,
              onDestinationSelected: (i) => _tapDest(destinations[i].$3),
              labelType: NavigationRailLabelType.all,
              indicatorColor: context.colors.primaryTint,
              selectedIconTheme: IconThemeData(
                color: context.colors.primaryStrong,
              ),
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: ShelfMark(),
              ),
              destinations: [
                for (final (icon, label, _, _) in destinations)
                  NavigationRailDestination(
                    icon: Icon(icon),
                    label: Text(label),
                  ),
              ],
            );
      scaffold = Scaffold(
        body: Row(
          children: [
            if (pageFull) const SizedBox.shrink() else nav,
            if (!expanded && !pageFull)
              VerticalDivider(width: 1, color: context.colors.divider)
            else
              const SizedBox.shrink(),
            Expanded(child: body),
          ],
        ),
      );
    }

    if (Platform.isWindows) {
      scaffold = Column(
        children: [
          if (pageFull)
            const SizedBox.shrink()
          else
            SizedBox(
              height: 40,
              child: WindowCaption(
                brightness: context.colors.isDark
                    ? Brightness.dark
                    : Brightness.light,
                backgroundColor: context.colors.hero,
                title: Text('رفّ', style: context.text.labelLarge),
              ),
            ),
          Expanded(child: scaffold),
        ],
      );
    }

    // Back from any page goes to Home first, and only leaves the app from
    // Home (George). The browser and an open «استمع» category handle their
    // own back (the browser comes Home when it runs out of pages).
    return PopScope(
      canPop: current == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || current == 3) return;
        if (current == 4 && listenCategoryOpen.value) return;
        // Library v2: a section page goes back to the Library home first.
        if (current == 1 && libraryPageOpen.value) return;
        _go(0);
      },
      child: ShelfBackground(
        breathe: current == 0,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyV, control: true):
                _pasteShortcut,
            const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
              _go(1);
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _library.currentState?.startSearch(),
              );
            },
            const SingleActivator(
              LogicalKeyboardKey.digit1,
              control: true,
            ): () =>
                _go(0),
            const SingleActivator(
              LogicalKeyboardKey.digit2,
              control: true,
            ): () =>
                _go(1),
            const SingleActivator(
              LogicalKeyboardKey.digit3,
              control: true,
            ): () =>
                _go(4),
            const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
                _sidebarToggle.value++,
            const SingleActivator(LogicalKeyboardKey.keyN, control: true):
                _addFromAnywhere,
            if (_hasBrowser)
              const SingleActivator(
                LogicalKeyboardKey.keyT,
                control: true,
              ): () {
                // In the browser: a new tab, like other browsers.
                if (index == 3) {
                  BrowserSession.instance.newTab();
                } else {
                  _go(3);
                }
              },
            const SingleActivator(LogicalKeyboardKey.comma, control: true):
                _openSettings,
          },
          child: Focus(autofocus: true, child: scaffold),
        ),
      ),
    );
  }
}

/// George's raised-button nav (§6.3): Home · Download · Library. The green
/// raised circle slides to whichever one you press (his request), with a
/// springy curve, and the pressed icon rides inside it.
/// Prefix of a shared text that means "open this in the in-app browser".
const browseScheme = 'shelf-browse:';

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.onTap,
    required this.onAdd,
    this.browser = false,
  });

  /// True where the in-app browser exists: it takes the raised centre slot.
  /// Elsewhere the centre is "download a link".
  final bool browser;
  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    final s = context.services;
    final bottom = MediaQuery.paddingOf(context).bottom;
    const lift = kNavBarLift; // the centre button rises above the bar
    const fab = 66.0;
    final barColor = c.isDark ? c.hero : c.surface;

    // Design "Listen tab · استمع": home, listen, [browser], library, settings.
    Widget item(
      int page,
      IconData off,
      IconData on,
      String label,
      String anchor, {
      bool dot = false,
    }) {
      final current = index == page;
      return Expanded(
        flex: 4,
        child: TourAnchor(
          id: anchor,
          child: Semantics(
            selected: current,
            button: true,
            label: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(page),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedSwitcher(
                        duration: context.motion(Tok.short),
                        child: Icon(
                          current ? on : off,
                          key: ValueKey(current),
                          color: current ? c.primaryStrong : c.textMuted,
                        ),
                      ),
                      if (dot)
                        PositionedDirectional(
                          top: -2,
                          end: -4,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: c.errorDot,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  ExcludeSemantics(
                    child: AnimatedDefaultTextStyle(
                      duration: context.motion(Tok.short),
                      style: context.text.labelMedium!.copyWith(
                        fontSize: 12,
                        color: current ? c.primaryStrong : c.textMuted,
                        fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  AnimatedContainer(
                    duration: context.motion(Tok.medium),
                    curve: Curves.easeOutBack,
                    width: current ? 4 : 0,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.primaryStrong,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: Listenable.merge([s.engine, BrowserSession.instance]),
      builder: (context, _) {
        final failed = s.engine.queue.any(
          (i) => i.state == DownloadState.failed,
        );
        final busy = s.engine.aggregate.count > 0;
        final caughtCount = BrowserSession.instance.ordered.length;
        final onCentre = browser && index == 3;
        final centre = Expanded(
          flex: 5,
          child: TourAnchor(
            id: browser ? 'nav.browser' : 'nav.add',
            child: Semantics(
              button: true,
              selected: onCentre,
              label: browser ? l.navBrowser : l.navAdd,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: browser ? () => onTap(3) : onAdd,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        PulseRing(
                          spread: busy ? 10 : 6,
                          period: Duration(milliseconds: busy ? 1400 : 2600),
                          color: c.primary.withValues(alpha: 0.8),
                          child: Container(
                            width: fab,
                            height: fab,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                begin: Alignment(-0.4, -1),
                                end: Alignment(0.4, 1),
                                colors: [Color(0xFF9BFBB2), Color(0xFF4FD97A)],
                              ),
                              border: Border.all(color: barColor, width: 5),
                              boxShadow: [
                                BoxShadow(
                                  color: c.primary.withValues(alpha: 0.35),
                                  blurRadius: 30,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Icon(
                              browser
                                  ? Icons.public_rounded
                                  : Icons.download_rounded,
                              color: c.onPrimary,
                              size: 28,
                            ),
                          ),
                        ),
                        // How many files the browser caught on the open page.
                        if (browser && caughtCount > 0)
                          PositionedDirectional(
                            top: -2,
                            end: -6,
                            child: Container(
                              height: 22,
                              constraints: const BoxConstraints(minWidth: 22),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: c.textPrimary,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: barColor, width: 2),
                              ),
                              child: Text(
                                context.fmt.integer(caughtCount),
                                style: TextStyle(
                                  color: barColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ExcludeSemantics(
                      child: Text(
                        browser ? l.navBrowser : l.navAdd,
                        maxLines: 1,
                        style: context.text.labelMedium!.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: onCentre ? c.primaryStrong : c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
          ),
        );
        return SizedBox(
          height: 84 + lift + bottom,
          child: Stack(
            children: [
              Positioned.fill(
                top: lift,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    border: Border(top: BorderSide(color: c.divider)),
                  ),
                ),
              ),
              Positioned(
                top: lift,
                bottom: bottom,
                left: 8,
                right: 8,
                child: Row(
                  children: [
                    item(
                      0,
                      Icons.home_outlined,
                      Icons.home_rounded,
                      l.navHome,
                      'nav.home',
                      dot: failed,
                    ),
                    item(
                      4,
                      Icons.headphones_outlined,
                      Icons.headphones_rounded,
                      l.navListen,
                      'nav.listen',
                    ),
                    const Expanded(flex: 5, child: SizedBox()),
                    item(
                      1,
                      Icons.video_library_outlined,
                      Icons.video_library_rounded,
                      l.navLibrary,
                      'nav.library',
                    ),
                    item(
                      2,
                      Icons.tune_outlined,
                      Icons.tune_rounded,
                      l.navSettings,
                      'nav.settings',
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                bottom: bottom,
                left: 8,
                right: 8,
                child: Row(
                  children: [
                    const Spacer(flex: 8),
                    centre,
                    const Spacer(flex: 8),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Desktop sidebar (§10.2), restyled after George's reference: a floating
/// rounded panel with a collapse button, an accent edge on the active item,
/// settings pinned at the bottom and the download status above it. Collapsed
/// it shrinks to an icon rail; the choice is remembered.
class _Sidebar extends StatefulWidget {
  const _Sidebar({
    required this.index,
    required this.onTap,
    required this.destinations,
    required this.onAdd,
  });
  final VoidCallback onAdd;
  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, String, int, String)> destinations;

  @override
  State<_Sidebar> createState() => _SidebarState();
}

/// Ctrl+B anywhere in the shell flips the sidebar.
final _sidebarToggle = ValueNotifier(0);

class _SidebarState extends State<_Sidebar> {
  late bool open = context.services.settings.sidebarOpen;

  @override
  void initState() {
    super.initState();
    _sidebarToggle.addListener(_toggle);
  }

  @override
  void dispose() {
    _sidebarToggle.removeListener(_toggle);
    super.dispose();
  }

  void _toggle() {
    setState(() => open = !open);
    context.services.settings.sidebarOpen = open;
  }

  Widget _item(BuildContext context, int i, {String? shortcut}) {
    final c = context.colors;
    final (icon, label, page, _) = widget.destinations[i];
    final on = widget.index == page;
    final fg = on ? c.primaryStrong : c.textSoft;
    final tile = Material(
      color: on ? c.primaryTint : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onTap(page),
        child: SizedBox(
          height: 44,
          child: Stack(
            children: [
              Row(
                mainAxisAlignment: open
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  if (open) const SizedBox(width: 14),
                  Icon(icon, size: 21, color: fg),
                  if (open) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: context.text.labelLarge!.copyWith(
                          color: on ? c.textPrimary : c.textSoft,
                        ),
                      ),
                    ),
                    if (shortcut != null && open)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 12),
                        child: Text(
                          shortcut,
                          style: context.text.labelSmall!.copyWith(
                            color: c.textMuted,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
              if (on)
                PositionedDirectional(
                  start: 0,
                  top: 12,
                  bottom: 12,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: TourAnchor(
        id: _navAnchor(page),
        child: open
            ? tile
            : Tooltip(
                message: shortcut == null ? label : '$label  ·  $shortcut',
                child: tile,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.services;
    final l = S.of(context);
    final last = widget.destinations.length - 1; // settings sits at the bottom
    return AnimatedContainer(
      duration: context.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: open ? 248 : 76,
      margin: const EdgeInsetsDirectional.fromSTEB(12, 12, 0, 12),
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: OverflowBox(
        alignment: AlignmentDirectional.topStart,
        minWidth: 0,
        maxWidth: open ? 228 : 56,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 40,
              child: Row(
                mainAxisAlignment: open
                    ? MainAxisAlignment.spaceBetween
                    : MainAxisAlignment.center,
                children: [
                  if (open)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 6),
                      child: Row(
                        children: [
                          const ShelfMark(size: 28),
                          const SizedBox(width: 10),
                          Text(
                            'رفّ',
                            style: context.text.headlineSmall!.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  IconButton(
                    tooltip:
                        '${open ? l.sidebarCollapse : l.sidebarExpand}  ·  Ctrl+B',
                    onPressed: _toggle,
                    icon: Icon(
                      open
                          ? Icons.view_sidebar_outlined
                          : Icons.view_sidebar_rounded,
                      size: 20,
                      color: c.textSoft,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (open)
              SizedBox(
                height: 44,
                child: FilledButton.icon(
                  onPressed: widget.onAdd,
                  icon: const Icon(Icons.add_link_rounded, size: 20),
                  label: Row(
                    children: [
                      Expanded(child: Text(l.sidebarAddLink)),
                      Text(
                        'Ctrl+N',
                        style: context.text.labelSmall!.copyWith(
                          color: c.onPrimary.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Center(
                child: Tooltip(
                  message: '${l.sidebarAddLink}  ·  Ctrl+N',
                  child: IconButton.filled(
                    onPressed: widget.onAdd,
                    icon: const Icon(Icons.add_link_rounded, size: 20),
                  ),
                ),
              ),
            const SizedBox(height: 18),
            if (open)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 14, bottom: 6),
                child: Text(
                  l.sidebarBrowse,
                  style: context.text.labelSmall!.copyWith(color: c.textMuted),
                ),
              ),
            for (var i = 0; i < last; i++)
              _item(context, i, shortcut: widget.destinations[i].$4),
            const Spacer(),
            ListenableBuilder(
              listenable: s.engine,
              builder: (context, _) {
                final agg = s.engine.aggregate;
                if (agg.count == 0) return const SizedBox.shrink();
                if (!open) {
                  return Tooltip(
                    message: l.statusLine(
                      agg.count,
                      context.fmt.speed(agg.speed),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Center(
                        child: SizedBox.square(
                          dimension: 30,
                          child: CircularProgressIndicator(
                            value: agg.fraction,
                            strokeWidth: 3,
                            color: c.primary,
                            backgroundColor: c.progressTrack,
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: () => widget.onTap(0),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.statusLine(
                                agg.count,
                                context.fmt.speed(agg.speed),
                              ),
                              style: context.text.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            ShelfProgressBar(
                              value: agg.fraction,
                              height: 4,
                              running: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 8),
            _item(context, last, shortcut: widget.destinations[last].$4),
          ],
        ),
      ),
    );
  }
}

/// Tour anchors for the pages' buttons (sidebar and bottom bar alike).
String _navAnchor(int page) => switch (page) {
  0 => 'nav.home',
  1 => 'nav.library',
  2 => 'nav.settings',
  4 => 'nav.listen',
  _ => 'nav.browser',
};

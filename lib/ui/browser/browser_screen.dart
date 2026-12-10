// window_manager 0.7: the 0.5 API under legacy.dart, as in shell.dart.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart';

import '../../app/services.dart';
import '../../browser/browser_session.dart';
import '../../core/request_hints.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../engine/download_engine.dart';
import '../../l10n/app_localizations.dart';
import '../add/add_sheet.dart';
import '../home/home_screen.dart' show showSnack;
import '../widgets/common.dart';
import '../widgets/fx.dart';

/// The in-app browser tab (design "in-app browser"): open a site, play the
/// video, and the caught bar offers the very file that is playing. Always
/// private. Android only for now.
class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key, required this.onExit});

  /// Back with nothing left to go back to: leave the tab.
  final VoidCallback onExit;

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  final session = BrowserSession.instance;
  final address = TextEditingController();
  final addressFocus = FocusNode();
  StreamSubscription<HeldTarget>? _heldSub;
  Widget? _fullscreen;
  void Function()? _fullscreenHidden;

  /// Windows: the page asked for full screen; the window goes full screen
  /// and only the page is shown.
  bool _deskFull = false;

  static const _quick = [
    ('YouTube', 'Y', 'https://m.youtube.com', 5),
    ('Facebook', 'F', 'https://m.facebook.com/watch', 1),
    ('Instagram', 'I', 'https://www.instagram.com', 3),
    ('TikTok', 'T', 'https://www.tiktok.com', 4),
    ('X', 'X', 'https://x.com', 2),
    ('SoundCloud', 'S', 'https://m.soundcloud.com', 2),
    ('Vimeo', 'V', 'https://vimeo.com/watch', 0),
    ('Dailymotion', 'D', 'https://www.dailymotion.com', 1),
  ];

  @override
  void initState() {
    super.initState();
    session.addListener(_onSession);
    session.openRequest.addListener(_onOpenRequest);
    _heldSub = session.held.listen(_onHeld);
    session.onShowFullscreen = (view, hidden) {
      if (!mounted) return;
      if (view == null) {
        unawaited(windowManager.setFullScreen(true));
        setState(() => _deskFull = true);
        return;
      }
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      setState(() {
        _fullscreen = view;
        _fullscreenHidden = hidden;
      });
    };
    session.onHideFullscreen = _leaveFullscreen;
    address.text = session.url;
    WidgetsBinding.instance.addPostFrameCallback((_) => _onOpenRequest());
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    session.openRequest.removeListener(_onOpenRequest);
    _heldSub?.cancel();
    session.onShowFullscreen = null;
    session.onHideFullscreen = null;
    if (_fullscreen != null) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    address.dispose();
    addressFocus.dispose();
    super.dispose();
  }

  void _leaveFullscreen() {
    if (_deskFull) {
      unawaited(windowManager.setFullScreen(false));
      if (mounted) setState(() => _deskFull = false);
      return;
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    if (mounted) setState(() => _fullscreen = null);
  }

  void _onSession() {
    if (!mounted) return;
    if (!addressFocus.hasFocus && address.text != session.url) {
      address.text = session.url;
    }
    setState(() {});
  }

  void _onOpenRequest() {
    final wanted = session.openRequest.value;
    if (wanted == null) return;
    session.openRequest.value = null;
    _go(wanted);
  }

  void _go(String input) {
    if (input.trim().isEmpty) return;
    addressFocus.unfocus();
    session.open(input);
  }

  Future<void> _back() async {
    if (_fullscreen != null) {
      _fullscreenHidden?.call();
      _leaveFullscreen();
      return;
    }
    if (await session.goBack()) return;
    widget.onExit();
  }

  // ---- downloading -------------------------------------------------------

  /// One link: the usual add sheet, so quality and name can be chosen.
  Future<void> _addOne(String url, String page) async {
    RequestHints.remember(url, page);
    await showAddSheet(context, url);
  }

  /// Several at once: each goes in with its default format, no questions.
  Future<void> _addMany(List<CaughtMedia> picked) async {
    final s = context.services;
    final l = S.of(context);
    var ok = 0;
    var failed = 0;
    for (var i = 0; i < picked.length; i++) {
      final m = picked[i];
      RequestHints.remember(m.url, m.page);
      final name = m.title.isEmpty
          ? null
          : (picked.length > 1 ? '${m.title} ${i + 1}' : m.title);
      try {
        final check = await s.adder.check(m.url);
        switch (check) {
          case AddReady():
            await s.adder.add(check, title: name);
            ok++;
          case AddSite():
            final formats = check.extraction.formats;
            if (formats.isEmpty) {
              failed++;
              break;
            }
            final wantsAudio =
                s.settings.defaultFormat == DefaultFormat.audioOnly;
            final audio = formats.indexWhere((f) => f.kind == MediaKind.audio);
            final hd = formats.indexWhere(
              (f) => f.kind == MediaKind.video && (f.height ?? 0) <= 1080,
            );
            final pick = wantsAudio && audio >= 0 ? audio : (hd >= 0 ? hd : 0);
            await s.adder.addSite(check, formats[pick], title: name);
            ok++;
          case AddOffline():
            await s.adder.addOffline(m.url);
            ok++;
          default:
            failed++;
        }
      } catch (_) {
        failed++;
      }
    }
    if (!mounted) return;
    showSnack(
      context,
      failed == 0
          ? l.browserAdded(context.fmt.integer(ok))
          : '${l.browserAdded(context.fmt.integer(ok))} · ${l.browserAddFailed(context.fmt.integer(failed))}',
    );
  }

  Future<void> _openPicker() async {
    final list = session.ordered;
    final picked = <String>{
      for (final m in list.where((m) => m.playing)) m.url,
    };
    if (picked.isEmpty && list.isNotEmpty) picked.add(list.first.url);
    final result = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colors.hero,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Tok.rHero)),
      ),
      builder: (_) =>
          _PickSheet(list: list, initial: picked, frames: session.frames),
    );
    if (!mounted || result == null) return;
    if (result is List<CaughtMedia>) {
      if (result.length == 1) {
        await _addOne(result.first.url, result.first.page);
      } else if (result.isNotEmpty) {
        await _addMany(result);
      }
    } else if (result == 'page') {
      await showAddSheet(context, session.url);
    } else if (result is String && result.startsWith('http')) {
      _go(result);
    }
  }

  Future<void> _openMenu() async {
    final l = S.of(context);
    final c = context.colors;
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      backgroundColor: c.hero,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Tok.rHero)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Grabber(),
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Text(l.browserMenuTitle, style: context.text.titleLarge),
            ),
            // A desktop already gets the full sites.
            if (!Platform.isWindows)
              _MenuRow(
                icon: Icons.desktop_windows_outlined,
                tint: c.primaryStrong,
                title: l.browserDesktop,
                subtitle: l.browserDesktopBody,
                trailing: Switch(
                  value: session.desktopMode,
                  onChanged: (_) => Navigator.pop(context, 'desktop'),
                ),
                onTap: () => Navigator.pop(context, 'desktop'),
              ),
            _MenuRow(
              icon: Icons.refresh_rounded,
              title: l.browserReload,
              onTap: () => Navigator.pop(context, 'reload'),
            ),
            _MenuRow(
              icon: Icons.copy_rounded,
              title: l.browserCopyPage,
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            const SizedBox(height: 6),
            DashedBorder(
              color: c.primary.withValues(alpha: 0.35),
              radius: 18,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      color: c.primaryStrong,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.browserPrivateShort,
                        style: context.text.bodySmall!.copyWith(
                          color: c.textSoft,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.error,
                        side: BorderSide(color: c.error.withValues(alpha: 0.4)),
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: () => Navigator.pop(context, 'clear'),
                      child: Text(l.browserClearNow),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'desktop':
        await session.setDesktopMode(!session.desktopMode);
      case 'reload':
        await session.reload();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: session.url));
        if (mounted) showSnack(context, l.copied);
      case 'clear':
        await session.clearNow();
        address.clear();
        if (mounted) showSnack(context, l.browserCleared);
    }
  }

  Future<void> _onHeld(HeldTarget held) async {
    if (!mounted) return;
    final l = S.of(context);
    final c = context.colors;
    final media = held.type == 'video' || held.type == 'audio';
    // A player that hides its address: use what was caught, else the page.
    var target = held.url;
    if (media && target.isEmpty) {
      final list = session.ordered;
      target = list.isNotEmpty ? list.first.url : held.page;
    }
    final name = media ? (held.title.isEmpty ? target : held.title) : target;
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      backgroundColor: c.hero,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Tok.rHero)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Grabber(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  GlowTile(
                    color: media ? c.primary : c.info,
                    icon: switch (held.type) {
                      'video' => Icons.smart_display_outlined,
                      'audio' => Icons.music_note_rounded,
                      'image' => Icons.image_outlined,
                      _ => Icons.link_rounded,
                    },
                    width: 64,
                    height: 64,
                    radius: 16,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall,
                        ),
                        Text(
                          switch (held.type) {
                            'video' => l.browserVideo,
                            'audio' => l.browserAudio,
                            'image' => l.browserImage,
                            _ => l.browserLink,
                          },
                          style: context.text.bodySmall!.copyWith(
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (media || target.startsWith('http'))
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Icons.download_rounded),
                label: Text(switch (held.type) {
                  'audio' => l.browserDownloadAudio,
                  'video' => l.browserDownloadVideo,
                  'image' => l.browserDownloadImage,
                  _ => l.browserDownloadFile,
                }),
                onPressed: () => Navigator.pop(context, 'download'),
              ),
            _MenuRow(
              icon: Icons.copy_rounded,
              title: l.browserCopyLink,
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            if (!media)
              _MenuRow(
                icon: Icons.open_in_browser_rounded,
                title: l.browserOpenLink,
                onTap: () => Navigator.pop(context, 'open'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'download':
        // A picture or a plain link is wanted as a file whatever its type.
        if (!media) RequestHints.allowAnyFile(target);
        await _addOne(target, held.page);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: target));
        if (mounted) showSnack(context, l.copied);
      case 'open':
        _go(target);
    }
  }

  // ---- build -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    if (_deskFull) {
      return ColoredBox(
        color: Colors.black,
        child: SizedBox.expand(child: session.view()),
      );
    }
    final full = _fullscreen;
    if (full != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (_, _) => _back(),
        child: ColoredBox(
          color: Colors.black,
          child: SizedBox.expand(child: full),
        ),
      );
    }
    final list = session.ordered;
    final playing = list.where((m) => m.playing).firstOrNull;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (!session.blank) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  children: [
                    RoundButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: l.browserBack,
                      onPressed: _back,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: _addressField(context, compact: true)),
                    const SizedBox(width: 8),
                    RoundButton(
                      icon: Icons.more_vert_rounded,
                      tooltip: l.browserOptions,
                      onPressed: _openMenu,
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 3,
                child: session.progress < 100
                    ? GradientBar(value: session.progress / 100, height: 3)
                    : ColoredBox(
                        color: c.divider,
                        child: const SizedBox.expand(),
                      ),
              ),
            ],
            Expanded(
              child: Stack(
                children: [
                  if (session.started)
                    Positioned.fill(
                      child: Offstage(
                        offstage: session.blank,
                        child: session.view(),
                      ),
                    ),
                  if (session.blank)
                    Positioned.fill(child: _startPage(context)),
                  if (!session.blank && list.isNotEmpty)
                    PositionedDirectional(
                      start: 12,
                      end: 12,
                      bottom: 12,
                      child: _CaughtBar(
                        count: list.length,
                        playing: playing,
                        first: list.first,
                        onTap: _openPicker,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addressField(BuildContext context, {required bool compact}) {
    final c = context.colors;
    final l = S.of(context);
    return Container(
      height: compact ? 44 : 60,
      padding: EdgeInsetsDirectional.only(
        start: compact ? 14 : 18,
        end: compact ? 6 : 6,
      ),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.fieldBorder),
      ),
      child: Row(
        children: [
          Icon(
            compact ? Icons.verified_user_outlined : Icons.search_rounded,
            size: compact ? 16 : 20,
            color: compact ? c.primaryStrong : c.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: address,
              focusNode: addressFocus,
              textDirection: compact ? TextDirection.ltr : null,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              autocorrect: false,
              enableSuggestions: false,
              onTap: () => address.selection = TextSelection(
                baseOffset: 0,
                extentOffset: address.text.length,
              ),
              onSubmitted: _go,
              style: context.text.bodyMedium!.copyWith(
                fontSize: compact ? 14 : 15,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: l.browserHint,
                hintStyle: context.text.bodyMedium!.copyWith(
                  color: c.textMuted,
                  fontSize: compact ? 14 : 15,
                ),
              ),
            ),
          ),
          if (!compact)
            Pressable(
              onTap: () => _go(address.text),
              semanticLabel: l.browserGo,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: c.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_forward_rounded, color: c.onPrimary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _startPage(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
      physics: const BouncingScrollPhysics(),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.browserHero,
                style: context.text.headlineSmall!.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l.browserHeroBody,
                style: context.text.bodySmall!.copyWith(
                  color: c.textSoft,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _addressField(context, compact: false),
        const SizedBox(height: 16),
        Text(
          l.browserQuick,
          style: context.text.titleSmall!.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 8.0;
            final w = (box.maxWidth - gap * 3) / 4;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (name, letter, mobileLink, tint) in _quick)
                  Pressable(
                    // A desktop gets the full sites.
                    onTap: () => _go(
                      Platform.isWindows
                          ? mobileLink.replaceFirst('://m.', '://www.')
                          : mobileLink,
                    ),
                    semanticLabel: name,
                    child: Container(
                      width: w,
                      height: 84,
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: c.divider),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: c.avatars[tint % c.avatars.length]
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              letter,
                              style: TextStyle(
                                color: c.avatars[tint % c.avatars.length],
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelSmall!.copyWith(
                              color: c.textSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: c.isDark
                ? const LinearGradient(
                    begin: Alignment(-0.6, -1),
                    end: Alignment(0.6, 1),
                    colors: [Color(0xFF122016), Color(0xFF0E110F)],
                    stops: [0, 0.55],
                  )
                : null,
            color: c.isDark ? null : c.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: c.isDark ? c.primary.withValues(alpha: 0.14) : c.divider,
            ),
          ),
          child: _infoRow(
            context,
            Icons.download_rounded,
            l.browserHowTitle,
            l.browserHowBody,
          ),
        ),
        const SizedBox(height: 16),
        DashedBorder(
          color: c.primary.withValues(alpha: 0.35),
          radius: 20,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(20),
            ),
            child: _infoRow(
              context,
              Icons.verified_user_outlined,
              l.browserPrivateTitle,
              l.browserPrivateBody,
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoRow(
    BuildContext context,
    IconData icon,
    String title,
    String body,
  ) {
    final c = context.colors;
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: c.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: c.primaryStrong, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: context.text.titleSmall!.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: context.text.bodySmall!.copyWith(
                  color: c.textSoft,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: context.colors.fieldBorder,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.tint,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.raised,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: tint ?? c.textSoft),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: context.text.titleSmall!.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: context.text.bodySmall!.copyWith(
                          color: c.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// The bar that lights up over the page when something was caught.
class _CaughtBar extends StatelessWidget {
  const _CaughtBar({
    required this.count,
    required this.playing,
    required this.first,
    required this.onTap,
  });
  final int count;
  final CaughtMedia? playing;
  final CaughtMedia first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    final shown = playing ?? first;
    final label = shown.title.isEmpty ? shown.name : shown.title;
    return Pressable(
      scale: 0.98,
      onTap: onTap,
      semanticLabel: l.browserDownload,
      child: Container(
        height: 64,
        padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF0E110F),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: c.primary.withValues(alpha: 0.35)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x73000000),
              blurRadius: 30,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: EqBars(
                playing: playing != null,
                color: c.primary,
                height: 14,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.browserCaught(context.fmt.integer(count)),
                    style: context.text.labelLarge!.copyWith(
                      color: c.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    playing != null ? l.browserPlayingNow(label) : label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall!.copyWith(
                      color: const Color(0xFFA3ADA7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PulseRing(
              spread: 12,
              period: const Duration(milliseconds: 1800),
              color: c.primary.withValues(alpha: 0.5),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: c.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.download_rounded, size: 18, color: c.onPrimary),
                    const SizedBox(width: 6),
                    Text(
                      l.browserDownload,
                      style: context.text.labelLarge!.copyWith(
                        color: c.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "What do you want to download?": the caught list with a tick each.
/// Pops a `List<CaughtMedia>`, `'page'`, or a player frame's address.
class _PickSheet extends StatefulWidget {
  const _PickSheet({
    required this.list,
    required this.initial,
    required this.frames,
  });
  final List<CaughtMedia> list;
  final Set<String> initial;
  final List<String> frames;

  @override
  State<_PickSheet> createState() => _PickSheetState();
}

class _PickSheetState extends State<_PickSheet> {
  late final Set<String> picked = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    final all = picked.length == widget.list.length;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Grabber(),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.browserFoundTitle,
                    style: context.text.titleLarge,
                  ),
                ),
                if (widget.list.length > 1)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      foregroundColor: c.primaryStrong,
                    ),
                    onPressed: () => setState(() {
                      if (all) {
                        picked.clear();
                      } else {
                        picked.addAll(widget.list.map((m) => m.url));
                      }
                    }),
                    child: Text(all ? l.browserSelectNone : l.browserSelectAll),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 8),
              child: Text(
                '${l.browserCaught(context.fmt.integer(widget.list.length))} · ${l.browserPickHint}',
                style: context.text.bodySmall!.copyWith(color: c.textMuted),
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final m = widget.list[i];
                  final on = picked.contains(m.url);
                  final tint = m.audio
                      ? c.secondary
                      : (i == 0 ? c.primary : c.violet);
                  final kind = m.stream
                      ? l.browserStream
                      : (m.audio ? l.browserAudio : l.browserVideo);
                  return Pressable(
                    scale: 0.98,
                    onTap: () => setState(
                      () => on ? picked.remove(m.url) : picked.add(m.url),
                    ),
                    semanticLabel: m.name,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 60),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: m.playing
                              ? c.primary.withValues(alpha: 0.35)
                              : c.divider,
                        ),
                      ),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: context.motion(Tok.short),
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: on ? c.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: on ? c.primary : c.textMuted,
                                width: 2,
                              ),
                            ),
                            child: on
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: c.onPrimary,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: tint.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              m.audio
                                  ? Icons.music_note_rounded
                                  : Icons.smart_display_outlined,
                              size: 20,
                              color: tint,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.title.isEmpty ? m.name : m.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleSmall!.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  [
                                    kind,
                                    if (m.extension.isNotEmpty) m.extension,
                                    Uri.tryParse(m.url)?.host ?? '',
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodySmall!.copyWith(
                                    color: c.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (m.playing) ...[
                            const SizedBox(width: 8),
                            Container(
                              height: 22,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: c.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                l.browserPlaying,
                                style: context.text.labelSmall!.copyWith(
                                  color: c.primaryStrong,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(Icons.download_rounded),
              label: Text(
                l.browserDownloadSelected(context.fmt.integer(picked.length)),
              ),
              onPressed: picked.isEmpty
                  ? null
                  : () => Navigator.pop(
                      context,
                      widget.list.where((m) => picked.contains(m.url)).toList(),
                    ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                    ),
                    onPressed: () => Navigator.pop(context, 'page'),
                    child: Text(
                      l.browserWholePage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (widget.frames.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                      ),
                      onPressed: () =>
                          Navigator.pop(context, widget.frames.first),
                      child: Text(
                        l.browserOpenPlayer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:file_selector/file_selector.dart';

import '../../core/error_log.dart';
import '../../platform/site_engine_desktop.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/background.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../l10n/app_localizations.dart';
import '../../platform/platform_bridge.dart';
import '../lock/app_lock.dart';
import '../widgets/common.dart';
import 'save_folder_sheet.dart';
import '../home/home_screen.dart' show showSnack;

const appVersion = '0.4.5';

/// The accessibility link catcher is left out of this build (0.3.6 with it
/// would not install on George's phone). Set to true together with the
/// service entry in AndroidManifest.xml.
/// George asked for this address on the developer card.
const developerEmail = 'mohamad2129880@gmail.com';

const linkCatcherBuilt = false;

/// S3 Settings (FR-45, design §2 S3, §6B).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.standalone = true});

  /// True when pushed as its own page (phone); false inside the shell.
  final bool standalone;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool? lockAvailable;
  String? engineVersion;

  /// Windows: YouTube cookies kept for yt-dlp (the bot check).
  bool ytCookies = false;
  Map<MediaKind, ({int count, int bytes})> kinds = const {};
  int? freeBytes;

  Future<void> _loadStorage() async {
    final s = context.services;
    final k = await s.repo.kindTotals().catchError(
      (_) => <MediaKind, ({int count, int bytes})>{},
    );
    final free = await s.bridge.freeBytes().catchError((_) => null);
    if (mounted) {
      setState(() {
        kinds = k;
        freeBytes = free;
      });
    }
  }

  bool engineBusy = false;

  @override
  void initState() {
    super.initState();
    AppLockGate.available().then(
      (v) => mounted ? setState(() => lockAvailable = v) : null,
    );
    _loadEngineVersion();
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      DesktopSiteEngine.hasCookies().then(
        (v) => mounted ? setState(() => ytCookies = v) : null,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadReport();
      _loadCatcher();
      _loadStorage();
    });
    // He turns the catcher on in Android's settings and comes back.
    _life = AppLifecycleListener(onResume: _loadCatcher);
  }

  late final AppLifecycleListener _life;
  bool catcherOn = false;

  Future<void> _loadCatcher() async {
    if (!mounted) return;
    final on = await context.services.bridge.linkCatcherOn().catchError(
      (_) => false,
    );
    if (mounted && on != catcherOn) setState(() => catcherOn = on);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  String? report;

  /// Last native crash (Android) and last Dart error, kept on the device.
  Future<void> _loadReport() async {
    final native = await context.services.bridge.lastCrash().catchError(
      (_) => null,
    );
    final dart = await ErrorLog.read();
    final text = [?native, ?dart].join('\n\n').trim();
    if (mounted) setState(() => report = text.isEmpty ? null : text);
  }

  Future<void> _clearReport() async {
    await context.services.bridge.clearCrash().catchError((_) {});
    await ErrorLog.clear();
    if (mounted) setState(() => report = null);
  }

  String? engineProblem;

  Future<void> _loadEngineVersion() async {
    try {
      final v = await context.services.bridge.siteEngineVersion();
      if (mounted) setState(() => engineVersion = v);
    } on SiteEngineException catch (e) {
      if (mounted) {
        setState(() => engineProblem = e.message.trim().split('\n').last);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final desktop = s.bridge.isDesktop;

    final content = ListenableBuilder(
      listenable: Listenable.merge([s.settings, s.library]),
      builder: (context, _) {
        final st = s.settings;

        final downloads = _Group(
          title: l.settingsDownloads,
          children: [
            _Tile(
              icon: Icons.wifi_rounded,
              tint: c.info,
              title: l.settingsNetwork,
              trailing: _Pills(
                options: [
                  (NetworkPolicy.any, l.netAny),
                  (
                    NetworkPolicy.unmeteredOnly,
                    desktop ? l.netUnmetered : l.netWifi,
                  ),
                ],
                value: st.networkPolicy,
                onChanged: (v) => st.networkPolicy = v,
              ),
            ),
            _Tile(
              icon: Icons.speed_rounded,
              tint: c.primary,
              title: l.settingsParts,
              subtitle: l.partsHelper,
              trailing: _Pills(
                options: [
                  for (final n in const [1, 2, 4, 8]) (n, f.integer(n)),
                ],
                value: st.defaultParts,
                onChanged: (v) => st.defaultParts = v,
              ),
            ),
            _Tile(
              icon: Icons.download_rounded,
              tint: c.secondary,
              title: l.settingsConcurrent,
              trailing: _Pills(
                options: [
                  for (final n in const [1, 2, 3]) (n, f.integer(n)),
                ],
                value: st.maxConcurrent,
                onChanged: (v) => st.maxConcurrent = v,
              ),
            ),
            _Tile(
              icon: Icons.smart_display_outlined,
              tint: c.secondary,
              title: l.settingsFormat,
              below: _Pills(
                options: [
                  (DefaultFormat.ask, l.formatAsk),
                  (DefaultFormat.video, l.formatVideo),
                  (DefaultFormat.audioOnly, l.formatAudioOnly),
                ],
                value: st.defaultFormat,
                onChanged: (v) => st.defaultFormat = v,
                expand: true,
              ),
            ),
            _Tile(
              icon: Icons.folder_rounded,
              tint: const Color(0xFFFFC98A),
              title: l.saveLocation,
              subtitleLtr: saveSummary(st, desktop: desktop),
              chevron: true,
              onTap: () => showSaveFolderSheet(context),
            ),
            _Tile(
              icon: Icons.info_outline_rounded,
              tint: c.info,
              title: l.settingsAskLarge,
              trailing: Switch(
                value: st.askLargeOnMetered,
                onChanged: (v) => st.askLargeOnMetered = v,
              ),
              last: true,
            ),
          ],
        );

        final engine = _Group(
          title: l.siteEngine,
          children: [
            _Tile(
              icon: Icons.travel_explore_rounded,
              tint: c.primary,
              title: 'yt-dlp',
              subtitle:
                  '${l.siteEngineBody}\n${engineVersion != null
                      ? l.siteEngineVersion(engineVersion!)
                      : engineProblem != null
                      ? '${l.siteEngineBroken}: $engineProblem'
                      : desktop
                      ? l.siteEngineInstalling
                      : l.siteEngineChecking}${st.siteEngineChecked != null ? '\n${l.siteEngineLastCheck(_when(context, st.siteEngineChecked!))}' : ''}',
              last: !desktop,
            ),
            if (desktop)
              _Tile(
                icon: Icons.cookie_outlined,
                tint: c.warning,
                title: l.ytCookies,
                subtitle: ytCookies ? l.ytCookiesOn : l.ytCookiesBody,
                chevron: !ytCookies,
                trailing: ytCookies
                    ? TextButton(
                        onPressed: () async {
                          await DesktopSiteEngine.clearCookies();
                          if (mounted) setState(() => ytCookies = false);
                        },
                        child: Text(l.ytCookiesClear),
                      )
                    : null,
                onTap: ytCookies
                    ? null
                    : () async {
                        final f = await openFile(
                          acceptedTypeGroups: const [
                            XTypeGroup(
                              label: 'cookies.txt',
                              extensions: ['txt'],
                            ),
                          ],
                        );
                        if (f == null) return;
                        await DesktopSiteEngine.useCookiesFrom(f.path);
                        final on = await DesktopSiteEngine.hasCookies();
                        if (!mounted) return;
                        setState(() => ytCookies = on);
                        if (!on && context.mounted) {
                          showSnack(context, l.ytCookiesBad);
                        }
                      },
                last: true,
              ),
          ],
        );

        final appearance = _Group(
          title: l.settingsAppearance,
          children: [
            _Tile(
              icon: Icons.lightbulb_outline_rounded,
              tint: c.warning,
              title: l.tourReset,
              subtitle: l.tourResetBody,
              chevron: true,
              onTap: () async {
                await st.resetTours();
                if (context.mounted) showSnack(context, l.tourResetDone);
              },
            ),
            _Tile(
              icon: Icons.light_mode_outlined,
              tint: c.violet,
              title: l.settingsTheme,
              trailing: _Pills(
                options: [
                  (ThemeMode.system, l.themeSystem),
                  (ThemeMode.dark, l.themeDark),
                  (ThemeMode.light, l.themeLight),
                ],
                value: st.themeMode,
                onChanged: (v) => st.themeMode = v,
              ),
            ),
            _Tile(
              icon: Icons.translate_rounded,
              tint: c.violet,
              title: l.settingsLanguage,
              trailing: _Pills(
                options: [
                  (AppLanguage.system, l.langSystem),
                  (AppLanguage.ar, 'العربية'),
                  (AppLanguage.en, 'English'),
                ],
                value: st.language,
                onChanged: (v) => st.language = v,
              ),
              last: true,
            ),
          ],
        );

        final quick = desktop
            ? null
            : _Group(
                title: l.settingsQuickAdd,
                children: [
                  _Tile(
                    icon: Icons.bubble_chart_rounded,
                    tint: c.primary,
                    title: l.settingsBubble,
                    subtitle: l.settingsBubbleBody,
                    trailing: Switch(
                      value: st.bubble,
                      onChanged: (v) async {
                        if (v && !await s.bridge.canDrawOverlays()) {
                          await s.bridge.requestOverlayPermission();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(l.bubblePermission)),
                            );
                          }
                          return;
                        }
                        st.bubble = v;
                        await s.bridge.setBubble(v);
                      },
                    ),
                  ),
                  if (linkCatcherBuilt)
                    _Tile(
                      icon: Icons.link_rounded,
                      tint: c.primary,
                      title: l.settingsCatcher,
                      subtitle: catcherOn
                          ? l.settingsCatcherOn
                          : l.settingsCatcherBody,
                      chevron: !catcherOn,
                      onTap: () async {
                        await s.bridge.openLinkCatcherSettings();
                        if (context.mounted && !catcherOn) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l.settingsCatcherHow),
                              duration: const Duration(seconds: 8),
                            ),
                          );
                        }
                      },
                    ),
                  _Tile(
                    icon: Icons.dashboard_customize_rounded,
                    tint: c.info,
                    title: l.settingsTile,
                    subtitle: l.settingsTileBody,
                    chevron: true,
                    onTap: s.bridge.requestAddTile,
                    last: true,
                  ),
                ],
              );

        final privacy = _Group(
          title: l.settingsLockGroup,
          children: [
            _Tile(
              icon: Icons.fingerprint_rounded,
              tint: c.primary,
              title: desktop ? l.settingsLockDesktop : l.settingsLock,
              subtitle: lockAvailable == false
                  ? l.lockUnavailable
                  : l.settingsLockBody,
              trailing: Switch(
                value: st.appLock,
                onChanged: lockAvailable != true
                    ? null
                    : (v) async {
                        // Turning it on asks once to confirm (§6B).
                        if (v &&
                            !await AppLockGate.authenticate(l.lockReason)) {
                          return;
                        }
                        st.appLock = v;
                        await s.bridge.setSecureWindow(v);
                      },
              ),
              last: !st.appLock,
            ),
            if (st.appLock)
              _Tile(
                icon: Icons.lock_outline_rounded,
                tint: c.primary,
                title: l.lockAfter,
                trailing: _Pills(
                  options: [
                    (0, l.lockNow),
                    (60, l.lockMinute),
                    (300, l.lockFive),
                  ],
                  value: st.lockAfterSeconds,
                  onChanged: (v) => st.lockAfterSeconds = v,
                ),
                last: true,
              ),
          ],
        );

        final problems = _Group(
          title: l.reportGroup,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    report == null ? l.reportNone : l.reportFound,
                    style: context.text.bodyMedium!.copyWith(color: c.textSoft),
                  ),
                  if (report != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 160),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.field,
                        borderRadius: BorderRadius.circular(Tok.rTile),
                        border: Border.all(color: c.divider),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          report!,
                          textDirection: TextDirection.ltr,
                          style: context.text.bodySmall!.copyWith(
                            fontFamily: 'monospace',
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: Text(l.reportCopy),
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await Clipboard.setData(
                                ClipboardData(text: report!),
                              );
                              messenger.showSnackBar(
                                SnackBar(content: Text(l.copied)),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _clearReport,
                          child: Text(l.reportClear),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        );

        final storage = _StorageCard(
          totals: kinds,
          free: freeBytes,
          desktop: desktop,
        );
        const developer = _DeveloperCard();
        final footer = Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Text(
            '${l.madeBy(l.developerName)} · © 2026',
            textAlign: TextAlign.center,
            style: context.text.labelSmall!.copyWith(
              color: c.textMuted,
              fontWeight: FontWeight.w400,
            ),
          ),
        );

        final bottom = 32 + MediaQuery.paddingOf(context).bottom;
        final wide = MediaQuery.sizeOf(context).width >= 1000;
        if (wide) {
          // Desktop: two columns (DeskSettings board).
          Widget column(List<Widget?> items) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final w in items.nonNulls) ...[
                w,
                const SizedBox(height: 18),
              ],
            ],
          );
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, 4, 24, bottom),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: column([storage, downloads, engine])),
                const SizedBox(width: 20),
                Expanded(
                  child: column([
                    appearance,
                    quick,
                    privacy,
                    problems,
                    developer,
                    footer,
                  ]),
                ),
              ],
            ),
          );
        }
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottom),
          children: [
            for (final w in [
              storage,
              downloads,
              appearance,
              quick,
              privacy,
              engine,
              problems,
              developer,
            ].nonNulls) ...[w, const SizedBox(height: 18)],
            footer,
          ],
        );
      },
    );

    if (!widget.standalone) {
      return Column(
        children: [
          SafeArea(
            bottom: false,
            child: SizedBox(
              height: 76,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.navSettings, style: context.text.titleLarge),
                      Text(l.statusIdle, style: context.text.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                // Desktop uses the whole window (George); phones and
                // tablets keep the 720 column.
                constraints: BoxConstraints(
                  maxWidth: context.services.bridge.isDesktop
                      ? double.infinity
                      : 720,
                ),
                child: content,
              ),
            ),
          ),
        ],
      );
    }
    return ShelfBackground(
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 76,
          leading: const Padding(
            padding: EdgeInsets.all(4),
            child: BackButton(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.navSettings, style: context.text.titleLarge),
              Text(l.statusIdle, style: context.text.bodySmall),
            ],
          ),
        ),
        body: content,
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6, bottom: 8),
          child: Text(
            title,
            style: context.text.labelLarge!.copyWith(
              fontSize: 13,
              color: c.primaryStrong,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.divider.withValues(alpha: 0.7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}

/// One settings row (Settings board): a tinted icon square, the title and a
/// line under it, and a control at the end (or under it when it is wide).
class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.tint,
    required this.title,
    this.subtitle,
    this.subtitleLtr,
    this.trailing,
    this.below,
    this.onTap,
    this.chevron = false,
    this.last = false,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String? subtitle;
  final String? subtitleLtr;
  final Widget? trailing;
  final Widget? below;
  final VoidCallback? onTap;
  final bool chevron;
  final bool last;

  @override
  Widget build(BuildContext context) {
    // A pill switcher does not fit beside the title on a phone: it goes under.
    // Measured on the tile itself: a desktop column can be narrow too.
    return LayoutBuilder(
      builder: (context, box) => _build(context, box.maxWidth < 520),
    );
  }

  Widget _build(BuildContext context, bool narrow) {
    final c = context.colors;
    final t = this.trailing;
    final pillsUnder = narrow && t is _Pills && !t.short;
    final trailing = pillsUnder ? null : this.trailing;
    final below = pillsUnder
        ? (this.trailing as _Pills).expanded()
        : this.below;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(color: c.divider.withValues(alpha: 0.6)),
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: tint),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.bodyLarge),
                    if (subtitle != null)
                      Text(subtitle!, style: context.text.bodySmall),
                    if (subtitleLtr != null)
                      Text(
                        subtitleLtr!,
                        textDirection: TextDirection.ltr,
                        style: context.text.bodySmall,
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
              if (chevron)
                Icon(
                  Icons.chevron_left_rounded,
                  color: c.textMuted,
                  textDirection: Directionality.of(context),
                ),
            ],
          ),
          if (below != null)
            Padding(padding: const EdgeInsets.only(top: 10), child: below),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: row,
    );
  }
}

/// Small pill switcher: the chosen option is filled green.
class _Pills<T> extends StatelessWidget {
  const _Pills({
    required this.options,
    required this.value,
    required this.onChanged,
    this.expand = false,
  });
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool expand;

  /// Numbers only (parts, at once): small enough to stay beside the title.
  bool get short => options.every((o) => o.$2.length <= 2);

  _Pills<T> expanded() => _Pills<T>(
    options: options,
    value: value,
    onChanged: onChanged,
    expand: true,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget pill(T v, String label) {
      final on = v == value;
      final child = Semantics(
        selected: on,
        button: true,
        child: InkWell(
          onTap: () => onChanged(v),
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? c.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium!.copyWith(
                color: on ? c.onPrimary : c.textSoft,
                fontWeight: on ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
      return expand ? Expanded(child: child) : child;
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.fieldBorder),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [for (final (v, label) in options) pill(v, label)],
      ),
    );
  }
}

/// Top card: what the shelf holds, per kind, and the free space.
class _StorageCard extends StatelessWidget {
  const _StorageCard({
    required this.totals,
    required this.free,
    required this.desktop,
  });
  final Map<MediaKind, ({int count, int bytes})> totals;
  final int? free;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = context.fmt;
    final l = S.of(context);
    int count(MediaKind k) => totals[k]?.count ?? 0;
    int bytes(MediaKind k) => totals[k]?.bytes ?? 0;
    final files = bytes(MediaKind.image) + bytes(MediaKind.file);
    final used = bytes(MediaKind.video) + bytes(MediaKind.audio) + files;
    final all =
        count(MediaKind.video) +
        count(MediaKind.audio) +
        count(MediaKind.image) +
        count(MediaKind.file);
    final capacity = used + (free ?? 0);
    double share(int b) => capacity <= 0 ? 0 : b / capacity;
    final parts = [
      (
        bytes(MediaKind.video),
        c.info,
        l.storageVideo(f.bytes(bytes(MediaKind.video))),
      ),
      (
        bytes(MediaKind.audio),
        const Color(0xFFFFC98A),
        l.storageAudio(f.bytes(bytes(MediaKind.audio))),
      ),
      if (files > 0) (files, c.violet, l.storageFiles(f.bytes(files))),
    ];
    final usedText = f.bytes(used).split(' ');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: c.divider),
        gradient: RadialGradient(
          center: AlignmentDirectional.topStart.resolve(
            Directionality.of(context),
          ),
          radius: 1.3,
          colors: [c.primary.withValues(alpha: 0.13), c.hero],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ShelfMark(size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.storageTitle, style: context.text.titleMedium),
                    Text(
                      l.storageSummary(
                        f.integer(count(MediaKind.audio)),
                        f.integer(all),
                        f.integer(count(MediaKind.video)),
                      ),
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: usedText.first,
                          style: context.text.headlineSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (usedText.length > 1)
                          TextSpan(
                            text: ' ${usedText.sublist(1).join(' ')}',
                            style: context.text.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (free != null)
                    Text(
                      l.storageFree(f.bytes(free)),
                      style: context.text.labelSmall!.copyWith(
                        color: c.textMuted,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Container(
              height: 10,
              color: c.raised,
              child: Row(
                children: [
                  for (final (b, color, _) in parts)
                    if (b > 0)
                      Flexible(
                        flex: (share(b) * 1000).round().clamp(8, 1000),
                        child: Container(
                          color: color,
                          margin: const EdgeInsetsDirectional.only(end: 2),
                        ),
                      ),
                  Flexible(
                    flex: ((1 - share(used)) * 1000).round().clamp(0, 1000),
                    child: const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (final (_, color, label) in parts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: context.text.labelMedium!.copyWith(
                        color: c.textSoft,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The developer card (SettingsMore board): name in the app's language,
/// role, e-mail, and the licenses.
class _DeveloperCard extends StatelessWidget {
  const _DeveloperCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    final f = context.fmt;
    Uri mail({bool subject = false}) => Uri(
      scheme: 'mailto',
      path: developerEmail,
      query: subject ? 'subject=Shelf%20$appVersion' : null,
    );
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: Material(
        color: c.surface.withValues(alpha: 0.8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.divider),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: c.primaryStrong),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium!.copyWith(color: c.textSoft),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: c.primary.withValues(alpha: 0.22)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(c.hero, c.primary, 0.1)!, c.hero, c.hero],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF9BFBB2), Color(0xFF4FD97A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: c.primary.withValues(alpha: 0.3),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Text(
                  l.developerInitial,
                  style: context.text.headlineSmall!.copyWith(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0A0A0A),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.designedBy,
                      style: context.text.labelMedium!.copyWith(
                        color: c.primaryStrong,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      l.developerName,
                      style: context.text.titleLarge!.copyWith(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(l.developerRole, style: context.text.bodySmall),
                    InkWell(
                      onTap: () => launchUrl(mail()),
                      child: Text(
                        developerEmail,
                        textDirection: TextDirection.ltr,
                        style: context.text.bodySmall!.copyWith(
                          color: c.primaryStrong,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              action(
                Icons.mail_outline_rounded,
                l.contactMe,
                () => launchUrl(mail(subject: true)),
              ),
              const SizedBox(width: 8),
              action(
                Icons.description_outlined,
                l.licenses,
                () => showLicensePage(
                  context: context,
                  applicationName: 'Shelf',
                  applicationVersion: appVersion,
                  applicationLegalese: '© ${l.developerName}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: c.textPrimary.withValues(alpha: 0.06)),
              ),
            ),
            child: Row(
              children: [
                const ShelfMark(size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.aboutVersion(f.digits(appVersion)),
                    style: context.text.bodySmall,
                  ),
                ),
                Flexible(
                  child: Text(
                    l.aboutFree,
                    textAlign: TextAlign.end,
                    style: context.text.labelSmall!.copyWith(
                      color: c.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "10/12 11:40" in the app's digits.
String _when(BuildContext context, DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return context.fmt.digits(
    '${t.day}/${t.month} ${two(t.hour)}:${two(t.minute)}',
  );
}

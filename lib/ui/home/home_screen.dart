import 'group_card.dart';
import 'scheduled_section.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/urls.dart';
import '../../l10n/app_localizations.dart';
import '../add/add_sheet.dart';
import '../add/list_finder.dart';
import '../library/item_actions.dart';
import '../../data/models.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../../app/strings.dart';
import '../../data/settings.dart';
import '../../engine/errors.dart';
import '../detail/download_detail.dart';
import 'download_row.dart';
import '../widgets/tours.dart';
import '../widgets/tour.dart';
import '../watch/watch_screen.dart';

/// S1 Home: hero with the link field, clipboard pill, downloads, recent.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenLibrary,
    required this.onOpenSettings,
  });
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenSettings;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final field = TextEditingController();
  final focus = FocusNode();
  String? fieldError;
  String? clipOffer; // clip id currently offered (FR-5)

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Tour.showOnce(context, 'home', homeTour),
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkClipboard();
      _loadFree();
    });
    field.addListener(() => setState(() {}));
    focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkClipboard();
      _loadFree();
    }
  }

  /// FR-5: offer a copied link once, never download on our own.
  Future<void> _checkClipboard() async {
    final s = context.services;
    final hint = await s.bridge.clipboardHint();
    if (!mounted) return;
    if (hint.hasUrl &&
        hint.clipId != null &&
        hint.clipId != s.settings.lastOfferedClip) {
      setState(() => clipOffer = hint.clipId);
    }
  }

  Future<void> _acceptClip() async {
    final s = context.services;
    s.settings.lastOfferedClip = clipOffer;
    setState(() => clipOffer = null);
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final url = data?.text == null ? null : extractFirstUrl(data!.text!);
    if (url != null && mounted) await showAddSheet(context, url);
  }

  void _dismissClip() {
    context.services.settings.lastOfferedClip = clipOffer;
    setState(() => clipOffer = null);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) field.text = data!.text!.trim();
  }

  Future<void> submit() async {
    final error = validateLink(context, field.text);
    setState(() => fieldError = error);
    if (error != null) return;
    final url = extractFirstUrl(field.text.trim())!;
    await showAddSheet(context, url);
    field.clear();
  }

  void focusField() => focus.requestFocus();

  int? _free;

  Future<void> _loadFree() async {
    final v = await context.services.bridge.freeBytes();
    if (mounted && v != _free) setState(() => _free = v);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.engine, s.library]),
      builder: (context, _) {
        // Scheduled items and playlists have their own cards (0.5).
        final scheduled = s.engine.scheduled.toSet();
        final groups = s.engine.activeGroups;
        final queue = [
          for (final i in s.engine.queue)
            if (i.groupId == null && !scheduled.contains(i)) i,
        ];
        final recent = s.library.recent;
        final expanded = context.isExpanded;
        // The big card shows the first download that is moving or waiting;
        // the rest sit in a two-column grid like the design.
        final lead = queue
            .where((i) => i.state != DownloadState.failed)
            .firstOrNull;
        final rest = [
          for (final i in queue)
            if (i != lead) i,
        ];
        final anyRunning = queue.any((i) => i.state.isActive);
        var n = 0;
        // The header stays put and only what is under it scrolls, like the
        // library (George, 0.5.7).
        final scroll = CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: expanded ? 32 : 16),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: context.services.bridge.isDesktop
                          ? double.infinity
                          : 880,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StaggerIn(
                          group: 'home',
                          index: n++,
                          child: _hero(context, l),
                        ),
                        AnimatedSize(
                          duration: context.motion(Tok.medium),
                          curve: Tok.enter,
                          child: clipOffer == null
                              ? const SizedBox(width: double.infinity)
                              : _clipPill(context, l),
                        ),
                        ScheduledSection(
                          title: (t, count, action) => _sectionTitle(
                            context,
                            t,
                            count: count,
                            action: action,
                          ),
                        ),
                        if (queue.isNotEmpty || groups.isNotEmpty) ...[
                          _sectionTitle(
                            context,
                            l.sectionDownloading,
                            count: queue.length + groups.length,
                            action: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: context.colors.textMuted,
                                textStyle: context.text.labelMedium,
                              ),
                              onPressed: anyRunning
                                  ? s.engine.pauseAll
                                  : s.engine.resumeAll,
                              child: Text(
                                anyRunning ? l.pauseAll : l.resumeAll,
                              ),
                            ),
                          ),
                          for (final g in groups) ...[
                            GroupCard(key: ValueKey('g${g.id}'), group: g),
                            const SizedBox(height: 8),
                          ],
                          if (lead != null)
                            StaggerIn(
                              key: ValueKey('lead${lead.id}'),
                              group: 'home',
                              index: n++,
                              child: _LeadCard(item: lead),
                            ),
                          if (rest.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _grid([
                              for (final i in rest)
                                StaggerIn(
                                  key: ValueKey('t${i.id}'),
                                  group: 'home',
                                  index: n++,
                                  child: _SmallCard(item: i),
                                ),
                            ]),
                          ],
                        ],
                        if (recent.isNotEmpty) ...[
                          _sectionTitle(
                            context,
                            l.sectionRecent,
                            action: TextButton(
                              style: TextButton.styleFrom(
                                textStyle: context.text.labelMedium,
                              ),
                              onPressed: widget.onOpenLibrary,
                              child: Text(l.seeAll),
                            ),
                          ),
                          SizedBox(
                            height: 112,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              clipBehavior: Clip.none,
                              physics: const BouncingScrollPhysics(),
                              itemCount: recent.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, i) => StaggerIn(
                                key: ValueKey('r${recent[i].id}'),
                                group: 'home',
                                index: n + i,
                                child: _RecentTile(
                                  item: recent[i],
                                  onTap: () =>
                                      playOrOpen(context, recent[i], recent),
                                ),
                              ),
                            ),
                          ),
                        ],
                        // «شاهد من يوتيوب» (George): under the shelf,
                        // search and watch, nothing saved.
                        StaggerIn(
                          group: 'home',
                          index: n + recent.length,
                          child: const WatchHomeCard(),
                        ),
                        if (queue.isEmpty && recent.isEmpty)
                          _emptyGuide(context, l),
                        // Clear of the bottom bar the page runs behind.
                        SizedBox(
                          height: 24 + MediaQuery.paddingOf(context).bottom,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
        return Column(
          children: [
            _Header(
              onSettings: widget.onOpenSettings,
              // Settings sits in the bottom bar now (design "Listen tab").
              showSettings: false,
            ),
            Expanded(child: scroll),
          ],
        );
      },
    );
  }

  Widget _grid(List<Widget> tiles) => LayoutBuilder(
    builder: (context, box) {
      final cols = box.maxWidth > 600 ? 3 : 2;
      final w = (box.maxWidth - 8 * (cols - 1)) / cols;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    },
  );

  Widget _sectionTitle(
    BuildContext context,
    String title, {
    int? count,
    Widget? action,
  }) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  if (count != null) ...[
                    const SizedBox(width: 8),
                    AnimatedSwitcher(
                      duration: context.motion(Tok.short),
                      transitionBuilder: (child, a) =>
                          ScaleTransition(scale: a, child: child),
                      child: Container(
                        key: ValueKey(count),
                        height: 20,
                        constraints: const BoxConstraints(minWidth: 20),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.raised,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          context.fmt.integer(count),
                          style: context.text.labelSmall!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, S l) {
    final c = context.colors;
    final s = context.services;
    final desktop = s.bridge.isDesktop;
    final used = s.library.totals.bytes;
    final free = _free;
    final total = used + (free ?? 0);
    final hasText = field.text.trim().isNotEmpty;
    final input = Container(
      height: 60,
      padding: const EdgeInsetsDirectional.only(start: 6, end: 6),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: focus.hasFocus
              ? c.primaryStrong.withValues(alpha: 0.6)
              : c.fieldBorder,
        ),
      ),
      child: Row(
        children: [
          Pressable(
            onTap: _paste,
            semanticLabel: l.paste,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: c.raised,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: c.fieldBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.content_paste_rounded,
                    size: 15,
                    color: c.textSoft,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l.paste,
                    style: context.text.labelMedium!.copyWith(
                      fontSize: 13,
                      color: c.textSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: field,
              focusNode: focus,
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.start,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => submit(),
              style: context.text.bodyLarge,
              decoration: InputDecoration(
                hintText: desktop ? l.linkHintDesktop : l.linkHint,
                hintTextDirection: Directionality.of(context),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          const SizedBox(width: 8),
          AnimatedScale(
            scale: hasText ? 1 : 0.9,
            duration: context.motion(Tok.short),
            curve: Curves.easeOutBack,
            child: PulseRing(
              child: Pressable(
                onTap: submit,
                semanticLabel: l.download,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: c.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.download_rounded,
                    color: c.onPrimary,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: c.isDark
            ? const LinearGradient(
                begin: Alignment(0.35, -1),
                end: Alignment(-0.35, 1),
                colors: [Color(0xFF122016), Color(0xFF0E110F)],
                stops: [0, 0.55],
              )
            : null,
        color: c.isDark ? null : c.hero,
        borderRadius: BorderRadius.circular(Tok.rHero),
        border: Border.all(
          color: c.isDark ? c.primary.withValues(alpha: 0.14) : c.divider,
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: -60,
            end: -40,
            child: IgnorePointer(
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      c.primary.withValues(alpha: 0.22),
                      c.primary.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l.heroLine,
                  style: context.text.headlineSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 32 / 22,
                  ),
                ),
                const SizedBox(height: 14),
                TourAnchor(id: 'home.add', child: input),
                if (fieldError != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 16,
                      top: 6,
                    ),
                    child: Text(
                      fieldError!,
                      style: context.text.bodySmall!.copyWith(color: c.error),
                    ),
                  ),
                const SizedBox(height: 10),
                // «تنزيل قائمة أو قناة» (George, 0.5.7: the whole-list
                // download has to be visible here, not only by a link).
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Pressable(
                    key: const ValueKey('home.lists'),
                    onTap: () => openListFinder(context),
                    semanticLabel: _lt(
                      context,
                      'تنزيل قائمة أو قناة كاملة',
                      'Download a whole playlist or channel',
                    ),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: c.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.playlist_add_check_rounded,
                            size: 18,
                            color: c.primaryStrong,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _lt(
                                context,
                                'تنزيل قائمة أو قناة كاملة',
                                'Download a whole playlist or channel',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelMedium!.copyWith(
                                color: c.primaryStrong,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: SizedBox(
                          height: 4,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: ColoredBox(color: c.raised),
                              ),
                              if (total > 0)
                                FractionallySizedBox(
                                  alignment: AlignmentDirectional.centerStart,
                                  widthFactor: (used / total).clamp(0.02, 1),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [c.primary, c.secondary],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      free == null
                          ? l.storageUsed(context.fmt.bytes(used))
                          : l.storageLine(
                              context.fmt.bytes(used),
                              context.fmt.bytes(free),
                            ),
                      style: context.text.labelSmall!.copyWith(
                        color: c.textMuted,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _clipPill(BuildContext context, S l) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Dismissible(
        key: const ValueKey('clip'),
        onDismissed: (_) => _dismissClip(),
        child: DashedBorder(
          color: c.primaryStrong.withValues(alpha: 0.35),
          child: Material(
            color: c.primaryTint,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _acceptClip,
              child: SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 6),
                  child: Row(
                    children: [
                      Nudge(
                        child: Icon(
                          Icons.link_rounded,
                          color: c.primaryStrong,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l.clipboardOffer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyMedium!.copyWith(
                            fontSize: 13,
                            color: c.primaryStrong,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Pressable(
                        onTap: _acceptClip,
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: c.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            l.download,
                            style: context.text.labelMedium!.copyWith(
                              color: c.onPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyGuide(BuildContext context, S l) {
    final c = context.colors;
    final desktop = context.services.bridge.isDesktop;
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: c.raised,
              shape: BoxShape.circle,
              border: Border.all(color: c.divider),
            ),
            child: Icon(icon, size: 20, color: c.primaryStrong),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: context.text.bodyMedium!.copyWith(color: c.textSoft),
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: desktop
            ? [line(Icons.keyboard_rounded, l.emptyHomeDesktop)]
            : [
                line(Icons.share_rounded, l.emptyHomeShare),
                line(Icons.content_paste_rounded, l.emptyHomeCopy),
              ],
      ),
    );
  }
}

/// Top header (§6.3): mark + "رفّ" + live status line + settings button.
class _Header extends StatelessWidget {
  const _Header({required this.onSettings, required this.showSettings});
  final VoidCallback onSettings;
  final bool showSettings;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final agg = s.engine.aggregate;
    final active = agg.count > 0;
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 20, end: 8),
          child: Row(
            children: [
              // No logo and no name here (George, 0.4.0): a greeting, and under
              // it what the downloads are doing.
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(l),
                      style: context.text.bodySmall!.copyWith(
                        color: c.textSoft,
                        height: 16 / 12,
                      ),
                    ),
                    Row(
                      children: [
                        if (active)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsetsDirectional.only(end: 6),
                            decoration: BoxDecoration(
                              color: c.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        Flexible(
                          child: Text(
                            active
                                ? l.statusLine(
                                    agg.count,
                                    context.fmt.speed(agg.speed),
                                  )
                                : l.statusIdle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleMedium!.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              height: 26 / 18,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (showSettings)
                TourAnchor(
                  id: 'nav.settings',
                  child: IconButton(
                    tooltip: l.navSettings,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(Icons.tune_rounded, color: c.textSoft),
                    onPressed: onSettings,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _greeting(S l) {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 12) return l.greetMorning;
    if (h >= 12 && h < 17) return l.greetDay;
    return l.greetEvening;
  }
}

/// Small helper so other files can show an "added" style snackbar.
void showSnack(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action));
}

(IconData, String, VoidCallback) _control(BuildContext context, Item item) {
  final s = context.services;
  final l = S.of(context);
  return switch (item.state) {
    DownloadState.running ||
    DownloadState.queued ||
    DownloadState.waitingForNetwork => (
      Icons.pause_rounded,
      l.pauseItem(item.fileName),
      () => s.engine.pause(item.id!),
    ),
    DownloadState.paused => (
      Icons.play_arrow_rounded,
      l.resumeItem(item.fileName),
      () => s.engine.resume(item.id!),
    ),
    _ => (
      Icons.refresh_rounded,
      l.retryItem(item.fileName),
      () => s.engine.retry(item.id!),
    ),
  };
}

/// The big "downloading now" card from the design: tile, name, pause, large
/// percent, speed, gradient bar with a sheen, time left and source.
class _LeadCard extends StatelessWidget {
  const _LeadCard({required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final live = s.engine.live(item.id!);
    final running = item.state == DownloadState.running;
    final fraction = item.fraction;
    final wifiOnly = s.settings.networkPolicy == NetworkPolicy.unmeteredOnly;
    final tint = item.kind == MediaKind.audio ? c.secondary : c.violet;
    final (icon, tip, action) = _control(context, item);
    final stateColor = switch (item.state) {
      DownloadState.paused => c.info,
      DownloadState.waitingForNetwork || DownloadState.queued => c.warning,
      _ => live?.retryAt != null ? c.warning : c.textMuted,
    };
    final tabular = const [FontFeature.tabularFigures()];
    final sizeText = item.totalBytes == null
        ? f.bytes(item.downloadedBytes)
        : l.progressOf(
            f.bytes(item.downloadedBytes).split(' ').first,
            f.bytes(item.totalBytes),
          );
    final status = running && live?.retryAt == null
        ? (live?.eta != null ? l.remaining(f.eta(live!.eta!)) : '')
        : l.downloadMeta(item, live, f, wifiOnly: wifiOnly);
    return ShelfCard(
      radius: Tok.rCard,
      border: Border.all(color: c.divider),
      onTap: () => openDownloadDetail(context, item),
      onLongPress: () => showDownloadMenu(context, item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ItemPicture(
                item: item,
                width: 72,
                height: 44,
                radius: 14,
                fallback: GlowTile(
                  color: tint,
                  icon: kindIcon(item.kind, outlined: true),
                  width: 72,
                  height: 44,
                  radius: 14,
                  iconSize: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyLarge!.copyWith(
                        fontWeight: FontWeight.w500,
                        height: 22 / 15,
                      ),
                    ),
                    Text(
                      [
                        if (item.extension.isNotEmpty)
                          item.extension.toUpperCase(),
                        if (item.host.isNotEmpty) item.host,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: tip,
                child: Pressable(
                  onTap: action,
                  semanticLabel: tip,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.raised,
                      shape: BoxShape.circle,
                      border: c.isDark ? null : Border.all(color: c.divider),
                    ),
                    child: AnimatedSwitcher(
                      duration: context.motion(Tok.short),
                      transitionBuilder: (child, a) => ScaleTransition(
                        scale: a,
                        child: FadeTransition(opacity: a, child: child),
                      ),
                      child: Icon(
                        icon,
                        key: ValueKey(icon),
                        size: 22,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                fraction == null ? '…' : f.percent(fraction),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 36 / 30,
                  color: c.textPrimary,
                  fontFeatures: tabular,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  sizeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall!.copyWith(
                    fontFeatures: tabular,
                  ),
                ),
              ),
              const Spacer(),
              if (running && live != null && live.speed > 0)
                Text(
                  f.speed(live.speed),
                  style: context.text.labelMedium!.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.secondary,
                    fontFeatures: tabular,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          GradientBar(
            value: fraction,
            running: running && live?.retryAt == null,
            colors: item.state == DownloadState.paused
                ? [c.info, c.info]
                : null,
          ),
          if (status.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              status,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall!.copyWith(
                color: stateColor,
                fontFeatures: tabular,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Small card in the two-column grid: paused, queued or failed downloads.
class _SmallCard extends StatelessWidget {
  const _SmallCard({required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final failed = item.state == DownloadState.failed;
    final live = s.engine.live(item.id!);
    final wifiOnly = s.settings.networkPolicy == NetworkPolicy.unmeteredOnly;
    final color = switch (item.state) {
      DownloadState.failed => c.error,
      DownloadState.paused => c.info,
      DownloadState.running => c.primaryStrong,
      _ => c.warning,
    };
    final label = switch (item.state) {
      DownloadState.failed => l.failedShort,
      DownloadState.paused => l.paused,
      DownloadState.running =>
        item.fraction == null
            ? l.sectionDownloading
            : f.percent(item.fraction!),
      DownloadState.queued => l.queued,
      _ => l.downloadMeta(item, live, f, wifiOnly: wifiOnly),
    };
    final (icon, tip, action) = _control(context, item);
    final canRetry = !failed || (item.errorCode?.canRetry ?? true);
    final card = ShelfCard(
      padding: const EdgeInsets.all(12),
      border: failed
          ? Border.all(color: c.error.withValues(alpha: 0.25))
          : null,
      onTap: () => openDownloadDetail(context, item),
      onLongPress: () => showDownloadMenu(context, item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (failed)
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: c.errorDot,
                    shape: BoxShape.circle,
                  ),
                )
              else
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: c.secondary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    kindIcon(item.kind, outlined: true),
                    size: 15,
                    color: c.secondary,
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Tooltip(
                message: canRetry ? tip : l.remove,
                child: Pressable(
                  onTap: canRetry ? action : () => s.engine.cancel(item.id!),
                  semanticLabel: canRetry ? tip : l.remove,
                  // 28 dp drawn, 40 dp touch area.
                  child: SizedBox.square(
                    dimension: 40,
                    child: Center(
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c.raised,
                          shape: BoxShape.circle,
                          border: c.isDark
                              ? null
                              : Border.all(color: c.divider),
                        ),
                        child: Icon(
                          canRetry ? icon : Icons.close_rounded,
                          size: 16,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Text(
            item.fileName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodyMedium!.copyWith(
              fontSize: 13,
              height: 18 / 13,
            ),
          ),
          const SizedBox(height: 8),
          if (failed)
            Text(
              l.errorMessage(item.errorCode ?? ErrorCode.unknown),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall!.copyWith(
                color: c.textMuted,
                fontWeight: FontWeight.w400,
                height: 1.45,
              ),
            )
          else
            GradientBar(
              value: item.fraction ?? 0,
              height: 4,
              running: item.state == DownloadState.running,
              colors: [color, color],
            ),
        ],
      ),
    );
    return ShakeOnFail(active: failed, child: card);
  }
}

/// "On the shelf lately" tile: tinted thumbnail with the duration, then the
/// name under it.
class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.item, required this.onTap});
  final Item item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = context.fmt;
    final tint = c.avatarFor(item.host);
    return Pressable(
      scale: 0.96,
      onTap: onTap,
      onLongPress: () =>
          showItemSheet(context, item, context.services.library.recent),
      semanticLabel: item.title,
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                ItemPicture(
                  item: item,
                  width: 150,
                  height: 76,
                  radius: 18,
                  fallback: GlowTile(
                    color: tint,
                    icon: kindIcon(item.kind, outlined: true),
                    width: 150,
                    height: 76,
                    badge: item.durationMs == null
                        ? null
                        : f.clock(Duration(milliseconds: item.durationMs!)),
                  ),
                ),
                if (ItemPicture.has(item) && item.durationMs != null)
                  PositionedDirectional(
                    bottom: 6,
                    end: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        f.clock(Duration(milliseconds: item.durationMs!)),
                        style: context.text.labelSmall!.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodyMedium!.copyWith(
                fontSize: 13,
                height: 18 / 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _lt(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

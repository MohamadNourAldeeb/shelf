import 'package:material_ui/material_ui.dart';

import '../../engine/cover_art.dart';
import '../../app/services.dart';
import '../../core/text.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../home/home_screen.dart' show showSnack;
import '../library/item_actions.dart';
import '../widgets/common.dart' show CoverImage;
import '../widgets/fx.dart';
import '../widgets/tour.dart';
import '../widgets/tours.dart';
import '../listen/listen_screen.dart'
    show ListenModeSwitch, ListenSaveButton, ListenSuggestions, StreamCover;

/// Full player (design "Player"): slides up over the app, swipe down to
/// put it back in the mini player.
void openPlayer(BuildContext context) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black54,
      transitionDuration: context.motion(const Duration(milliseconds: 450)),
      reverseTransitionDuration: context.motion(
        const Duration(milliseconds: 280),
      ),
      pageBuilder: (_, _, _) => const PlayerScreen(),
      transitionsBuilder: (context, a, _, child) {
        final curved = CurvedAnimation(
          parent: a,
          curve: Tok.enter,
          reverseCurve: Curves.easeIn,
        );
        return SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    ),
  );
}

Color _tintOf(BuildContext context, Item item) =>
    context.colors.avatarFor(item.host);

/// Persistent mini player above the nav bar while something is loaded
/// (design "Library": warm gradient, art tile, time, white play button).
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final f = context.fmt;
    return ListenableBuilder(
      listenable: s.player,
      builder: (context, _) {
        final item = s.player.current;
        final c = context.colors;
        final Widget child;
        if (item == null) {
          child = const SizedBox(width: double.infinity);
        } else {
          final p = s.player.player;
          final dur = p.duration ?? Duration.zero;
          final pos = p.position > dur && dur > Duration.zero
              ? dur
              : p.position;
          final fraction = dur.inMilliseconds == 0
              ? 0.0
              : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
          final tint = _tintOf(context, item);
          child = Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
            child: Dismissible(
              key: ValueKey('mini${item.id}'),
              onDismissed: (_) => s.player.stop(),
              child: Pressable(
                scale: 0.98,
                onTap: () => openPlayer(context),
                semanticLabel: '${l.navPlayer}: ${item.title}',
                child: Container(
                  height: 64,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: tint.withValues(alpha: 0.22)),
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [
                        Color.lerp(c.raised, tint, c.isDark ? 0.22 : 0.3)!,
                        c.raised,
                      ],
                      stops: const [0, 0.7],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 12,
                          end: 8,
                        ),
                        child: Row(
                          children: [
                            Hero(
                              tag: 'player-art',
                              child: SizedBox.square(
                                dimension: 44,
                                child: item.stream
                                    ? StreamCover(
                                        url: item.thumbUrl,
                                        size: 44,
                                        radius: 12,
                                      )
                                    : CoverImage(
                                        id: item.id ?? -1,
                                        radius: 12,
                                        fallback: GlowTile(
                                          color: tint,
                                          icon: Icons.music_note_rounded,
                                          width: 44,
                                          height: 44,
                                          radius: 12,
                                          iconSize: 22,
                                          strong: true,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.titleSmall!.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    item.stream
                                        ? '${l.streamFromYoutube} · ${l.positionOf(f.clock(pos), f.clock(dur))}'
                                        : l.positionOf(
                                            f.clock(pos),
                                            f.clock(dur),
                                          ),
                                    style: context.text.labelSmall!.copyWith(
                                      color: c.textMuted,
                                      fontWeight: FontWeight.w400,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            EqBars(playing: p.playing, color: tint, height: 16),
                            const SizedBox(width: 10),
                            Tooltip(
                              message: l.playPause,
                              child: Pressable(
                                onTap: s.player.toggle,
                                semanticLabel: l.playPause,
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: c.textPrimary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: context.motion(Tok.short),
                                    transitionBuilder: (child, a) =>
                                        ScaleTransition(scale: a, child: child),
                                    child: s.player.loading
                                        ? SizedBox.square(
                                            key: const ValueKey('loading'),
                                            dimension: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: c.bg,
                                            ),
                                          )
                                        : Icon(
                                            p.playing
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                            key: ValueKey(p.playing),
                                            color: c.bg,
                                            size: 24,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      PositionedDirectional(
                        start: 0,
                        bottom: 0,
                        child: LayoutBuilder(
                          builder: (context, _) => Container(
                            width:
                                (MediaQuery.sizeOf(context).width - 20) *
                                fraction,
                            height: 2,
                            color: tint,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        return AnimatedSize(
          duration: context.motion(Tok.medium),
          curve: Tok.enter,
          alignment: Alignment.bottomCenter,
          child: child,
        );
      },
    );
  }
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Tour.showOnce(
        context,
        'player',
        playerTour,
        delay: const Duration(milliseconds: 500),
      ),
    );
  }

  double _drag = 0;
  double? _scrub; // 0..1 while the thumb is held

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final f = context.fmt;
    final c = context.colors;
    return ListenableBuilder(
      listenable: s.player,
      builder: (context, _) {
        final pc = s.player;
        final item = pc.current;
        if (item == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.of(context).maybePop();
          });
          return const SizedBox.shrink();
        }
        final p = pc.player;
        final dur = p.duration ?? Duration.zero;
        final pos = p.position > dur && dur > Duration.zero ? dur : p.position;
        final fraction =
            _scrub ??
            (dur.inMilliseconds == 0
                ? 0.0
                : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0));
        final tint = _tintOf(context, item);
        final when = item.completedAt == null
            ? null
            : s.library.relativeDate(
                item.completedAt!,
                today: l.today,
                yesterday: l.yesterday,
                daysAgo: (n) => l.daysAgo(f.integer(n)),
              );
        final sleeping = pc.sleepAt != null || pc.sleepAtEndOfTrack;
        final stream = item.stream;
        final size = MediaQuery.sizeOf(context);
        final disc = (size.height < 700 ? 220.0 : 290.0).clamp(
          160.0,
          size.width - 100,
        );

        Widget round(
          IconData icon,
          String tip,
          VoidCallback? onTap, {
          double box = 48,
          double iconSize = 28,
        }) => Tooltip(
          message: tip,
          child: Pressable(
            onTap: onTap,
            semanticLabel: tip,
            scale: 0.85,
            child: SizedBox.square(
              dimension: box,
              child: Icon(
                icon,
                size: iconSize,
                color: onTap == null
                    ? c.textMuted.withValues(alpha: 0.4)
                    : c.textPrimary,
              ),
            ),
          ),
        );

        Widget chip({
          required IconData icon,
          required String label,
          required bool on,
          required VoidCallback? onTap,
        }) => Pressable(
          onTap: onTap,
          semanticLabel: label,
          child: AnimatedContainer(
            duration: context.motion(Tok.short),
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: on ? c.primaryTint : c.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: on ? c.primaryStrong.withValues(alpha: 0.45) : c.divider,
              ),
            ),
            // One row of four (George): each chip takes a quarter, and a
            // long label shrinks to fit rather than wrapping.
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: on ? c.primaryStrong : c.textSoft,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      label,
                      maxLines: 1,
                      style: context.text.labelMedium!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: on ? c.primaryStrong : c.textSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final page = DecoratedBox(
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(_drag > 0 ? 28 : 0),
            ),
          ),
          child: Stack(
            children: [
              // Warm glow behind the record, taken from the file's colour.
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.4),
                        radius: 0.9,
                        colors: [
                          tint.withValues(alpha: c.isDark ? 0.16 : 0.22),
                          tint.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: _UpNextScroll(
                  enabled: stream,
                  // At the top, pulling down moves the player down, as on
                  // a downloaded song (George: from the middle of the cover).
                  onPull: (dy) =>
                      setState(() => _drag = (_drag + dy).clamp(0, 600)),
                  onPullEnd: (v) {
                    if (_drag == 0) return;
                    if (_drag > 120 || v > 700) {
                      Navigator.of(context).maybePop();
                    } else {
                      setState(() => _drag = 0);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 64,
                          child: Row(
                            children: [
                              _HeaderButton(
                                icon: Icons.keyboard_arrow_down_rounded,
                                tooltip: l.minimizePlayer,
                                onTap: () => Navigator.of(context).maybePop(),
                              ),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      l.playingFrom,
                                      style: context.text.bodySmall,
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (stream) ...[
                                          Icon(
                                            Icons.headphones_rounded,
                                            size: 16,
                                            color: c.primaryStrong,
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Flexible(
                                          child: Text(
                                            stream
                                                ? l.fromListen
                                                : pc.currentIsVideo
                                                ? l.fromLibraryVideo
                                                : l.fromLibraryAudio,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.text.titleSmall!
                                                .copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (stream)
                                // Saving is the big button below; the
                                // corner shares the link at once (George).
                                _HeaderButton(
                                  icon: Icons.share_rounded,
                                  tooltip: l.share,
                                  onTap: () async {
                                    final copied = await s.bridge.shareText(
                                      item.title.isEmpty ||
                                              item.title == item.url
                                          ? item.url
                                          : '${item.title}\n${item.url}',
                                    );
                                    if (copied && context.mounted) {
                                      showSnack(context, l.linkCopied);
                                    }
                                  },
                                )
                              else
                                _HeaderButton(
                                  icon: Icons.more_horiz_rounded,
                                  tooltip: l.moreFor(item.title),
                                  onTap: () =>
                                      showItemSheet(context, item, [item]),
                                ),
                            ],
                          ),
                        ),
                        if (stream) ...[
                          const SizedBox(height: 4),
                          ListenModeSwitch(item: item),
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                child: StreamCover(
                                  url: item.thumbUrl,
                                  size: disc,
                                  glow: tint,
                                ),
                              ),
                            ),
                          ),
                        ] else
                          Expanded(
                            child: Center(
                              child: SizedBox.square(
                                dimension: disc,
                                child: Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned.fill(
                                      left: -30,
                                      top: -30,
                                      right: -30,
                                      bottom: -30,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            colors: [
                                              tint.withValues(alpha: 0.25),
                                              tint.withValues(alpha: 0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    AnimatedScale(
                                      scale: p.playing ? 1 : 0.92,
                                      duration: context.motion(
                                        const Duration(milliseconds: 500),
                                      ),
                                      curve: Curves.easeOutBack,
                                      child: Spin(
                                        running: p.playing,
                                        child: CustomPaint(
                                          painter: _RecordPainter(
                                            groove: c.surface,
                                            base: c.field,
                                            rim: c.divider,
                                          ),
                                          child: Center(
                                            child: Hero(
                                              tag: 'player-art',
                                              child: _RecordLabel(
                                                id: item.id ?? -1,
                                                size: disc * 0.46,
                                                hole: c.bg,
                                                fallback: GlowTile(
                                                  color: tint,
                                                  icon:
                                                      Icons.music_note_rounded,
                                                  width: disc * 0.414,
                                                  height: disc * 0.414,
                                                  radius: 999,
                                                  iconSize: disc * 0.16,
                                                  strong: true,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isolate(item.title),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.headlineSmall!.copyWith(
                                      fontWeight: FontWeight.w600,
                                      height: 32 / 22,
                                    ),
                                  ),
                                  if (stream)
                                    Text(
                                      item.artist ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.text.bodySmall!.copyWith(
                                        fontSize: 13,
                                      ),
                                    )
                                  else
                                    Text(
                                      [
                                        if (item.extension.isNotEmpty)
                                          item.extension.toUpperCase(),
                                        f.bytes(item.totalBytes),
                                        if (when != null && when.isNotEmpty)
                                          l.downloadedWhen(when),
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.text.bodySmall!.copyWith(
                                        fontSize: 13,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: EqBars(playing: p.playing),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        // The timeline always runs left → right, like every media
                        // player; the labels are LTR too (§9).
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Column(
                            children: [
                              _SeekBar(
                                value: fraction,
                                buffered: stream && dur.inMilliseconds > 0
                                    ? p.bufferedPosition.inMilliseconds /
                                          dur.inMilliseconds
                                    : 0,
                                enabled: dur > Duration.zero,
                                label: l.positionOf(f.clock(pos), f.clock(dur)),
                                onChanged: (v) => setState(() => _scrub = v),
                                onDone: (v) {
                                  pc.seek(dur * v);
                                  setState(() => _scrub = null);
                                },
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    f.clock(
                                      _scrub == null ? pos : dur * _scrub!,
                                    ),
                                    style: context.text.bodySmall!.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    f.clock(dur),
                                    style: context.text.bodySmall!.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  round(
                                    Icons.skip_previous_rounded,
                                    l.previous,
                                    pc.previous,
                                  ),
                                  round(
                                    Icons.replay_10_rounded,
                                    l.seekBack,
                                    () =>
                                        pc.seekBy(const Duration(seconds: -10)),
                                    box: 52,
                                    iconSize: 30,
                                  ),
                                  Tooltip(
                                    message: l.playPause,
                                    child: Pressable(
                                      onTap: pc.toggle,
                                      semanticLabel: l.playPause,
                                      scale: 0.9,
                                      child: Container(
                                        width: 78,
                                        height: 78,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: const LinearGradient(
                                            begin: Alignment(-0.4, -1),
                                            end: Alignment(0.4, 1),
                                            colors: [
                                              Color(0xFF9BFBB2),
                                              Color(0xFF4FD97A),
                                            ],
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: c.primary.withValues(
                                                alpha: 0.35,
                                              ),
                                              blurRadius: 34,
                                              offset: const Offset(0, 12),
                                            ),
                                          ],
                                        ),
                                        child: AnimatedSwitcher(
                                          duration: context.motion(Tok.short),
                                          transitionBuilder: (child, a) =>
                                              RotationTransition(
                                                turns: Tween(
                                                  begin: 0.75,
                                                  end: 1.0,
                                                ).animate(a),
                                                child: ScaleTransition(
                                                  scale: a,
                                                  child: child,
                                                ),
                                              ),
                                          child: pc.loading
                                              ? SizedBox.square(
                                                  key: const ValueKey(
                                                    'loading',
                                                  ),
                                                  dimension: 34,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 3.2,
                                                        color: c.onPrimary,
                                                      ),
                                                )
                                              : Icon(
                                                  p.playing
                                                      ? Icons.pause_rounded
                                                      : Icons
                                                            .play_arrow_rounded,
                                                  key: ValueKey(p.playing),
                                                  color: c.onPrimary,
                                                  size: 40,
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  round(
                                    Icons.forward_10_rounded,
                                    l.seekForward10,
                                    () =>
                                        pc.seekBy(const Duration(seconds: 10)),
                                    box: 52,
                                    iconSize: 30,
                                  ),
                                  round(
                                    Icons.skip_next_rounded,
                                    l.next,
                                    pc.hasNext ? pc.next : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (stream) ...[
                          const SizedBox(height: 14),
                          ListenSaveButton(item: item),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: PopupMenuButton<double>(
                                tooltip: l.playerSpeed,
                                initialValue: p.speed,
                                onSelected: pc.setSpeed,
                                itemBuilder: (_) => [
                                  for (final v in const [
                                    0.75,
                                    1.0,
                                    1.25,
                                    1.5,
                                    1.75,
                                    2.0,
                                  ])
                                    PopupMenuItem(
                                      value: v,
                                      child: Text('${f.digits('$v')}×'),
                                    ),
                                ],
                                child: IgnorePointer(
                                  child: chip(
                                    icon: Icons.speed_rounded,
                                    label: '${f.digits('${p.speed}')}×',
                                    on: p.speed != 1.0,
                                    onTap: () {},
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: chip(
                                icon: Icons.repeat_one_rounded,
                                label: l.repeatOne,
                                on: pc.repeatOne,
                                onTap: pc.toggleRepeat,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: chip(
                                icon: Icons.shuffle_rounded,
                                label: l.shuffle,
                                on: pc.shuffle,
                                onTap: pc.toggleShuffle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: PopupMenuButton<int>(
                                tooltip: l.sleepTimer,
                                onSelected: (m) => switch (m) {
                                  0 => pc.cancelSleep(),
                                  -1 => pc.setSleep(null, endOfTrack: true),
                                  _ => pc.setSleep(Duration(minutes: m)),
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 0,
                                    child: Text(l.sleepOff),
                                  ),
                                  for (final m in const [15, 30, 45, 60])
                                    PopupMenuItem(
                                      value: m,
                                      child: Text(l.sleepMinutes(f.integer(m))),
                                    ),
                                  PopupMenuItem(
                                    value: -1,
                                    child: Text(l.sleepEndOfTrack),
                                  ),
                                ],
                                child: IgnorePointer(
                                  child: chip(
                                    icon: Icons.bedtime_rounded,
                                    label: pc.sleepAt != null
                                        ? l.sleepShort(
                                            f.eta(
                                              pc.sleepAt!.difference(
                                                DateTime.now(),
                                              ),
                                            ),
                                          )
                                        : pc.sleepAtEndOfTrack
                                        ? l.sleepEndOfTrack
                                        : l.sleepTimer,
                                    on: sleeping,
                                    onTap: () {},
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l.playerFootnote(f.clock(pos)),
                          textAlign: TextAlign.center,
                          style: context.text.labelSmall!.copyWith(
                            color: c.textMuted,
                            fontWeight: FontWeight.w400,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        // Swipe down to minimize.
        return GestureDetector(
          onVerticalDragUpdate: (d) =>
              setState(() => _drag = (_drag + d.delta.dy).clamp(0, 600)),
          onVerticalDragEnd: (d) {
            if (_drag > 120 || d.velocity.pixelsPerSecond.dy > 700) {
              Navigator.of(context).maybePop();
            } else {
              setState(() => _drag = 0);
            }
          },
          child: AnimatedContainer(
            duration: _drag == 0 ? context.motion(Tok.medium) : Duration.zero,
            curve: Tok.enter,
            transform: Matrix4.translationValues(0, _drag, 0),
            child: Material(type: MaterialType.transparency, child: page),
          ),
        );
      },
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: onTap,
        semanticLabel: tooltip,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: c.raised.withValues(alpha: 0.7),
            shape: BoxShape.circle,
            border: Border.all(color: c.divider),
          ),
          child: Icon(icon, size: 22, color: c.textSoft),
        ),
      ),
    );
  }
}

/// The middle of the record: the file's cover as a round label with a
/// small spindle hole, or the coloured note when there is no cover.
class _RecordLabel extends StatelessWidget {
  const _RecordLabel({
    required this.id,
    required this.size,
    required this.hole,
    required this.fallback,
  });
  final int id;
  final double size;
  final Color hole;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (!Covers.has(id)) return fallback;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CoverImage(id: id, radius: size / 2, fallback: fallback),
          ),
          Container(
            width: size * 0.09,
            height: size * 0.09,
            decoration: BoxDecoration(
              color: hole,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black26),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vinyl record: fine grooves and a thin rim.
class _RecordPainter extends CustomPainter {
  _RecordPainter({required this.groove, required this.base, required this.rim});
  final Color groove, base, rim;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(center, r, Paint()..color = base);
    final line = Paint()
      ..color = groove
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (var x = 4.0; x < r; x += 5) {
      canvas.drawCircle(center, x, line);
    }
    // A soft highlight so the rotation is visible.
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = SweepGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.06),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.06),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    canvas.drawCircle(
      center,
      r - 0.5,
      Paint()
        ..color = rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_RecordPainter o) => o.groove != groove || o.base != base;
}

/// Seek bar from the design: 6 dp gradient track, white thumb with a soft
/// green ring that grows while held.
class _SeekBar extends StatefulWidget {
  const _SeekBar({
    required this.value,
    required this.enabled,
    required this.label,
    required this.onChanged,
    required this.onDone,
    this.buffered = 0,
  });
  final double value;

  /// How much of a stream is already loaded (Listen tab), 0..1.
  final double buffered;
  final bool enabled;
  final String label;
  final ValueChanged<double> onChanged, onDone;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  bool _held = false;
  double _last = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      slider: true,
      label: S.of(context).seekPosition,
      value: widget.label,
      onIncrease: widget.enabled
          ? () => widget.onDone((widget.value + 0.05).clamp(0, 1))
          : null,
      onDecrease: widget.enabled
          ? () => widget.onDone((widget.value - 0.05).clamp(0, 1))
          : null,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          double at(Offset p) => (p.dx / w).clamp(0.0, 1.0);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: !widget.enabled
                ? null
                : (d) {
                    setState(() => _held = true);
                    widget.onChanged(_last = at(d.localPosition));
                  },
            onHorizontalDragUpdate: !widget.enabled
                ? null
                : (d) => widget.onChanged(_last = at(d.localPosition)),
            onHorizontalDragEnd: !widget.enabled
                ? null
                : (_) {
                    setState(() => _held = false);
                    widget.onDone(_last);
                  },
            onTapUp: !widget.enabled
                ? null
                : (d) => widget.onDone(at(d.localPosition)),
            child: SizedBox(
              height: 36,
              child: Stack(
                alignment: Alignment.centerLeft,
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: c.progressTrack,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  if (widget.buffered > widget.value)
                    Container(
                      height: 6,
                      width: w * widget.buffered.clamp(0.0, 1.0),
                      decoration: BoxDecoration(
                        color: c.textPrimary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  Container(
                    height: 6,
                    width: w * widget.value,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: LinearGradient(
                        colors: [c.secondary, c.progress],
                      ),
                    ),
                  ),
                  Positioned(
                    left: (w * widget.value - 8).clamp(-8.0, w - 8),
                    child: AnimatedContainer(
                      duration: context.motion(Tok.short),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: c.isDark ? c.textPrimary : c.primaryStrong,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: c.primary.withValues(
                              alpha: _held ? 0.3 : 0.18,
                            ),
                            spreadRadius: _held ? 12 : 6,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// «استمع» on a phone: the player fills the screen and «التالي» waits
/// under it, one scroll down (George). Library songs keep the fixed page.
class _UpNextScroll extends StatefulWidget {
  const _UpNextScroll({
    required this.enabled,
    required this.child,
    required this.onPull,
    required this.onPullEnd,
  });
  final bool enabled;
  final Widget child;

  /// Pulled down past the top by this many pixels.
  final ValueChanged<double> onPull;

  /// The pull ended, with its downward speed.
  final ValueChanged<double> onPullEnd;

  @override
  State<_UpNextScroll> createState() => _UpNextScrollState();
}

class _UpNextScrollState extends State<_UpNextScroll> {
  final _scroll = ScrollController();

  /// The up-next list is on screen: its rows rise in (George).
  final _revealed = ValueNotifier<bool>(false);

  /// The big controls have scrolled away: a small bar stays on top.
  final _pinned = ValueNotifier<bool>(false);
  double _height = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    final y = _scroll.offset;
    if (y > _height * 0.18) {
      _revealed.value = true;
    } else if (y < 8) {
      // Back at the top: they rise in again next time.
      _revealed.value = false;
    }
    _pinned.value = y > _height * 0.55;
  }

  @override
  void dispose() {
    _scroll.dispose();
    _revealed.dispose();
    _pinned.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final c = context.colors;
    final l = S.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        _height = box.maxHeight;
        final list = NotificationListener<ScrollNotification>(
          onNotification: (n) {
            // The player keeps the pull; this widget is rebuilt meanwhile,
            // so nothing is remembered here.
            if (n is OverscrollNotification &&
                n.overscroll < 0 &&
                n.dragDetails != null) {
              widget.onPull(-n.overscroll);
            } else if (n is ScrollEndNotification) {
              widget.onPullEnd(n.dragDetails?.velocity.pixelsPerSecond.dy ?? 0);
            }
            return false;
          },
          child: SingleChildScrollView(
            controller: _scroll,
            // Clamping, so a pull at the top reaches the player, not a bounce.
            physics: const ClampingScrollPhysics(),
            child: Column(
              children: [
                SizedBox(height: box.maxHeight - 28, child: widget.child),
                // A peek so the list below is found.
                SizedBox(
                  height: 28,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: c.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l.listenUpNext,
                        style: context.text.labelMedium!.copyWith(
                          color: c.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: ListenSuggestions(inline: true, revealed: _revealed),
                ),
              ],
            ),
          ),
        );
        return Stack(
          children: [
            Positioned.fill(child: list),
            PositionedDirectional(
              start: 12,
              end: 12,
              top: 6,
              child: ValueListenableBuilder<bool>(
                valueListenable: _pinned,
                builder: (context, on, bar) => IgnorePointer(
                  ignoring: !on,
                  child: AnimatedSlide(
                    offset: on ? Offset.zero : const Offset(0, -0.4),
                    duration: context.motion(Tok.short),
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: on ? 1 : 0,
                      duration: context.motion(Tok.short),
                      child: bar,
                    ),
                  ),
                ),
                child: _PinnedControls(
                  onTap: () => _scroll.animateTo(
                    0,
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The small bar that stays on top while the up-next list is read:
/// cover, title, and previous / play / next (George).
class _PinnedControls extends StatelessWidget {
  const _PinnedControls({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final pc = s.player;
    return ListenableBuilder(
      listenable: pc,
      builder: (context, _) {
        final item = pc.current;
        if (item == null) return const SizedBox.shrink();
        return Material(
          color: c.raised,
          elevation: 6,
          shadowColor: Colors.black54,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: c.divider),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
              child: Row(
                children: [
                  StreamCover(url: item.thumbUrl, size: 44, radius: 12),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if ((item.artist ?? '').isNotEmpty)
                          Text(
                            item.artist!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelSmall!.copyWith(
                              color: c.textSoft,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l.previous,
                    onPressed: pc.hasPrevious ? pc.previous : null,
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                  IconButton.filled(
                    tooltip: l.playPause,
                    onPressed: pc.toggle,
                    icon: pc.loading
                        ? SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: c.onPrimary,
                            ),
                          )
                        : Icon(
                            pc.player.playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                  ),
                  IconButton(
                    tooltip: l.next,
                    onPressed: pc.hasNext ? pc.next : null,
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../engine/playlist.dart' show isListUrl;
import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../listen/listen.dart';
import '../../platform/pip.dart';
import '../home/home_screen.dart' show showSnack;
import '../add/add_sheet.dart' show showAddSheet;
import '../add/list_finder.dart';
import '../../engine/list_search.dart';
import '../player/player_screen.dart' show openPlayer;
import '../player/hold_speed.dart';
import '../player/video_screen.dart';
import '../widgets/data_saver_toast.dart';
import '../widgets/fx.dart';
import '../../app/data_saver.dart';
import '../../watch/watch.dart';

/// «شاهد من يوتيوب» (George, 0.4.6; design boards Watch*, approved on
/// 15 Dec): search YouTube from Home and watch straight from the stream in
/// any quality, nothing saved. Texts are فصحى.

String _t(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

WatchService? _service;
WatchService _watch(BuildContext context) =>
    _service ??= WatchService(context.services.bridge);
WatchStore _store(BuildContext context) =>
    WatchStore(context.services.settings);

/// Bumped when the history or searches change, so Home redraws.
final watchChanged = ValueNotifier<int>(0);

// ---- small pieces ---------------------------------------------------------

String _views(BuildContext context, int n) {
  final f = context.fmt;
  final ar = Localizations.localeOf(context).languageCode == 'ar';
  String one(double v) {
    var s = v >= 10 ? v.round().toString() : v.toStringAsFixed(1);
    if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
    return f.digits(s).replaceAll('.', ar ? '٫' : '.');
  }

  if (n >= 1000000000) {
    return ar ? '${one(n / 1e9)} مليار مشاهدة' : '${one(n / 1e9)}B views';
  }
  if (n >= 1000000) {
    return ar ? '${one(n / 1e6)} مليون مشاهدة' : '${one(n / 1e6)}M views';
  }
  if (n >= 1000) {
    return ar
        ? '${f.digits((n / 1000).round().toString())} ألف مشاهدة'
        : '${(n / 1000).round()}K views';
  }
  return ar ? '${f.digits('$n')} مشاهدة' : '$n views';
}

String _age(BuildContext context, DateTime when) {
  final f = context.fmt;
  final ar = Localizations.localeOf(context).languageCode == 'ar';
  final d = DateTime.now().difference(when);
  String unit(
    int n,
    String one,
    String two,
    String few,
    String many,
    String en,
  ) {
    if (!ar) return '$n $en${n == 1 ? '' : 's'} ago';
    if (n == 1) return 'قبل $one';
    if (n == 2) return 'قبل $two';
    return 'قبل ${f.digits('$n')} ${n <= 10 ? few : many}';
  }

  if (d.inDays >= 365) {
    return unit(d.inDays ~/ 365, 'سنة', 'سنتين', 'سنوات', 'سنة', 'year');
  }
  if (d.inDays >= 30) {
    return unit(d.inDays ~/ 30, 'شهر', 'شهرين', 'أشهر', 'شهرًا', 'month');
  }
  if (d.inDays >= 7) {
    return unit(d.inDays ~/ 7, 'أسبوع', 'أسبوعين', 'أسابيع', 'أسبوعًا', 'week');
  }
  if (d.inDays >= 1) {
    return unit(d.inDays, 'يوم', 'يومين', 'أيام', 'يومًا', 'day');
  }
  return unit(
    d.inHours.clamp(1, 23),
    'ساعة',
    'ساعتين',
    'ساعات',
    'ساعة',
    'hour',
  );
}

String _meta(BuildContext context, WatchEntry e, {bool channel = true}) => [
  if (channel && e.r.channel.isNotEmpty) e.r.channel,
  if (e.views != null) _views(context, e.views!),
  if (e.uploaded != null) _age(context, e.uploaded!),
].join(' · ');

/// The channel's first letter on a colour of its own.
class _Avatar extends StatelessWidget {
  const _Avatar(this.name, {this.size = 24});
  final String name;
  final double size;

  static const _colors = [
    Color(0xFF7CF599),
    Color(0xFFB4C6FF),
    Color(0xFFFFC27A),
    Color(0xFFD9B8FF),
    Color(0xFF8FE3E0),
    Color(0xFFFFA8A8),
  ];

  @override
  Widget build(BuildContext context) {
    final t = name.trim();
    final letter = t.isEmpty ? '?' : String.fromCharCode(t.runes.first);
    final color = _colors[t.hashCode.abs() % _colors.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        letter.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: size * 0.46,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF0A0A0A),
          height: 1.1,
        ),
      ),
    );
  }
}

/// «4K» / «2K» in green, «HD» in white.
class _Badge extends StatelessWidget {
  const _Badge(this.text, {this.onDark = true});
  final String text;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final green = text != 'HD';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: green
            ? c.primary
            : (onDark ? const Color(0xF2FFFFFF) : c.raised),
        borderRadius: BorderRadius.circular(7),
        border: onDark || green ? null : Border.all(color: c.divider),
      ),
      child: Text(
        text,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: green || onDark ? const Color(0xFF0A0A0A) : c.textPrimary,
          height: 1.4,
        ),
      ),
    );
  }
}

String? _badgeFor(int? h) => h == null
    ? null
    : h >= 2160
    ? '4K'
    : h >= 1440
    ? '2K'
    : h >= 720
    ? 'HD'
    : null;

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.id,
    required this.width,
    this.seconds,
    this.badge,
    this.radius = 16,
    this.play = 0,
    this.progress,
    this.leftLabel,
  });
  final String id;
  final double width;
  final int? seconds;
  final String? badge;
  final double radius;

  /// Size of a translucent play button in the middle (0 = none).
  final double play;

  /// Resume bar, 0..1.
  final double? progress;

  /// Shown instead of the duration, e.g. «متبقٍ ٨ د».
  final String? leftLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = context.fmt;
    final label =
        leftLabel ??
        (seconds == null ? null : f.clock(Duration(seconds: seconds!)));
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: width * 9 / 16,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: c.raised),
            if (id.isNotEmpty)
              Image.network(
                context.services.saver.thumb(
                  'https://i.ytimg.com/vi/$id/${width > 200 ? 'hqdefault' : 'mqdefault'}.jpg',
                ),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(Icons.smart_display_rounded, color: c.textMuted),
              ),
            if (badge != null)
              PositionedDirectional(top: 8, end: 8, child: _Badge(badge!)),
            if (play > 0)
              Center(
                child: Container(
                  width: play,
                  height: play,
                  decoration: BoxDecoration(
                    color: const Color(0x66000000),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0x33FFFFFF)),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: play * 0.55,
                  ),
                ),
              ),
            if (label != null)
              PositionedDirectional(
                bottom: progress != null ? 12 : 8,
                start: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xD1080908),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      color: Color(0xFFF2F5F3),
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                ),
              ),
            if (progress != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 4,
                child: ColoredBox(
                  color: const Color(0x59FFFFFF),
                  child: FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: progress!.clamp(0.02, 1.0),
                    child: ColoredBox(color: c.primary),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.tip,
    required this.onTap,
    this.outlined = false,
  });
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tip,
      child: Pressable(
        semanticLabel: tip,
        onTap: onTap,
        scale: 0.9,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: outlined ? Colors.transparent : c.raised,
            border: outlined ? Border.all(color: c.fieldBorder) : null,
          ),
          child: Icon(icon, size: 20, color: c.textSoft),
        ),
      ),
    );
  }
}

InputDecoration _bare(String hint) => InputDecoration(
  isCollapsed: true,
  filled: false,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  hintText: hint,
);

void _playAudio(BuildContext context, ListenResult r, {int positionMs = 0}) {
  final song = r.toItem()..positionMs = positionMs;
  unawaited(context.services.player.play(song, [song], resume: positionMs > 0));
  openPlayer(context);
}

ListenResult _fromLink(String id) => ListenResult(
  id: id,
  title: '',
  channel: '',
  url: 'https://www.youtube.com/watch?v=$id',
);

// ---- Home -------------------------------------------------------------

/// The section on Home, under «على الرف مؤخرًا» (board WatchHome).
class WatchHomeCard extends StatefulWidget {
  const WatchHomeCard({super.key});

  @override
  State<WatchHomeCard> createState() => _WatchHomeCardState();
}

class _WatchHomeCardState extends State<WatchHomeCard> {
  final field = TextEditingController();
  final focus = FocusNode();

  @override
  void initState() {
    super.initState();
    focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  /// A link opens the player; text runs a search.
  void _go() {
    final q = field.text.trim();
    focus.unfocus();
    if (q.isEmpty) {
      openWatchSearch(context);
      return;
    }
    field.clear();
    if (isListUrl(q)) {
      downloadWholeList(context, q);
      return;
    }
    final id = videoIdOf(q);
    if (id != null) {
      openWatch(context, _fromLink(id));
      return;
    }
    openWatchSearch(context, query: q);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: watchChanged,
    builder: (context, _, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final c = context.colors;
    final store = _store(context);
    final history = store.history;
    final searches = store.searches;
    final quality = store.quality;
    final cont = history.where((v) => v.left != null).toList();

    final header = Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              Icons.smart_display_rounded,
              size: 17,
              color: c.primaryStrong,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    _t(context, 'شاهد من يوتيوب', 'Watch YouTube'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Gives way on narrow phones instead of overflowing.
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.fieldBorder),
                    ),
                    child: Text(
                      _t(context, 'بدون تنزيل', 'No download'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelSmall!.copyWith(
                        color: c.textSoft,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(textStyle: context.text.labelMedium),
            onPressed: () => openWatchSearch(context),
            child: Text(_t(context, 'سجل المشاهدة', 'History')),
          ),
        ],
      ),
    );

    final search = AnimatedContainer(
      duration: context.motion(Tok.short),
      height: 56,
      padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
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
          Icon(Icons.search_rounded, color: c.textSoft, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: field,
              focusNode: focus,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _go(),
              decoration: _bare(
                _t(
                  context,
                  'ابحث أو الصق رابط فيديو…',
                  'Search or paste a video link…',
                ),
              ),
            ),
          ),
          Pressable(
            onTap: _go,
            semanticLabel: _t(context, 'تشغيل', 'Play'),
            scale: 0.9,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: c.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.play_arrow_rounded,
                color: c.onPrimary,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );

    final options = <(int?, String)>[
      (null, _t(context, 'تلقائي', 'Auto')),
      (720, '720p'),
      (1080, '1080p'),
      (2160, '4K'),
    ];
    final segmented = Row(
      children: [
        Text(
          _t(context, 'الدقة', 'Quality'),
          style: context.text.bodyMedium!.copyWith(color: c.textSoft),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: c.fieldBorder),
            ),
            child: Row(
              children: [
                for (final (h, label) in options)
                  Expanded(
                    child: Pressable(
                      semanticLabel: label,
                      scale: 0.95,
                      onTap: () {
                        store.quality = h;
                        watchChanged.value++;
                      },
                      child: AnimatedContainer(
                        duration: context.motion(Tok.short),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: quality == h
                              ? (c.isDark ? c.primary : const Color(0xFF14181A))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          label,
                          textDirection: TextDirection.ltr,
                          style: context.text.labelLarge!.copyWith(
                            fontWeight: quality == h
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: quality == h
                                ? (c.isDark ? c.onPrimary : Colors.white)
                                : c.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    // Three fanned pictures: the last watched, else coloured tiles.
    final fan = SizedBox(
      width: 132,
      height: 76,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, (dx, dy, turn)) in const [
            (0.0, 20.0, -0.035),
            (34.0, 0.0, 0.03),
            (62.0, 24.0, 0.06),
          ].indexed)
            PositionedDirectional(
              end: dx,
              top: dy,
              child: Transform.rotate(
                angle: turn * 3.14159 * 2,
                child: Container(
                  width: 70,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x40000000),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: i < history.length
                        ? Image.network(
                            'https://i.ytimg.com/vi/${history[i].r.id}/mqdefault.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _fanTile(i),
                          )
                        : _fanTile(i),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final hero = Container(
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
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t(
                        context,
                        'ماذا تريد أن تشاهد؟',
                        'What do you want to watch?',
                      ),
                      style: context.text.titleLarge!.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _t(
                        context,
                        'تشغيل فوري بأي دقة حتى 4K',
                        'Plays at once, any quality up to 4K',
                      ),
                      style: context.text.bodySmall!.copyWith(
                        color: c.textSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              fan,
            ],
          ),
          const SizedBox(height: 16),
          search,
          const SizedBox(height: 12),
          segmented,
          if (searches.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: searches.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => Pressable(
                  semanticLabel: searches[i],
                  scale: 0.95,
                  onTap: () => openWatchSearch(context, query: searches[i]),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.fieldBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 17,
                          color: c.textSoft,
                        ),
                        const SizedBox(width: 6),
                        Text(searches[i], style: context.text.labelLarge),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        hero,
        if (cont.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 22, bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _t(context, 'متابعة المشاهدة', 'Continue watching'),
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: c.textMuted,
                    textStyle: context.text.labelMedium,
                  ),
                  onPressed: () {
                    store.clearHistory();
                    watchChanged.value++;
                  },
                  child: Text(_t(context, 'مسح', 'Clear')),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 117 + 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              physics: const BouncingScrollPhysics(),
              itemCount: cont.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final v = cont[i];
                final mins = (v.left!.inSeconds / 60).ceil();
                return SizedBox(
                  width: 208,
                  child: Pressable(
                    scale: 0.96,
                    semanticLabel: v.r.title,
                    onTap: () => openWatch(
                      context,
                      v.r,
                      at: Duration(milliseconds: v.positionMs),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Thumb(
                          id: v.r.id,
                          width: 208,
                          radius: 18,
                          badge: _badgeFor(v.maxHeight),
                          play: 40,
                          progress: v.progress,
                          leftLabel: _t(
                            context,
                            'متبقٍ ${context.fmt.digits('$mins')} د',
                            '$mins min left',
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          v.r.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall!.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          v.r.channel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall!.copyWith(
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _fanTile(int i) {
    const sets = [
      [Color(0xFF2B2466), Color(0xFF5A3A8C)],
      [Color(0xFFE38B4F), Color(0xFF8C3B2A)],
      [Color(0xFF14213D), Color(0xFF3A5BA0)],
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sets[i % 3],
        ),
      ),
    );
  }
}

// ---- Results ----------------------------------------------------------

Future<void> openWatchSearch(BuildContext context, {String? query}) =>
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: context.motion(Tok.medium),
        pageBuilder: (_, _, _) => WatchSearchScreen(query: query),
        transitionsBuilder: (_, a, _, child) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: Tok.enter)),
            child: child,
          ),
        ),
      ),
    );

enum _Filter { all, uhd, long, short }

/// Board WatchResults. With no query it shows the watch history.
class WatchSearchScreen extends StatefulWidget {
  const WatchSearchScreen({super.key, this.query});
  final String? query;

  @override
  State<WatchSearchScreen> createState() => _WatchSearchScreenState();
}

class _WatchSearchScreenState extends State<WatchSearchScreen> {
  final field = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();

  String _query = '';
  _Filter filter = _Filter.all;

  /// 0 videos, 1 playlists, 2 channels (George, 0.5.7: «بالمشاهدة يكون
  /// في تاب للقوائم واقدر حملا منن»).
  int _tab = 0;
  final _lists = <String, List<ListHit>>{};
  bool _listsLoading = false;
  bool _listsFailed = false;
  int _listSeq = 0;
  List<WatchEntry> results = const [];
  String? _next;
  bool _more = false;
  bool _loadingMore = false;
  bool loading = false;
  bool failed = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    focus.addListener(() => setState(() {}));
    scroll.addListener(() {
      if (scroll.position.extentAfter < 600) _loadMore();
    });
    final q = widget.query?.trim() ?? '';
    if (q.isNotEmpty) {
      field.text = q;
      WidgetsBinding.instance.addPostFrameCallback((_) => _submit(q));
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
    }
  }

  @override
  void dispose() {
    field.dispose();
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }

  /// The 4K chip asks YouTube for 4K videos (its search has no quality
  /// filter NewPipe can use).
  String get _asked => filter == _Filter.uhd ? '$_query 4K' : _query;

  Future<void> _submit([String? text]) async {
    final q = (text ?? field.text).trim();
    if (q.isEmpty) return;
    focus.unfocus();
    // A playlist or channel link: download it whole (0.5.7).
    if (isListUrl(q)) {
      unawaited(downloadWholeList(context, q));
      return;
    }
    final id = videoIdOf(q);
    if (id != null) {
      unawaited(openWatch(context, _fromLink(id)));
      return;
    }
    _store(context).addSearch(q);
    watchChanged.value++;
    _query = q;
    if (_tab != 0) unawaited(_loadLists());
    await _run();
  }

  Future<void> _run() async {
    final seq = ++_seq;
    setState(() {
      loading = true;
      failed = false;
      results = const [];
      _more = false;
    });
    try {
      final page = await _watch(context).search(_asked);
      if (!mounted || seq != _seq) return;
      setState(() {
        results = page.entries;
        _next = page.next;
        _more = page.more;
        loading = false;
      });
    } catch (_) {
      if (!mounted || seq != _seq) return;
      setState(() {
        loading = false;
        failed = true;
      });
    }
  }

  Future<void> _loadMore() async {
    if (!_more || _loadingMore || loading || results.isEmpty) return;
    final seq = _seq;
    setState(() => _loadingMore = true);
    try {
      final page = await _watch(context).more(_asked, results, next: _next);
      if (!mounted || seq != _seq) return;
      setState(() {
        results = [...results, ...page.entries];
        _next = page.next;
        _more = page.more;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingMore = false;
          _more = false;
        });
      }
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) return;
    field.text = text;
    unawaited(_submit(text));
  }

  List<WatchEntry> get _visible => switch (filter) {
    _Filter.long => [
      for (final e in results)
        if ((e.r.seconds ?? 0) >= 1200) e,
    ],
    _Filter.short => [
      for (final e in results)
        if (e.r.seconds != null && e.r.seconds! < 240) e,
    ],
    _ => results,
  };

  String get _listKey => '${_tab == 2 ? 'c' : 'p'}:$_query';

  void _setTab(int t) {
    if (t == _tab) return;
    setState(() {
      _tab = t;
      _listsFailed = false;
    });
    if (t != 0) unawaited(_loadLists());
  }

  Future<void> _loadLists() async {
    if (_query.isEmpty || _tab == 0 || _lists[_listKey] != null) return;
    final seq = ++_listSeq;
    final key = _listKey;
    final channels = _tab == 2;
    setState(() {
      _listsLoading = true;
      _listsFailed = false;
    });
    try {
      final json = await context.services.bridge.siteListSearch(
        _query,
        channels: channels,
      );
      if (!mounted || seq != _listSeq) return;
      setState(() {
        _lists[key] = parseListSearch(json, channels: channels);
        _listsLoading = false;
      });
    } catch (_) {
      if (!mounted || seq != _listSeq) return;
      setState(() {
        _listsLoading = false;
        _listsFailed = true;
      });
    }
  }

  Widget _tabs(BuildContext context) {
    final c = context.colors;
    final labels = [
      _t(context, 'فيديوهات', 'Videos'),
      _t(context, 'قوائم التشغيل', 'Playlists'),
      _t(context, 'القنوات', 'Channels'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: c.field,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.fieldBorder),
        ),
        child: Row(
          children: [
            for (final (i, label) in labels.indexed)
              Expanded(
                child: Semantics(
                  selected: i == _tab,
                  button: true,
                  child: Pressable(
                    key: ValueKey('watch.tab$i'),
                    semanticLabel: label,
                    scale: 0.97,
                    onTap: () => _setTab(i),
                    child: AnimatedContainer(
                      duration: context.motion(Tok.short),
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _tab ? c.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelLarge!.copyWith(
                          fontWeight: i == _tab
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: i == _tab ? c.onPrimary : c.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _listsBody(BuildContext context) {
    final c = context.colors;
    final hits = _lists[_listKey];
    if (_listsFailed) {
      return _message(
        context,
        Icons.wifi_off_rounded,
        _t(
          context,
          'تعذّر البحث الآن. تحقّق من اتصالك بالإنترنت وحاول مرة أخرى.',
          "Couldn't search right now. Check the connection and try again.",
        ),
        retry: _loadLists,
      );
    }
    if (hits == null || _listsLoading) {
      return Center(child: CircularProgressIndicator(color: c.primary));
    }
    if (hits.isEmpty) {
      return _message(
        context,
        Icons.search_off_rounded,
        _t(context, 'لا توجد نتائج', 'No results'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: hits.length + 1,
      separatorBuilder: (_, i) => i == 0
          ? const SizedBox.shrink()
          : Divider(height: 1, color: c.divider),
      itemBuilder: (context, i) => i == 0
          ? Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                _t(
                  context,
                  'نزّل كل فيديوهاتها دفعة واحدة، بجودة واحدة.',
                  'Download all its videos at once, in one quality.',
                ),
                style: context.text.bodySmall!.copyWith(color: c.textMuted),
              ),
            )
          : ListHitRow(hit: hits[i - 1]),
    );
  }

  void _setFilter(_Filter f) {
    if (f == filter) return;
    final refetch = (f == _Filter.uhd) != (filter == _Filter.uhd);
    setState(() => filter = f);
    if (refetch && _query.isNotEmpty) _run();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final focused = focus.hasFocus;
    final searchBox = AnimatedContainer(
      duration: context.motion(Tok.short),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: focused ? c.primary.withValues(alpha: 0.10) : Colors.transparent,
      ),
      child: Container(
        height: 54,
        padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
        decoration: BoxDecoration(
          color: c.field,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: focused ? c.primaryStrong : c.fieldBorder,
            width: focused ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: c.textSoft, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: field,
                focusNode: focus,
                textInputAction: TextInputAction.search,
                onSubmitted: _submit,
                onChanged: (_) => setState(() {}),
                decoration: _bare(
                  _t(
                    context,
                    'ابحث أو الصق رابط فيديو…',
                    'Search or paste a video link…',
                  ),
                ),
              ),
            ),
            if (field.text.isNotEmpty)
              _RoundIcon(
                icon: Icons.close_rounded,
                tip: _t(context, 'مسح', 'Clear'),
                onTap: () {
                  field.clear();
                  focus.requestFocus();
                  setState(() {});
                },
              ),
            const SizedBox(width: 4),
            _RoundIcon(
              icon: Icons.content_paste_rounded,
              tip: _t(context, 'لصق', 'Paste'),
              outlined: true,
              onTap: _paste,
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              // Back at the start (right in Arabic), like every other
              // screen (George, 0.5.7).
              padding: const EdgeInsetsDirectional.fromSTEB(4, 8, 12, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const BackButtonIcon(),
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                  ),
                  Expanded(child: searchBox),
                ],
              ),
            ),
            if (_query.isNotEmpty) _tabs(context),
            if (_query.isNotEmpty && _tab == 0)
              SizedBox(
                height: 54,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  children: [
                    for (final (f, label) in [
                      (_Filter.all, _t(context, 'الكل', 'All')),
                      (_Filter.uhd, '4K'),
                      (
                        _Filter.long,
                        _t(context, 'طويلة +٢٠ د', 'Long 20+ min'),
                      ),
                      (_Filter.short, _t(context, 'قصيرة', 'Short')),
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: Pressable(
                          semanticLabel: label,
                          scale: 0.95,
                          onTap: () => _setFilter(f),
                          child: AnimatedContainer(
                            duration: context.motion(Tok.short),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: filter == f
                                  ? c.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: filter == f ? c.primary : c.fieldBorder,
                              ),
                            ),
                            child: Text(
                              label,
                              style: context.text.labelLarge!.copyWith(
                                fontWeight: filter == f
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: filter == f
                                    ? c.onPrimary
                                    : c.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: _query.isNotEmpty && _tab != 0
                  ? _listsBody(context)
                  : _body(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _message(
    BuildContext context,
    IconData icon,
    String text, {
    VoidCallback? retry,
  }) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: c.textMuted),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(color: c.textSoft),
            ),
            if (retry != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: retry,
                child: Text(_t(context, 'إعادة المحاولة', 'Try again')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final c = context.colors;
    if (_query.isEmpty) {
      final history = _store(context).history;
      if (history.isEmpty) {
        return _message(
          context,
          Icons.smart_display_rounded,
          _t(
            context,
            'ابحث عن أي فيديو وشاهده فورًا، دون تنزيل.',
            'Search any video and watch it right away, nothing downloaded.',
          ),
        );
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _t(context, 'سجل المشاهدة', 'Watch history'),
              style: context.text.titleSmall!.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          for (final v in history)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _ResultRow(
                entry: WatchEntry(v.r),
                badge: _badgeFor(v.maxHeight),
                progress: v.positionMs > 0 ? v.progress : null,
                onTap: () => openWatch(
                  context,
                  v.r,
                  at: Duration(milliseconds: v.positionMs),
                ),
              ),
            ),
        ],
      );
    }
    if (loading) {
      return Center(child: CircularProgressIndicator(color: c.primary));
    }
    if (failed) {
      return _message(
        context,
        Icons.wifi_off_rounded,
        _t(
          context,
          'تعذّر البحث الآن. تحقّق من اتصالك بالإنترنت وحاول مرة أخرى.',
          "Couldn't search right now. Check the connection and try again.",
        ),
        retry: _run,
      );
    }
    final list = _visible;
    if (list.isEmpty) {
      return _message(
        context,
        Icons.search_off_rounded,
        _t(context, 'لا توجد نتائج', 'No results'),
      );
    }
    final queue = [for (final e in list) e.r];
    return ListView.builder(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: list.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= list.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ),
          );
        }
        final e = list[i];
        void open() =>
            openWatch(context, e.r, entry: e, queue: queue, queueTitle: _query);
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: _TopResult(entry: e, onTap: open),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: _ResultRow(entry: e, onTap: open),
        );
      },
    );
  }
}

/// «أفضل نتيجة»: the first result, big.
class _TopResult extends StatelessWidget {
  const _TopResult({required this.entry, required this.onTap});
  final WatchEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = entry.r;
    return Pressable(
      scale: 0.98,
      semanticLabel: r.title,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                _Thumb(
                  id: r.id,
                  width: box.maxWidth,
                  seconds: r.seconds,
                  radius: 28,
                ),
                PositionedDirectional(
                  top: 12,
                  start: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xB3221812),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _t(context, 'أفضل نتيجة', 'Top result'),
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: Colors.white,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.lerp(c.primary, Colors.white, 0.15)!,
                            c.primary,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: c.primary.withValues(alpha: 0.45),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: c.onPrimary,
                        size: 34,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Avatar(r.channel, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    Text(
                      _meta(context, entry),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall!.copyWith(
                        color: c.textSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _RoundIcon(
                icon: Icons.download_rounded,
                tip: _t(context, 'تنزيل إلى الرف', 'Save to the shelf'),
                outlined: true,
                onTap: () => _downloadOptions(context, r),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.entry,
    required this.onTap,
    this.badge,
    this.progress,
  });
  final WatchEntry entry;
  final VoidCallback onTap;
  final String? badge;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = entry.r;
    final views = entry.views == null ? '' : _views(context, entry.views!);
    return Pressable(
      scale: 0.98,
      semanticLabel: r.title,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Thumb(
            id: r.id,
            width: 148,
            seconds: r.seconds,
            badge: badge,
            progress: progress,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                if (r.channel.isNotEmpty)
                  Row(
                    children: [
                      _Avatar(r.channel, size: 20),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          r.channel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                if (views.isNotEmpty)
                  Text(
                    views,
                    style: context.text.bodySmall!.copyWith(color: c.textMuted),
                  ),
              ],
            ),
          ),
          PopupMenuButton<int>(
            icon: Icon(Icons.more_vert_rounded, color: c.textSoft),
            onSelected: (v) {
              switch (v) {
                case 0:
                  _downloadOptions(context, r);
                case 1:
                  _playAudio(context, r);
                case 2:
                  context.services.bridge.shareText(r.url);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 0,
                child: Text(_t(context, 'تنزيل إلى الرف', 'Save to the shelf')),
              ),
              PopupMenuItem(
                value: 1,
                child: Text(_t(context, 'الصوت فقط', 'Audio only')),
              ),
              PopupMenuItem(
                value: 2,
                child: Text(_t(context, 'مشاركة', 'Share')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---- Player -----------------------------------------------------------

/// Opens the watch player on [r]. [queue] feeds «التالي».
Future<void> openWatch(
  BuildContext context,
  ListenResult r, {
  WatchEntry? entry,
  List<ListenResult> queue = const [],
  String? queueTitle,
  Duration? at,
  bool replace = false,
  WatchHandoff? resume,
}) {
  unawaited(context.services.player.pause());
  // One video at a time: a new one closes the mini player.
  if (resume == null) WatchMini.instance.close();
  final route = PageRouteBuilder<void>(
    // See-through, so dragging the video down shows the app under it.
    opaque: false,
    transitionDuration: context.motion(Tok.medium),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (_, _, _) => WatchPlayerScreen(
      result: r,
      entry: entry,
      queue: queue,
      queueTitle: queueTitle,
      startAt: at,
      resume: resume,
    ),
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: Tok.enter)),
        child: child,
      ),
    ),
  );
  final nav = Navigator.of(context);
  return replace ? nav.pushReplacement(route) : nav.push(route);
}

/// Board WatchPlayer: the video on top, then what it is, the actions and
/// «التالي».
class WatchPlayerScreen extends StatefulWidget {
  const WatchPlayerScreen({
    super.key,
    required this.result,
    this.entry,
    this.queue = const [],
    this.queueTitle,
    this.startAt,
    this.resume,
  });
  final ListenResult result;
  final WatchEntry? entry;
  final List<ListenResult> queue;
  final String? queueTitle;
  final Duration? startAt;

  /// Coming back from the mini player: the same video, already playing.
  final WatchHandoff? resume;

  @override
  State<WatchPlayerScreen> createState() => _WatchPlayerScreenState();
}

class _WatchPlayerScreenState extends State<WatchPlayerScreen>
    with SingleTickerProviderStateMixin {
  late ListenResult r = widget.result;
  String? json;

  /// The video's channel page, from the page read (NewPipe or yt-dlp).
  String? get _channelUrl {
    final j = json;
    if (j == null) return null;
    if (identical(j, _channelOf)) return _channel;
    _channelOf = j;
    return _channel = _readChannel(j);
  }

  String? _channelOf;
  String? _channel;

  static String? _readChannel(String j) {
    try {
      final root = jsonDecode(j);
      if (root is! Map) return null;
      for (final k in const ['channel_url', 'uploader_url']) {
        final v = root[k];
        if (v is String && isListUrl(v)) return v;
      }
    } catch (_) {}
    return null;
  }

  List<WatchQuality> qualities = const [];

  /// null with [auto] = «تلقائي».
  WatchQuality? quality;
  bool auto = false;
  WatchSource? source;
  VideoPlayerController? video;
  bool failed = false;
  bool controls = true;
  Timer? _hide;
  Timer? _saveTimer;
  late List<ListenResult> upNext = [
    for (final q in widget.queue)
      if (q.id != widget.result.id) q,
  ];
  bool autoplay = true;
  bool _ended = false;
  late final WatchStore store;
  StreamSubscription<String>? _pipActions;
  bool? _pipPlaying;

  /// Set while the data-saver toast shows: why, the lowered height and the
  /// quality it would have been (null = تلقائي).
  ({SaverWhy why, int low, WatchQuality? normal})? _saver;
  int _normalHeight = 0;
  Timer? _toastTimer;

  Future<void> _restoreQuality() async {
    final s = _saver;
    if (s == null) return;
    _toastTimer?.cancel();
    setState(() => _saver = null);
    final pos = video?.value.position ?? Duration.zero;
    try {
      await _play(s.normal, pos);
    } catch (_) {}
  }

  bool _booted = false;

  // Starts here rather than in initState: it reads the app's services,
  // which is only allowed once the widget is in the tree.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_booted) return;
    _booted = true;
    store = WatchStore(context.services.settings);
    _pipActions = Pip.instance.actions.listen(_onPipAction);
    if (Platform.isAndroid || Platform.isIOS) {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
    final h = widget.resume;
    if (h != null) {
      r = h.r;
      json = h.json;
      qualities = h.qualities;
      quality = h.quality;
      auto = h.auto;
      source = h.source;
      video = h.video;
      upNext = h.upNext;
      autoplay = h.autoplay;
      h.video.addListener(_tick);
      _saveTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _remember(),
      );
      _armPip(force: true);
      _scheduleHide();
    } else {
      _load(widget.startAt ?? Duration.zero);
    }
  }

  bool _titleOpen = false;

  /// Repeat this video (George, 0.5.7). Kept on the controller, so the mini
  /// player and full screen loop too.
  bool get _looping => video?.value.isLooping ?? false;

  Future<void> _toggleLoop() async {
    final v = video;
    if (v == null) return;
    final on = !v.value.isLooping;
    await v.setLooping(on);
    _scheduleHide();
    if (!mounted) return;
    setState(() {});
    showSnack(
      context,
      on
          ? _t(context, 'سيُعاد الفيديو من أوله عند انتهائه', 'Repeat on')
          : _t(context, 'أُوقف التكرار', 'Repeat off'),
    );
  }

  Future<void> _pickSleep() async {
    final v = video;
    if (v == null) return;
    _hide?.cancel();
    final choice = await showSleepSheet(context);
    if (!mounted) return;
    _scheduleHide();
    if (choice == null) return;
    WatchSleep.instance.start(v, choice);
    setState(() {});
  }

  /// Handed to the mini player: dispose must leave the video alone.
  bool _handedOff = false;

  /// How far the page is dragged down (YouTube-style minimise), 0 to 1
  /// of [_travel]. The page follows the finger exactly; letting go springs
  /// it to the mini player or back, with the finger's speed carried on,
  /// and a new touch catches it mid-way (George, 0.5.7: «سلسة وذكية»).
  late final AnimationController _drag = AnimationController(vsync: this);

  /// How far the page moves to reach the mini player's place.
  double get _travel {
    final mq = MediaQuery.of(context);
    final phone = mq.size.width < 600;
    return (mq.size.height -
            mq.padding.top -
            mq.padding.bottom -
            (phone ? 96 : 16) -
            90)
        .clamp(200.0, 2000.0);
  }

  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 40, // about critical: no bounce past the end
  );

  void _onDragStart(DragStartDetails d) {
    // Catch it where it is, even while it is springing.
    _drag.stop();
    if (controls) setState(() => controls = false);
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (video == null || !(video!.value.isInitialized)) return;
    final dy = d.delta.dy;
    final t = _drag.value;
    // Up past the top resists.
    final step = dy / _travel * (t <= 0 && dy < 0 ? 0.0 : 1.0);
    _drag.value = (t + step).clamp(0.0, 1.0);
  }

  void _onDragEnd(DragEndDetails d) {
    final v = (d.primaryVelocity ?? 0) / _travel; // in t per second
    final t = _drag.value;
    // Where a flick would carry it: speed counts, not only distance.
    final landing = t + v * 0.22;
    if (landing > 0.42) {
      _minimize(velocity: v);
    } else {
      _drag.animateWith(SpringSimulation(_spring, t, 0, v));
    }
  }

  /// Shrinks to the mini player at the bottom; the video keeps playing
  /// while the rest of the app is used (George, 0.5.2).
  Future<void> _minimize({double velocity = 0}) async {
    if (_handedOff) return;
    final v0 = video;
    if (v0 != null &&
        v0.value.isInitialized &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (controls) setState(() => controls = false);
      await _drag
          .animateWith(
            SpringSimulation(_spring, _drag.value, 1, velocity.clamp(0.0, 8.0)),
          )
          .orCancel
          .catchError((_) {});
      if (!mounted || _drag.value < 0.98) return;
    }
    _minimizeNow();
  }

  void _minimizeNow() {
    if (_handedOff) return;
    final v = video;
    if (v == null || !v.value.isInitialized) {
      Navigator.of(context).maybePop();
      return;
    }
    _remember();
    v.removeListener(_tick);
    _handedOff = true;
    WatchMini.instance.show(
      context,
      WatchHandoff(
        r: r,
        entry: widget.entry,
        queueTitle: widget.queueTitle,
        json: json,
        qualities: qualities,
        quality: quality,
        auto: auto,
        source: source,
        video: v,
        upNext: upNext,
        autoplay: autoplay,
        maxHeight: _maxHeight,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _drag.dispose();
    _hide?.cancel();
    _saveTimer?.cancel();
    _pipActions?.cancel();
    _toastTimer?.cancel();
    unawaited(Pip.instance.disarm(this));
    if (_handedOff) {
      super.dispose();
      return;
    }
    // Closed for good: the sleep timer has nothing left to pause.
    WatchSleep.instance.cancel();
    _remember();
    final v = video;
    video = null;
    if (v != null) {
      v.removeListener(_tick);
      unawaited(v.pause().catchError((_) {}).whenComplete(v.dispose));
    }
    super.dispose();
  }

  int? get _maxHeight => qualities.isEmpty ? null : qualities.first.height;

  void _remember() {
    final v = video?.value;
    final pos = v != null && v.isInitialized
        ? v.position.inMilliseconds
        : (widget.startAt?.inMilliseconds ?? 0);
    store.save(WatchedVideo(r, positionMs: pos, maxHeight: _maxHeight));
    watchChanged.value++;
  }

  Future<void> _load(Duration at) async {
    final svc = _watch(context);
    try {
      final split = Platform.isAndroid;
      var j = await svc.info(r.url);
      var list = watchQualities(j, split: split);
      if (list.isEmpty) {
        j = await svc.fullInfo(r.url);
        list = watchQualities(j, split: split);
      }
      if (list.isEmpty) throw const FormatException('nothing to watch');
      if (!mounted) return;
      // A pasted link starts with no name.
      if (r.title.isEmpty) {
        try {
          final root = jsonDecode(j) as Map;
          r = ListenResult(
            id: r.id,
            title: '${root['title'] ?? ''}'.trim(),
            channel: '${root['channel'] ?? root['uploader'] ?? ''}'.trim(),
            url: r.url,
            seconds: (root['duration'] as num?)?.round(),
          );
        } catch (_) {}
      }
      if (upNext.isEmpty) upNext = parseRelated(j, except: r.id);
      json = j;
      qualities = list;
      final wanted = store.quality;
      final canAuto = list.where((q) => !q.muxed).length > 1;
      final normal = wanted == null && canAuto
          ? null
          : pickQuality(list, wanted);
      // Data saver: a weak connection or mobile data plays lower and says
      // so, with a button back to the normal quality.
      final saver = context.services.saver;
      final normalHeight = normal?.height ?? pickQuality(list, 1080).height;
      final cap = saver.cap(normalHeight);
      if (saver.active && cap != null && cap < normalHeight) {
        final low = pickQuality(list, cap);
        if (low.height < normalHeight) {
          _saver = (why: saver.why!, low: low.height, normal: normal);
          _normalHeight = normalHeight;
          await _play(low, at);
          _toastTimer = Timer(const Duration(seconds: 10), () {
            if (mounted) setState(() => _saver = null);
          });
          return;
        }
      }
      await _play(normal, at);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _play(WatchQuality? q, Duration at) async {
    final svc = _watch(context);
    WatchSource src;
    try {
      src = await svc.source(q, json!, all: qualities);
    } catch (_) {
      // No seek index: the best file with picture and sound.
      final muxed = qualities.where((x) => x.muxed).toList();
      if (muxed.isEmpty) rethrow;
      q = muxed.first;
      src = await svc.source(q, json!);
    }
    final next = VideoPlayerController.networkUrl(
      Uri.parse(src.url),
      httpHeaders: src.headers,
      formatHint: src.dash ? VideoFormat.dash : null,
    );
    await next.initialize();
    if (!mounted) {
      unawaited(next.dispose());
      return;
    }
    if (at > const Duration(seconds: 3)) await next.seekTo(at);
    final old = video;
    old?.removeListener(_tick);
    setState(() {
      video = next;
      source = src;
      quality = q;
      auto = q == null;
      failed = false;
      _ended = false;
    });
    next.addListener(_tick);
    await next.setLooping(_looping);
    WatchSleep.instance.follow(next);
    await next.play();
    if (old != null) {
      // From full screen, give it a moment to switch to the new one.
      final wait = _fullOpen ? const Duration(seconds: 1) : Duration.zero;
      unawaited(
        old
            .pause()
            .catchError((_) {})
            .then((_) => Future<void>.delayed(wait))
            .whenComplete(old.dispose),
      );
    }
    _saveTimer ??= Timer.periodic(
      const Duration(seconds: 10),
      (_) => _remember(),
    );
    _armPip(force: true);
    _scheduleHide();
  }

  /// Leaving the app moves the video into a small window (George).
  void _armPip({bool force = false}) {
    final v = video?.value;
    if (v == null || !v.isInitialized) return;
    if (!force && _pipPlaying == v.isPlaying) return;
    _pipPlaying = v.isPlaying;
    final size = v.size;
    unawaited(
      Pip.instance.arm(
        this,
        width: size.width > 0 ? size.width.round() : 16,
        height: size.height > 0 ? size.height.round() : 9,
        playing: v.isPlaying,
      ),
    );
  }

  void _onPipAction(String a) {
    final v = video;
    if (v == null || !mounted) return;
    switch (a) {
      case 'back':
        _skip(-10);
      case 'forward':
        _skip(10);
      case 'toggle':
        v.value.isPlaying ? v.pause() : v.play();
    }
  }

  void _tick() {
    final v = video?.value;
    if (v == null || !mounted) return;
    _armPip();
    if (!_ended && v.isCompleted) {
      _ended = true;
      // «حتى نهاية الفيديو»: stop here, no next video.
      if (WatchSleep.instance.atEnd && !v.isLooping) {
        WatchSleep.instance.cancel();
        setState(() {});
        return;
      }
      if (autoplay && upNext.isNotEmpty) {
        _next(upNext.first);
        return;
      }
    }
    setState(() {});
  }

  void _next(ListenResult n) {
    openWatch(
      context,
      n,
      queue: upNext,
      queueTitle: widget.queueTitle,
      replace: true,
    );
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted && (video?.value.isPlaying ?? false)) {
        setState(() => controls = false);
      }
    });
  }

  void _showControls() {
    if (!controls) setState(() => controls = true);
    _scheduleHide();
  }

  void _toggleControls() {
    setState(() => controls = !controls);
    if (controls) _scheduleHide();
  }

  Future<void> _skip(int s) async {
    final v = video;
    if (v == null) return;
    final d = v.value.duration;
    var t = v.value.position + Duration(seconds: s);
    if (t < Duration.zero) t = Duration.zero;
    if (d > Duration.zero && t > d) t = d;
    await v.seekTo(t);
    _scheduleHide();
  }

  String get _qualityLabel {
    if (auto) {
      final h = video?.value.size.height ?? 0;
      final a = _t(context, 'تلقائي', 'Auto');
      return h > 0 ? '$a · ${h.round()}p' : a;
    }
    return quality?.label ?? '';
  }

  Future<void> _pickQuality() async {
    final v = video;
    if (v == null || json == null) return;
    _hide?.cancel();
    final picked = await showQualitySheet(
      context,
      qualities,
      auto ? null : quality,
    );
    if (picked == null || !mounted) return;
    final (q, keep) = picked;
    _toastTimer?.cancel();
    if (_saver != null) setState(() => _saver = null);
    if (keep) {
      store.quality = q?.height;
      watchChanged.value++;
    }
    if (q == null ? auto : (!auto && q.height == quality?.height)) return;
    try {
      await _play(q, v.value.position);
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          _t(
            context,
            'تعذّر تشغيل هذه الدقة. جرّب دقة أخرى.',
            "Couldn't play this quality. Try another.",
          ),
        );
      }
    }
  }

  /// Full screen is the app's video player showing this same video, so it
  /// goes on from the same second without loading again, and it has the
  /// quality button too (George, 0.5.7).
  Future<void> _fullScreen() async {
    final v = video;
    final src = source;
    if (v == null || src == null) return;
    final item = r.toItem()
      ..extension = 'mp4'
      ..kind = MediaKind.video
      ..positionMs = v.value.position.inMilliseconds;
    v.removeListener(_tick);
    _fullOpen = true;
    final asAudio = await Navigator.of(context).push<bool>(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => VideoScreen(
          item: item,
          controller: v,
          streamUrl: src.url,
          headers: src.headers,
          dash: src.dash,
          quality: _qualityLabel,
          onQuality: _qualityFromFull,
        ),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
    _fullOpen = false;
    if (Platform.isAndroid) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
    final now = video;
    if (!mounted || now == null) return;
    now.removeListener(_tick);
    now.addListener(_tick);
    if (asAudio == true) {
      _audioOnly(at: now.value.position.inMilliseconds);
      return;
    }
    _armPip(force: true);
    setState(() {});
  }

  /// Full screen is showing [video]: a quality change there must not
  /// dispose the old one until full screen has switched to the new one.
  bool _fullOpen = false;

  Future<(VideoPlayerController, String)?> _qualityFromFull(Duration at) async {
    if (json == null) return null;
    final picked = await showQualitySheet(
      context,
      qualities,
      auto ? null : quality,
    );
    if (picked == null || !mounted) return null;
    final (q, keep) = picked;
    if (keep) {
      store.quality = q?.height;
      watchChanged.value++;
    }
    if (q == null ? auto : (!auto && q.height == quality?.height)) return null;
    try {
      await _play(q, at);
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          _t(
            context,
            'تعذّر تشغيل هذه الدقة. جرّب دقة أخرى.',
            "Couldn't play this quality. Try another.",
          ),
        );
      }
      return null;
    }
    final v = video;
    if (v == null || !mounted) return null;
    // Full screen listens to it from now on.
    v.removeListener(_tick);
    return (v, _qualityLabel);
  }

  void _audioOnly({int? at}) {
    final pos = at ?? video?.value.position.inMilliseconds ?? 0;
    unawaited(video?.pause());
    final nav = Navigator.of(context);
    final song = r.toItem()..positionMs = pos;
    unawaited(context.services.player.play(song, [song], resume: pos > 0));
    nav.pop();
    openPlayer(nav.context);
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry != null && widget.entry!.r.id == r.id
        ? widget.entry!
        : WatchEntry(r);
    final meta = _meta(context, entry, channel: false);
    return ValueListenableBuilder(
      valueListenable: Pip.instance.inPip,
      builder: (context, small, page) {
        final v = video;
        if (!small || v == null || !v.value.isInitialized) return page!;
        // The small window: only the picture.
        return ColoredBox(
          color: Colors.black,
          child: Center(
            child: AspectRatio(
              aspectRatio: v.value.aspectRatio,
              child: VideoPlayer(v),
            ),
          ),
        );
      },
      child: AnimatedBuilder(
        animation: _drag,
        // The page is built once; only the transform changes per frame.
        child: RepaintBoundary(child: _page(context, entry, meta)),
        builder: (context, page) {
          final t = _drag.value;
          if (t == 0) return page!;
          // The top edge stays under the finger; the page shrinks toward
          // the mini player's size and fades only at the very end, where
          // the mini player takes over.
          final scale = 1 - 0.68 * Curves.easeOut.transform(t);
          final fade = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
          return Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.translationValues(0, _travel * t, 0)
              ..scaleByDouble(scale, scale, 1, 1),
            child: Opacity(
              opacity: fade.clamp(0.0, 1.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32 * t),
                child: page,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _page(BuildContext context, WatchEntry entry, String meta) {
    final c = context.colors;
    final toast = _saver;
    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          _content(context, entry, meta),
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: AnimatedSwitcher(
                duration: context.motion(Tok.medium),
                child: toast == null
                    ? const SizedBox.shrink()
                    : DataSaverToast(
                        key: ValueKey(toast.low),
                        why: toast.why,
                        lowered: toast.low,
                        higher: _normalHeight,
                        onRestore: _restoreQuality,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, WatchEntry entry, String meta) {
    final c = context.colors;
    return Column(
      children: [
        ColoredBox(
          color: Colors.black,
          child: SafeArea(
            bottom: false,
            child: AspectRatio(aspectRatio: 16 / 9, child: _videoArea(context)),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            children: [
              // Title: two lines, a tap shows all of it.
              GestureDetector(
                onTap: () => setState(() => _titleOpen = !_titleOpen),
                child: AnimatedSize(
                  duration: context.motion(Tok.short),
                  alignment: AlignmentDirectional.topStart,
                  child: Text(
                    r.title.isEmpty ? '…' : r.title,
                    maxLines: _titleOpen ? null : 2,
                    overflow: _titleOpen ? null : TextOverflow.ellipsis,
                    style: context.text.titleMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // One quiet line: views · age, then the live mark.
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (meta.isNotEmpty)
                    Text(
                      meta,
                      style: context.text.bodySmall!.copyWith(
                        color: c.textMuted,
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _PulseDot(color: c.primaryStrong),
                        const SizedBox(width: 6),
                        Text(
                          _t(context, 'بثّ دون تنزيل', 'Streaming'),
                          style: context.text.labelSmall!.copyWith(
                            color: c.primaryStrong,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Quality, always in sight while watching (George, 0.5.7:
                  // «بدي اتحكم بدقته أثناء المشاهدة»), not only on the video.
                  if (video != null && video!.value.isInitialized)
                    Pressable(
                      semanticLabel: _t(context, 'الدقة', 'Quality'),
                      scale: 0.94,
                      onTap: _pickQuality,
                      child: Container(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          8,
                          2,
                          4,
                          2,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.divider),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 14,
                              color: c.textSoft,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _qualityLabel,
                              style: context.text.labelSmall!.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 18,
                              color: c.textSoft,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              // Channel.
              Row(
                children: [
                  _Avatar(r.channel, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      r.channel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall!.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  // The whole channel, one quality for all (0.5.7).
                  if (_channelUrl case final channel?)
                    TextButton.icon(
                      key: const ValueKey('watch.channelList'),
                      onPressed: () => downloadWholeList(context, channel),
                      icon: const Icon(
                        Icons.playlist_add_check_rounded,
                        size: 18,
                      ),
                      label: Text(
                        _t(context, 'فيديوهات القناة', 'Channel videos'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              // The app's own buttons, three across (George, 0.5.7).
              _ActionBar(
                items: [
                  (
                    Icons.download_rounded,
                    _t(context, 'تنزيل', 'Download'),
                    () => _downloadOptions(context, r),
                    true,
                  ),
                  (
                    Icons.headphones_rounded,
                    _t(context, 'الصوت فقط', 'Audio only'),
                    _audioOnly,
                    false,
                  ),
                  (
                    Icons.ios_share_rounded,
                    _t(context, 'مشاركة', 'Share'),
                    () => context.services.bridge.shareText(r.url),
                    false,
                  ),
                ],
              ),
              if (failed)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _t(
                      context,
                      'تعذّر تشغيل هذا الفيديو. حاول لاحقًا.',
                      "Couldn't play this video. Try later.",
                    ),
                    style: context.text.bodyMedium!.copyWith(color: c.error),
                  ),
                ),
              if (upNext.isNotEmpty) ...[
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.queueTitle != null
                            ? _t(
                                context,
                                'التالي من نتائج «${widget.queueTitle}»',
                                'Up next from “${widget.queueTitle}”',
                              )
                            : _t(context, 'التالي', 'Up next'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      _t(context, 'تشغيل تلقائي', 'Autoplay'),
                      style: context.text.bodySmall!.copyWith(
                        color: c.textSoft,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Switch(
                      value: autoplay,
                      onChanged: (v) => setState(() => autoplay = v),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final n in upNext.take(20))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Pressable(
                      scale: 0.98,
                      semanticLabel: n.title,
                      onTap: () => _next(n),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Thumb(
                            id: n.id,
                            width: 120,
                            seconds: n.seconds,
                            radius: 14,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleSmall!.copyWith(
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  n.channel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _videoArea(BuildContext context) {
    final c = context.colors;
    final v = video;
    final value = v?.value;
    const white = Colors.white;
    final ready = value != null && value.isInitialized;
    final dur = value?.duration ?? Duration.zero;
    final pos = value?.position ?? Duration.zero;
    var buffered = Duration.zero;
    for (final b in value?.buffered ?? const <DurationRange>[]) {
      if (b.start <= pos + const Duration(seconds: 1) && b.end > buffered) {
        buffered = b.end;
      }
    }
    String clock(Duration d) {
      final s = d.inSeconds;
      final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
      final mm = h > 0 ? m.toString().padLeft(2, '0') : '$m';
      return '${h > 0 ? '$h:' : ''}$mm:${sec.toString().padLeft(2, '0')}';
    }

    Widget glass(
      IconData icon,
      String tip,
      VoidCallback onTap, {
      double size = 44,
      bool on = false,
      String? badge,
    }) => Tooltip(
      message: tip,
      child: Pressable(
        semanticLabel: tip,
        scale: 0.88,
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Icon(icon, color: on ? c.primary : white, size: 24),
              if (badge != null)
                PositionedDirectional(
                  bottom: 2,
                  end: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 9,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return HoldToSpeed(
      controller: v,
      onTap: _toggleControls,
      onActivity: _showControls,
      child: GestureDetector(
        onVerticalDragStart: _onDragStart,
        onVerticalDragUpdate: _onDragUpdate,
        onVerticalDragEnd: _onDragEnd,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (ready)
              Center(
                child: AspectRatio(
                  aspectRatio: value.aspectRatio,
                  child: VideoPlayer(v!),
                ),
              )
            else ...[
              Opacity(
                opacity: 0.55,
                child: Image.network(
                  'https://i.ytimg.com/vi/${r.id}/hqdefault.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              if (!failed)
                Center(child: CircularProgressIndicator(color: c.primary)),
              if (failed)
                const Center(
                  child: Icon(Icons.error_rounded, color: white, size: 40),
                ),
            ],
            IgnorePointer(
              ignoring: !controls,
              child: AnimatedOpacity(
                opacity: controls || !ready ? 1 : 0,
                duration: context.motion(Tok.short),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x99000000),
                        Color(0x00000000),
                        Color(0x00000000),
                        Color(0xB3000000),
                      ],
                      stops: [0, 0.3, 0.6, 1],
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Minimise at the start; small window and quality at the end.
                      PositionedDirectional(
                        top: 6,
                        start: 8,
                        child: glass(
                          Icons.keyboard_arrow_down_rounded,
                          _t(context, 'تصغير', 'Minimise'),
                          _minimize,
                        ),
                      ),
                      PositionedDirectional(
                        top: 8,
                        end: 12,
                        child: Row(
                          children: [
                            if (ready) ...[
                              // Loop this video (George, 0.5.7).
                              glass(
                                Icons.repeat_one_rounded,
                                _looping
                                    ? _t(
                                        context,
                                        'إيقاف التكرار',
                                        'Stop repeat',
                                      )
                                    : _t(
                                        context,
                                        'تكرار الفيديو',
                                        'Repeat video',
                                      ),
                                _toggleLoop,
                                size: 40,
                                on: _looping,
                              ),
                              // Sleep timer (George, 0.5.7).
                              ValueListenableBuilder<int>(
                                valueListenable: WatchSleep.instance.changes,
                                builder: (context, _, _) => glass(
                                  WatchSleep.instance.until == null
                                      ? Icons.bedtime_outlined
                                      : Icons.bedtime_rounded,
                                  _t(context, 'مؤقّت النوم', 'Sleep timer'),
                                  _pickSleep,
                                  size: 40,
                                  on:
                                      WatchSleep.instance.until != null ||
                                      WatchSleep.instance.atEnd,
                                  badge: WatchSleep.instance.badge,
                                ),
                              ),
                            ],
                            if (Pip.available && ready) ...[
                              glass(
                                Icons.picture_in_picture_alt_rounded,
                                _t(context, 'نافذة مصغّرة', 'Small window'),
                                () => Pip.instance.enter(),
                                size: 40,
                              ),
                              const SizedBox(width: 2),
                            ],
                            const SizedBox(width: 4),
                            if (ready)
                              Pressable(
                                semanticLabel: _qualityLabel,
                                scale: 0.92,
                                onTap: _pickQuality,
                                child: Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0x80000000),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: const Color(0x33FFFFFF),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _qualityLabel,
                                        style: const TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: white,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: white,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (ready)
                        Center(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _CircleButton(
                                  icon: Icons.replay_10_rounded,
                                  size: 48,
                                  onTap: () => _skip(-10),
                                ),
                                const SizedBox(width: 28),
                                _CircleButton(
                                  icon: value.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 60,
                                  primary: true,
                                  onTap: () {
                                    value.isPlaying ? v!.pause() : v!.play();
                                    _scheduleHide();
                                  },
                                ),
                                const SizedBox(width: 28),
                                _CircleButton(
                                  icon: Icons.forward_10_rounded,
                                  size: 48,
                                  onTap: () => _skip(10),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (ready)
                        Positioned(
                          left: 14,
                          right: 6,
                          bottom: 0,
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '${clock(pos)} / ${clock(dur)}',
                                      style: const TextStyle(
                                        fontFamily: 'Cairo',
                                        fontSize: 13,
                                        color: white,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    glass(
                                      Icons.fullscreen_rounded,
                                      _t(context, 'ملء الشاشة', 'Full screen'),
                                      _fullScreen,
                                      size: 40,
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _SeekBar(
                                    position: pos,
                                    buffered: buffered,
                                    duration: dur,
                                    color: c.primary,
                                    onSeek: (d) {
                                      v!.seekTo(d);
                                      _scheduleHide();
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.size,
    required this.onTap,
    this.primary = false,
  });
  final IconData icon;
  final double size;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      semanticLabel: '',
      scale: 0.88,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: primary ? c.primary : const Color(0x59000000),
          boxShadow: primary
              ? [
                  BoxShadow(
                    color: c.primary.withValues(alpha: 0.45),
                    blurRadius: 22,
                  ),
                ]
              : null,
        ),
        child: Icon(
          icon,
          color: primary ? c.onPrimary : Colors.white,
          size: size * 0.5,
        ),
      ),
    );
  }
}

class _SeekBar extends StatelessWidget {
  const _SeekBar({
    required this.position,
    required this.buffered,
    required this.duration,
    required this.color,
    required this.onSeek,
  });
  final Duration position, buffered, duration;
  final Color color;
  final ValueChanged<Duration> onSeek;

  @override
  Widget build(BuildContext context) {
    final total = duration.inMilliseconds;
    double frac(Duration d) =>
        total <= 0 ? 0 : (d.inMilliseconds / total).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, box) {
        void seekAt(double x) => onSeek(
          Duration(
            milliseconds: (total * (x / box.maxWidth).clamp(0.0, 1.0)).round(),
          ),
        );
        Widget bar(double w, Color c) => FractionallySizedBox(
          widthFactor: w,
          child: Container(
            height: 4,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => seekAt(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
          child: SizedBox(
            height: 26,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                bar(1, const Color(0x40FFFFFF)),
                bar(frac(buffered), const Color(0x80FFFFFF)),
                bar(frac(position), color),
                Positioned(
                  left: (box.maxWidth * frac(position) - 8).clamp(
                    0.0,
                    box.maxWidth - 16,
                  ),
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.5),
                          blurRadius: 8,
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
    );
  }
}

/// The actions under the video with the app's own buttons (George, 0.5.7:
/// «الأزرار خليها متل باقي التطبيق»): the first is the filled green pill,
/// the others outlined pills, side by side in equal widths.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.items});
  final List<(IconData, String, VoidCallback, bool)> items;

  @override
  Widget build(BuildContext context) {
    const pad = EdgeInsets.symmetric(horizontal: 10);
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Builder(
              builder: (context) {
                final (icon, label, onTap, main) = items[i];
                // One line always (George, 0.5.7): the words shrink a
                // little on a narrow phone or with large text, never wrap.
                final content = Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 19),
                    const SizedBox(width: 6),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          textScaler: TextScaler.linear(
                            MediaQuery.textScalerOf(context)
                                .scale(1)
                                .clamp(1.0, 1.15),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
                return main
                    ? FilledButton(
                        style: FilledButton.styleFrom(
                          padding: pad,
                          minimumSize: const Size(0, 44),
                          textStyle: context.text.labelLarge!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: onTap,
                        child: content,
                      )
                    : OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: pad,
                          minimumSize: const Size(0, 44),
                        ),
                        onPressed: onTap,
                        child: content,
                      );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});
  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      a.stop();
    } else if (!a.isAnimating) {
      a.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.35, end: 1.0).animate(a),
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    ),
  );
}

// ---- Quality sheet ----------------------------------------------------

/// Board WatchQuality. Returns the choice (a null quality = «تلقائي») and
/// whether to keep it for the next videos.
Future<(WatchQuality?, bool)?> showQualitySheet(
  BuildContext context,
  List<WatchQuality> list,
  WatchQuality? now,
) => showModalBottomSheet<(WatchQuality?, bool)>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => _QualitySheet(list: list, now: now),
);

class _QualitySheet extends StatefulWidget {
  const _QualitySheet({required this.list, required this.now});
  final List<WatchQuality> list;
  final WatchQuality? now;

  @override
  State<_QualitySheet> createState() => _QualitySheetState();
}

class _QualitySheetState extends State<_QualitySheet> {
  bool keep = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = context.fmt;
    final top = widget.list.first;
    final canAuto = widget.list.where((q) => !q.muxed).length > 1;
    Widget row({
      required bool selected,
      required Widget title,
      required String sub,
      required VoidCallback onTap,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Pressable(
        semanticLabel: sub,
        scale: 0.98,
        onTap: onTap,
        child: AnimatedContainer(
          duration: context.motion(Tok.short),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? c.primary.withValues(alpha: 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? c.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    if (sub.isNotEmpty)
                      Text(
                        sub,
                        style: context.text.bodySmall!.copyWith(
                          color: c.textSoft,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? c.primary : Colors.transparent,
                  border: selected
                      ? null
                      : Border.all(color: c.fieldBorder, width: 2),
                ),
                child: selected
                    ? Icon(Icons.check_rounded, size: 18, color: c.onPrimary)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );

    String perHour(WatchQuality q) {
      final b = bytesPerHour(q);
      return b == null
          ? ''
          : _t(
              context,
              '≈ ${f.bytes(b)} في الساعة',
              '≈ ${f.bytes(b)} per hour',
            );
    }

    final label = context.text.titleMedium!.copyWith(
      fontWeight: FontWeight.w700,
    );
    final best = top.badge ?? top.label;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t(context, 'الدقة', 'Quality'),
                          style: context.text.headlineSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _t(
                            context,
                            'هذا الفيديو متوفر حتى $best · الأحجام تقريبية',
                            'Available up to $best · sizes are rough',
                          ),
                          style: context.text.bodySmall!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _RoundIcon(
                    icon: Icons.close_rounded,
                    tip: _t(context, 'إغلاق', 'Close'),
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (canAuto)
                    row(
                      selected: widget.now == null,
                      title: Row(
                        children: [
                          Text(_t(context, 'تلقائي', 'Auto'), style: label),
                          const SizedBox(width: 6),
                          Icon(Icons.wifi_rounded, size: 18, color: c.textSoft),
                        ],
                      ),
                      sub: _t(
                        context,
                        'تتغيّر تلقائيًا حسب سرعة الاتصال',
                        'Changes with the connection speed',
                      ),
                      onTap: () => Navigator.of(context).pop((null, keep)),
                    ),
                  for (final q in widget.list)
                    row(
                      selected: widget.now?.height == q.height,
                      title: Row(
                        children: [
                          Text(
                            q.label,
                            textDirection: TextDirection.ltr,
                            style: label,
                          ),
                          if (_badgeFor(q.height) case final b?) ...[
                            const SizedBox(width: 8),
                            _Badge(b, onDark: false),
                          ],
                          if (q.height == 1080) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: c.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _t(context, 'موصى بها', 'Recommended'),
                                style: context.text.labelSmall!.copyWith(
                                  color: c.primaryStrong,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          if (q.height <= 144) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.eco_rounded,
                              size: 18,
                              color: c.textSoft,
                            ),
                          ],
                        ],
                      ),
                      sub: [
                        if (q.height == top.height && top.height >= 1440)
                          _t(context, 'أعلى وضوح', 'Sharpest'),
                        if (q.height <= 144)
                          _t(context, 'توفير البيانات', 'Data saver'),
                        perHour(q),
                      ].where((x) => x.isNotEmpty).join(' · '),
                      onTap: () => Navigator.of(context).pop((q, keep)),
                    ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
              decoration: BoxDecoration(
                color: c.raised,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t(
                            context,
                            'اعتمادها للفيديوهات القادمة',
                            'Use for the next videos',
                          ),
                          style: context.text.titleSmall!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _t(
                            context,
                            'إن لم تتوفر، تُختار أقرب دقة إليها',
                            "If it isn't there, the nearest one plays",
                          ),
                          style: context.text.bodySmall!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: keep,
                    onChanged: (v) => setState(() => keep = v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Mini player (drag the video down) -------------------------------

/// What the player hands to the mini player and back: the playing video
/// and everything needed to show the full player again without reloading.
class WatchHandoff {
  WatchHandoff({
    required this.r,
    required this.entry,
    required this.queueTitle,
    required this.json,
    required this.qualities,
    required this.quality,
    required this.auto,
    required this.source,
    required this.video,
    required this.upNext,
    required this.autoplay,
    required this.maxHeight,
  });
  final ListenResult r;
  final WatchEntry? entry;
  final String? queueTitle;
  final String? json;
  final List<WatchQuality> qualities;
  final WatchQuality? quality;
  final bool auto;
  final WatchSource? source;
  final VideoPlayerController video;
  final List<ListenResult> upNext;
  final bool autoplay;
  final int? maxHeight;
}

/// The video docked at the bottom, above the bottom bar, while the rest of
/// the app is used (George: «متل يوتيوب … ويضل شغال تحت»). Tap to open the
/// player again, × or a sideways swipe to stop. It also arms picture in
/// picture, so leaving the app keeps it playing.
class WatchMini {
  WatchMini._();
  static final instance = WatchMini._();

  OverlayEntry? _entry;
  WatchHandoff? _h;
  NavigatorState? _nav;
  StreamSubscription<String>? _pipActions;
  VoidCallback? _stopAudioWatch;

  bool get showing => _entry != null;

  void show(BuildContext context, WatchHandoff h) {
    close();
    _h = h;
    _nav = Navigator.of(context);
    final overlay = Overlay.of(context, rootOverlay: true);
    // A song started elsewhere pauses the video: one sound at a time.
    final pc = context.services.player;
    void onAudio() {
      if (pc.player.playing && h.video.value.isPlaying) h.video.pause();
    }

    pc.addListener(onAudio);
    _stopAudioWatch = () => pc.removeListener(onAudio);
    _pipActions = Pip.instance.actions.listen((a) {
      final v = h.video;
      final pos = v.value.position;
      switch (a) {
        case 'back':
          v.seekTo(pos - const Duration(seconds: 10));
        case 'forward':
          v.seekTo(pos + const Duration(seconds: 10));
        case 'toggle':
          v.value.isPlaying ? v.pause() : v.play();
      }
    });
    _entry = OverlayEntry(builder: (_) => _MiniView(h: h));
    overlay.insert(_entry!);
    _arm();
    h.video.addListener(_arm);
  }

  bool? _armedPlaying;
  void _arm() {
    final h = _h;
    if (h == null) return;
    final v = h.video.value;
    if (_armedPlaying == v.isPlaying) return;
    _armedPlaying = v.isPlaying;
    unawaited(
      Pip.instance.arm(
        this,
        width: v.size.width > 0 ? v.size.width.round() : 16,
        height: v.size.height > 0 ? v.size.height.round() : 9,
        playing: v.isPlaying,
      ),
    );
  }

  void _detach() {
    _entry?.remove();
    _entry = null;
    _pipActions?.cancel();
    _pipActions = null;
    _stopAudioWatch?.call();
    _stopAudioWatch = null;
    _h?.video.removeListener(_arm);
    _armedPlaying = null;
    unawaited(Pip.instance.disarm(this));
  }

  /// Back to the full player, same video, no reload.
  void expand() {
    final h = _h;
    final nav = _nav;
    _detach();
    _h = null;
    if (h == null || nav == null || !nav.mounted) return;
    openWatch(
      nav.context,
      h.r,
      entry: h.entry,
      queue: h.upNext,
      queueTitle: h.queueTitle,
      resume: h,
    );
  }

  /// Stops the video and keeps where it got to for «متابعة المشاهدة».
  void close() {
    final h = _h;
    final nav = _nav;
    _detach();
    _h = null;
    if (h == null) return;
    final v = h.video;
    if (nav != null && nav.mounted) {
      WatchStore(nav.context.services.settings).save(
        WatchedVideo(
          h.r,
          positionMs: v.value.position.inMilliseconds,
          maxHeight: h.maxHeight,
        ),
      );
      watchChanged.value++;
    }
    WatchSleep.instance.cancel();
    unawaited(v.pause().catchError((_) {}).whenComplete(v.dispose));
  }
}

class _MiniView extends StatelessWidget {
  const _MiniView({required this.h});
  final WatchHandoff h;

  @override
  Widget build(BuildContext context) {
    final v = h.video;
    return ValueListenableBuilder(
      valueListenable: Pip.instance.inPip,
      builder: (context, small, _) {
        if (small) {
          // The small window outside the app: only the picture.
          return Positioned.fill(
            child: ColoredBox(
              color: Colors.black,
              child: Center(
                child: AspectRatio(
                  aspectRatio: v.value.aspectRatio,
                  child: VideoPlayer(v),
                ),
              ),
            ),
          );
        }
        final mq = MediaQuery.of(context);
        final phone = mq.size.width < 600;
        return Positioned(
          left: 12,
          right: 12,
          // Above the phone's bottom bar.
          bottom: mq.padding.bottom + (phone ? 96 : 16),
          child: Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              // Grows in where the page shrank to.
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                builder: (context, a, child) => Opacity(
                  opacity: a,
                  child: Transform.scale(scale: 0.92 + 0.08 * a, child: child),
                ),
                child: Dismissible(
                  key: ValueKey(v),
                  onDismissed: (_) => WatchMini.instance.close(),
                  child: _MiniCard(h: h),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({required this.h});
  final WatchHandoff h;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = h.video;
    return Material(
      color: Colors.transparent,
      child: Pressable(
        semanticLabel: h.r.title,
        scale: 0.98,
        onTap: WatchMini.instance.expand,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.primary.withValues(alpha: 0.22)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: ValueListenableBuilder(
            valueListenable: v,
            builder: (context, value, _) {
              final total = value.duration.inMilliseconds;
              final done = total <= 0
                  ? 0.0
                  : (value.position.inMilliseconds / total).clamp(0.0, 1.0);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 112,
                            height: 63,
                            child: ColoredBox(
                              color: Colors.black,
                              child: FittedBox(
                                fit: BoxFit.cover,
                                clipBehavior: Clip.hardEdge,
                                child: SizedBox(
                                  width: value.size.width > 0
                                      ? value.size.width
                                      : 16,
                                  height: value.size.height > 0
                                      ? value.size.height
                                      : 9,
                                  child: VideoPlayer(v),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                h.r.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.titleSmall!.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                h.r.channel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall!.copyWith(
                                  color: c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: value.isPlaying
                              ? _t(context, 'إيقاف مؤقت', 'Pause')
                              : _t(context, 'تشغيل', 'Play'),
                          onPressed: () =>
                              value.isPlaying ? v.pause() : v.play(),
                          icon: Icon(
                            value.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: c.textPrimary,
                          ),
                        ),
                        IconButton(
                          tooltip: _t(context, 'إغلاق', 'Close'),
                          onPressed: WatchMini.instance.close,
                          icon: Icon(Icons.close_rounded, color: c.textSoft),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 3,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: done,
                        child: ColoredBox(color: c.primary),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// «تنزيل إلى الرف» opens the usual download choices (picture qualities,
/// sound only, format) for this video, rather than saving at once in the
/// quality that is playing (George, 0.5.5).
Future<void> _downloadOptions(BuildContext context, ListenResult r) =>
    showAddSheet(context, r.url, choose: true);

// ---- Sleep timer ----------------------------------------------------------

/// Pauses the watched video after a while or at its end (George, 0.5.7:
/// «سليب تايمر»). One for the app, following the playing video into the
/// mini player and full screen, since they share it.
class WatchSleep {
  WatchSleep._();
  static final instance = WatchSleep._();

  /// When it pauses; null when off or set to the end of the video.
  DateTime? until;

  /// Bumped on every change and every half minute, for the button.
  final changes = ValueNotifier<int>(0);
  void _changed() => changes.value++;

  /// Set to pause at the end of the video rather than at a time.
  bool atEnd = false;

  VideoPlayerController? _video;
  Timer? _timer, _tick;

  /// Minutes left, for the small badge on the button.
  String? get badge {
    if (atEnd) return '⏹';
    final u = until;
    if (u == null) return null;
    final m = (u.difference(DateTime.now()).inSeconds / 60).ceil();
    return '${m < 1 ? 1 : m}';
  }

  /// [minutes] 0 means at the end of this video; negative turns it off.
  void start(VideoPlayerController v, int minutes) {
    cancel();
    if (minutes < 0) return;
    _video = v;
    if (minutes == 0) {
      atEnd = true;
      until = null;
      _changed();
      return;
    }
    final at = DateTime.now().add(Duration(minutes: minutes));
    until = at;
    _changed();
    _timer = Timer(Duration(minutes: minutes), _fire);
    // Refresh the minutes on the badge.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => _changed());
  }

  /// A new quality is a new controller: pause that one instead.
  void follow(VideoPlayerController v) {
    if (_timer != null || atEnd) _video = v;
  }

  void _fire() {
    final v = _video;
    cancel();
    if (v == null) return;
    unawaited(v.pause().catchError((_) {}));
  }

  void cancel() {
    _timer?.cancel();
    _tick?.cancel();
    _timer = null;
    _tick = null;
    _video = null;
    final was = atEnd || until != null;
    atEnd = false;
    until = null;
    if (was) _changed();
  }
}

/// The sleep timer choices: minutes, 0 for «حتى نهاية الفيديو», -1 to turn
/// it off.
Future<int?> showSleepSheet(BuildContext context) {
  final c = context.colors;
  final on = WatchSleep.instance.until != null || WatchSleep.instance.atEnd;
  Widget row(BuildContext ctx, String label, int value, {IconData? icon}) =>
      ListTile(
        leading: Icon(icon ?? Icons.timer_outlined, color: c.textSoft),
        title: Text(label),
        onTap: () => Navigator.of(ctx).pop(value),
      );
  return showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              _t(ctx, 'مؤقّت النوم', 'Sleep timer'),
              style: ctx.text.titleMedium!.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final m in const [15, 30, 45, 60])
            row(ctx, _t(ctx, 'بعد $m دقيقة', 'In $m minutes'), m),
          row(
            ctx,
            _t(ctx, 'حتى نهاية الفيديو', 'At the end of the video'),
            0,
            icon: Icons.stop_circle_outlined,
          ),
          if (on)
            row(
              ctx,
              _t(ctx, 'إيقاف المؤقّت', 'Turn off'),
              -1,
              icon: Icons.close_rounded,
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

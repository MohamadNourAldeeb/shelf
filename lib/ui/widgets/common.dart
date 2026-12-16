import 'dart:io';

import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../engine/cover_art.dart';

/// How far the phone bottom bar's centre button rises above the bar. That
/// band is see-through; the browser paints into it.
const kNavBarLift = 34.0;

/// Progress bar with round ends, RTL-aware fill, a tween between updates
/// and the moving sheen while running (§6.3, §6.4b).
class ShelfProgressBar extends StatefulWidget {
  const ShelfProgressBar({
    super.key,
    required this.value,
    this.color,
    this.height = 6,
    this.running = false,
  });

  /// null = indeterminate.
  final double? value;
  final Color? color;
  final double height;
  final bool running;

  @override
  State<ShelfProgressBar> createState() => _ShelfProgressBarState();
}

class _ShelfProgressBarState extends State<ShelfProgressBar>
    with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ShelfProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final animate =
        !context.reduceMotion && (widget.running || widget.value == null);
    if (animate && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!animate) {
      _loop.stop();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = widget.color ?? c.progress;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.height),
      child: SizedBox(
        height: widget.height,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.value ?? 0),
          duration: const Duration(milliseconds: 250),
          builder: (context, v, _) => AnimatedBuilder(
            animation: _loop,
            builder: (context, _) => CustomPaint(
              painter: _BarPainter(
                value: widget.value == null ? null : v,
                color: color,
                track: c.progressTrack == c.bg ? c.raised : c.progressTrack,
                phase: _loop.value,
                sheen: widget.running && !context.reduceMotion,
                rtl: rtl,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.value,
    required this.color,
    required this.track,
    required this.phase,
    required this.sheen,
    required this.rtl,
  });
  final double? value;
  final Color color, track;
  final double phase;
  final bool sheen, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = track,
    );
    Rect fill;
    if (value == null) {
      // 30% band sweeping start → end every 1.4 s.
      final w = size.width * 0.3;
      final x = (size.width + w) * phase - w;
      fill = Rect.fromLTWH(rtl ? size.width - x - w : x, 0, w, size.height);
    } else {
      final w = size.width * value!.clamp(0, 1);
      fill = rtl
          ? Rect.fromLTWH(size.width - w, 0, w, size.height)
          : Rect.fromLTWH(0, 0, w, size.height);
    }
    canvas.drawRRect(RRect.fromRectAndRadius(fill, r), Paint()..color = color);
    if (sheen && value != null && fill.width > 0) {
      final band = fill.width * 0.4;
      final pos = (fill.width + band) * phase - band;
      final x = rtl ? fill.right - pos - band : fill.left + pos;
      final rect = Rect.fromLTWH(x, 0, band, size.height);
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(fill, r));
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.55),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BarPainter o) =>
      o.value != value || o.phase != phase || o.color != color || o.rtl != rtl;
}

/// A saved cover picture, clipped; [fallback] when it cannot be read.
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.id,
    required this.radius,
    required this.fallback,
  });
  final int id;
  final double radius;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final path = Covers.pathFor(id);
    if (path == null || !Covers.has(id)) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.file(
        File(path),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// An item's picture: its saved cover, else the site's thumbnail while it
/// downloads, else [fallback] (George, 0.4.2: show thumbnails on Home).
class ItemPicture extends StatelessWidget {
  const ItemPicture({
    super.key,
    required this.item,
    required this.width,
    required this.height,
    required this.radius,
    required this.fallback,
  });
  final Item item;
  final double width;
  final double height;
  final double radius;
  final Widget fallback;

  /// Whether [item] has a picture to show instead of the fallback.
  static bool has(Item item) =>
      (item.id != null && Covers.has(item.id!)) ||
      (item.thumbUrl ?? '').startsWith('http');

  @override
  Widget build(BuildContext context) {
    final id = item.id;
    final Widget? picture = id != null && Covers.has(id)
        ? CoverImage(id: id, radius: radius, fallback: fallback)
        : (item.thumbUrl ?? '').startsWith('http')
        ? ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Image.network(
              item.thumbUrl!,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => fallback,
            ),
          )
        : null;
    if (picture == null) return fallback;
    return SizedBox(width: width, height: height, child: picture);
  }
}

/// The icon for a kind: note for audio, play for video, picture, file.
IconData kindIcon(MediaKind kind, {bool outlined = false}) => switch (kind) {
  MediaKind.audio => Icons.music_note_rounded,
  MediaKind.video =>
    outlined ? Icons.smart_display_outlined : Icons.movie_rounded,
  MediaKind.image => Icons.image_rounded,
  MediaKind.file => Icons.insert_drive_file_rounded,
};

/// Media tile: thumbnail placeholder coloured by host (§5.5).
class MediaTile extends StatelessWidget {
  const MediaTile({
    super.key,
    required this.kind,
    required this.host,
    this.size = 48,
    this.wide = false,
    this.missing = false,
    this.failed = false,
    this.badge,
    this.coverId,
  });

  final MediaKind kind;
  final String host;
  final double size;
  final bool wide;
  final bool missing;
  final bool failed;
  final String? badge;

  /// Item id: its saved cover replaces the coloured tile when there is one.
  final int? coverId;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = failed || missing ? c.error : c.avatarFor(host);
    final icon = missing
        ? Icons.broken_image_rounded
        : failed
        ? Icons.error_rounded
        : kindIcon(kind);
    final w = wide ? size * 16 / 9 : size;
    return Container(
      width: w,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: c.isDark ? 0.14 : 0.12),
        borderRadius: BorderRadius.circular(Tok.rTile),
      ),
      child: Stack(
        children: [
          if (!missing && !failed && coverId != null && Covers.has(coverId!))
            Positioned.fill(
              child: CoverImage(
                id: coverId!,
                radius: Tok.rTile,
                fallback: Center(
                  child: Icon(icon, size: size * 0.46, color: tint),
                ),
              ),
            )
          else
            Center(
              child: Icon(icon, size: size * 0.46, color: tint),
            ),
          if (badge != null)
            PositionedDirectional(
              start: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E1411).withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badge!,
                  textDirection: TextDirection.ltr,
                  style: context.text.labelSmall!.copyWith(color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A surface card with the row radius.
class ShelfCard extends StatelessWidget {
  const ShelfCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = Tok.rRow,
    this.color,
    this.onTap,
    this.onLongPress,
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: border ?? (c.isDark ? null : Border.all(color: c.divider)),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Round 44 dp header button (§6.3 top header).
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Material(
            color: c.raised.withValues(alpha: 0.7),
            shape: CircleBorder(side: BorderSide(color: c.divider)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox.square(
                dimension: 44,
                child: Icon(icon, size: 22, color: c.textSoft),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Section header: title + optional count / trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: context.text.titleSmall!.copyWith(
              color: context.colors.textSoft,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Centered empty state with an icon, two lines and an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: c.primaryTint,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: c.primaryStrong, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: context.text.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (body != null) ...[
            const SizedBox(height: 4),
            Text(
              body!,
              style: context.text.bodyMedium!.copyWith(color: c.textMuted),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}

/// The approved logo (design X15): "رفّ" built from books on a shelf.
class ShelfMark extends StatelessWidget {
  const ShelfMark({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/logo/mark.svg',
    width: size,
    height: size,
    semanticsLabel: 'رفّ',
  );
}

/// §6.5 failure: shakes 3× horizontally (±6, 300 ms) when [active] turns
/// true, with a haptic tap. Reduced motion: no movement.
class ShakeOnFail extends StatefulWidget {
  const ShakeOnFail({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<ShakeOnFail> createState() => _ShakeOnFailState();
}

class _ShakeOnFailState extends State<ShakeOnFail>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );

  @override
  void didUpdateWidget(ShakeOnFail old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      HapticFeedback.mediumImpact();
      if (!context.reduceMotion) _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) {
      final t = _c.value;
      final dx = math.sin(t * math.pi * 6) * 6 * (1 - t);
      return Transform.translate(offset: Offset(dx, 0), child: child);
    },
  );
}

/// Entrance motion from the design ("rise"): each row fades in, rises 18 dp
/// and scales 0.97 → 1 over 700 ms with the emphasized curve, 80 ms apart.
/// It plays every time a screen is opened (a new visit), not on rebuilds.
/// Reduced motion shows rows at once.
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    required this.group,
    required this.index,
    required this.child,
  });

  /// Rows of one screen share a group (e.g. 'home', 'library').
  final String group;
  final int index;
  final Widget child;

  static final _visit = <String, DateTime>{};
  static final _last = <String, DateTime>{};

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null) return;
    final now = DateTime.now();
    final last = StaggerIn._last[widget.group];
    // A pause of more than a second between new rows starts a new visit.
    if (last == null || now.difference(last) > const Duration(seconds: 1)) {
      StaggerIn._visit[widget.group] = now;
    }
    StaggerIn._last[widget.group] = now;
    final fresh =
        now.difference(StaggerIn._visit[widget.group]!) <
        const Duration(milliseconds: 400);
    if (!fresh || context.reduceMotion || widget.index >= 8) return;
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    Future<void>.delayed(Duration(milliseconds: 80 * widget.index), () {
      if (mounted) _c!.forward();
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return widget.child;
    return AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (context, child) {
        final t = Tok.enter.transform(c.value);
        return Opacity(
          opacity: Curves.easeOut.transform(c.value.clamp(0, 1)),
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - t)),
            child: Transform.scale(scale: 0.97 + 0.03 * t, child: child),
          ),
        );
      },
    );
  }
}

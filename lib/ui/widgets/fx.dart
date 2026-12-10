import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';

/// Small motion pieces from the approved design (rise, sheen, ring, nudge,
/// spin, press). All of them stop when the system asks for reduced motion.

/// A looping controller that respects reduced motion.
mixin _Loop<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController loop;
  Duration get period;

  @override
  void initState() {
    super.initState();
    loop = AnimationController(vsync: this, duration: period);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      loop.stop();
    } else if (!loop.isAnimating) {
      loop.repeat();
    }
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }
}

/// Progress bar with the green → teal gradient and a moving sheen while it
/// runs (design "sheen").
class GradientBar extends StatefulWidget {
  const GradientBar({
    super.key,
    required this.value,
    this.height = 8,
    this.running = true,
    this.colors,
  });
  final double? value;
  final double height;
  final bool running;
  final List<Color>? colors;

  @override
  State<GradientBar> createState() => _GradientBarState();
}

class _GradientBarState extends State<GradientBar>
    with SingleTickerProviderStateMixin, _Loop<GradientBar> {
  @override
  Duration get period => const Duration(milliseconds: 1800);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final colors = widget.colors ?? [c.secondary, c.progress];
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.height / 2),
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final v = widget.value;
            return Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: c.progressTrack)),
                if (v == null)
                  AnimatedBuilder(
                    animation: loop,
                    builder: (_, _) {
                      final x = (loop.value * 1.6 - 0.3) * w;
                      return Positioned(
                        left: rtl ? w - x - w * 0.3 : x,
                        width: w * 0.3,
                        top: 0,
                        bottom: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              widget.height / 2,
                            ),
                            gradient: LinearGradient(colors: colors),
                          ),
                        ),
                      );
                    },
                  )
                else
                  PositionedDirectional(
                    start: 0,
                    top: 0,
                    bottom: 0,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: v.clamp(0, 1)),
                      duration: const Duration(milliseconds: 250),
                      builder: (_, value, _) => Container(
                        width: w * value,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            widget.height / 2,
                          ),
                          // Fill grows from the reading start; the gradient
                          // ends in green at the leading edge.
                          gradient: LinearGradient(
                            begin: AlignmentDirectional.centerStart,
                            end: AlignmentDirectional.centerEnd,
                            colors: colors,
                          ),
                        ),
                        child: widget.running && !context.reduceMotion
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  widget.height / 2,
                                ),
                                child: AnimatedBuilder(
                                  animation: loop,
                                  builder: (_, _) => FractionalTranslation(
                                    translation: Offset(
                                      (rtl ? -1 : 1) * (loop.value * 1.4 - 0.4),
                                      0,
                                    ),
                                    child: FractionallySizedBox(
                                      widthFactor: 0.4,
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: const DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              Color(0x00FFFFFF),
                                              Color(0x8CFFFFFF),
                                              Color(0x00FFFFFF),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A soft ring that keeps pulsing out of a round button (design "ring" /
/// "halo").
class PulseRing extends StatefulWidget {
  const PulseRing({
    super.key,
    required this.child,
    this.color,
    this.spread = 14,
    this.period = const Duration(milliseconds: 2400),
    this.radius,
  });
  final Widget child;
  final Color? color;
  final double spread;
  final Duration period;

  /// Null = circle.
  final double? radius;

  @override
  State<PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<PulseRing>
    with SingleTickerProviderStateMixin, _Loop<PulseRing> {
  @override
  Duration get period => widget.period;

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.primary;
    return AnimatedBuilder(
      animation: loop,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeOut.transform(loop.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: widget.radius == null ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.radius == null
                ? null
                : BorderRadius.circular(widget.radius!),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.45 * (1 - t)),
                spreadRadius: widget.spread * t,
              ),
            ],
          ),
          child: child,
        );
      },
    );
  }
}

/// Gentle up-and-down hint (design "nudge").
class Nudge extends StatefulWidget {
  const Nudge({super.key, required this.child});
  final Widget child;

  @override
  State<Nudge> createState() => _NudgeState();
}

class _NudgeState extends State<Nudge>
    with SingleTickerProviderStateMixin, _Loop<Nudge> {
  @override
  Duration get period => const Duration(milliseconds: 1600);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: loop,
    child: widget.child,
    builder: (_, child) => Transform.translate(
      offset: Offset(0, -3 * math.sin(loop.value * math.pi)),
      child: child,
    ),
  );
}

/// Slow rotation (the player's record).
class Spin extends StatefulWidget {
  const Spin({
    super.key,
    required this.child,
    required this.running,
    this.period = const Duration(seconds: 18),
  });
  final Widget child;
  final bool running;
  final Duration period;

  @override
  State<Spin> createState() => _SpinState();
}

class _SpinState extends State<Spin> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  void _sync() {
    if (widget.running && !context.reduceMotion) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Spin old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: _c, child: widget.child);
}

/// Equalizer bars that bounce while audio plays.
class EqBars extends StatefulWidget {
  const EqBars({
    super.key,
    required this.playing,
    this.color,
    this.height = 22,
  });
  final bool playing;
  final Color? color;
  final double height;

  @override
  State<EqBars> createState() => _EqBarsState();
}

class _EqBarsState extends State<EqBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  void _sync() {
    if (widget.playing && !context.reduceMotion) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(EqBars old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.primary;
    const delays = [0.0, 0.2, 0.4, 0.1];
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final d in delays)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                width: 4,
                height:
                    widget.height *
                    (widget.playing
                        ? 0.3 +
                              0.7 *
                                  (0.5 -
                                      0.5 *
                                          math.cos(
                                            2 * math.pi * ((_c.value + d) % 1),
                                          ))
                        : 0.3),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Shrinks a little while pressed, so taps feel physical.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.scale = 0.94,
    this.semanticLabel,
  });
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          // Quick on the way down so the press is felt at once, softer back up.
          duration: context.motion(Duration(milliseconds: _down ? 60 : 140)),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Rounded-rect border drawn in dashes (the clipboard offer).
class DashedBorder extends StatelessWidget {
  const DashedBorder({
    super.key,
    required this.child,
    required this.color,
    this.radius = 999,
    this.dash = 5,
    this.gap = 4,
  });
  final Widget child;
  final Color color;
  final double radius, dash, gap;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _DashPainter(color, radius, dash, gap),
    child: child,
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.radius, this.dash, this.gap);
  final Color color;
  final double radius, dash, gap;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(radius, size.shortestSide / 2);
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(r),
        ).deflate(0.5),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => o.color != color;
}

/// Tinted gradient tile with a type icon, as in the design's thumbnails.
class GlowTile extends StatelessWidget {
  const GlowTile({
    super.key,
    required this.color,
    required this.icon,
    required this.width,
    required this.height,
    this.radius = 20,
    this.iconSize = 26,
    this.badge,
    this.strong = false,
  });
  final Color color;
  final IconData icon;
  final double width, height, radius, iconSize;
  final String? badge;

  /// Solid gradient (player art, mini player) instead of a soft tint.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final dark = context.colors.isDark;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: strong
              ? [color, Color.lerp(color, Colors.black, 0.25)!]
              : [
                  color.withValues(alpha: dark ? 0.28 : 0.22),
                  color.withValues(alpha: 0.06),
                ],
        ),
        border: strong
            ? null
            : Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Stack(
        children: [
          Center(
            child: Icon(
              icon,
              size: iconSize,
              color: strong ? const Color(0xFF1A1205) : color,
            ),
          ),
          if (badge != null)
            PositionedDirectional(
              start: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: const Color(0xBF080908),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 10,
                    height: 1.8,
                    color: Color(0xFFF2F5F3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Duration for entrance motion shared by sheets and pages.
const riseDuration = Duration(milliseconds: 700);
const riseCurve = Tok.enter;

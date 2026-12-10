import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The app background (§5.1, "not plain black"): a primary glow at the top
/// end, a secondary glow at the bottom start, and a dot grid.
///
/// This is a placeholder until George picks a background direction (A–D);
/// it is isolated here so swapping it changes one file.
class ShelfBackground extends StatefulWidget {
  const ShelfBackground({super.key, required this.child, this.breathe = false});

  final Widget child;

  /// Home's top glow slowly drifts and scales (§6.4b).
  final bool breathe;

  @override
  State<ShelfBackground> createState() => _ShelfBackgroundState();
}

class _ShelfBackgroundState extends State<ShelfBackground>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ShelfBackground old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.breathe && !context.reduceMotion) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ColoredBox(
      color: c.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _DotGrid(
                c.textPrimary.withValues(alpha: c.dotGrid),
                context.isExpanded ? 22 : 20,
              ),
            ),
          ),
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(
                painter: _Glows(
                  colors: c,
                  t: Curves.easeInOut.transform(_controller.value),
                  rtl: rtl,
                  wide: context.isExpanded,
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _DotGrid extends CustomPainter {
  _DotGrid(this.color, this.step);
  final Color color;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final points = <Offset>[];
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        points.add(Offset(x, y));
      }
    }
    canvas.drawRawPoints(
      PointMode.points,
      Float32List.fromList([
        for (final p in points) ...[p.dx, p.dy],
      ]),
      paint
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_DotGrid old) => old.color != color || old.step != step;
}

class _Glows extends CustomPainter {
  _Glows({
    required this.colors,
    required this.t,
    required this.rtl,
    required this.wide,
  });
  final ShelfColors colors;
  final double t;
  final bool rtl;
  final bool wide;

  @override
  void paint(Canvas canvas, Size size) {
    final w = wide ? 900.0 : 420.0;
    final h = wide ? 420.0 : 300.0;
    // Top end: right in LTR, left in RTL.
    final endX = rtl ? 0.0 : size.width;
    final drift = 18 * t;
    final scale = 1 + 0.12 * t;
    _glow(
      canvas,
      Offset(endX + (rtl ? drift : -drift), drift),
      Size(w * scale, h * scale),
      colors.primary,
      colors.glowPrimary,
    );
    final startX = rtl ? size.width : 0.0;
    _glow(
      canvas,
      Offset(startX, size.height),
      Size(w * 0.9, h),
      colors.secondary,
      colors.glowSecondary,
    );
  }

  void _glow(
    Canvas canvas,
    Offset center,
    Size size,
    Color color,
    double alpha,
  ) {
    final rect = Rect.fromCenter(
      center: center,
      width: size.width * 2,
      height: size.height * 2,
    );
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1, size.height / math.max(size.width, 1));
    canvas.translate(-center.dx, -center.dy);
    canvas.drawCircle(center, size.width, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Glows old) =>
      old.t != t || old.colors != colors || old.rtl != rtl || old.wide != wide;
}

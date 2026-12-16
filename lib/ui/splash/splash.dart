import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';

/// Launch animation: the app icon builds itself. The shelf slides out, the
/// books land on it one by one, the download arrow drops in, a light sheen
/// crosses the tile, then the name rises under it and the whole screen fades
/// into the app.
///
/// The app is built underneath from the first frame, so the splash costs no
/// start-up time: it only covers the screen for [SplashGate.total]. A tap
/// skips it. Under reduced motion it shows the finished mark and fades.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});
  final Widget child;

  /// Whole sequence, exit fade included.
  static const total = Duration(milliseconds: 1750);

  /// Off in widget tests, so taps reach the app from the first frame.
  static bool enabled = true;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: SplashGate.total)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed && mounted) {
            setState(() => _done = true);
          }
        });
  bool _done = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      // Finished mark, then the exit fade only.
      _c.value = _SplashTimeline.reducedStart;
    }
    _c.forward();
  }

  void _skip() {
    if (_done || _c.value >= _SplashTimeline.exitStart) return;
    // Jump to the exit fade from wherever we are.
    _c.value = math.max(_c.value, _SplashTimeline.exitStart);
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_done && SplashGate.enabled)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _skip,
            child: SplashView(animation: _c),
          ),
      ],
    );
  }
}

/// Key times of the sequence, as fractions of [SplashGate.total].
abstract final class _SplashTimeline {
  static const _ms = 1750.0;
  static double at(int ms) => ms / _ms;

  static final exitStart = at(1420);
  static final reducedStart = at(1100);
}

/// The splash picture for a given progress (0–1). Public so tests and
/// previews can render single frames.
class SplashView extends StatelessWidget {
  const SplashView({super.key, required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    final shortest = MediaQuery.sizeOf(context).shortestSide;
    final tile = (shortest * 0.36).clamp(116.0, 176.0);

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value * _SplashTimeline._ms;
        final exit = _seg(t, 1420, 1750, Curves.easeInCubic);
        final nameIn = _seg(t, 880, 1240, Tok.enter);
        final lineIn = _seg(t, 1000, 1360, Tok.enter);

        return Opacity(
          opacity: 1 - exit,
          child: Material(
            type: MaterialType.transparency,
            child: ColoredBox(
              color: c.bg,
              child: CustomPaint(
                painter: _Halo(
                  color: c.primary,
                  strength: c.isDark ? 0.22 : 0.38,
                  t: _seg(t, 60, 900, Curves.easeOutCubic),
                  tileSize: tile,
                ),
                child: Center(
                  child: Transform.scale(
                    scale: 1 + 0.06 * exit,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: tile,
                          child: CustomPaint(
                            painter: _MarkPainter(t: t, isDark: c.isDark),
                          ),
                        ),
                        SizedBox(height: tile * 0.2),
                        _Rise(
                          t: nameIn,
                          child: Text(
                            l.appName,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w700,
                              fontSize: tile * 0.27,
                              height: 1.1,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        _Rise(
                          t: lineIn,
                          child: Text(
                            l.onb1Title,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w500,
                              fontSize: 15,
                              height: 1.3,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                        // Keeps the tile visually centred above the text.
                        SizedBox(height: tile * 0.3),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Rise extends StatelessWidget {
  const _Rise({required this.t, required this.child});
  final double t;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: t,
    child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
  );
}

/// Progress of a segment [from, to] (ms) through [curve], clamped 0–1.
double _seg(double t, double from, double to, [Curve curve = Curves.linear]) {
  if (t <= from) return 0;
  if (t >= to) return 1;
  return curve.transform((t - from) / (to - from));
}

/// Like [_seg] but lets overshooting curves (easeOutBack) go past 1.
double _segRaw(double t, double from, double to, Curve curve) {
  if (t <= from) return 0;
  if (t >= to) return 1;
  return curve.transform((t - from) / (to - from));
}

/// Soft brand glow behind the tile.
class _Halo extends CustomPainter {
  _Halo({
    required this.color,
    required this.strength,
    required this.t,
    required this.tileSize,
  });
  final Color color;
  final double strength, t, tileSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    // Same centre as the tile: the column is centred, the tile sits above.
    final center = Offset(
      size.width / 2,
      size.height / 2 - tileSize * 0.5 + tileSize * 0.08,
    );
    final r = tileSize * (1.2 + 0.5 * t);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: strength * t),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
  }

  @override
  bool shouldRepaint(_Halo old) =>
      old.t != t || old.color != color || old.tileSize != tileSize;
}

/// The mark from assets/logo/mark.svg, drawn piece by piece in its own
/// 200×200 space so each piece can move.
class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.t, required this.isDark});

  /// Milliseconds into the sequence.
  final double t;
  final bool isDark;

  static const _ink = [Color(0xFFC4FFD3), Color(0xFF7CF599), Color(0xFF43CF71)];
  static const _inkStops = [0.0, 0.6, 1.0];
  static const _frame = [Color(0xFF4FD97A), Color(0xFF2FB59C)];
  static const _outline = Color(0xFF070907);
  static const _green = Color(0xFF7CF599);
  static const _teal = Color(0xFF5AE0C8);

  Paint _inkFill(Rect r) => Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: _ink,
      stops: _inkStops,
    ).createShader(r);

  Paint _frameFill(Rect r) => Paint()
    ..shader = const LinearGradient(
      begin: Alignment.centerRight,
      end: Alignment.centerLeft,
      colors: _frame,
    ).createShader(r);

  final _stroke = Paint()
    ..color = _outline
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;

  void _line(
    Canvas c,
    double x1,
    double y1,
    double x2,
    double y2, [
    double opacity = 1,
  ]) {
    c.drawLine(
      Offset(x1, y1),
      Offset(x2, y2),
      opacity == 1
          ? _stroke
          : (Paint()
              ..color = _outline.withValues(alpha: opacity)
              ..strokeWidth = 2.2
              ..strokeCap = StrokeCap.round),
    );
  }

  void _book(Canvas c, RRect r, Paint fill) {
    c.drawRRect(r, fill);
    c.drawRRect(r, _stroke);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 200;

    // ── Tile ──
    final tileIn = _segRaw(t, 0, 420, Curves.easeOutBack);
    final tileFade = _seg(t, 0, 220);
    if (tileFade <= 0) return;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(0.84 + 0.16 * tileIn);
    canvas.translate(-size.width / 2, -size.height / 2);
    canvas.scale(s);

    final tile = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 200, 200),
      const Radius.circular(46),
    );

    canvas.saveLayer(
      const Rect.fromLTWH(-40, -40, 280, 280),
      Paint()..color = Color.fromRGBO(0, 0, 0, tileFade),
    );

    // Shadow under the tile (light mode needs it to lift off the page).
    canvas.drawRRect(
      tile.shift(const Offset(0, 10)),
      Paint()
        ..color = (isDark ? _green : const Color(0xFF0E3A1E)).withValues(
          alpha: isDark ? 0.10 : 0.22,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    canvas.drawRRect(
      tile,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment.topCenter,
          radius: 1.2,
          colors: [Color(0xFF17301F), Color(0xFF0D1A11), Color(0xFF070907)],
          stops: [0, 0.55, 1],
        ).createShader(tile.outerRect),
    );

    canvas.save();
    canvas.clipRRect(tile);

    // Floor glow under the shelf.
    final floor = _seg(t, 760, 1200, Curves.easeOut);
    if (floor > 0) {
      const r = Rect.fromLTWH(28, 144, 144, 28);
      canvas.drawOval(
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              _green.withValues(alpha: 0.35 * floor),
              _green.withValues(alpha: 0),
            ],
          ).createShader(r),
      );
    }

    // ── Books (drawn before the shelf so the plank covers their feet) ──

    // Thin upright book: grows up from the shelf.
    final upright = _segRaw(t, 380, 680, Curves.easeOutBack);
    if (upright > 0) {
      canvas.save();
      canvas.translate(0, 146);
      canvas.scale(1, upright);
      canvas.translate(0, -146);
      const r = Rect.fromLTWH(30, 104, 17, 42);
      _book(
        canvas,
        RRect.fromRectAndRadius(r, const Radius.circular(3.5)),
        _frameFill(r),
      );
      _line(canvas, 33.5, 112, 43.5, 112);
      _line(canvas, 33.5, 138, 43.5, 138);
      canvas.restore();
    }

    // Flat book: slides in from the start side and settles.
    final flat = _seg(t, 430, 760, Tok.enter);
    if (flat > 0) {
      canvas.save();
      canvas.translate(-60 * (1 - flat), 0);
      const r = Rect.fromLTWH(49, 122, 97, 24);
      _book(
        canvas,
        RRect.fromRectAndRadius(r, const Radius.circular(4)),
        _inkFill(r),
      );
      _line(canvas, 60, 126, 60, 142);
      _line(canvas, 135, 126, 135, 142);
      _line(canvas, 76, 134, 118, 134, 0.55);
      canvas.restore();
    }

    // Book with the rounded top (the head of ف): drops onto the flat one.
    final head = _segRaw(t, 540, 880, Curves.easeOutBack);
    if (head > 0) {
      canvas.save();
      canvas.translate(0, -70 * (1 - head));
      const r = Rect.fromLTWH(106, 82, 34, 38);
      final rr = RRect.fromRectAndCorners(
        r,
        topLeft: const Radius.circular(14),
        topRight: const Radius.circular(14),
      );
      _book(canvas, rr, _inkFill(r));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(115, 94, 16, 12),
          const Radius.circular(3),
        ),
        Paint()..color = _outline.withValues(alpha: 0.75),
      );
      canvas.restore();
    }

    // Leaning book (ر): stands up, then tips over to rest at 20°.
    final stand = _seg(t, 600, 760, Curves.easeOutCubic);
    final tip = _segRaw(t, 720, 1040, Curves.easeOutBack);
    if (stand > 0) {
      canvas.save();
      canvas.translate(153, 146);
      canvas.rotate(20 * math.pi / 180 * tip);
      canvas.scale(1, stand);
      canvas.translate(-153, -146);
      const r = Rect.fromLTWH(153, 92, 19, 54);
      _book(
        canvas,
        RRect.fromRectAndRadius(r, const Radius.circular(3.5)),
        _inkFill(r),
      );
      _line(canvas, 156.5, 100, 168.5, 100);
      _line(canvas, 156.5, 138, 168.5, 138);
      canvas.restore();
    }

    // ── Shelf: grows out from the centre ──
    final plank = _seg(t, 200, 520, Tok.enter);
    if (plank > 0) {
      canvas.save();
      canvas.translate(100, 0);
      canvas.scale(plank, 1);
      canvas.translate(-100, 0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(22, 146, 158, 5),
          const Radius.circular(2.5),
        ),
        Paint()..color = _ink.first,
      );
      const band = Rect.fromLTWH(24, 150, 154, 9);
      canvas.drawRRect(
        RRect.fromRectAndRadius(band, const Radius.circular(3)),
        _frameFill(band),
      );
      canvas.restore();
    }
    final feet = _seg(t, 440, 620, Curves.easeOut);
    if (feet > 0) {
      canvas.save();
      canvas.translate(0, -8 * (1 - feet));
      final p = Path()
        ..moveTo(48, 159)
        ..lineTo(54, 159)
        ..lineTo(48, 171)
        ..close()
        ..moveTo(154, 159)
        ..lineTo(148, 159)
        ..lineTo(154, 171)
        ..close();
      canvas.drawPath(
        p,
        Paint()..color = _frame.last.withValues(alpha: 0.9 * feet),
      );
      canvas.restore();
    }

    // ── Download arrow: drops in with a small bounce ──
    final arrow = _segRaw(t, 840, 1140, Curves.easeOutBack);
    if (arrow > 0) {
      canvas.save();
      canvas.translate(0, -34 * (1 - arrow));
      final p = Path()
        ..moveTo(123, 46)
        ..lineTo(123, 74)
        ..moveTo(112, 63)
        ..lineTo(123, 75)
        ..lineTo(134, 63);
      canvas.drawPath(
        p,
        Paint()
          ..color = _green.withValues(alpha: _seg(t, 840, 960))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
    }

    // ── Wave (the shadda): draws itself left to right ──
    final wave = _seg(t, 960, 1220, Curves.easeInOutCubic);
    if (wave > 0) {
      final full = Path()
        ..moveTo(109, 22)
        ..quadraticBezierTo(114, 32, 119, 22)
        ..quadraticBezierTo(124, 32, 129, 22);
      final metric = full.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * wave),
        Paint()
          ..color = _teal
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // ── Sheen: one diagonal light pass across the tile ──
    final sheen = _seg(t, 1080, 1460, Curves.easeInOutSine);
    if (sheen > 0 && sheen < 1) {
      final x = -120 + 440 * sheen;
      canvas.save();
      canvas.translate(x, 0);
      canvas.rotate(-0.42);
      const band = Rect.fromLTWH(-40, -120, 80, 480);
      canvas.drawRect(
        band,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.16),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(band),
      );
      canvas.restore();
    }

    canvas.restore(); // clip

    // Hairline edge, brightening once the mark is complete.
    final edge = 0.16 + 0.22 * _seg(t, 1100, 1300) * (1 - _seg(t, 1300, 1500));
    canvas.drawRRect(
      tile.deflate(0.5),
      Paint()
        ..color = _green.withValues(alpha: edge)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    canvas.restore(); // layer
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.t != t || old.isDark != isDark;
}

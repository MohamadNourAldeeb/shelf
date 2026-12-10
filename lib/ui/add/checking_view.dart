import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/fx.dart';

/// Shown while a link is being read (it can take a while for sites): a
/// living orbit around the link, the steps ticking off, and a tip that
/// changes every few seconds, so waiting never looks frozen.
class CheckingView extends StatefulWidget {
  const CheckingView({super.key, required this.header});
  final Widget header;

  @override
  State<CheckingView> createState() => _CheckingViewState();
}

class _CheckingViewState extends State<CheckingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  final _started = DateTime.now();
  Timer? _tick;
  int _step = 0;
  int _tip = 0;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final t = DateTime.now().difference(_started).inMilliseconds;
      final step = t < 1200
          ? 0
          : t < 3500
          ? 1
          : t < 9000
          ? 2
          : 3;
      final tip = t ~/ 4000;
      if (step != _step || tip != _tip) {
        setState(() {
          _step = step;
          _tip = tip;
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _orbit.stop();
    } else if (!_orbit.isAnimating) {
      _orbit.repeat();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    final steps = [l.checkStep1, l.checkStep2, l.checkStep3, l.checkStep4];
    final tips = [l.checkTip1, l.checkTip2, l.checkTip3, l.checkTip4];
    final shown =
        math.min(_step, 2) + 1; // the 4th line replaces the 3rd's text
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.header,
        const SizedBox(height: 20),
        Center(
          child: SizedBox.square(
            dimension: 132,
            child: AnimatedBuilder(
              animation: _orbit,
              builder: (context, child) => CustomPaint(
                painter: _OrbitPainter(
                  _orbit.value,
                  c.primary,
                  c.secondary,
                  c.divider,
                ),
                child: child,
              ),
              child: Center(
                child: PulseRing(
                  spread: 10,
                  period: const Duration(milliseconds: 1600),
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment(-0.4, -1),
                        end: Alignment(0.4, 1),
                        colors: [Color(0xFF9BFBB2), Color(0xFF4FD97A)],
                      ),
                    ),
                    child: Icon(
                      Icons.link_rounded,
                      color: c.onPrimary,
                      size: 28,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < shown; i++)
          TweenAnimationBuilder<double>(
            key: ValueKey('step$i'),
            tween: Tween(begin: 0, end: 1),
            duration: context.motion(const Duration(milliseconds: 450)),
            curve: Tok.enter,
            builder: (_, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, 10 * (1 - t)),
                child: child,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  AnimatedSwitcher(
                    duration: context.motion(Tok.medium),
                    transitionBuilder: (child, a) => ScaleTransition(
                      scale: CurvedAnimation(
                        parent: a,
                        curve: Curves.easeOutBack,
                      ),
                      child: child,
                    ),
                    child: i < _step && i < 2
                        ? Icon(
                            Icons.check_circle_rounded,
                            key: const ValueKey('done'),
                            size: 20,
                            color: c.primaryStrong,
                          )
                        : SizedBox.square(
                            key: const ValueKey('busy'),
                            dimension: 20,
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.secondary,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: context.motion(Tok.medium),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: AlignmentDirectional.centerStart,
                        children: [...previous, ?current],
                      ),
                      child: Text(
                        i == 2 && _step == 3 ? steps[3] : steps[i],
                        key: ValueKey(i == 2 && _step == 3),
                        style: context.text.bodyMedium!.copyWith(
                          color: i < _step && i < 2
                              ? c.textMuted
                              : c.textPrimary,
                          fontWeight: i < _step && i < 2
                              ? FontWeight.w400
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        const GradientBar(value: null, height: 4),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: c.primaryTint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 18,
                color: c.primaryStrong,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AnimatedSwitcher(
                  duration: context.motion(const Duration(milliseconds: 500)),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.4),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [...previous, ?current],
                  ),
                  child: Text(
                    tips[_tip % tips.length],
                    key: ValueKey(_tip),
                    style: context.text.bodySmall!.copyWith(color: c.textSoft),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.t, this.a, this.b, this.ring);
  final double t;
  final Color a, b, ring;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 6;
    final track = Paint()
      ..color = ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(center, r, track);
    canvas.drawCircle(center, r * 0.72, track);
    // A comet on the outer ring.
    final angle = t * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      angle - 1.6,
      1.6,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: 1.6,
          colors: [a.withValues(alpha: 0), a],
          transform: GradientRotation(angle - 1.6),
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    canvas.drawCircle(
      center + Offset(math.cos(angle), math.sin(angle)) * r,
      5,
      Paint()..color = a,
    );
    // Two smaller dots the other way round on the inner ring.
    for (final phase in [0.0, math.pi]) {
      final x = -t * 2 * math.pi * 1.5 + phase;
      canvas.drawCircle(
        center + Offset(math.cos(x), math.sin(x)) * r * 0.72,
        3.5,
        Paint()..color = b,
      );
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter o) => o.t != t;
}

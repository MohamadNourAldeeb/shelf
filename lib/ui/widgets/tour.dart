import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';

/// First-run tours (George, 0.4.1): the first time a screen opens, a short
/// spotlight walk through what is on it. Each screen's tour shows once;
/// Settings can show them all again.

/// Marks a widget a tour can point at.
class TourAnchor extends StatefulWidget {
  const TourAnchor({super.key, required this.id, required this.child});
  final String id;
  final Widget child;

  @override
  State<TourAnchor> createState() => _TourAnchorState();
}

class _TourAnchorState extends State<TourAnchor> {
  final _key = GlobalKey();

  @override
  void initState() {
    super.initState();
    Tour._anchors[widget.id] = _key;
  }

  @override
  void didUpdateWidget(TourAnchor old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      if (Tour._anchors[old.id] == _key) Tour._anchors.remove(old.id);
      Tour._anchors[widget.id] = _key;
    }
  }

  @override
  void dispose() {
    if (Tour._anchors[widget.id] == _key) Tour._anchors.remove(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: _key, child: widget.child);
}

/// One stop of a tour. Without [anchor] (or when it isn't on screen) the
/// card sits in the middle with nothing lit.
class TourStep {
  const TourStep({
    this.anchor,
    required this.icon,
    required this.title,
    required this.body,
  });
  final String? anchor;
  final IconData icon;
  final String title;
  final String body;
}

class Tour {
  Tour._();

  static final Map<String, GlobalKey> _anchors = {};

  /// Off in widget tests, so taps reach the screens.
  static bool enabled = true;

  static OverlayEntry? _entry;
  static bool get showing => _entry != null;

  /// Shows [steps] once for [id], after the screen has settled.
  static void showOnce(
    BuildContext context,
    String id,
    List<TourStep> Function(S l) steps, {
    Duration delay = const Duration(milliseconds: 650),
  }) {
    if (!enabled) return;
    final settings = context.services.settings;
    if (settings.tourSeen(id)) return;
    Timer(delay, () {
      if (!context.mounted || showing || settings.tourSeen(id)) return;
      // Another page may have taken over during the wait.
      if (ModalRoute.of(context)?.isCurrent == false) return;
      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      if (overlay == null) return;
      settings.markTourSeen(id);
      final list = steps(S.of(context));
      late final OverlayEntry entry;
      entry = OverlayEntry(
        builder: (_) => _TourView(
          steps: list,
          onDone: () {
            entry.remove();
            _entry = null;
          },
        ),
      );
      _entry = entry;
      overlay.insert(entry);
    });
  }

  static Rect? _rectOf(String? id) {
    if (id == null) return null;
    final ctx = _anchors[id]?.currentContext;
    final box = ctx?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final r = box.localToGlobal(Offset.zero) & box.size;
    return r.isEmpty ? null : r;
  }
}

class _TourView extends StatefulWidget {
  const _TourView({required this.steps, required this.onDone});
  final List<TourStep> steps;
  final VoidCallback onDone;

  @override
  State<_TourView> createState() => _TourViewState();
}

class _TourViewState extends State<_TourView>
    with SingleTickerProviderStateMixin {
  int i = 0;
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..forward();

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    await _in.reverse();
    widget.onDone();
  }

  void _next() {
    if (i >= widget.steps.length - 1) {
      _close();
    } else {
      setState(() => i++);
    }
  }

  void _back() {
    if (i > 0) setState(() => i--);
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[i];
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final lit = Tour._rectOf(step.anchor)?.inflate(6);
    final hole = lit?.intersect(Offset.zero & size);
    final slow = context.reduceMotion ? Duration.zero : Tok.medium;

    // The card goes under the light if there is room, else above it.
    const cardWidth = 340.0;
    final w = (size.width - 32).clamp(0.0, cardWidth);
    double? top, bottom;
    if (hole == null) {
      top = null;
    } else if (hole.center.dy < size.height * 0.55) {
      top = hole.bottom + 14;
    } else {
      bottom = size.height - hole.top + 14;
    }
    final left = hole == null
        ? (size.width - w) / 2
        : (hole.center.dx - w / 2).clamp(16.0, size.width - w - 16);

    final card = _Card(
      step: step,
      index: i,
      count: widget.steps.length,
      onNext: _next,
      onBack: i > 0 ? _back : null,
      onSkip: _close,
    );

    return FadeTransition(
      opacity: _in,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _next,
                child: TweenAnimationBuilder<Rect?>(
                  tween: RectTween(
                    end:
                        hole ??
                        Rect.fromCenter(
                          center: size.center(Offset.zero),
                          width: 0,
                          height: 0,
                        ),
                  ),
                  duration: slow,
                  curve: Tok.enter,
                  builder: (context, r, _) => CustomPaint(
                    painter: _ScrimPainter(
                      hole: r,
                      color: Colors.black.withValues(alpha: 0.72),
                      ring: context.colors.primary,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
            if (hole == null)
              Center(
                child: SizedBox(width: w, child: card),
              )
            else
              AnimatedPositioned(
                duration: slow,
                curve: Tok.enter,
                left: left.toDouble(),
                width: w.toDouble(),
                top: top?.clamp(pad.top + 8, size.height - 120),
                bottom: bottom?.clamp(pad.bottom + 8, size.height - 120),
                child: card,
              ),
          ],
        ),
      ),
    );
  }
}

class _ScrimPainter extends CustomPainter {
  _ScrimPainter({required this.hole, required this.color, required this.ring});
  final Rect? hole;
  final Color color;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Path()..addRect(Offset.zero & size);
    final h = hole;
    if (h == null || h.isEmpty) {
      canvas.drawPath(all, Paint()..color = color);
      return;
    }
    final radius = Radius.circular((h.shortestSide / 2).clamp(8, 22));
    final rr = RRect.fromRectAndRadius(h, radius);
    canvas.drawPath(
      Path.combine(PathOperation.difference, all, Path()..addRRect(rr)),
      Paint()..color = color,
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring,
    );
    canvas.drawRRect(
      rr.inflate(5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = ring.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(_ScrimPainter old) =>
      old.hole != hole || old.color != color;
}

class _Card extends StatelessWidget {
  const _Card({
    required this.step,
    required this.index,
    required this.count,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });
  final TourStep step;
  final int index;
  final int count;
  final VoidCallback onNext;
  final VoidCallback? onBack;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    final last = index == count - 1;
    return AnimatedSwitcher(
      duration: context.motion(Tok.short),
      child: Container(
        key: ValueKey(index),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        decoration: BoxDecoration(
          color: c.hero,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: c.primary.withValues(alpha: 0.35)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 30,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(step.icon, color: c.primaryStrong, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    step.title,
                    style: context.text.titleMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  context.fmt.digits('${index + 1}/$count'),
                  style: context.text.labelMedium!.copyWith(color: c.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              step.body,
              style: context.text.bodyMedium!.copyWith(
                color: c.textSoft,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var d = 0; d < count; d++)
                  AnimatedContainer(
                    duration: context.motion(Tok.short),
                    margin: const EdgeInsetsDirectional.only(end: 5),
                    width: d == index ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: d == index ? c.primary : c.divider,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                const Spacer(),
                if (!last)
                  TextButton(
                    onPressed: onSkip,
                    style: TextButton.styleFrom(foregroundColor: c.textMuted),
                    child: Text(l.tourSkip),
                  ),
                if (onBack != null)
                  IconButton(
                    tooltip: l.tourBack,
                    onPressed: onBack,
                    icon: const Icon(Icons.chevron_left_rounded),
                    color: c.textSoft,
                  ),
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: onNext,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  child: Text(last ? l.tourDone : l.tourNext),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

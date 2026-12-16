import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

/// The touch gestures a video picture answers, shared by the Watch player
/// and the full screen player (George):
/// - press and hold the right half: 2× until the finger lifts
///   («كبسة طويلة على يمين النص يصير أسرع 2x»);
/// - drag sideways: move through the video, the seek bar follows
///   («وقت يسحب الشاشة يسار ويمين يسحب معو شريط التشغيل»);
/// - when [onTap] is given, two quick taps on the right skip 10 s
///   forward and on the left 10 s back («النقر اليمين بزيد 10 ثواني
///   واليسار برجع»). A screen with its own tap handling leaves it null.
///
/// Right and left are the physical sides in Arabic too, the same way the
/// seek bar runs.
class HoldToSpeed extends StatefulWidget {
  const HoldToSpeed({
    super.key,
    required this.controller,
    required this.child,
    this.speed = 2.0,
    this.onTap,
    this.onActivity,
  });

  final VideoPlayerController? controller;
  final Widget child;
  final double speed;

  /// A single tap; set it to have this widget handle double taps too.
  final VoidCallback? onTap;

  /// Called when a drag starts, so the screen can show its controls and
  /// the seek bar moving with the finger.
  final VoidCallback? onActivity;

  @override
  State<HoldToSpeed> createState() => _HoldToSpeedState();
}

class _HoldToSpeedState extends State<HoldToSpeed> {
  double? _before;
  bool get _fast => _before != null;

  // Sideways drag.
  Duration? _from;
  Duration _to = Duration.zero;
  double _dx = 0;
  DateTime _lastSeek = DateTime(0);

  // Double tap.
  DateTime? _lastTap;
  bool _lastRight = false;
  int _flash = 0; // -1 back, 1 forward
  int _flashSeq = 0;

  VideoPlayerController? get _v {
    final v = widget.controller;
    return v != null && v.value.isInitialized ? v : null;
  }

  // ---- 2× while held ----

  void _start(LongPressStartDetails d, double width) {
    final v = _v;
    if (v == null || _from != null) return;
    if (d.localPosition.dx < width / 2) return;
    _before = v.value.playbackSpeed;
    v.setPlaybackSpeed(widget.speed);
    if (!v.value.isPlaying) v.play();
    HapticFeedback.selectionClick();
    setState(() {});
  }

  void _stop() {
    final before = _before;
    if (before == null) return;
    _before = null;
    widget.controller?.setPlaybackSpeed(before);
    if (mounted) setState(() {});
  }

  // ---- Drag sideways to move through the video ----

  void _dragStart(DragStartDetails _) {
    final v = _v;
    if (v == null || _fast) return;
    _from = v.value.position;
    _to = _from!;
    _dx = 0;
    widget.onActivity?.call();
    setState(() {});
  }

  void _dragUpdate(DragUpdateDetails d, double width) {
    final v = _v;
    final from = _from;
    if (v == null || from == null) return;
    _dx += d.delta.dx;
    final total = v.value.duration;
    // The whole width is two minutes, or the whole video when shorter, so
    // a small move is a few seconds and a long one goes far.
    final span = total < const Duration(minutes: 2)
        ? total
        : const Duration(minutes: 2);
    final ms = from.inMilliseconds + (_dx / width * span.inMilliseconds);
    _to = Duration(milliseconds: ms.clamp(0, total.inMilliseconds).round());
    final now = DateTime.now();
    if (now.difference(_lastSeek) > const Duration(milliseconds: 160)) {
      _lastSeek = now;
      v.seekTo(_to);
    }
    widget.onActivity?.call();
    setState(() {});
  }

  void _dragEnd() {
    if (_from == null) return;
    _from = null;
    _v?.seekTo(_to);
    if (mounted) setState(() {});
  }

  // ---- Taps ----

  void _tapUp(TapUpDetails d, double width) {
    final now = DateTime.now();
    final right = d.localPosition.dx > width / 2;
    final last = _lastTap;
    final v = _v;
    if (v != null &&
        last != null &&
        now.difference(last) < const Duration(milliseconds: 280) &&
        right == _lastRight) {
      _lastTap = null;
      // The first tap already toggled the controls: put them back.
      widget.onTap?.call();
      final target = v.value.position + Duration(seconds: right ? 10 : -10);
      v.seekTo(target < Duration.zero ? Duration.zero : target);
      final seq = ++_flashSeq;
      setState(() => _flash = right ? 1 : -1);
      Timer(const Duration(milliseconds: 650), () {
        if (mounted && seq == _flashSeq) setState(() => _flash = 0);
      });
      return;
    }
    _lastTap = now;
    _lastRight = right;
    widget.onTap?.call();
  }

  @override
  void didUpdateWidget(HoldToSpeed old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      _before = null;
      _from = null;
    }
  }

  @override
  void dispose() {
    final before = _before;
    if (before != null) widget.controller?.setPlaybackSpeed(before);
    super.dispose();
  }

  static String _clock(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
  }

  Widget _pill(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0x99000000),
      borderRadius: BorderRadius.circular(999),
    ),
    child: child,
  );

  static const _style = TextStyle(
    fontFamily: 'Cairo',
    color: Colors.white,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final from = _from;
    final total = widget.controller?.value.duration ?? Duration.zero;
    final diff = from == null ? Duration.zero : _to - from;
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPressStart: (d) => _start(d, box.maxWidth),
        onLongPressEnd: (_) => _stop(),
        onLongPressCancel: _stop,
        onHorizontalDragStart: _v == null ? null : _dragStart,
        onHorizontalDragUpdate: _v == null
            ? null
            : (d) => _dragUpdate(d, box.maxWidth),
        onHorizontalDragEnd: (_) => _dragEnd(),
        onHorizontalDragCancel: _dragEnd,
        onTapUp: widget.onTap == null ? null : (d) => _tapUp(d, box.maxWidth),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.child,
            // «2×» while held.
            Positioned(
              top: 14,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _fast ? 1 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: _pill(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        textDirection: TextDirection.ltr,
                        children: [
                          Text('${_fmt(widget.speed)}×', style: _style),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.fast_forward_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Where the drag will land.
            if (from != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: _pill(
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${diff.isNegative ? '−' : '+'}'
                            '${_clock(diff.abs())}',
                            textDirection: TextDirection.ltr,
                            style: _style.copyWith(fontSize: 18),
                          ),
                          Text(
                            '${_clock(_to)} / ${_clock(total)}',
                            textDirection: TextDirection.ltr,
                            style: _style.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xCCFFFFFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            // Double tap: «+10» on the right, «−10» on the left.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _flash == 0 ? 0 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: Align(
                    alignment: _flash >= 0
                        ? const Alignment(0.7, 0)
                        : const Alignment(-0.7, 0),
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: const BoxDecoration(
                        color: Color(0x33FFFFFF),
                        shape: BoxShape.circle,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _flash >= 0
                                ? Icons.fast_forward_rounded
                                : Icons.fast_rewind_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                          Text(
                            _flash >= 0 ? '+10' : '−10',
                            textDirection: TextDirection.ltr,
                            style: _style,
                          ),
                        ],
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

  static String _fmt(double s) =>
      s == s.roundToDouble() ? s.toInt().toString() : s.toString();
}

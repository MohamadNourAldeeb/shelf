// window_manager 0.7 keeps the 0.5 API under legacy.dart (see shell.dart).
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:window_manager/legacy.dart';

import '../../app/services.dart';
import '../../core/text.dart';
import '../../core/theme/tokens.dart';
import '../../data/item_repository.dart';
import '../../data/models.dart';
import '../../platform/pip.dart';
import '../../platform/platform_bridge.dart';
import '../../l10n/app_localizations.dart';
import '../../listen/listen.dart';
import '../library/item_actions.dart';
import 'hold_speed.dart';
import '../listen/listen_screen.dart' show saveListened;
import '../widgets/fx.dart';
import '../widgets/tour.dart';
import '../widgets/tours.dart';

/// In-app video player (FR-40, design "Video player"): full screen, tap to
/// show controls, double-tap to skip, swipe up/down for volume, rotate,
/// fill the screen, lock the controls, speed, continue as audio, and
/// "open in another app". Resumes where you stopped.
Future<void> openVideo(BuildContext context, Item item) {
  final s = context.services;
  // One thing plays at a time.
  unawaited(s.player.pause());
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: context.motion(Tok.medium),
      pageBuilder: (_, _, _) => VideoScreen(item: item),
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ),
  );
}

class VideoScreen extends StatefulWidget {
  const VideoScreen({
    super.key,
    required this.item,
    this.streamUrl,
    this.headers = const {},
    this.startAt,
    this.onStarted,
    this.dash = false,
    this.quality,
    this.onQuality,
    this.onDownload,
    this.sourceLabel,
    this.controller,
  });

  /// «شاهد»: the video already playing in the Watch player. Full screen
  /// shows that same controller, so it goes on from the same second with
  /// nothing loaded again (George, 0.5.7), and leaves it alive on close.
  final VideoPlayerController? controller;
  final Item item;

  /// The browser: a video from a page plays here; this downloads the very
  /// link that is playing (George). Shown in place of the other save button.
  /// Gets the player's own context: the sheet must open from the player,
  /// since the screen that opened it may be rebuilt meanwhile (landscape
  /// turns the shell into its rail layout).
  final void Function(BuildContext context)? onDownload;

  /// What the top line says the stream is (the site); «استمع» and «شاهد»
  /// leave it to "YouTube".
  final String? sourceLabel;

  /// «شاهد»: [streamUrl] is a DASH description (picture and sound apart).
  final bool dash;

  /// «شاهد»: the quality now (e.g. "1080p") and what its button does; it
  /// gets the position so the new quality starts from there, and gives back
  /// the new video and its label to show here (null: nothing changed).
  final String? quality;
  final Future<(VideoPlayerController, String)?> Function(Duration position)?
  onQuality;

  /// «استمع»: where the sound is now, read once the picture is ready, so
  /// the video picks up exactly where the still-playing sound got to.
  final Duration Function()? startAt;

  /// «استمع»: called just before the picture plays, to stop the sound then
  /// (and not earlier, so there is no silent wait).
  final VoidCallback? onStarted;

  /// Set when watching from «استمع»: the picture streams, nothing is saved.
  final String? streamUrl;
  final Map<String, String> headers;

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  late VideoPlayerController video;
  late String? _qualityText = widget.quality;
  bool get _shared => widget.controller != null;
  // Looked up once: inherited widgets can't be read while disposing.
  late ItemRepository repo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    repo = context.services.repo;
    if (!_bridgeReady) {
      _bridgeReady = true;
      // One sound at a time: a song still playing stops for the video
      // (George, 0.4.2: «استمع» kept singing under the video).
      final pc = context.services.player;
      if (pc.player.playing) unawaited(pc.pause());
      bridge = context.services.bridge;
      bridge
          .currentBrightness()
          .then((v) {
            if (mounted && v != null) brightness = v.clamp(0.0, 1.0);
          })
          .catchError((_) {});
    }
    _tablet = MediaQuery.sizeOf(context).shortestSide >= 600;
  }

  StreamSubscription<String>? _pipActions;
  bool? _pipPlaying;

  /// Leaving the app moves the video into a small window (George, 0.4.6).
  void _armPip({bool force = false}) {
    final v = video.value;
    if (!v.isInitialized) return;
    if (!force && _pipPlaying == v.isPlaying) return;
    _pipPlaying = v.isPlaying;
    unawaited(
      Pip.instance.arm(
        this,
        width: v.size.width > 0 ? v.size.width.round() : 16,
        height: v.size.height > 0 ? v.size.height.round() : 9,
        playing: v.isPlaying,
      ),
    );
  }

  void _onPipAction(String a) {
    if (!mounted || !ready) return;
    switch (a) {
      case 'back':
        _seekBy(-10);
      case 'forward':
        _seekBy(10);
      case 'toggle':
        video.value.isPlaying ? video.pause() : video.play();
    }
  }

  bool ready = false;
  bool failed = false;
  bool controls = true;
  bool locked = false;
  bool fill = false;
  bool? landscape; // null = follow the video's shape
  bool windowFull = false;
  double volume = 1;
  bool volumeShown = false;
  double brightness = 0.5;
  bool brightShown = false;
  bool _dragBrightness = false;
  Timer? _brightHide;
  DateTime? _lastTap;
  bool _lastTapRight = false;
  int skipFlash = 0; // -1 back, 1 forward, 0 none
  int _skipSeq = 0;
  Timer? _hide;
  Timer? _save;
  Timer? _volumeHide;
  bool _handedOff = false;
  static const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  bool get _android => Platform.isAndroid;
  bool _tablet = false;
  bool _bridgeReady = false;
  late PlatformBridge bridge;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Tour.showOnce(
        context,
        'video',
        videoTour,
        delay: const Duration(milliseconds: 500),
      ),
    );
    final ref = widget.streamUrl ?? widget.item.mediaRef ?? '';
    video = widget.controller != null
        ? widget.controller!
        : widget.streamUrl != null
        ? VideoPlayerController.networkUrl(
            Uri.parse(ref),
            httpHeaders: widget.headers,
            formatHint: widget.dash ? VideoFormat.dash : null,
          )
        : ref.startsWith('content://')
        ? VideoPlayerController.contentUri(Uri.parse(ref))
        : VideoPlayerController.file(
            File(ref.startsWith('file://') ? Uri.parse(ref).toFilePath() : ref),
          );
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (_android) {
      // We draw our own volume bar, so hide the system one while swiping.
      VolumeController.instance.showSystemUI = false;
      // Also follows the phone's own volume buttons.
      VolumeController.instance.addListener((v) {
        if (mounted && (v - volume).abs() > 0.001) setState(() => volume = v);
      }, fetchInitialVolume: true);
    }
    _init();
  }

  Future<void> _init() async {
    if (_shared && video.value.isInitialized) {
      // Already playing in the Watch player: carry straight on.
      if (_android) await _applyOrientation(video.value.aspectRatio > 1.05);
      if (!mounted) return;
      if (!video.value.isPlaying) unawaited(video.play());
      _started();
      return;
    }
    try {
      await video.initialize();
      if (!mounted) return;
      final resume =
          widget.startAt?.call().inMilliseconds ?? widget.item.positionMs;
      final total = video.value.duration.inMilliseconds;
      // Resume unless it was near the end (then start over).
      if (resume > 5000 && (total == 0 || resume < total - 10000)) {
        await video.seekTo(Duration(milliseconds: resume));
      }
      // Wide videos open in landscape, tall ones stay upright.
      if (_android) await _applyOrientation(video.value.aspectRatio > 1.05);
      if (!mounted) return;
      widget.onStarted?.call();
      await video.play();
      if (!mounted) {
        // Closed while starting: make sure nothing keeps sounding.
        unawaited(video.pause().catchError((_) {}));
        return;
      }
      _started();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void _started() {
    video.addListener(_onTick);
    _save = Timer.periodic(const Duration(seconds: 5), (_) => _savePosition());
    if (mounted) setState(() => ready = true);
    _pipActions = Pip.instance.actions.listen(_onPipAction);
    _armPip(force: true);
    _scheduleHide();
  }

  /// «شاهد»: another quality from full screen, without leaving it.
  Future<void> _pickQuality(
    Future<(VideoPlayerController, String)?> Function(Duration) pick,
  ) async {
    _hide?.cancel();
    final got = await pick(video.value.position);
    if (got == null || !mounted) {
      _scheduleHide();
      return;
    }
    final (next, label) = got;
    video.removeListener(_onTick);
    setState(() {
      video = next;
      _qualityText = label;
    });
    next.addListener(_onTick);
    _armPip(force: true);
    _scheduleHide();
  }

  Future<void> _applyOrientation(bool wide) async {
    landscape = wide;
    await SystemChrome.setPreferredOrientations(
      wide
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp],
    );
  }

  /// Rotate button: flip between landscape and portrait. On Windows it
  /// toggles the full-screen window instead.
  Future<void> _rotate() async {
    _scheduleHide();
    if (_android) {
      final now =
          landscape ??
          (MediaQuery.orientationOf(context) == Orientation.landscape);
      await _applyOrientation(!now);
      if (mounted) setState(() {});
    } else if (Platform.isWindows) {
      windowFull = !windowFull;
      await windowManager.setFullScreen(windowFull);
      if (mounted) setState(() {});
    }
  }

  void _onTick() {
    _armPip();
    if (mounted) setState(() {});
  }

  Future<void> _savePosition() async {
    if (!ready) return;
    final pos = video.value.position.inMilliseconds;
    widget.item.positionMs = pos;
    if (widget.item.id != null) await repo.savePosition(widget.item.id!, pos);
  }

  @override
  void dispose() {
    _pipActions?.cancel();
    unawaited(Pip.instance.disarm(this));
    _hide?.cancel();
    _save?.cancel();
    _volumeHide?.cancel();
    _brightHide?.cancel();
    // Back to the phone's own brightness.
    unawaited(bridge.setBrightness(null).catchError((_) {}));
    // Silence the video before anything else, so no later step can leave it
    // sounding behind the app (George, 0.3.3: sound went on after leaving).
    final pos = video.value.position.inMilliseconds;
    video.removeListener(_onTick);
    if (_shared) {
      // The Watch player owns it and goes on playing it.
      if (_handedOff) unawaited(video.pause().catchError((_) {}));
    } else {
      unawaited(video.pause().catchError((_) {}).whenComplete(video.dispose));
    }
    if (ready && !_handedOff) {
      try {
        widget.item.positionMs = pos;
        if (widget.item.id != null) {
          unawaited(repo.savePosition(widget.item.id!, pos));
        }
      } catch (_) {}
    }
    if (_android) {
      VolumeController.instance.removeListener();
      VolumeController.instance.showSystemUI = true;
      // Back to upright when leaving. Just lifting the lock left the whole
      // app sideways on phones (George, 0.3.3). Tablets get free rotation
      // back a moment later.
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      if (_tablet) {
        Future<void>.delayed(
          const Duration(milliseconds: 800),
          () => SystemChrome.setPreferredOrientations(const []),
        );
      }
    }
    if (windowFull) windowManager.setFullScreen(false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted && video.value.isPlaying) setState(() => controls = false);
    });
  }

  void _setBrightness(double v) {
    v = v.clamp(0.02, 1.0);
    setState(() {
      brightness = v;
      brightShown = true;
    });
    bridge.setBrightness(v).catchError((_) {});
    _brightHide?.cancel();
    _brightHide = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => brightShown = false);
    });
  }

  /// Right is forward and left is back on both sides of the language
  /// switch, the way the seek bar runs (George).
  ///
  /// Taps answer at once. Waiting to see whether a second tap follows made
  /// every tap feel late (George, 0.3.8), so the first tap acts right away
  /// and a quick second one on the same side turns into a skip.
  void _onTapUp(TapUpDetails d, double width, bool rtl) {
    final now = DateTime.now();
    final right = d.localPosition.dx > width / 2;
    final last = _lastTap;
    if (!locked &&
        last != null &&
        now.difference(last) < const Duration(milliseconds: 280) &&
        right == _lastTapRight) {
      _lastTap = null;
      // Undo what the first tap did to the controls, then skip.
      setState(() => controls = !controls);
      _seekBy(right ? 10 : -10, flash: true);
      return;
    }
    _lastTap = now;
    _lastTapRight = right;
    _toggleControls();
  }

  void _toggleControls() {
    setState(() => controls = !controls);
    if (controls) _scheduleHide();
  }

  void _playPause() {
    video.value.isPlaying ? video.pause() : video.play();
    _scheduleHide();
  }

  void _seekBy(int seconds, {bool flash = false}) {
    final target = video.value.position + Duration(seconds: seconds);
    video.seekTo(target < Duration.zero ? Duration.zero : target);
    _scheduleHide();
    if (flash) {
      final seq = ++_skipSeq;
      setState(() => skipFlash = seconds > 0 ? 1 : -1);
      Timer(const Duration(milliseconds: 650), () {
        if (mounted && seq == _skipSeq) setState(() => skipFlash = 0);
      });
    }
  }

  void _setVolume(double v) {
    v = v.clamp(0.0, 1.0);
    setState(() {
      volume = v;
      volumeShown = true;
    });
    if (_android) {
      VolumeController.instance.setVolume(v).catchError((_) {});
    } else {
      video.setVolume(v);
    }
    _volumeHide?.cancel();
    _volumeHide = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => volumeShown = false);
    });
  }

  /// "Continue as audio": keep listening with the screen off, from here.
  Future<void> _continueAsAudio() async {
    final s = context.services;
    final nav = Navigator.of(context);
    final pos = video.value.position.inMilliseconds;
    _handedOff = true;
    await video.pause();
    widget.item.positionMs = pos;
    if (widget.item.id != null) await s.repo.savePosition(widget.item.id!, pos);
    if (widget.streamUrl != null) {
      // «استمع» keeps its sound loaded: it carries on from here.
      nav.maybePop(true);
      return;
    }
    unawaited(s.player.play(widget.item, [widget.item], resume: true));
    nav.maybePop();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Pip.instance.inPip,
    builder: (context, small, _) {
      if (!small || !ready) return _full(context);
      // The small window: only the picture.
      return ColoredBox(
        color: Colors.black,
        child: Center(
          child: AspectRatio(
            aspectRatio: video.value.aspectRatio,
            child: VideoPlayer(video),
          ),
        ),
      );
    },
  );

  Widget _full(BuildContext context) {
    final l = S.of(context);
    final f = context.fmt;
    final c = context.colors;
    final v = video.value;
    const white = Colors.white;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final size = MediaQuery.sizeOf(context);
    final tabular = const [FontFeature.tabularFigures()];

    Widget glass(
      IconData icon,
      String tip,
      VoidCallback onTap, {
      double box = 44,
      double iconSize = 22,
    }) => Tooltip(
      message: tip,
      child: Pressable(
        onTap: onTap,
        semanticLabel: tip,
        scale: 0.88,
        child: Container(
          width: box,
          height: box,
          decoration: const BoxDecoration(
            color: Color(0x59000000),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: white, size: iconSize),
        ),
      ),
    );

    Widget levelBar({
      required bool shown,
      required double value,
      required Alignment alignment,
      required IconData icon,
    }) => IgnorePointer(
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: context.motion(Tok.short),
        child: Align(
          alignment: alignment,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Container(
              width: 48,
              height: 180,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0x99000000),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: RotatedBox(
                      quarterTurns: rtl ? 1 : 3,
                      child: Center(
                        child: SizedBox(
                          width: 110,
                          child: GradientBar(
                            value: value,
                            height: 6,
                            running: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Icon(icon, color: white, size: 22),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Widget footerAction(
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool on = false,
    }) => Tooltip(
      message: label,
      child: Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: on ? c.primary : const Color(0xFFD5DBD8),
              ),
              // Phones held upright only have room for the icons.
              if (size.width >= 620) ...[
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    color: on ? c.primary : const Color(0xFFD5DBD8),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    final picture = !ready
        ? const SizedBox.shrink()
        : SizedBox.expand(
            child: FittedBox(
              fit: fill ? BoxFit.cover : BoxFit.contain,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: v.size.width == 0 ? 16 : v.size.width,
                height: v.size.height == 0 ? 9 : v.size.height,
                child: VideoPlayer(video),
              ),
            ),
          );

    return Scaffold(
      backgroundColor: Colors.black,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): _playPause,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _seekBy(-10),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _seekBy(10),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              _setVolume(volume + 0.05),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              _setVolume(volume - 0.05),
          const SingleActivator(LogicalKeyboardKey.keyF): _rotate,
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).maybePop(),
        },
        child: Focus(
          autofocus: true,
          child: HoldToSpeed(
            controller: locked ? null : video,
            onActivity: () {
              if (!controls) setState(() => controls = true);
              _scheduleHide();
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _onTapUp(d, size.width, rtl),
              // Swipe up or down: brightness on the left half, volume on the
              // right half.
              onVerticalDragStart: locked || !ready
                  ? null
                  : (d) => _dragBrightness =
                        _android && d.localPosition.dx < size.width / 2,
              onVerticalDragUpdate: locked || !ready
                  ? null
                  : (d) {
                      final step = -d.delta.dy / (size.height * 0.7);
                      _dragBrightness
                          ? _setBrightness(brightness + step)
                          : _setVolume(volume + step);
                    },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedSwitcher(
                    duration: context.motion(Tok.medium),
                    child: KeyedSubtree(key: ValueKey(fill), child: picture),
                  ),
                  if (failed)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_rounded,
                              color: white,
                              size: 40,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              l.videoFailed,
                              style: const TextStyle(color: white),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: widget.streamUrl != null
                                  ? () => Navigator.of(context).maybePop()
                                  : () => openExternally(context, widget.item),
                              child: Text(
                                widget.streamUrl != null ? l.close : l.openWith,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (!ready) ...[
                    // The cover while the picture loads, not a black screen.
                    if (widget.item.thumbUrl case final t?)
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0.5,
                          child: Image.network(
                            t,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    const Center(
                      child: CircularProgressIndicator(color: white),
                    ),
                  ],

                  // Double-tap ripple with "+10 s".
                  IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: skipFlash == 0 ? 0 : 1,
                      duration: context.motion(Tok.short),
                      child: Align(
                        alignment: skipFlash >= 0
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: FractionalTranslation(
                          translation: Offset(skipFlash >= 0 ? 0.3 : -0.3, 0),
                          child: Container(
                            width: size.height * 1.1,
                            height: size.height * 1.3,
                            decoration: const BoxDecoration(
                              color: Color(0x1AFFFFFF),
                              shape: BoxShape.circle,
                            ),
                            alignment: skipFlash >= 0
                                ? const Alignment(-0.5, 0)
                                : const Alignment(0.5, 0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  skipFlash >= 0
                                      ? Icons.fast_forward_rounded
                                      : Icons.fast_rewind_rounded,
                                  color: white,
                                  size: 30,
                                ),
                                Text(
                                  l.seconds10(skipFlash >= 0 ? '+' : '−'),
                                  style: const TextStyle(
                                    fontFamily: 'Cairo',
                                    color: white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Level bars while swiping: brightness on the left, volume on
                  // the right (the sides of the phone, whatever the language).
                  levelBar(
                    shown: brightShown,
                    value: brightness,
                    alignment: Alignment.centerLeft,
                    icon: brightness < 0.35
                        ? Icons.brightness_low_rounded
                        : (brightness < 0.7
                              ? Icons.brightness_medium_rounded
                              : Icons.brightness_high_rounded),
                  ),
                  levelBar(
                    shown: volumeShown,
                    value: volume,
                    alignment: Alignment.centerRight,
                    icon: volume == 0
                        ? Icons.volume_off_rounded
                        : (volume < 0.5
                              ? Icons.volume_down_rounded
                              : Icons.volume_up_rounded),
                  ),

                  // Locked: only a small unlock button, shown on tap.
                  if (locked)
                    IgnorePointer(
                      ignoring: !controls,
                      child: AnimatedOpacity(
                        opacity: controls ? 1 : 0,
                        duration: context.motion(Tok.short),
                        child: SafeArea(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 24),
                              child: Pressable(
                                onTap: () {},
                                onLongPress: () {
                                  setState(() => locked = false);
                                  _scheduleHide();
                                },
                                semanticLabel: l.unlockControls,
                                child: Container(
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0x99000000),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: Colors.white24),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.lock_rounded,
                                        color: white,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        l.unlockControls,
                                        style: const TextStyle(
                                          fontFamily: 'Cairo',
                                          color: white,
                                          fontSize: 13,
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
                    )
                  else
                    IgnorePointer(
                      ignoring: !controls,
                      child: AnimatedOpacity(
                        opacity: controls || failed ? 1 : 0,
                        duration: context.motion(Tok.medium),
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xA6000000),
                                Color(0x00000000),
                                Color(0x00000000),
                                Color(0xBF000000),
                              ],
                              stops: [0, 0.3, 0.62, 1],
                            ),
                          ),
                          child: SafeArea(
                            child: Stack(
                              children: [
                                // Header
                                Positioned(
                                  top: 10,
                                  left: 20,
                                  right: 20,
                                  child: Row(
                                    children: [
                                      glass(
                                        Icons.arrow_back_rounded,
                                        l.close,
                                        () => Navigator.of(context).maybePop(),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              isolate(widget.item.title),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontFamily: 'Cairo',
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: white,
                                              ),
                                            ),
                                            Text(
                                              [
                                                if (ready && v.size.height > 0)
                                                  '${v.size.height.round()}p',
                                                if (widget.streamUrl != null)
                                                  widget.sourceLabel ??
                                                      'YouTube'
                                                else if (widget
                                                    .item
                                                    .extension
                                                    .isNotEmpty)
                                                  widget.item.extension
                                                      .toUpperCase(),
                                              ].join(' · '),
                                              textDirection: TextDirection.ltr,
                                              style: const TextStyle(
                                                fontFamily: 'Cairo',
                                                fontSize: 12,
                                                color: Color(0xFFD5DBD8),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (ready) ...[
                                        const SizedBox(width: 8),
                                        Pressable(
                                          onTap: _continueAsAudio,
                                          semanticLabel: l.continueAsAudio,
                                          child: Container(
                                            height: 40,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                            decoration: BoxDecoration(
                                              color: c.primary.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: c.primary.withValues(
                                                  alpha: 0.5,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.headphones_rounded,
                                                  size: 18,
                                                  color: c.primary,
                                                ),
                                                if (size.width >= 520)
                                                  const SizedBox(width: 6),
                                                if (size.width >= 520)
                                                  Text(
                                                    l.continueAsAudio,
                                                    style: TextStyle(
                                                      fontFamily: 'Cairo',
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: c.primary,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: 8),
                                      if (widget.onQuality
                                          case final pick?) ...[
                                        Pressable(
                                          onTap: () => _pickQuality(pick),
                                          semanticLabel: _qualityText ?? '',
                                          scale: 0.9,
                                          child: Container(
                                            height: 40,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0x59000000),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.tune_rounded,
                                                  color: white,
                                                  size: 18,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  _qualityText ?? '',
                                                  textDirection:
                                                      TextDirection.ltr,
                                                  style: const TextStyle(
                                                    fontFamily: 'Cairo',
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      if (widget.onDownload != null)
                                        glass(
                                          Icons.download_rounded,
                                          l.browserDownload,
                                          // The video keeps playing under the
                                          // add sheet (George, 0.5.5).
                                          () => widget.onDownload!(context),
                                        )
                                      else if (widget.streamUrl != null)
                                        // «احفظها بالمكتبة» while watching: MP4.
                                        glass(
                                          Icons.download_rounded,
                                          l.listenSaveVideo,
                                          () => saveListened(
                                            context,
                                            ListenResult.fromItem(widget.item),
                                            video: true,
                                          ),
                                        )
                                      else
                                        glass(
                                          Icons.open_in_new_rounded,
                                          l.openWith,
                                          () {
                                            video.pause();
                                            openExternally(
                                              context,
                                              widget.item,
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                                // Centre controls (always left → right like the timeline).
                                if (ready)
                                  Center(
                                    child: Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          glass(
                                            Icons.replay_10_rounded,
                                            l.seekBack,
                                            () => _seekBy(-10),
                                            box: 56,
                                            iconSize: 28,
                                          ),
                                          SizedBox(
                                            width: size.width < 500 ? 28 : 56,
                                          ),
                                          Tooltip(
                                            message: v.isPlaying
                                                ? l.pause
                                                : l.play,
                                            child: Pressable(
                                              onTap: _playPause,
                                              scale: 0.9,
                                              semanticLabel: v.isPlaying
                                                  ? l.pause
                                                  : l.play,
                                              child: Container(
                                                width: 76,
                                                height: 76,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  gradient:
                                                      const LinearGradient(
                                                        begin: Alignment(
                                                          -0.4,
                                                          -1,
                                                        ),
                                                        end: Alignment(0.4, 1),
                                                        colors: [
                                                          Color(0xFF9BFBB2),
                                                          Color(0xFF4FD97A),
                                                        ],
                                                      ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: c.primary
                                                          .withValues(
                                                            alpha: 0.35,
                                                          ),
                                                      blurRadius: 30,
                                                      offset: const Offset(
                                                        0,
                                                        10,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                child: AnimatedSwitcher(
                                                  duration: context.motion(
                                                    Tok.short,
                                                  ),
                                                  transitionBuilder:
                                                      (child, a) =>
                                                          ScaleTransition(
                                                            scale: a,
                                                            child: child,
                                                          ),
                                                  child: Icon(
                                                    v.isPlaying
                                                        ? Icons.pause_rounded
                                                        : Icons
                                                              .play_arrow_rounded,
                                                    key: ValueKey(v.isPlaying),
                                                    color: const Color(
                                                      0xFF0A0A0A,
                                                    ),
                                                    size: 40,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: size.width < 500 ? 28 : 56,
                                          ),
                                          glass(
                                            Icons.forward_10_rounded,
                                            l.seekForward10,
                                            () => _seekBy(10),
                                            box: 56,
                                            iconSize: 28,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                // Footer
                                if (ready)
                                  Positioned(
                                    left: 16,
                                    right: 16,
                                    bottom: 8,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: SliderTheme(
                                            data: SliderTheme.of(context)
                                                .copyWith(
                                                  trackHeight: 5,
                                                  activeTrackColor: c.primary,
                                                  inactiveTrackColor:
                                                      Colors.white30,
                                                  thumbColor: white,
                                                  overlayColor: Colors.white24,
                                                  thumbShape:
                                                      const RoundSliderThumbShape(
                                                        enabledThumbRadius: 7,
                                                      ),
                                                ),
                                            child: Slider(
                                              value: v.position.inMilliseconds
                                                  .clamp(
                                                    0,
                                                    v.duration.inMilliseconds,
                                                  )
                                                  .toDouble(),
                                              max: v.duration.inMilliseconds
                                                  .toDouble()
                                                  .clamp(1, double.infinity),
                                              onChangeStart: (_) =>
                                                  _hide?.cancel(),
                                              onChanged: (x) => video.seekTo(
                                                Duration(
                                                  milliseconds: x.round(),
                                                ),
                                              ),
                                              onChangeEnd: (_) =>
                                                  _scheduleHide(),
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          child: Row(
                                            children: [
                                              Text(
                                                '${f.clock(v.position)} / ${f.clock(v.duration)}',
                                                textDirection:
                                                    TextDirection.ltr,
                                                style: TextStyle(
                                                  fontFamily: 'Cairo',
                                                  color: white,
                                                  fontSize: 12,
                                                  fontFeatures: tabular,
                                                ),
                                              ),
                                              const Spacer(),
                                              PopupMenuButton<double>(
                                                tooltip: l.playerSpeed,
                                                initialValue: v.playbackSpeed,
                                                onSelected:
                                                    video.setPlaybackSpeed,
                                                itemBuilder: (_) => [
                                                  for (final sp in _speeds)
                                                    PopupMenuItem(
                                                      value: sp,
                                                      child: Text(
                                                        '${f.digits(sp.toString())}×',
                                                      ),
                                                    ),
                                                ],
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 10,
                                                      ),
                                                  child: Text(
                                                    '${f.digits(v.playbackSpeed.toString())}×',
                                                    style: const TextStyle(
                                                      fontFamily: 'Cairo',
                                                      color: white,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              footerAction(
                                                volume == 0
                                                    ? Icons.volume_off_rounded
                                                    : Icons.volume_up_rounded,
                                                l.volume,
                                                () => _setVolume(
                                                  volume == 0 ? 0.5 : 0,
                                                ),
                                              ),
                                              footerAction(
                                                Icons.lock_outline_rounded,
                                                l.lockControls,
                                                () => setState(() {
                                                  locked = true;
                                                  controls = false;
                                                }),
                                              ),
                                              footerAction(
                                                fill
                                                    ? Icons.fit_screen_rounded
                                                    : Icons
                                                          .aspect_ratio_rounded,
                                                fill
                                                    ? l.fitScreen
                                                    : l.fillScreen,
                                                () {
                                                  setState(() => fill = !fill);
                                                  _scheduleHide();
                                                },
                                                on: fill,
                                              ),
                                              footerAction(
                                                _android
                                                    ? Icons
                                                          .screen_rotation_rounded
                                                    : (windowFull
                                                          ? Icons
                                                                .fullscreen_exit_rounded
                                                          : Icons
                                                                .fullscreen_rounded),
                                                _android
                                                    ? l.rotate
                                                    : l.fillScreen,
                                                _rotate,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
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
      ),
    );
  }
}

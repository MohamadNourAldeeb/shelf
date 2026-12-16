import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/item_repository.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../engine/cover_art.dart';
import '../platform/android_bridge.dart';
import '../platform/platform_bridge.dart';

/// In-app audio player with background playback (George's request).
///
/// Android: audio_service gives the media notification, lock-screen and
/// headset controls, and keeps playing when the app is in the background.
/// Videos can be played "as audio" the same way. Headphones unplugged or a
/// call coming in pauses playback (just_audio + audio_session).
/// Windows: plays through media_kit; SMTC/media keys come in a later step.
class PlayerController extends ChangeNotifier {
  PlayerController({
    required this.repo,
    required this.bridge,
    required this.settings,
  });

  final ItemRepository repo;
  final PlatformBridge bridge;
  final Settings settings;

  final AudioPlayer player = AudioPlayer(handleInterruptions: true);
  _ShelfAudioHandler? _handler;
  List<Item> _queue = [];
  int _index = -1;
  Timer? _sleepTimer;
  Timer? _saveTimer;
  DateTime? sleepAt;
  bool sleepAtEndOfTrack = false;
  final _subs = <StreamSubscription<Object?>>[];

  /// Turns a streamed item (Listen tab) into a playable address and the
  /// HTTP headers it needs. Set by the Listen service.
  Future<({String url, Map<String, String> headers})> Function(Item)?
  resolveStream;

  /// The streamed item being resolved now (its row shows a spinner).
  Item? preparing;

  /// The longest a song may take to find its sound before it fails.
  Duration resolveLimit = const Duration(seconds: 45);

  /// Getting ready to sound: finding the stream, opening it, or waiting for
  /// more of it. The play buttons show a spinner meanwhile (George).
  bool get loading =>
      preparing != null ||
      player.processingState == ProcessingState.loading ||
      player.processingState == ProcessingState.buffering;

  /// Why the last stream failed to start, for the Listen tab to say.
  final ValueNotifier<Object?> streamError = ValueNotifier(null);

  /// Same file: stored items by id, streamed ones by page address.
  /// Songs already on the device (0.5.8) have no id: their uri tells them
  /// apart.
  static bool sameItem(Item? a, Item? b) =>
      a != null &&
      b != null &&
      (a.id != null
          ? a.id == b.id
          : a.stream
          ? (b.stream && a.url == b.url)
          : (b.id == null &&
                !b.stream &&
                a.mediaRef != null &&
                a.mediaRef == b.mediaRef));

  bool get currentIsStream => current?.stream == true;

  /// Tests only: show [item] as the current one without loading sound.
  @visibleForTesting
  void debugShow(Item item) {
    _queue = [item];
    _index = 0;
    notifyListeners();
  }

  Item? get current =>
      _index >= 0 && _index < _queue.length ? _queue[_index] : null;
  bool get hasNext =>
      (shuffle ? _queue.length > 1 : _index < _queue.length - 1) ||
      _suggestion() != null;

  /// «استمع»: the next suggestion after a streamed song (set by Services).
  Item? Function(Item current)? streamNext;

  /// «استمع»: whether a streamed song ends into the next one by itself.
  bool Function()? streamAutoplay;

  Item? _suggestion() {
    final item = current;
    if (item == null || !item.stream || streamNext == null) return null;
    if (shuffle ? _queue.length > 1 : _index < _queue.length - 1) return null;
    return streamNext!(item);
  }

  bool get hasPrevious => _index > 0;

  /// Repeat the current file when it ends.
  bool repeatOne = false;

  /// Pick the next file at random.
  bool shuffle = false;
  final _random = math.Random();

  void toggleRepeat() {
    repeatOne = !repeatOne;
    notifyListeners();
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    _handler?.broadcast();
    notifyListeners();
  }

  /// Where the current file came from: video played as audio or audio.
  bool get currentIsVideo => current?.kind == MediaKind.video;

  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    if (Platform.isAndroid) {
      _handler = await AudioService.init(
        builder: () => _ShelfAudioHandler(this),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'app.shelf.playback',
          androidNotificationChannelName: 'Playback',
          androidNotificationIcon: 'drawable/ic_stat_shelf',
          androidStopForegroundOnPause: true,
          fastForwardInterval: Duration(seconds: 10),
          rewindInterval: Duration(seconds: 10),
          notificationColor: ui.Color(0xFF7CF599),
        ),
      );
    }
    await player.setSpeed(settings.playbackSpeed);
    _subs.add(
      player.playerStateStream.listen((s) {
        if (s.processingState == ProcessingState.completed) _onTrackEnded();
        _handler?.broadcast();
        notifyListeners();
      }),
    );
    _subs.add(
      player.durationStream.listen((d) async {
        final item = current;
        if (d != null && item != null && item.durationMs == null) {
          item.durationMs = d.inMilliseconds;
          if (item.id != null) await repo.update(item);
        }
        _handler?.setItem(_mediaItem());
      }),
    );
    _subs.add(
      player.positionStream.listen((_) {
        notifyListeners();
        _pushWidget(force: false);
      }),
    );
  }

  /// Plays [item] with [queue] (the visible library order) for next/previous.
  ///
  /// George's rule: coming back to the song that is already loaded (paused
  /// or playing) continues it; picking a different song starts it from the
  /// beginning. [resume] is only for the video "continue as audio" hand-off.
  Future<void> play(Item item, List<Item> queue, {bool resume = false}) async {
    final same =
        sameItem(current, item) &&
        player.processingState != ProcessingState.idle;
    if (same && !resume) {
      if (!player.playing) unawaited(player.play());
      notifyListeners();
      return;
    }
    await _savePosition();
    _queue = queue.isEmpty ? [item] : [...queue];
    _index = _queue.indexWhere((i) => sameItem(i, item));
    if (_index < 0) {
      _queue.insert(0, item);
      _index = 0;
    }
    await _load(resume: resume);
  }

  Future<void> _load({required bool resume}) async {
    final item = current;
    if (item == null) return;
    var headers = const <String, String>{};
    if (item.stream) {
      final resolve = resolveStream;
      if (resolve == null) return;
      preparing = item;
      streamError.value = null;
      notifyListeners();
      try {
        // The address expires after a few hours: always ask afresh.
        // Never a spinner forever (George, 0.5.8): give up, say so, and
        // let the next tap try again.
        final got = await resolve(item).timeout(resolveLimit);
        item.mediaRef = got.url;
        headers = got.headers;
      } catch (e) {
        if (identical(preparing, item)) preparing = null;
        streamError.value = e;
        notifyListeners();
        return;
      }
      // Another item was picked while this one resolved.
      if (!identical(current, item)) return;
      preparing = null;
    }
    final uri = Uri.parse(bridge.playableUri(item.mediaRef!));
    final start =
        resume &&
            item.positionMs > 5000 &&
            (item.durationMs == null ||
                item.positionMs < item.durationMs! - 5000)
        ? Duration(milliseconds: item.positionMs)
        : Duration.zero;
    try {
      final load = player.setAudioSource(
        AudioSource.uri(uri, headers: headers.isEmpty ? null : headers),
        initialPosition: start,
      );
      await (item.stream ? load.timeout(openLimit) : load);
    } catch (e) {
      if (!item.stream) rethrow;
      if (!identical(current, item)) return;
      // YouTube can refuse or starve the sound-only stream while the
      // picture one plays (George: Watch plays, Listen spins forever).
      if (await _useFallback(item, start)) return;
      if (e is TimeoutException) unawaited(player.stop());
      streamError.value = e;
      notifyListeners();
      return;
    }
    _started(item);
    if (item.stream) _watchStall(item, start);
  }

  /// The stream with sound and picture, for when the sound-only one won't
  /// play (set by Services). Null when there is none.
  Future<({String url, Map<String, String> headers})?> Function(Item item)?
  fallbackStream;

  /// How long a stream may take to open before the fallback is tried.
  Duration openLimit = const Duration(seconds: 15);

  final _fellBack = <Item>{};

  Future<bool> _useFallback(Item item, Duration start) async {
    final get = fallbackStream;
    if (get == null || _fellBack.contains(item)) return false;
    if (!(item.mediaRef ?? '').startsWith('http')) return false;
    if (_fellBack.length > 50) _fellBack.clear();
    _fellBack.add(item);
    try {
      final alt = await get(item).timeout(resolveLimit);
      if (alt == null || !identical(current, item)) return false;
      item.mediaRef = alt.url;
      await player
          .setAudioSource(
            AudioSource.uri(
              Uri.parse(alt.url),
              headers: alt.headers.isEmpty ? null : alt.headers,
            ),
            initialPosition: start,
          )
          .timeout(resolveLimit);
    } catch (_) {
      return false;
    }
    if (!identical(current, item)) return true;
    streamError.value = null;
    _started(item);
    return true;
  }

  /// Opened but no sound comes: switch to the fallback once.
  void _watchStall(Item item, Duration start) {
    Timer(openLimit, () async {
      if (!identical(current, item) || _fellBack.contains(item)) return;
      final st = player.processingState;
      final stuck =
          (st == ProcessingState.loading || st == ProcessingState.buffering) &&
          player.playing &&
          player.position - start < const Duration(milliseconds: 500);
      if (!stuck) return;
      if (!await _useFallback(item, start) && identical(current, item)) {
        streamError.value = TimeoutException('no sound');
        unawaited(player.stop());
        notifyListeners();
      }
    });
  }

  void _started(Item item) {
    _handler?.setItem(_mediaItem());
    notifyListeners();
    unawaited(player.play());
    _saveTimer?.cancel();
    _saveTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _savePosition(),
    );
  }

  // Home-screen «يُشغَّل الآن» widget (ShelfWidgets.kt): pushed on every
  // change, and every 15 s while playing so its progress line moves.
  DateTime _widgetAt = DateTime(0);

  void _pushWidget({bool force = true}) {
    final b = bridge;
    if (b is! AndroidBridge) return;
    final now = DateTime.now();
    if (!force &&
        (!player.playing ||
            now.difference(_widgetAt) < const Duration(seconds: 15))) {
      return;
    }
    _widgetAt = now;
    final item = current;
    final m = _mediaItem();
    final id = item?.id;
    final Map<String, Object?>? data = item == null || m == null
        ? null
        : {
            'title': m.title,
            'artist': m.artist,
            'art': id != null && Covers.has(id)
                ? Covers.pathFor(id)
                : (item.thumbUrl ?? '').startsWith('http')
                ? item.thumbUrl
                : null,
            'playing': player.playing,
            'position': player.position.inMilliseconds,
            'duration': m.duration?.inMilliseconds,
            'hasNext': hasNext,
          };
    unawaited(b.updateNowPlaying(data).catchError((Object _) {}));
  }

  MediaItem? _mediaItem() {
    final item = current;
    if (item == null) return null;
    return MediaItem(
      id: item.id != null ? '${item.id}' : item.url,
      title: item.title,
      album: 'Shelf',
      artist: item.stream
          ? (item.artist?.isNotEmpty == true ? item.artist! : 'YouTube')
          : item.host.isEmpty
          ? 'رفّ'
          : 'رفّ · ${item.host}',
      artUri: item.stream && item.thumbUrl != null
          ? Uri.parse(item.thumbUrl!)
          : _artFor(item),
      duration:
          player.duration ??
          (item.durationMs == null
              ? null
              : Duration(milliseconds: item.durationMs!)),
    );
  }

  // Cover art for the media notification and lock screen. Android tints
  // the notification from it, so each source gets its own colour (design
  // "Notifications"). Six small PNGs, drawn once and cached on disk.
  static const _artColors = [
    0xFF7CF599,
    0xFF9DB8FF,
    0xFFFFC98A,
    0xFFD3B4FF,
    0xFF7FE3E0,
    0xFFFF9F8F,
  ];
  final _art = <int, Uri>{};
  bool _artStarted = false;

  Uri? _artFor(Item item) {
    if (!Platform.isAndroid) return null;
    if (!_artStarted) {
      _artStarted = true;
      unawaited(_drawArt());
    }
    return _art[item.host.hashCode.abs() % _artColors.length];
  }

  Future<void> _drawArt() async {
    try {
      final dir = Directory(
        p.join((await getApplicationSupportDirectory()).path, 'art'),
      );
      await dir.create(recursive: true);
      for (var i = 0; i < _artColors.length; i++) {
        final file = File(p.join(dir.path, 'cover$i.png'));
        if (!file.existsSync()) {
          const size = 320.0;
          final rec = ui.PictureRecorder();
          final canvas = ui.Canvas(rec);
          final base = ui.Color(_artColors[i]);
          final rect = const ui.Offset(0, 0) & const ui.Size(size, size);
          canvas.drawRect(
            rect,
            ui.Paint()
              ..shader = ui.Gradient.linear(
                const ui.Offset(0, 0),
                const ui.Offset(size, size),
                [base, ui.Color.lerp(base, const ui.Color(0xFF000000), 0.45)!],
              ),
          );
          // A simple note: two stems, a beam and two heads.
          final ink = ui.Paint()
            ..color = const ui.Color(0xFF14100A)
            ..strokeWidth = 16
            ..strokeCap = ui.StrokeCap.round
            ..style = ui.PaintingStyle.stroke;
          canvas.drawLine(
            const ui.Offset(132, 214),
            const ui.Offset(132, 108),
            ink,
          );
          canvas.drawLine(
            const ui.Offset(132, 108),
            const ui.Offset(220, 90),
            ink,
          );
          canvas.drawLine(
            const ui.Offset(220, 90),
            const ui.Offset(220, 196),
            ink,
          );
          final fill = ui.Paint()..color = const ui.Color(0xFF14100A);
          canvas.drawCircle(const ui.Offset(110, 216), 26, fill);
          canvas.drawCircle(const ui.Offset(198, 198), 26, fill);
          final image = await rec.endRecording().toImage(
            size.toInt(),
            size.toInt(),
          );
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          if (bytes == null) continue;
          await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
        }
        _art[i] = file.uri;
      }
      _handler?.setItem(_mediaItem());
    } catch (_) {
      // No art is fine: the notification just uses the default colours.
    }
  }

  Future<void> _savePosition() async {
    final item = current;
    if (item?.id == null) return;
    item!.positionMs = player.position.inMilliseconds;
    // A song opened from outside the library has no row to save into.
    if (item.id != null) await repo.savePosition(item.id!, item.positionMs);
  }

  void _onTrackEnded() {
    final item = current;
    if (item != null) {
      item.positionMs = 0;
      if (item.id != null) repo.savePosition(item.id!, 0);
    }
    if (sleepAtEndOfTrack) {
      cancelSleep();
      player.pause();
      return;
    }
    if (repeatOne) {
      player.seek(Duration.zero);
      player.play();
    } else if (item != null &&
        item.stream &&
        !(streamAutoplay?.call() ?? true)) {
      // Autoplay off: a streamed song just stops.
      player.pause();
      player.seek(Duration.zero);
    } else if (hasNext) {
      next();
    } else {
      player.pause();
      player.seek(Duration.zero);
    }
  }

  Future<void> toggle() => player.playing ? pause() : player.play();

  Future<void> pause() async {
    await player.pause();
    await _savePosition();
  }

  Future<void> seek(Duration d) => player.seek(d);

  Future<void> seekBy(Duration d) {
    final dur = player.duration ?? Duration.zero;
    var target = player.position + d;
    if (target < Duration.zero) target = Duration.zero;
    if (dur > Duration.zero && target > dur) target = dur;
    return player.seek(target);
  }

  Future<void> next() async {
    if (!hasNext) return;
    final more = _suggestion();
    if (more != null) _queue.insert(_index + 1, more);
    await _savePosition();
    if (shuffle) {
      var j = _random.nextInt(_queue.length - 1);
      if (j >= _index) j++;
      _index = j;
    } else {
      _index++;
    }
    await _load(resume: false);
  }

  Future<void> previous() async {
    // Restart the track when more than 3 s in, like every music player.
    if (player.position > const Duration(seconds: 3) || !hasPrevious) {
      await player.seek(Duration.zero);
      return;
    }
    await _savePosition();
    _index--;
    await _load(resume: false);
  }

  Future<void> setSpeed(double speed) async {
    settings.playbackSpeed = speed;
    await player.setSpeed(speed);
    notifyListeners();
  }

  void setSleep(Duration? after, {bool endOfTrack = false}) {
    cancelSleep();
    if (endOfTrack) {
      sleepAtEndOfTrack = true;
    } else if (after != null) {
      sleepAt = DateTime.now().add(after);
      _sleepTimer = Timer(after, () {
        pause();
        cancelSleep();
      });
    }
    notifyListeners();
  }

  void cancelSleep() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepAt = null;
    sleepAtEndOfTrack = false;
    notifyListeners();
  }

  Future<void> stop() async {
    await _savePosition();
    _saveTimer?.cancel();
    await player.stop();
    _index = -1;
    _queue = [];
    _handler?.setItem(null);
    notifyListeners();
  }

  /// Keep the queue in step with library edits (rename, delete).
  void onItemRemoved(int id) {
    if (current?.id == id) {
      stop();
    } else {
      final i = _queue.indexWhere((e) => e.id == id);
      if (i >= 0) {
        _queue.removeAt(i);
        if (i < _index) _index--;
      }
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _sleepTimer?.cancel();
    _saveTimer?.cancel();
    player.dispose();
    super.dispose();
  }
}

/// Bridges the player to the Android media session (notification,
/// lock screen, headset buttons, Bluetooth).
class _ShelfAudioHandler extends BaseAudioHandler with SeekHandler {
  _ShelfAudioHandler(this.c);
  final PlayerController c;

  void setItem(MediaItem? item) {
    mediaItem.add(item);
    c._pushWidget();
  }

  void broadcast() {
    final p = c.player;
    playbackState.add(
      PlaybackState(
        // Same buttons as the design: −10 s, play/pause, +10 s, then
        // previous/next when there is a queue. They also drive the lock
        // screen and Bluetooth buttons.
        controls: [
          MediaControl.rewind,
          p.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.fastForward,
          if (c.hasPrevious) MediaControl.skipToPrevious,
          if (c.hasNext) MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (p.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: p.playing,
        updatePosition: p.position,
        bufferedPosition: p.bufferedPosition,
        speed: p.speed,
      ),
    );
    c._pushWidget();
  }

  @override
  Future<void> play() => c.player.play();
  @override
  Future<void> pause() => c.pause();
  @override
  Future<void> stop() => c.stop();
  @override
  Future<void> seek(Duration position) => c.seek(position);
  @override
  Future<void> skipToNext() => c.next();
  @override
  Future<void> skipToPrevious() => c.previous();
  @override
  Future<void> fastForward() => c.seekBy(const Duration(seconds: 10));
  @override
  Future<void> rewind() => c.seekBy(const Duration(seconds: -10));
}

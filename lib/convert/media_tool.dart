import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// "Convert and trim" (George, 0.4.6): one ffmpeg run per job.
///
/// Android runs the ffmpeg youtubedl-android already ships (nothing added to
/// the app). Windows runs a small ffmpeg built only for these jobs
/// (tools/build_ffmpeg.sh, about 4 MB) from `tools\ffmpeg.exe` in the app
/// folder, else any ffmpeg next to the app or on PATH.
///
/// Kept apart from PlatformBridge so the download engine's bridge and its
/// test fakes don't change. Tests set [instance].
abstract class MediaTool {
  static MediaTool? _instance;
  static MediaTool get instance => _instance ??= Platform.isAndroid
      ? _AndroidMediaTool()
      : DesktopMediaTool();
  static set instance(MediaTool tool) => _instance = tool;

  Future<bool> available();

  /// Duration, size and codecs of a library file, or null if unreadable.
  Future<MediaInfo?> info(String mediaRef);

  /// JPEG thumbnails at [atMs] (null where a frame could not be read).
  Future<List<Uint8List?>> frames(
    String mediaRef,
    List<int> atMs, {
    int width = 160,
  });

  /// Runs ffmpeg with [args]; `{in}` in them stands for [mediaRef]. Progress
  /// is reported as the output time reached. Throws [MediaToolException], or
  /// [MediaCancelled] after [cancel].
  Future<void> run(
    int id,
    String mediaRef,
    List<String> args, {
    void Function(Duration done)? onProgress,
  });

  Future<void> cancel(int id);
}

class MediaToolException implements Exception {
  MediaToolException(this.message);
  final String message;
  @override
  String toString() => 'ffmpeg: $message';
}

class MediaCancelled implements Exception {}

class MediaInfo {
  const MediaInfo({
    this.durationMs,
    this.width,
    this.height,
    this.videoCodec,
    this.audioCodec,
    this.audioBitrate,
    this.bytes,
  });

  final int? durationMs;
  final int? width;
  final int? height;
  final String? videoCodec;

  /// ffmpeg's short name: aac, opus, vorbis, mp3, flac, …
  final String? audioCodec;

  /// Bits per second, when the container says.
  final int? audioBitrate;
  final int? bytes;

  bool get hasVideo => videoCodec != null;
  bool get hasAudio => audioCodec != null;

  MediaInfo withBytes(int? b) => MediaInfo(
    durationMs: durationMs,
    width: width,
    height: height,
    videoCodec: videoCodec,
    audioCodec: audioCodec,
    audioBitrate: audioBitrate,
    bytes: b ?? bytes,
  );

  static MediaInfo fromMap(Map<String, Object?> m) => MediaInfo(
    durationMs: (m['durationMs'] as num?)?.toInt(),
    width: (m['width'] as num?)?.toInt(),
    height: (m['height'] as num?)?.toInt(),
    videoCodec: _codec(m['videoCodec'] as String?),
    audioCodec: m['audioCodec'] as String?,
    audioBitrate: (m['audioBitrate'] as num?)?.toInt(),
    bytes: (m['bytes'] as num?)?.toInt(),
  );

  // Android names video codecs by MIME subtype.
  static String? _codec(String? c) => switch (c) {
    null => null,
    'avc' => 'h264',
    'hevc' => 'hevc',
    'x-vnd.on2.vp8' => 'vp8',
    'x-vnd.on2.vp9' => 'vp9',
    'av01' => 'av1',
    'mp4v-es' => 'mpeg4',
    _ => c,
  };

  /// Reads `ffmpeg -i <file>`'s stderr (desktop).
  static MediaInfo? parseFfmpegBanner(String text) {
    final d = RegExp(r'Duration:\s*(\d+):(\d{2}):(\d{2})(?:\.(\d+))?')
        .firstMatch(text);
    int? durationMs;
    if (d != null) {
      final frac = d.group(4) ?? '0';
      durationMs =
          ((int.parse(d.group(1)!) * 3600 +
                  int.parse(d.group(2)!) * 60 +
                  int.parse(d.group(3)!)) *
              1000) +
          (int.parse(frac.padRight(3, '0').substring(0, 3)));
    }
    String? vCodec, aCodec;
    int? w, h, abr;
    for (final line in const LineSplitter().convert(text)) {
      if (!line.contains('Stream #')) continue;
      final v = RegExp(r'Video:\s*([A-Za-z0-9_]+)').firstMatch(line);
      if (v != null && vCodec == null) {
        // Cover pictures are "video" streams too; skip them.
        if (line.contains('attached pic')) continue;
        vCodec = v.group(1);
        final size = RegExp(r',\s*(\d{2,5})x(\d{2,5})').firstMatch(line);
        if (size != null) {
          w = int.parse(size.group(1)!);
          h = int.parse(size.group(2)!);
        }
      }
      final a = RegExp(r'Audio:\s*([A-Za-z0-9_]+)').firstMatch(line);
      if (a != null && aCodec == null) {
        aCodec = a.group(1);
        final b = RegExp(r'(\d+)\s*kb/s').firstMatch(line);
        if (b != null) abr = int.parse(b.group(1)!) * 1000;
      }
    }
    if (durationMs == null && vCodec == null && aCodec == null) return null;
    return MediaInfo(
      durationMs: durationMs,
      width: w,
      height: h,
      videoCodec: vCodec,
      audioCodec: aCodec,
      audioBitrate: abr,
    );
  }
}

/// Reads ffmpeg's `-progress pipe:1` lines: the output time reached.
Duration? progressTime(String line) {
  if (!line.startsWith('out_time_us=') && !line.startsWith('out_time_ms=')) {
    return null;
  }
  final us = int.tryParse(line.substring(line.indexOf('=') + 1).trim());
  return us == null || us < 0 ? null : Duration(microseconds: us);
}

// ---- Android: MediaTool.kt over "app.shelf/media" ------------------------

class _AndroidMediaTool implements MediaTool {
  _AndroidMediaTool() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'progress') {
        final a = Map<String, Object?>.from(call.arguments as Map);
        _progress[a['id'] as int]?.call(
          Duration(microseconds: (a['us'] as num).toInt()),
        );
      }
    });
  }

  static const _channel = MethodChannel('app.shelf/media');
  final _progress = <int, void Function(Duration)>{};

  @override
  Future<bool> available() async {
    try {
      return await _channel.invokeMethod<bool>('available') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<MediaInfo?> info(String mediaRef) async {
    try {
      final m = await _channel.invokeMethod<Map>('info', {'ref': mediaRef});
      return m == null ? null : MediaInfo.fromMap(Map.from(m));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Uint8List?>> frames(
    String mediaRef,
    List<int> atMs, {
    int width = 160,
  }) async {
    try {
      final list = await _channel.invokeMethod<List>('frames', {
        'ref': mediaRef,
        'atMs': atMs,
        'width': width,
      });
      return [for (final f in list ?? const []) f as Uint8List?];
    } catch (_) {
      return List.filled(atMs.length, null);
    }
  }

  @override
  Future<void> run(
    int id,
    String mediaRef,
    List<String> args, {
    void Function(Duration done)? onProgress,
  }) async {
    if (onProgress != null) _progress[id] = onProgress;
    try {
      await _channel.invokeMethod('run', {
        'id': id,
        'ref': mediaRef,
        'args': args,
      });
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') throw MediaCancelled();
      throw MediaToolException(e.message ?? e.code);
    } finally {
      _progress.remove(id);
    }
  }

  @override
  Future<void> cancel(int id) => _channel.invokeMethod('cancel', {'id': id});
}

// ---- Windows (and Linux, for tests): ffmpeg as a child process -----------

class DesktopMediaTool implements MediaTool {
  DesktopMediaTool({this.executable});

  /// Fixed path (tests); otherwise looked up once.
  final String? executable;
  String? _found;
  final _running = <int, Process>{};
  final _cancelled = <int>{};

  static String get _name => Platform.isWindows ? 'ffmpeg.exe' : 'ffmpeg';

  Future<String?> _ffmpeg() async {
    if (executable != null) return executable;
    if (_found != null && await File(_found!).exists()) return _found;
    final appDir = p.dirname(Platform.resolvedExecutable);
    for (final c in [p.join(appDir, 'tools', _name), p.join(appDir, _name)]) {
      if (await File(c).exists()) return _found = c;
    }
    try {
      final r = await Process.run(Platform.isWindows ? 'where' : 'which', [
        _name,
      ]);
      if (r.exitCode == 0) {
        final path = (r.stdout as String).split(RegExp(r'\r?\n')).first.trim();
        if (path.isNotEmpty) return _found = path;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<bool> available() async => await _ffmpeg() != null;

  @override
  Future<MediaInfo?> info(String mediaRef) async {
    final ff = await _ffmpeg();
    if (ff == null) return null;
    try {
      final r = await Process.run(ff, [
        '-hide_banner',
        '-nostdin',
        '-i',
        mediaRef,
      ], stderrEncoding: const Utf8Codec(allowMalformed: true));
      final info = MediaInfo.parseFfmpegBanner(r.stderr as String);
      int? bytes;
      try {
        bytes = await File(mediaRef).length();
      } catch (_) {}
      return info?.withBytes(bytes);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Uint8List?>> frames(
    String mediaRef,
    List<int> atMs, {
    int width = 160,
  }) async {
    final ff = await _ffmpeg();
    final out = <Uint8List?>[];
    for (final ms in atMs) {
      if (ff == null) {
        out.add(null);
        continue;
      }
      try {
        final r = await Process.run(ff, [
          '-hide_banner', '-nostdin', '-loglevel', 'error', //
          '-ss', seconds(ms), '-i', mediaRef,
          '-frames:v', '1', '-an', '-vf', 'scale=$width:-2',
          '-f', 'image2pipe', '-c:v', 'mjpeg', '-q:v', '6', 'pipe:1',
        ], stdoutEncoding: null);
        final bytes = r.stdout as List<int>;
        out.add(
          r.exitCode == 0 && bytes.isNotEmpty
              ? Uint8List.fromList(bytes)
              : null,
        );
      } catch (_) {
        out.add(null);
      }
    }
    return out;
  }

  @override
  Future<void> run(
    int id,
    String mediaRef,
    List<String> args, {
    void Function(Duration done)? onProgress,
  }) async {
    final ff = await _ffmpeg();
    if (ff == null) throw MediaToolException('ffmpeg not found');
    _cancelled.remove(id);
    final proc = await Process.start(ff, [
      for (final a in args) a == '{in}' ? mediaRef : a,
    ]);
    _running[id] = proc;
    final err = StringBuffer();
    final errDone = proc.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen((s) {
          err.write(s);
          if (err.length > 8000) {
            final keep = err.toString().substring(err.length - 4000);
            err
              ..clear()
              ..write(keep);
          }
        })
        .asFuture<void>();
    final outDone = proc.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen((line) {
          final t = progressTime(line);
          if (t != null) onProgress?.call(t);
        })
        .asFuture<void>();
    final code = await proc.exitCode;
    await Future.wait([errDone, outDone]).catchError((_) => const <void>[]);
    _running.remove(id);
    if (_cancelled.remove(id)) throw MediaCancelled();
    if (code != 0) {
      final e = err.toString();
      throw MediaToolException(
        e.length > 1500 ? e.substring(e.length - 1500) : e,
      );
    }
  }

  @override
  Future<void> cancel(int id) async {
    _cancelled.add(id);
    // ffmpeg stops cleanly on "q"; kill if it doesn't.
    final proc = _running[id];
    if (proc == null) return;
    try {
      proc.stdin.write('q');
      await proc.stdin.flush();
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 500));
    _running[id]?.kill();
  }
}

/// "12.345" for ffmpeg's -ss / -t.
String seconds(int ms) {
  final s = ms ~/ 1000;
  final r = (ms % 1000).toString().padLeft(3, '0');
  return '$s.$r';
}

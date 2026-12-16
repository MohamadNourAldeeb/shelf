import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/convert/convert_jobs.dart';
import 'package:shelf/convert/media_tool.dart';

/// Convert and trim (0.4.6). The argument lists are checked by running them:
/// with an ffmpeg on PATH (or SHELF_FFMPEG), sample files are made and every
/// job is run on them. Without ffmpeg only the pure helpers are tested.
void main() {
  group('helpers', () {
    test('clock round trip', () {
      expect(clipClock(318400), '05:18.4');
      expect(clipClock(3723500), '1:02:03.5');
      expect(parseClipClock('05:18.4'), 318400);
      expect(parseClipClock('١٤:٢٨٫٠'.replaceAll('٫', '.')), 868000);
      expect(parseClipClock('1:02:03.5'), 3723500);
      expect(parseClipClock('42'), 42000);
      expect(parseClipClock('a:b'), isNull);
    });

    test('ffmpeg banner', () {
      const banner = '''
Input #0, mov,mp4,m4a,3gp,3g2,mj2, from 'x.mp4':
  Duration: 00:24:10.12, start: 0.000000, bitrate: 1600 kb/s
  Stream #0:0[0x1](und): Video: h264 (High) (avc1 / 0x31637661), yuv420p(progressive), 1920x1080 [SAR 1:1 DAR 16:9], 1470 kb/s, 30 fps (default)
  Stream #0:1[0x2](und): Audio: aac (LC) (mp4a / 0x6134706D), 44100 Hz, stereo, fltp, 128 kb/s (default)
  Stream #0:2: Video: mjpeg (Baseline), yuvj420p(pc), 300x300, 90k tbr (attached pic)
''';
      final i = MediaInfo.parseFfmpegBanner(banner)!;
      expect(i.durationMs, 1450120);
      expect(i.videoCodec, 'h264');
      expect((i.width, i.height), (1920, 1080));
      expect(i.audioCodec, 'aac');
      expect(i.audioBitrate, 128000);
      expect(MediaInfo.parseFfmpegBanner('nothing here'), isNull);
    });

    test('progress lines', () {
      expect(
        progressTime('out_time_us=1500000'),
        const Duration(seconds: 1, milliseconds: 500),
      );
      expect(progressTime('out_time_us=N/A'), isNull);
      expect(progressTime('frame=12'), isNull);
    });

    test('estimates', () {
      expect(audioEstimate(60000, 128), 960000);
      const info = MediaInfo(durationMs: 100000, bytes: 1000000);
      expect(clipEstimate(info, 25000), 250000);
      expect(copiedAudioFormat('opus').ext, 'opus');
      expect(copiedAudioFormat('aac').ext, 'm4a');
    });
  });

  final exe = Platform.environment['SHELF_FFMPEG'] ?? _which('ffmpeg');
  group('ffmpeg runs', () {
    late Directory dir;
    late MediaTool tool;
    late String mp4, webm;

    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('shelf_convert');
      tool = DesktopMediaTool(executable: exe);
      // Samples with whatever encoders this ffmpeg has (a full one in CI).
      mp4 = '${dir.path}/src.mp4';
      webm = '${dir.path}/src.webm';
      await _make(exe!, mp4, ['-c:v', 'libx264', '-g', '60', '-c:a', 'aac']);
      await _make(exe, webm, [
        '-c:v',
        'libvpx-vp9',
        '-b:v',
        '300k',
        '-c:a',
        'libopus',
      ]);
    });
    tearDownAll(() => dir.delete(recursive: true));

    test('info', () async {
      final i = (await tool.info(mp4))!;
      expect(i.durationMs, closeTo(8000, 100));
      expect(i.videoCodec, 'h264');
      expect(i.audioCodec, 'aac');
      expect(i.bytes, greaterThan(0));
    });

    for (final f in AudioFormat.values) {
      test('audio $f from mp4 and webm', () async {
        for (final src in [mp4, webm]) {
          final info = (await tool.info(src))!;
          final job = audioJob(
            outBase: '${dir.path}/a_${f.name}_${src.hashCode}',
            format: f,
            kbps: 128,
            sourceCodec: info.audioCodec,
            title: 'أمسية عود',
          );
          var last = Duration.zero;
          await tool.run(1, src, job.args, onProgress: (d) => last = d);
          final out = File(job.args.last);
          expect(await out.length(), greaterThan(1000));
          final o = (await tool.info(out.path))!;
          expect(o.hasVideo, isFalse);
          expect(o.durationMs, closeTo(8000, 150));
          expect(last.inMilliseconds, greaterThan(0));
        }
      });
    }

    test('audio range', () async {
      final job = audioJob(
        outBase: '${dir.path}/range',
        format: AudioFormat.mp3,
        startMs: 2000,
        endMs: 5500,
      );
      await tool.run(2, mp4, job.args);
      final o = (await tool.info(job.args.last))!;
      expect(o.durationMs, closeTo(3500, 120));
    });

    test('video clip copies streams', () async {
      for (final (src, ext) in [(mp4, 'mp4'), (webm, 'webm')]) {
        final job = videoClipJob(
          outBase: '${dir.path}/clip_$ext',
          sourceExt: ext,
          startMs: 2000,
          endMs: 6000,
          title: 'مقطع',
        );
        await tool.run(3, src, job.args);
        final o = (await tool.info(job.args.last))!;
        expect(o.hasVideo, isTrue);
        expect(o.hasAudio, isTrue);
        // Starts on the key frame at or before 2 s.
        expect(o.durationMs!, inInclusiveRange(3900, 6200));
      }
    });

    test('gif', () async {
      final job = gifJob(
        outBase: '${dir.path}/g',
        startMs: 1000,
        endMs: 3000,
        sourceWidth: 1280,
      );
      await tool.run(4, mp4, job.args);
      // The small Windows build has no GIF reader; check the header.
      final head = File(job.args.last).readAsBytesSync().sublist(0, 10);
      expect(String.fromCharCodes(head.sublist(0, 6)), 'GIF89a');
      expect(head[6] | head[7] << 8, gifMaxWidth);
    });

    test('frames', () async {
      final f = await tool.frames(mp4, [0, 4000, 7500]);
      expect(f.length, 3);
      for (final b in f) {
        expect(b, isNotNull);
        expect(b!.sublist(0, 2), [0xFF, 0xD8]); // JPEG
      }
    });

    test('cancel', () async {
      final job = gifJob(outBase: '${dir.path}/c', startMs: 0, endMs: 8000);
      final done = expectLater(
        tool.run(5, mp4, job.args),
        throwsA(isA<MediaCancelled>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tool.cancel(5);
      await done;
    });

    test('a broken input says why', () async {
      final bad = File('${dir.path}/bad.mp4')..writeAsStringSync('not media');
      final job = audioJob(outBase: '${dir.path}/bad', format: AudioFormat.mp3);
      await expectLater(
        tool.run(6, bad.path, job.args),
        throwsA(isA<MediaToolException>()),
      );
    });
  }, skip: exe == null ? 'no ffmpeg on PATH' : false);
}

String? _which(String name) {
  try {
    final r = Process.runSync('which', [name]);
    final s = (r.stdout as String).trim();
    return r.exitCode == 0 && s.isNotEmpty ? s : null;
  } catch (_) {
    return null;
  }
}

/// 8 s of test picture and tone. SHELF_SAMPLE_FFMPEG can name a fuller
/// ffmpeg for making them when the one under test has no encoders.
Future<void> _make(String exe, String out, List<String> codecs) async {
  final maker = Platform.environment['SHELF_SAMPLE_FFMPEG'] ?? exe;
  final r = await Process.run(maker, [
    '-loglevel',
    'error',
    '-y',
    '-f',
    'lavfi',
    '-i',
    'testsrc2=size=1280x720:rate=30',
    '-f',
    'lavfi',
    '-i',
    'sine=frequency=440:sample_rate=48000',
    '-t',
    '8',
    ...codecs,
    out,
  ]);
  if (r.exitCode != 0) throw StateError('sample: ${r.stderr}');
}

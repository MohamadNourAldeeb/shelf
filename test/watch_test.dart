import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/watch/watch.dart';

Uint8List _box(String type, int bodyLen) {
  final b = ByteData(8 + bodyLen);
  b.setUint32(0, 8 + bodyLen);
  for (var i = 0; i < 4; i++) {
    b.setUint8(4 + i, type.codeUnitAt(i));
  }
  return b.buffer.asUint8List();
}

void main() {
  test('mp4: init through moov, index is sidx', () {
    final bytes = Uint8List.fromList([
      ..._box('ftyp', 16), // 0..23
      ..._box('moov', 700), // 24..731
      ..._box('sidx', 300), // 732..1039
      ..._box('moof', 10),
    ]);
    final r = parseDashRanges(bytes)!;
    expect(r.initEnd, 731);
    expect(r.indexStart, 732);
    expect(r.indexEnd, 1039);
  });

  test('webm: init through Tracks, index is Cues', () {
    final bytes = <int>[
      // EBML header, 4 bytes of body
      0x1A, 0x45, 0xDF, 0xA3, 0x84, 0, 0, 0, 0, //
      // Segment, unknown size
      0x18, 0x53, 0x80, 0x67, 0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
      // Info, 3 bytes
      0x15, 0x49, 0xA9, 0x66, 0x83, 0, 0, 0,
      // Tracks, 2 bytes
      0x16, 0x54, 0xAE, 0x6B, 0x82, 0, 0,
      // Cues, 5 bytes (2-byte size)
      0x1C, 0x53, 0xBB, 0x6B, 0x40, 0x05, 0, 0, 0, 0, 0,
      // Cluster
      0x1F, 0x43, 0xB6, 0x75, 0x81, 0,
    ];
    final r = parseDashRanges(Uint8List.fromList(bytes))!;
    // Cues start after 9 + 12 + 8 + 7 = 36 bytes.
    expect(r.initEnd, 35);
    expect(r.indexStart, 36);
    expect(r.indexEnd, 36 + 6 + 5 - 1);
  });

  final json = jsonEncode({
    'duration': 212,
    'formats': [
      {
        'url': 'https://a/1',
        'vcodec': 'none',
        'acodec': 'mp4a.40.2',
        'ext': 'm4a',
        'abr': 128,
        'language_preference': 10,
      },
      {
        'url': 'https://a/2',
        'vcodec': 'none',
        'acodec': 'mp4a.40.2',
        'ext': 'm4a',
        'abr': 128,
        'language_preference': -1,
      },
      {
        'url': 'https://a/3',
        'vcodec': 'avc1.640028',
        'acodec': 'none',
        'ext': 'mp4',
        'height': 1080,
        'fps': 30,
        'tbr': 2500,
      },
      {
        'url': 'https://a/4',
        'vcodec': 'vp09.00.40.08',
        'acodec': 'none',
        'ext': 'webm',
        'height': 1080,
        'tbr': 2000,
      },
      {
        'url': 'https://a/5',
        'vcodec': 'vp09.00.50.08',
        'acodec': 'none',
        'ext': 'webm',
        'height': 2160,
        'fps': 60,
        'tbr': 15000,
      },
      {
        'url': 'https://a/6',
        'vcodec': 'avc1.42001E',
        'acodec': 'mp4a.40.2',
        'ext': 'mp4',
        'height': 360,
      },
      {
        'url': 'https://a/7',
        'protocol': 'm3u8_native',
        'vcodec': 'avc1',
        'acodec': 'mp4a',
        'height': 720,
      },
    ],
  });

  test('qualities: every height, H.264 first, original sound', () {
    final list = watchQualities(json, split: true);
    expect(list.map((q) => q.label), ['2160p60', '1080p', '360p']);
    expect(list[1].video['url'], 'https://a/3');
    expect(list[1].audio!['url'], 'https://a/1');
    expect(list.last.muxed, isTrue);
    expect(pickQuality(list, null).height, 1080);
    expect(pickQuality(list, 480).height, 360);
  });

  test('qualities without joining: muxed only', () {
    final list = watchQualities(json, split: false);
    expect(list.map((q) => q.height), [360]);
  });

  test('mpd names both streams with their ranges', () {
    final q = watchQualities(json, split: true)[1];
    final mpd = buildMpd(
      seconds: 212,
      videos: [
        (
          {...q.video, 'url': 'https://v/x?a=1&b=2'},
          (initEnd: 740, indexStart: 741, indexEnd: 1500),
        ),
      ],
      audio: q.audio!,
      audioRanges: (initEnd: 600, indexStart: 601, indexEnd: 900),
    );
    expect(mpd, contains('a=1&amp;b=2'));
    expect(mpd, contains('indexRange="741-1500"'));
    expect(mpd, contains('<Initialization range="0-600"/>'));
    expect(mpd, contains('codecs="mp4a.40.2"'));
    expect(mpd, contains('mediaPresentationDuration="PT212.000S"'));
  });

  test('per hour and history', () {
    final q = watchQualities(json, split: true)[1];
    // (2500 + 128) kbps for an hour.
    expect(bytesPerHour(q), ((2500 + 128) * 1000 / 8 * 3600).round());
    final w = WatchedVideo.fromJson({
      'id': 'aaaaaaaaaaa',
      'title': 't',
      'duration': 600,
      'pos': 120000,
      'maxh': 2160,
    })!;
    expect(w.left, const Duration(minutes: 8));
    expect(w.progress, closeTo(0.2, 0.001));
    final e = parseWatchSearch(
      jsonEncode({
        'shelf_search': [
          {
            'id': 'bbbbbbbbbbb',
            'title': 'x',
            'view_count': 1200000,
            'timestamp': 1700000000,
          },
        ],
      }),
    );
    expect(e.single.views, 1200000);
    expect(e.single.uploaded!.year, 2023);
  });
}

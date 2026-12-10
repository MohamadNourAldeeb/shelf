import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/engine/cover_art.dart';

Uint8List box(String type, List<int> body) {
  final h = ByteData(4)..setUint32(0, body.length + 8);
  return Uint8List.fromList([
    ...h.buffer.asUint8List(),
    ...type.codeUnits,
    ...body,
  ]);
}

/// A tiny MP4 skeleton: one track whose chunk table points into mdat.
Uint8List mp4({
  required bool moovFirst,
  required int Function(int mdatData) offset,
}) {
  final ftyp = box('ftyp', [...'isom'.codeUnits, 0, 0, 2, 0]);
  final payload = List<int>.generate(32, (i) => i);
  Uint8List moovWith(int chunk) {
    final stco = box('stco', [
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      1,
      ...(ByteData(4)..setUint32(0, chunk)).buffer.asUint8List(),
    ]);
    return box(
      'moov',
      box('trak', box('mdia', box('minf', box('stbl', stco)))),
    );
  }

  final mdat = box('mdat', payload);
  if (moovFirst) {
    final moovLen = moovWith(0).length;
    final dataAt = ftyp.length + moovLen + 8;
    return Uint8List.fromList([...ftyp, ...moovWith(offset(dataAt)), ...mdat]);
  }
  final dataAt = ftyp.length + 8;
  return Uint8List.fromList([...ftyp, ...mdat, ...moovWith(offset(dataAt))]);
}

int indexOf(List<int> hay, List<int> needle) {
  for (var i = 0; i + needle.length <= hay.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return i;
  }
  return -1;
}

int stcoValue(Uint8List f) {
  final at = indexOf(f, 'stco'.codeUnits);
  return ByteData.sublistView(f).getUint32(at + 4 + 8);
}

void main() {
  late Directory tmp;
  final jpeg = Uint8List.fromList([
    0xFF,
    0xD8,
    0xFF,
    0xE0,
    1,
    2,
    3,
    4,
    0xFF,
    0xD9,
  ]);

  setUp(() async => tmp = await Directory.systemTemp.createTemp('cover'));
  tearDown(() => tmp.delete(recursive: true));

  for (final moovFirst in [false, true]) {
    test(
      'MP4 cover goes in, chunk offsets still point at the data (moov ${moovFirst ? 'first' : 'last'})',
      () async {
        final f = File('${tmp.path}/a.mp4');
        await f.writeAsBytes(mp4(moovFirst: moovFirst, offset: (d) => d));
        expect(await embedCover(f, 'mp4', jpeg), isTrue);
        final out = await f.readAsBytes();
        expect(indexOf(out, 'covr'.codeUnits), greaterThan(0));
        expect(indexOf(out, jpeg), greaterThan(0));
        // The stco entry must still land on the first payload byte (0x00 0x01 …).
        final dataAt = stcoValue(out);
        expect(out.sublist(dataAt, dataAt + 4), [0, 1, 2, 3]);
        // A second cover replaces the first instead of adding another.
        expect(await embedCover(f, 'mp4', jpeg), isTrue);
        final again = await f.readAsBytes();
        expect(
          indexOf(
            again.sublist(indexOf(again, 'covr'.codeUnits) + 4),
            'covr'.codeUnits,
          ),
          -1,
        );
        final d2 = stcoValue(again);
        expect(again.sublist(d2, d2 + 4), [0, 1, 2, 3]);
      },
    );
  }

  test('MP3 gets an ID3 APIC frame and keeps the audio and old tags', () async {
    final f = File('${tmp.path}/a.mp3');
    final title = [...'TIT2'.codeUnits, 0, 0, 0, 3, 0, 0, 0, ...'hi'.codeUnits];
    final tag = [
      0x49,
      0x44,
      0x33,
      3,
      0,
      0,
      0,
      0,
      0,
      title.length + 5,
      ...title,
      0,
      0,
      0,
      0,
      0,
    ];
    final audio = [0xFF, 0xFB, 0x90, 0x64, 9, 9, 9];
    await f.writeAsBytes([...tag, ...audio]);
    expect(await embedCover(f, 'mp3', jpeg), isTrue);
    final out = await f.readAsBytes();
    expect(out.sublist(0, 3), 'ID3'.codeUnits);
    expect(indexOf(out, 'TIT2'.codeUnits), greaterThan(0));
    expect(indexOf(out, 'APIC'.codeUnits), greaterThan(0));
    expect(out.sublist(out.length - audio.length), audio);
  });

  test('WebP and other formats are left alone', () async {
    final f = File('${tmp.path}/a.mp4');
    await f.writeAsBytes(mp4(moovFirst: false, offset: (d) => d));
    final before = await f.readAsBytes();
    expect(
      await embedCover(f, 'mp4', Uint8List.fromList('RIFF0000WEBP'.codeUnits)),
      isFalse,
    );
    expect(await f.readAsBytes(), before);
    expect(await embedCover(f, 'webm', jpeg), isFalse);
  });

  test('YouTube WebP thumbnails are asked for as JPEG', () {
    expect(
      preferJpeg('https://i.ytimg.com/vi_webp/abc/maxresdefault.webp'),
      'https://i.ytimg.com/vi/abc/maxresdefault.jpg',
    );
    expect(
      preferJpeg('https://example.com/a.webp'),
      'https://example.com/a.webp',
    );
  });
}

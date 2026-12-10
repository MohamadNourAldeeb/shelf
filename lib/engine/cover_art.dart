import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Cover pictures (George, 0.4.0): a site download's thumbnail is kept next
/// to the library, so rows and the player can show it, and written into the
/// file itself (MP4/M4A as an `covr` atom, MP3 as an ID3 APIC frame), so
/// other players and the gallery show it too.
///
/// Done in Dart for every engine (NewPipe's fast path, yt-dlp, desktop), so
/// no ffmpeg run is needed. Anything unexpected leaves the file untouched.
class Covers {
  Covers._();

  /// Set at start-up to the app's support folder; null in tests.
  static String? root;

  static final Map<int, bool> _known = {};

  static String? pathFor(int id) =>
      root == null ? null : p.join(root!, 'covers', '$id.img');

  /// Whether item [id] has a saved cover (cached; cheap to call in build).
  static bool has(int id) {
    final path = pathFor(id);
    if (path == null) return false;
    return _known[id] ??= File(path).existsSync();
  }

  static Future<void> save(int id, Uint8List bytes) async {
    final path = pathFor(id);
    if (path == null) return;
    final f = File(path);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes, flush: true);
    _known[id] = true;
  }

  static Future<void> delete(int id) async {
    final path = pathFor(id);
    _known.remove(id);
    if (path == null) return;
    try {
      await File(path).delete();
    } catch (_) {}
  }
}

/// The thumbnail address as a JPEG where the site offers one: YouTube's
/// `vi_webp/.../x.webp` has the same picture at `vi/.../x.jpg`, and only JPEG
/// and PNG can go inside the file.
String preferJpeg(String url) {
  final u = Uri.tryParse(url);
  if (u == null) return url;
  if (u.host.endsWith('ytimg.com') && u.path.contains('/vi_webp/')) {
    return u
        .replace(
          path: u.path
              .replaceFirst('/vi_webp/', '/vi/')
              .replaceFirst(RegExp(r'\.webp$'), '.jpg'),
        )
        .toString();
  }
  return url;
}

Future<Uint8List?> fetchCover(
  String url, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client
        .getUrl(Uri.parse(preferJpeg(url)))
        .timeout(timeout);
    final res = await req.close().timeout(timeout);
    if (res.statusCode != 200) {
      await res.drain<void>().catchError((_) {});
      return null;
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in res.timeout(timeout)) {
      builder.add(chunk);
      if (builder.length > 8 * 1024 * 1024) return null; // not a thumbnail
    }
    return builder.takeBytes();
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

enum ImageType { jpeg, png, other }

ImageType imageTypeOf(Uint8List b) {
  if (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return ImageType.jpeg;
  }
  if (b.length > 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47) {
    return ImageType.png;
  }
  return ImageType.other;
}

/// Writes [image] into [file] as its cover when the format allows.
/// Returns true when the file was changed.
Future<bool> embedCover(File file, String extension, Uint8List image) async {
  final type = imageTypeOf(image);
  if (type == ImageType.other) return false;
  try {
    switch (extension.toLowerCase()) {
      case 'mp4' || 'm4a' || 'm4v' || 'mov':
        return await embedMp4Cover(file, image, type);
      case 'mp3':
        return await embedMp3Cover(file, image, type);
    }
  } catch (_) {}
  return false;
}

// ---- MP4 ----------------------------------------------------------------

class _Box {
  _Box(this.type, this.start, this.size, this.header);
  final String type;
  final int start; // offset of the header
  final int size; // whole box, header included
  final int header; // 8 or 16
}

Future<List<_Box>> _topBoxes(RandomAccessFile raf, int length) async {
  final boxes = <_Box>[];
  var pos = 0;
  while (pos + 8 <= length) {
    await raf.setPosition(pos);
    final h = await raf.read(16);
    if (h.length < 8) break;
    final bd = ByteData.sublistView(Uint8List.fromList(h));
    var size = bd.getUint32(0);
    final type = String.fromCharCodes(h.sublist(4, 8));
    var header = 8;
    if (size == 1) {
      if (h.length < 16) break;
      size = bd.getUint64(8);
      header = 16;
    } else if (size == 0) {
      size = length - pos;
    }
    if (size < header || pos + size > length) {
      throw const FormatException('bad box');
    }
    boxes.add(_Box(type, pos, size, header));
    pos += size;
  }
  return boxes;
}

List<_Box> _children(Uint8List data, int from, int to) {
  final out = <_Box>[];
  final bd = ByteData.sublistView(data);
  var pos = from;
  while (pos + 8 <= to) {
    var size = bd.getUint32(pos);
    var header = 8;
    if (size == 1) {
      size = bd.getUint64(pos + 8);
      header = 16;
    } else if (size == 0) {
      size = to - pos;
    }
    if (size < header || pos + size > to) {
      throw const FormatException('bad child box');
    }
    out.add(
      _Box(
        String.fromCharCodes(data.sublist(pos + 4, pos + 8)),
        pos,
        size,
        header,
      ),
    );
    pos += size;
  }
  return out;
}

Uint8List _box(String type, List<int> body) {
  final out = BytesBuilder();
  final h = ByteData(8)..setUint32(0, body.length + 8);
  out.add(h.buffer.asUint8List(0, 4));
  out.add(type.codeUnits);
  out.add(body);
  return out.takeBytes();
}

const _metaHdlr = [
  0, 0, 0, 0x21, 0x68, 0x64, 0x6C, 0x72, 0, 0, 0, 0, 0, 0, 0, 0, //
  0x6D, 0x64, 0x69, 0x72, 0x61, 0x70, 0x70, 0x6C, 0, 0, 0, 0, 0, 0, 0, 0, 0,
];

/// Rebuilds the children of a container, replacing the one named [type]
/// (or adding it at the end) with [make]'s result.
Uint8List _withChild(
  Uint8List data,
  int from,
  int to,
  String type,
  Uint8List Function(_Box? old) make,
) {
  final kids = _children(data, from, to);
  final out = BytesBuilder();
  var done = false;
  for (final k in kids) {
    if (k.type == type && !done) {
      out.add(make(k));
      done = true;
    } else {
      out.add(data.sublist(k.start, k.start + k.size));
    }
  }
  if (!done) out.add(make(null));
  return out.takeBytes();
}

Uint8List _newMoov(Uint8List moov, Uint8List image, ImageType type) {
  final covr = _box(
    'covr',
    _box('data', [
      0,
      0,
      0,
      type == ImageType.png ? 14 : 13,
      0,
      0,
      0,
      0,
      ...image,
    ]),
  );
  final moovBody = _withChild(moov, 8, moov.length, 'udta', (udta) {
    final udtaBody = udta == null
        ? Uint8List(0)
        : moov.sublist(udta.start + udta.header, udta.start + udta.size);
    final newUdta = _withChild(udtaBody, 0, udtaBody.length, 'meta', (meta) {
      // meta is a full box: 4 bytes of version and flags before children.
      final metaBody = meta == null
          ? Uint8List.fromList([0, 0, 0, 0, ..._metaHdlr])
          : udtaBody.sublist(meta.start + meta.header, meta.start + meta.size);
      final children = _withChild(metaBody, 4, metaBody.length, 'ilst', (ilst) {
        final ilstBody = ilst == null
            ? Uint8List(0)
            : metaBody.sublist(
                ilst.start + ilst.header,
                ilst.start + ilst.size,
              );
        return _box(
          'ilst',
          _withChild(ilstBody, 0, ilstBody.length, 'covr', (_) => covr),
        );
      });
      return _box('meta', [...metaBody.sublist(0, 4), ...children]);
    });
    return _box('udta', newUdta);
  });
  return _box('moov', moovBody);
}

/// Shifts every chunk offset (stco/co64) in [moov] by [delta].
void _shiftOffsets(Uint8List moov, int delta) {
  final bd = ByteData.sublistView(moov);
  void walk(int from, int to) {
    for (final b in _children(moov, from, to)) {
      final body = b.start + b.header;
      final end = b.start + b.size;
      switch (b.type) {
        case 'trak' || 'mdia' || 'minf' || 'stbl':
          walk(body, end);
        case 'stco':
          final n = bd.getUint32(body + 4);
          for (var i = 0; i < n; i++) {
            final at = body + 8 + i * 4;
            final v = bd.getUint32(at) + delta;
            if (v > 0xFFFFFFFF) throw const FormatException('stco overflow');
            bd.setUint32(at, v);
          }
        case 'co64':
          final n = bd.getUint32(body + 4);
          for (var i = 0; i < n; i++) {
            final at = body + 8 + i * 8;
            bd.setUint64(at, bd.getUint64(at) + delta);
          }
      }
    }
  }

  walk(8, moov.length);
}

Future<bool> embedMp4Cover(File file, Uint8List image, ImageType type) async {
  final length = await file.length();
  final raf = await file.open(mode: FileMode.append);
  try {
    final boxes = await _topBoxes(raf, length);
    final moovBox = boxes.where((b) => b.type == 'moov').firstOrNull;
    if (moovBox == null || moovBox.size > 64 * 1024 * 1024) return false;
    await raf.setPosition(moovBox.start);
    var moov = Uint8List.fromList(await raf.read(moovBox.size));
    if (moovBox.header == 16) {
      // Normalise a 64-bit header to the plain form the rebuild expects.
      moov = _box('moov', moov.sublist(16));
    }
    final newMoov = _newMoov(moov, image, type);
    final delta = newMoov.length - moovBox.size;
    final mdatAfter = boxes.any(
      (b) => b.type == 'mdat' && b.start > moovBox.start,
    );
    if (mdatAfter && delta != 0) _shiftOffsets(newMoov, delta);

    if (moovBox.start + moovBox.size == length) {
      // moov is last (Android's muxer and most servers): rewrite the tail.
      await raf.truncate(moovBox.start);
      await raf.setPosition(moovBox.start);
      await raf.writeFrom(newMoov);
      await raf.flush();
      return true;
    }
    await raf.close();
    // moov in the middle or at the front: write a new file and swap it in.
    final tmp = File('${file.path}.cover');
    final src = await file.open();
    final out = await tmp.open(mode: FileMode.write);
    try {
      Future<void> copy(int from, int to) async {
        await src.setPosition(from);
        var left = to - from;
        while (left > 0) {
          final chunk = await src.read(left < 1 << 20 ? left : 1 << 20);
          if (chunk.isEmpty) throw const FormatException('short read');
          await out.writeFrom(chunk);
          left -= chunk.length;
        }
      }

      await copy(0, moovBox.start);
      await out.writeFrom(newMoov);
      await copy(moovBox.start + moovBox.size, length);
      await out.flush();
    } finally {
      await src.close();
      await out.close();
    }
    await tmp.rename(file.path);
    return true;
  } finally {
    try {
      await raf.close();
    } catch (_) {}
  }
}

// ---- MP3 ----------------------------------------------------------------

int _syncsafe(List<int> b) =>
    (b[0] & 0x7F) << 21 |
    (b[1] & 0x7F) << 14 |
    (b[2] & 0x7F) << 7 |
    (b[3] & 0x7F);

List<int> _toSyncsafe(int v) => [
  (v >> 21) & 0x7F,
  (v >> 14) & 0x7F,
  (v >> 7) & 0x7F,
  v & 0x7F,
];

Future<bool> embedMp3Cover(File file, Uint8List image, ImageType type) async {
  final bytes = await file.readAsBytes();
  var version = 3;
  var frames = <int>[];
  var audioStart = 0;
  if (bytes.length > 10 &&
      bytes[0] == 0x49 &&
      bytes[1] == 0x44 &&
      bytes[2] == 0x33) {
    version = bytes[3];
    final flags = bytes[5];
    if (version < 3 || version > 4 || flags & 0x80 != 0 || flags & 0x10 != 0) {
      return false;
    }
    final size = _syncsafe(bytes.sublist(6, 10));
    audioStart = 10 + size;
    if (audioStart > bytes.length) return false;
    frames = _dropFrames(bytes.sublist(10, audioStart), version, flags, 'APIC');
  }
  final mime = type == ImageType.png ? 'image/png' : 'image/jpeg';
  final body = [0, ...mime.codeUnits, 0, 3, 0, ...image];
  final frameSize = version == 4
      ? _toSyncsafe(body.length)
      : (ByteData(4)..setUint32(0, body.length)).buffer.asUint8List();
  final apic = [...'APIC'.codeUnits, ...frameSize, 0, 0, ...body];
  final tagBody = [...frames, ...apic];
  final header = [
    0x49,
    0x44,
    0x33,
    version,
    0,
    0,
    ..._toSyncsafe(tagBody.length),
  ];
  final out = BytesBuilder(copy: false)
    ..add(header)
    ..add(tagBody)
    ..add(bytes.sublist(audioStart));
  final tmp = File('${file.path}.cover');
  await tmp.writeAsBytes(out.takeBytes(), flush: true);
  await tmp.rename(file.path);
  return true;
}

/// The tag's frames without any named [drop] (an old cover), and without
/// padding. An extended header is kept as it is.
List<int> _dropFrames(Uint8List tag, int version, int flags, String drop) {
  final out = <int>[];
  var pos = 0;
  if (flags & 0x40 != 0) {
    final ext = version == 4
        ? _syncsafe(tag.sublist(0, 4))
        : ByteData.sublistView(tag).getUint32(0) + 4;
    out.addAll(tag.sublist(0, ext));
    pos = ext;
  }
  while (pos + 10 <= tag.length) {
    if (tag[pos] == 0) break; // padding
    final id = String.fromCharCodes(tag.sublist(pos, pos + 4));
    final size = version == 4
        ? _syncsafe(tag.sublist(pos + 4, pos + 8))
        : ByteData.sublistView(tag).getUint32(pos + 4);
    final end = pos + 10 + size;
    if (end > tag.length) break;
    if (id != drop) out.addAll(tag.sublist(pos, end));
    pos = end;
  }
  return out;
}

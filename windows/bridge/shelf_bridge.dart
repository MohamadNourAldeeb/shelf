// shelf_bridge: native messaging host for the Shelf browser extension.
//
// Chrome/Edge start this program for each message and talk to it over
// stdin/stdout (4-byte little-endian length + UTF-8 JSON). It answers "ping"
// and hands "add" requests to Shelf by starting
//   shelf.exe --add <base64url(json)>
// next to this file. Shelf forwards that to its running window (single
// instance) or opens with it. Build: dart compile exe shelf_bridge.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const version = '1';

Future<Map<String, dynamic>?> readMessage() async {
  final bytes = BytesBuilder();
  await for (final chunk in stdin) {
    bytes.add(chunk);
    final all = bytes.toBytes();
    if (all.length >= 4) {
      final len = ByteData.sublistView(all, 0, 4).getUint32(0, Endian.little);
      if (len > 1024 * 1024) return null;
      if (all.length >= 4 + len) {
        return jsonDecode(utf8.decode(all.sublist(4, 4 + len))) as Map<String, dynamic>;
      }
    }
  }
  return null;
}

void writeMessage(Map<String, dynamic> msg) {
  final body = utf8.encode(jsonEncode(msg));
  final head = ByteData(4)..setUint32(0, body.length, Endian.little);
  stdout.add(head.buffer.asUint8List());
  stdout.add(body);
}

String shelfExe() {
  final dir = File(Platform.resolvedExecutable).parent.path;
  return '$dir${Platform.pathSeparator}shelf.exe';
}

Future<void> main() async {
  Map<String, dynamic>? msg;
  try {
    msg = await readMessage();
  } catch (_) {}
  final exe = shelfExe();
  final installed = File(exe).existsSync();
  if (msg == null) {
    writeMessage({'ok': false, 'error': 'bad message'});
  } else if (msg['type'] == 'ping') {
    writeMessage({'ok': installed, 'version': version, if (!installed) 'error': 'shelf.exe not found'});
  } else if (msg['type'] == 'add') {
    final url = msg['url'];
    final ok = url is String && (url.startsWith('https://') || url.startsWith('http://'));
    if (!installed || !ok) {
      writeMessage({'ok': false, 'error': installed ? 'bad url' : 'shelf.exe not found'});
    } else {
      final payload = base64Url.encode(utf8.encode(jsonEncode({
        'url': url,
        'title': msg['title'],
        'quality': msg['quality'] ?? 'best',
        'pageUrl': msg['pageUrl'],
        'referrer': msg['referrer'],
      })));
      await Process.start(exe, ['--add', payload], mode: ProcessStartMode.detached);
      writeMessage({'ok': true});
    }
  } else {
    writeMessage({'ok': false, 'error': 'unknown type'});
  }
  await stdout.flush();
  exit(0);
}

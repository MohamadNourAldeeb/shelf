import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Windows: one Shelf at a time, and `shelf.exe --add <payload>` from the
/// browser extension's bridge (docs/native-host.md in the extension).
///
/// The running window listens on a loopback port that only this user can
/// find: the port and a random token sit in the app data folder. A second
/// launch hands its link over and exits.
class SingleInstance {
  static const _file = 'instance.json';
  static ServerSocket? _server;
  static const _utf8 = Utf8Codec(allowMalformed: true);

  /// Tests only: where instance.json goes.
  static Directory? debugDir;

  static Future<File> _info() async => File(
    p.join((debugDir ?? await getApplicationSupportDirectory()).path, _file),
  );

  /// The link inside an `--add` argument (base64url JSON `{url, title,
  /// quality, pageUrl, referrer}`), or the argument itself when it is a
  /// plain link. Null when there is none.
  static String? linkFrom(List<String> args) {
    final i = args.indexOf('--add');
    if (i < 0 || i + 1 >= args.length) return null;
    final raw = args[i + 1].trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    try {
      final json = jsonDecode(
        _utf8.decode(base64Url.decode(base64Url.normalize(raw))),
      ) as Map<String, dynamic>;
      final url = json['url'];
      if (url is String &&
          (url.startsWith('http://') || url.startsWith('https://'))) {
        return url;
      }
    } catch (_) {}
    return null;
  }

  /// YouTube cookies the extension sent along (cookies.txt text, inline as
  /// `cookies` or in the file named by `cookiesFile`), if any.
  static String? cookiesFrom(List<String> args) {
    final i = args.indexOf('--add');
    if (i < 0 || i + 1 >= args.length) return null;
    try {
      final json = jsonDecode(
        _utf8.decode(base64Url.decode(base64Url.normalize(args[i + 1]))),
      ) as Map<String, dynamic>;
      final c = json['cookies'];
      if (c is String && c.isNotEmpty) return c;
      // The bridge may keep them in a file instead (off the command line).
      final f = json['cookiesFile'];
      if (f is String && f.isNotEmpty && File(f).existsSync()) {
        return File(f).readAsStringSync();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// True when another Shelf took [link] (or just came to the front):
  /// this process should exit.
  static Future<bool> forward(String? link) async {
    try {
      final info = await _info();
      if (!await info.exists()) return false;
      final j = jsonDecode(await info.readAsString()) as Map<String, dynamic>;
      final socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        j['port'] as int,
        timeout: const Duration(seconds: 1),
      );
      socket.write('${j['token']}\n${link ?? ''}\n');
      await socket.flush();
      // Only Shelf answers "ok": a stale file pointing at someone else's
      // port must not make us quit.
      final reply = await socket
          .cast<List<int>>()
          .transform(_utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 2), onTimeout: () => '');
      socket.destroy();
      return reply.trim() == 'ok';
    } catch (_) {
      return false; // Nobody listening: we are the first.
    }
  }

  /// Start listening; [onLink] gets each forwarded link ('' = just show).
  static Future<void> serve(void Function(String link) onLink) async {
    try {
      final rnd = Random.secure();
      final token = base64Url.encode(
        List<int>.generate(24, (_) => rnd.nextInt(256)),
      );
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      _server = server;
      final info = await _info();
      await info.parent.create(recursive: true);
      await info.writeAsString(
        jsonEncode({'port': server.port, 'token': token}),
      );
      server.listen((s) {
        final lines = <String>[];
        late StreamSubscription<String> sub;
        sub = s
            .cast<List<int>>()
            .transform(_utf8.decoder)
            .transform(const LineSplitter())
            .listen(
              (line) async {
                lines.add(line);
                if (lines.length < 2) return;
                await sub.cancel();
                if (lines.first == token) {
                  s.write('ok\n');
                  await s.flush();
                  onLink(lines[1].trim());
                }
                await s.close();
                s.destroy();
              },
              onError: (_) => s.destroy(),
              cancelOnError: true,
            );
      });
    } catch (_) {
      // Without the listener Shelf still works; a second copy may open.
    }
  }

  static Future<void> close() async => _server?.close();

  /// Registers the browser extension's bridge for Chrome and Edge (current
  /// user, no admin), the same as install-bridge.ps1, so nothing has to be
  /// run by hand. Only when shelf_bridge.exe ships next to shelf.exe.
  static Future<void> registerBrowserBridge() async {
    if (!Platform.isWindows) return;
    try {
      final dir = File(Platform.resolvedExecutable).parent.path;
      final exe = p.join(dir, 'shelf_bridge.exe');
      if (!await File(exe).exists()) return;
      final support = await getApplicationSupportDirectory();
      final manifest = File(p.join(support.path, 'app.shelf.bridge.json'));
      await manifest.parent.create(recursive: true);
      await manifest.writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          'name': 'app.shelf.bridge',
          'description': 'Shelf bridge',
          'path': exe,
          'type': 'stdio',
          'allowed_origins': [
            'chrome-extension://nnfginocjclbncheddmdhkleeeeinjgo/',
          ],
        }),
      );
      for (final key in const [
        r'HKCU\Software\Google\Chrome\NativeMessagingHosts\app.shelf.bridge',
        r'HKCU\Software\Microsoft\Edge\NativeMessagingHosts\app.shelf.bridge',
      ]) {
        await Process.run('reg', [
          'add',
          key,
          '/ve',
          '/t',
          'REG_SZ',
          '/d',
          manifest.path,
          '/f',
        ]);
      }
    } catch (_) {}
  }
}

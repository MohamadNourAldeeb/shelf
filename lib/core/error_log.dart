import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Keeps the last unexpected Dart error in a small local file, so it can be
/// copied from Settings → Problem report. Nothing is sent anywhere.
class ErrorLog {
  static File? _file;

  static Future<void> install(String version) async {
    try {
      _file = File(
        p.join((await getApplicationSupportDirectory()).path, 'last-error.txt'),
      );
    } catch (_) {
      return;
    }
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      // Layout overflow and similar paint warnings are not crashes.
      if (details.silent || details.library == 'rendering library') return;
      _write(version, details.exception, details.stack);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      _write(version, error, stack);
      return true; // keep the app running
    };
  }

  static void _write(String version, Object error, StackTrace? stack) {
    try {
      final lines = (stack?.toString() ?? '').split('\n').take(25).join('\n');
      _file?.writeAsStringSync(
        'Shelf $version · ${Platform.operatingSystem} ${Platform.operatingSystemVersion}\n${DateTime.now().toIso8601String()}\n$error\n$lines\n',
        flush: true,
      );
    } catch (_) {}
  }

  static Future<String?> read() async {
    try {
      final f = _file;
      if (f == null || !f.existsSync()) return null;
      final text = await f.readAsString();
      return text.trim().isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      final f = _file;
      if (f != null && f.existsSync()) await f.delete();
    } catch (_) {}
  }
}

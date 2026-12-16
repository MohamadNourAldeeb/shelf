import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/settings.dart';
import '../engine/cover_art.dart';
import '../player/player_controller.dart';

/// The two Windows desktop widgets (board: shelf/brand/screens/widgets/
/// windows-widgets.png). Windows only; nothing here runs on the phone.
enum DeskWidget { hadith, player }

/// Main window side of the desktop widgets.
///
/// Each widget is its own small Shelf process (`shelf.exe --widget hadith`)
/// with a frameless window, so the main window, its tray and its single
/// instance stay as they are. The widgets talk to this hub over a loopback
/// socket guarded by a random token (the same idea as SingleInstance): the
/// hub sends the language, theme and what is playing; a widget sends its
/// buttons back. When Shelf quits the socket closes and the widgets go too.
class DesktopWidgets {
  DesktopWidgets({
    required this.settings,
    required this.player,
    required this.onOpenPlayer,
  });

  final Settings settings;
  final PlayerController player;
  final VoidCallback onOpenPlayer;

  /// The running hub (Windows, once the main window is up), for Settings.
  static DesktopWidgets? instance;

  /// Tests only: where widgets.json goes.
  static Directory? debugDir;

  ServerSocket? _server;
  String _token = '';
  final _clients = <DeskWidget, Socket>{};
  final _starting = <DeskWidget>{};
  String _lastNow = '';
  Timer? _nowTimer;

  /// Fires when a widget is closed from its own ✕, so the tray ticks follow.
  final changed = ValueNotifier<int>(0);

  static Future<File> _info() async => File(
    p.join(
      (debugDir ?? await getApplicationSupportDirectory()).path,
      'widgets.json',
    ),
  );

  Future<void> start() async {
    if (!Platform.isWindows || _server != null) return;
    instance = this;
    try {
      final rnd = Random.secure();
      _token = base64Url.encode(List<int>.generate(24, (_) => rnd.nextInt(256)));
      final server = _server = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      final info = await _info();
      await info.parent.create(recursive: true);
      await info.writeAsString(jsonEncode({'port': server.port, 'token': _token}));
      server.listen(_accept);
    } catch (_) {
      return; // No widgets this time; the app itself is unaffected.
    }
    settings.addListener(_onSettings);
    player.addListener(_onPlayer);
    for (final w in DeskWidget.values) {
      if (isOn(w)) unawaited(_launch(w));
    }
  }

  bool isOn(DeskWidget w) => switch (w) {
    DeskWidget.hadith => settings.deskHadith,
    DeskWidget.player => settings.deskPlayer,
  };

  bool get pinned => settings.deskPinned;

  Future<void> setOn(DeskWidget w, bool on) async {
    switch (w) {
      case DeskWidget.hadith:
        settings.deskHadith = on;
      case DeskWidget.player:
        settings.deskPlayer = on;
    }
    if (on) {
      await _launch(w);
    } else {
      _send(w, {'type': 'close'});
    }
    changed.value++;
  }

  void setPinned(bool v) {
    settings.deskPinned = v;
    _broadcastLook();
    changed.value++;
  }

  Future<void> _launch(DeskWidget w) async {
    if (_server == null || _clients.containsKey(w) || _starting.contains(w)) {
      return;
    }
    _starting.add(w);
    try {
      await Process.start(Platform.resolvedExecutable, [
        '--widget',
        w.name,
      ], mode: ProcessStartMode.detached);
    } catch (_) {
      _starting.remove(w);
      return;
    }
    // The widget says hello within a few seconds; if it never does, allow a
    // new try from the tray.
    Timer(const Duration(seconds: 20), () => _starting.remove(w));
  }

  void _accept(Socket s) {
    DeskWidget? who;
    s
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            final Map<String, dynamic> m;
            try {
              m = jsonDecode(line) as Map<String, dynamic>;
            } catch (_) {
              return;
            }
            if (who == null) {
              final kind = DeskWidget.values.asNameMap()[m['hello']];
              if (m['token'] != _token || kind == null) {
                s.destroy();
                return;
              }
              who = kind;
              _starting.remove(kind);
              _clients[kind]?.destroy();
              _clients[kind] = s;
              if (!isOn(kind)) {
                _send(kind, {'type': 'close'});
                return;
              }
              _sendLook(kind);
              if (kind == DeskWidget.player) {
                _lastNow = '';
                _pushNow();
              }
              return;
            }
            _command(who!, m);
          },
          onDone: () {
            if (who != null && _clients[who] == s) _clients.remove(who);
          },
          onError: (_) {
            if (who != null && _clients[who] == s) _clients.remove(who);
          },
          cancelOnError: true,
        );
  }

  void _command(DeskWidget w, Map<String, dynamic> m) {
    switch (m['cmd']) {
      case 'playPause':
        unawaited(player.toggle());
      case 'next':
        unawaited(player.next());
      case 'previous':
        unawaited(player.previous());
      case 'open':
        onOpenPlayer();
      case 'pin':
        setPinned(!pinned);
      case 'mini':
        settings.deskPlayerMini = m['value'] == true;
      case 'moved':
        final x = (m['x'] as num?)?.round(), y = (m['y'] as num?)?.round();
        if (x != null && y != null) settings.setDeskPosition(w.name, x, y);
      case 'closed':
        // The widget's own ✕: off until turned on again (tray or Settings).
        switch (w) {
          case DeskWidget.hadith:
            settings.deskHadith = false;
          case DeskWidget.player:
            settings.deskPlayer = false;
        }
        changed.value++;
    }
  }

  void _send(DeskWidget w, Map<String, Object?> m) {
    final s = _clients[w];
    if (s == null) return;
    try {
      s.write('${jsonEncode(m)}\n');
    } catch (_) {
      _clients.remove(w);
    }
  }

  Map<String, Object?> _look(DeskWidget w) {
    final lang = settings.language.name;
    final ar = lang == 'ar' ||
        (lang == 'system' && Platform.localeName.toLowerCase().startsWith('ar'));
    final pos = settings.deskPosition(w.name);
    return {
      'type': 'look',
      'ar': ar,
      'theme': settings.themeMode.name,
      'pinned': pinned,
      'mini': settings.deskPlayerMini,
      if (pos != null) 'x': pos.$1,
      if (pos != null) 'y': pos.$2,
    };
  }

  void _sendLook(DeskWidget w) => _send(w, _look(w));

  void _broadcastLook() {
    for (final w in _clients.keys.toList()) {
      _sendLook(w);
    }
  }

  String _lookKey = '';
  void _onSettings() {
    final key = '${settings.language}|${settings.themeMode}|$pinned';
    if (key == _lookKey) return;
    _lookKey = key;
    _broadcastLook();
  }

  /// At most a few times a second: the controller notifies on every
  /// position tick.
  void _onPlayer() {
    if (!_clients.containsKey(DeskWidget.player)) return;
    _nowTimer ??= Timer(const Duration(milliseconds: 400), () {
      _nowTimer = null;
      _pushNow();
    });
  }

  void _pushNow() {
    final item = player.current;
    final id = item?.id;
    final art = item == null
        ? null
        : id != null && Covers.has(id)
        ? Covers.pathFor(id)
        : (item.thumbUrl ?? '').startsWith('http')
        ? item.thumbUrl
        : null;
    final dur = player.player.duration?.inMilliseconds ?? item?.durationMs;
    final m = <String, Object?>{
      'type': 'now',
      if (item != null) ...{
        'title': item.title,
        'artist': item.artist ?? (item.host.isEmpty ? null : item.host),
        'art': art,
        'playing': player.player.playing,
        'position': player.player.position.inMilliseconds,
        'duration': dur,
        'hasNext': player.hasNext,
      },
    };
    // Position moves every tick; send it only when something else changed
    // or once a second while playing (the widget animates in between).
    final key = jsonEncode({...m, 'position': null});
    final now = DateTime.now().millisecondsSinceEpoch;
    if (key == _lastNow && now - _lastAt < 1000) return;
    _lastNow = key;
    _lastAt = now;
    _send(DeskWidget.player, m);
  }

  int _lastAt = 0;

  Future<void> dispose() async {
    settings.removeListener(_onSettings);
    player.removeListener(_onPlayer);
    for (final w in _clients.keys.toList()) {
      _send(w, {'type': 'close'});
    }
    await _server?.close();
    _server = null;
  }
}

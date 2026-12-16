// tray_manager / hotkey_manager 0.x keep the 0.5 API under legacy.dart,
// like window_manager (docs/DECISIONS.md C12).
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:tray_manager/legacy.dart';
import 'package:window_manager/legacy.dart';

import '../desktop_widgets/widget_hub.dart';

/// Labels for the tray menu, in the app's language.
typedef TrayLabels = ({
  String open,
  String addLink,
  String pauseAll,
  String resumeAll,
  String quit,
  String tooltip,
  String deskHadith,
  String deskPlayer,
  String deskPinned,
});

/// Windows integration around the main window (design §10): tray icon and
/// menu, the global "download a link" shortcut (Ctrl+Alt+D), and the
/// keyboard media keys while something plays.
class DesktopShell with TrayListener {
  DesktopShell({
    required this.onAddLink,
    required this.onPauseAll,
    required this.onResumeAll,
    required this.onQuit,
    required this.onPlayPause,
    required this.onNext,
    required this.onPrevious,
    this.widgets,
  });

  /// The desktop widgets, ticked on and off from the tray (C47).
  final DesktopWidgets? widgets;
  TrayLabels? _labels;

  final VoidCallback onAddLink;
  final VoidCallback onPauseAll;
  final VoidCallback onResumeAll;
  final VoidCallback onQuit;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrevious;

  static final addLinkKey = HotKey(
    key: PhysicalKeyboardKey.keyD,
    modifiers: [HotKeyModifier.control, HotKeyModifier.alt],
  );
  static final _mediaKeys = [
    HotKey(key: PhysicalKeyboardKey.mediaPlayPause),
    HotKey(key: PhysicalKeyboardKey.mediaTrackNext),
    HotKey(key: PhysicalKeyboardKey.mediaTrackPrevious),
  ];
  bool _mediaRegistered = false;

  static Future<void> setupNotifications() async {
    if (!Platform.isWindows) return;
    await localNotifier.setup(
      appName: 'Shelf',
      shortcutPolicy: ShortcutPolicy.requireCreate,
    );
  }

  Future<void> init(TrayLabels labels) async {
    if (!Platform.isWindows) return;
    await hotKeyManager.unregisterAll();
    try {
      await hotKeyManager.register(
        addLinkKey,
        keyDownHandler: (_) => onAddLink(),
      );
    } catch (_) {
      // Another app owns the shortcut; the tray item still works.
    }
    trayManager.addListener(this);
    await trayManager.setIcon('assets/logo/tray.ico');
    await setLabels(labels);
  }

  /// Redraws the menu, e.g. after a widget was closed from its own ✕.
  Future<void> refreshMenu() async {
    final l = _labels;
    if (l != null) await setLabels(l);
  }

  Future<void> setLabels(TrayLabels l) async {
    if (!Platform.isWindows) return;
    _labels = l;
    final w = widgets;
    await trayManager.setToolTip(l.tooltip);
    await trayManager.setContextMenu(
      Menu(
        items: [
          MenuItem(key: 'open', label: l.open, onClick: (_) => showWindow()),
          MenuItem(
            key: 'add',
            label: '${l.addLink}\tCtrl+Alt+D',
            onClick: (_) => onAddLink(),
          ),
          MenuItem.separator(),
          MenuItem(
            key: 'pauseAll',
            label: l.pauseAll,
            onClick: (_) => onPauseAll(),
          ),
          MenuItem(
            key: 'resumeAll',
            label: l.resumeAll,
            onClick: (_) => onResumeAll(),
          ),
          if (w != null) ...[
            MenuItem.separator(),
            MenuItem.checkbox(
              key: 'deskHadith',
              label: l.deskHadith,
              checked: w.isOn(DeskWidget.hadith),
              onClick: (_) => w.setOn(
                DeskWidget.hadith,
                !w.isOn(DeskWidget.hadith),
              ),
            ),
            MenuItem.checkbox(
              key: 'deskPlayer',
              label: l.deskPlayer,
              checked: w.isOn(DeskWidget.player),
              onClick: (_) => w.setOn(
                DeskWidget.player,
                !w.isOn(DeskWidget.player),
              ),
            ),
            MenuItem.checkbox(
              key: 'deskPinned',
              label: l.deskPinned,
              checked: w.pinned,
              onClick: (_) => w.setPinned(!w.pinned),
            ),
          ],
          MenuItem.separator(),
          MenuItem(key: 'quit', label: l.quit, onClick: (_) => onQuit()),
        ],
      ),
    );
  }

  /// Media keys belong to Shelf only while it plays, so other players keep
  /// them the rest of the time.
  Future<void> setPlaying(bool playing) async {
    if (!Platform.isWindows || playing == _mediaRegistered) return;
    _mediaRegistered = playing;
    if (playing) {
      final handlers = [onPlayPause, onNext, onPrevious];
      for (var i = 0; i < _mediaKeys.length; i++) {
        try {
          await hotKeyManager.register(
            _mediaKeys[i],
            keyDownHandler: (_) => handlers[i](),
          );
        } catch (_) {}
      }
    } else {
      for (final k in _mediaKeys) {
        try {
          await hotKeyManager.unregister(k);
        } catch (_) {}
      }
    }
  }

  static Future<void> showWindow() async {
    await windowManager.show();
    if (await windowManager.isMinimized()) await windowManager.restore();
    await windowManager.focus();
  }

  @override
  void onTrayIconMouseDown() => unawaited(showWindow());

  @override
  void onTrayIconRightMouseDown() => unawaited(trayManager.popUpContextMenu());

  Future<void> dispose() async {
    if (!Platform.isWindows) return;
    trayManager.removeListener(this);
    await hotKeyManager.unregisterAll();
    await trayManager.destroy();
  }
}

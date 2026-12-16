import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Picture in picture (George, 0.4.6): while a video player is on screen it
/// arms PiP, and Android moves the video into a small window when he leaves
/// the app. Android only (MainActivity / Pip.kt); a no-op elsewhere.
class Pip {
  Pip._() {
    if (_supported) _channel.setMethodCallHandler(_onCall);
  }
  static final instance = Pip._();

  static const _channel = MethodChannel('app.shelf/pip');
  static bool get _supported => !kIsWeb && Platform.isAndroid;

  /// True while the app shows only the small window.
  final inPip = ValueNotifier<bool>(false);

  /// "back", "toggle" or "forward" from the small window's buttons.
  final _actions = StreamController<String>.broadcast();
  Stream<String> get actions => _actions.stream;

  Object? _owner;

  Future<Object?> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'pipChanged':
        inPip.value = call.arguments == true;
      case 'pipAction':
        _actions.add('${call.arguments}');
    }
    return null;
  }

  /// [owner] (a player's state) wants PiP with a video of [width]×[height].
  /// Called again when play/pause changes, so the button shows the right
  /// icon.
  Future<void> arm(
    Object owner, {
    required int width,
    required int height,
    required bool playing,
  }) async {
    if (!_supported) return;
    _owner = owner;
    try {
      await _channel.invokeMethod('set', {
        'armed': true,
        'w': width,
        'h': height,
        'playing': playing,
      });
    } catch (_) {}
  }

  /// [owner] leaves the screen. Another player that armed since keeps it.
  Future<void> disarm(Object owner) async {
    if (!_supported || !identical(_owner, owner)) return;
    _owner = null;
    try {
      await _channel.invokeMethod('set', {'armed': false});
    } catch (_) {}
  }

  /// Goes into the small window now (a button in the player).
  Future<bool> enter() async {
    if (!_supported) return false;
    try {
      return await _channel.invokeMethod<bool>('enter') ?? false;
    } catch (_) {
      return false;
    }
  }

  static bool get available => _supported;
}

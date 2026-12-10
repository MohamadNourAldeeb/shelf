import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/background.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/common.dart';

/// Optional app lock (Settings → Privacy). Uses the device's biometrics,
/// falling back to the device PIN/pattern; Windows Hello on desktop.
///
/// Locks on cold start and when the app returns after the "lock after"
/// time in the background (design §6B). Downloads and playback keep running while locked.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  static final auth = LocalAuthentication();

  /// True when the device can authenticate (has a screen lock).
  static Future<bool> available() async {
    try {
      return await auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate(String reason) async {
    try {
      return await auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException {
      return false;
    } on LocalAuthException {
      return false;
    }
  }

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  bool locked = true;
  bool authenticating = false;
  DateTime? backgroundedAt;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      locked = context.services.settings.appLock;
      if (locked) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!context.services.settings.appLock || authenticating) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final away = backgroundedAt == null
          ? Duration.zero
          : DateTime.now().difference(backgroundedAt!);
      backgroundedAt = null;
      if (away >=
          Duration(seconds: context.services.settings.lockAfterSeconds)) {
        setState(() => locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (authenticating) return;
    authenticating = true;
    final ok = await AppLockGate.authenticate(S.of(context).lockReason);
    authenticating = false;
    if (ok && mounted) setState(() => locked = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!locked) return widget.child;
    final l = S.of(context);
    final c = context.colors;
    final desktop = context.services.bridge.isDesktop;
    return ShelfBackground(
      breathe: true,
      child: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ShelfMark(size: 120),
                const SizedBox(height: 24),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_rounded, color: c.primaryStrong, size: 22),
                    const SizedBox(width: 8),
                    Text(l.lockTitle, style: context.text.titleLarge),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l.lockBody,
                  style: context.text.bodyMedium!.copyWith(color: c.textMuted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                Semantics(
                  label: desktop ? l.unlockHello : l.unlockFingerprint,
                  button: true,
                  child: Material(
                    color: c.primaryTint,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _unlock,
                      child: SizedBox.square(
                        dimension: 96,
                        child: Icon(
                          Icons.fingerprint_rounded,
                          size: 48,
                          color: c.primaryStrong,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 280,
                  child: FilledButton(
                    autofocus: true,
                    onPressed: _unlock,
                    child: Text(desktop ? l.unlockHello : l.unlock),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

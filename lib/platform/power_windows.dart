import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// SYSTEM_POWER_STATUS (winbase.h).
final class _PowerStatus extends Struct {
  @Uint8()
  external int acLineStatus;
  @Uint8()
  external int batteryFlag;
  @Uint8()
  external int batteryLifePercent;
  @Uint8()
  external int systemStatusFlag;
  @Uint32()
  external int batteryLifeTime;
  @Uint32()
  external int batteryFullLifeTime;
}

typedef _GetNative = Int32 Function(Pointer<_PowerStatus>);
typedef _GetDart = int Function(Pointer<_PowerStatus>);

/// "While charging only" on Windows (0.5): on mains power, or a desktop
/// without a battery. Anything unexpected counts as charging, so a
/// scheduled download is never stuck on a PC.
bool windowsOnPower() {
  if (!Platform.isWindows) return true;
  try {
    final get = DynamicLibrary.open('kernel32.dll')
        .lookupFunction<_GetNative, _GetDart>('GetSystemPowerStatus');
    final p = calloc<_PowerStatus>();
    try {
      if (get(p) == 0) return true;
      // 128 = no system battery.
      if (p.ref.batteryFlag == 128) return true;
      return p.ref.acLineStatus != 0;
    } finally {
      calloc.free(p);
    }
  } catch (_) {
    return true;
  }
}

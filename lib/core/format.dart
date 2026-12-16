/// One formatter for every number the user sees (D7, NFR-9).
///
/// Numbers are formatted in Latin digits first, then mapped to Arabic-Indic
/// digits when the device's numbering system is `arab`. This keeps sizes,
/// percentages, durations and counts consistent everywhere.
class ShelfFormat {
  ShelfFormat({required this.arabicUnits, required this.arabicDigits});

  /// Units in Arabic (م.ب) vs English (MB).
  final bool arabicUnits;

  /// Arabic-Indic digits (٠١٢) vs Western (012), from the OS setting.
  final bool arabicDigits;

  static const _arabicDigits = [
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];

  String digits(String latin) {
    if (!arabicDigits) return latin;
    final b = StringBuffer();
    for (final ch in latin.split('')) {
      final code = ch.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        b.write(_arabicDigits[code - 48]);
      } else if (ch == '.') {
        b.write('٫');
      } else if (ch == ',') {
        b.write('٬');
      } else if (ch == '%') {
        b.write('٪');
      } else {
        b.write(ch);
      }
    }
    return b.toString();
  }

  String integer(int value) => digits(value.toString());

  String percent(double fraction) {
    final p = (fraction.clamp(0, 1) * 100).floor();
    return arabicDigits ? '${digits('$p')}٪' : '$p%';
  }

  List<String> get _units => arabicUnits
      ? const ['بايت', 'ك.ب', 'م.ب', 'غ.ب', 'ت.ب']
      : const ['B', 'KB', 'MB', 'GB', 'TB'];

  /// Decimal (1000-based) sizes, the same convention Android's file manager uses.
  String bytes(int? value) {
    if (value == null) return arabicUnits ? 'غير معروف' : 'unknown';
    var v = value.toDouble();
    var unit = 0;
    while (v >= 1000 && unit < _units.length - 1) {
      v /= 1000;
      unit++;
    }
    final text = unit == 0 || v >= 100
        ? v.round().toString()
        : v >= 10
        ? v.toStringAsFixed(1)
        : v.toStringAsFixed(1);
    return '${digits(_trimZero(text))} ${_units[unit]}';
  }

  String speed(double bytesPerSecond) {
    final perSecond = arabicUnits ? '/ث' : '/s';
    return '${bytes(bytesPerSecond.round())}$perSecond';
  }

  /// "3 د" / "45 ث" / "1 س 5 د" style remaining time.
  String eta(Duration d) {
    final s = d.inSeconds;
    if (arabicUnits) {
      if (s < 60) return '${integer(s)} ث';
      if (s < 3600) return '${integer((s / 60).ceil())} د';
      return '${integer(s ~/ 3600)} س ${integer((s % 3600) ~/ 60)} د';
    }
    if (s < 60) return '${s}s';
    if (s < 3600) return '${(s / 60).ceil()} min';
    return '${s ~/ 3600} h ${(s % 3600) ~/ 60} min';
  }

  /// Media duration, 12:34 or 1:02:03. Always LTR-isolated by callers.
  String clock(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return digits(h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}');
  }

  static String _trimZero(String s) =>
      s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

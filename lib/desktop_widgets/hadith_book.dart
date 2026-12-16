import 'dart:convert';

import 'package:flutter/services.dart';

/// One hadith of «حديث اليوم»: the matn verbatim, who narrated it, and its
/// number in Sahih al-Bukhari (Fath al-Bari numbering).
class Hadith {
  const Hadith(this.number, this.text, this.narrator);
  final int number;
  final String text;
  final String? narrator;
}

/// The same 64 hadiths and the same "hadith of the day" as the Android
/// widget (HadithWidget.kt): day = days since 1970-01-01 in local time,
/// hadith = day mod count. Offline; the list ships in the app.
class HadithBook {
  HadithBook._(this.items);
  final List<Hadith> items;

  static const asset = 'assets/hadith/bukhari.json';

  static Future<HadithBook> load([AssetBundle? bundle]) async {
    final raw = await (bundle ?? rootBundle).loadString(asset);
    final list = (jsonDecode(raw) as Map<String, dynamic>)['hadiths'] as List;
    return HadithBook._([
      for (final o in list.cast<Map<String, dynamic>>())
        Hadith(o['n'] as int, o['t'] as String, o['r'] as String?),
    ]);
  }

  /// Today's number, the same on the phone and on Windows.
  static int today([DateTime? now]) {
    final d = now ?? DateTime.now();
    return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  Hadith forDay(int day) => items[day % items.length];

  static String quoted(Hadith h) => '«${h.text}»';

  static String source(Hadith h, {required bool ar}) => ar
      ? 'صحيح البخاري ${arabicDigits('${h.number}')}'
      : 'Sahih al-Bukhari ${h.number}';

  /// What "copy" puts on the clipboard.
  static String shareText(Hadith h, {required bool ar}) => [
    quoted(h),
    [if (h.narrator != null) h.narrator!, source(h, ar: ar)].join(' · '),
  ].join('\n');

  static String arabicDigits(String s) => s.replaceAllMapped(
    RegExp('[0-9]'),
    (m) => String.fromCharCode(0x0660 + int.parse(m[0]!)),
  );
}

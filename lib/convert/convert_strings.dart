import 'package:material_ui/material_ui.dart';

/// Texts of «تحويل وقص» (0.4.6), Arabic (فصحى) and English. Kept here, not
/// in the .arb files, so this feature can land while other work edits them;
/// move them into the .arb files when convenient.
class ConvertStrings {
  const ConvertStrings._(this._ar);
  final bool _ar;

  static ConvertStrings of(BuildContext context) =>
      ConvertStrings._(Localizations.localeOf(context).languageCode == 'ar');

  String _t(String ar, String en) => _ar ? ar : en;

  String get openAction => _t('تحويل وقص', 'Convert & trim');
  String get title => _t('تحويل وقص', 'Convert & trim');
  String get subtitle => _t(
    'تُحفظ نسخة جديدة في المكتبة، ويبقى الأصل كما هو',
    'A new copy is saved in the library; the original stays as it is',
  );
  String get back => _t('رجوع', 'Back');
  String get tabConvert => _t('تحويل إلى صوت', 'Convert to audio');
  String get tabTrim => _t('قص مقطع', 'Trim a clip');

  // Convert tab
  String get format => _t('الصيغة', 'Format');
  String get quality => _t('الجودة', 'Quality');
  String get mp3Hint => _t('يعمل في كل مكان', 'Plays everywhere');
  String get m4aHint => _t('أصغر حجمًا', 'Smaller');
  String get originalHint => _t('الأصلية بلا تحويل', 'Original, no re-encode');
  String get addCover => _t('إضافة الغلاف والعنوان', 'Add cover and title');
  String get addCoverHint =>
      _t('يظهر في المشغّل وشاشة القفل', 'Shown in the player and lock screen');
  String get deleteVideo =>
      _t('حذف الفيديو بعد التحويل', 'Delete the video after converting');
  String deleteVideoHint(String size) =>
      _t('يوفّر $size من المساحة', 'Frees $size');
  String convertButton(String format) =>
      _t('تحويل إلى $format', 'Convert to $format');
  String audioFileTitle(String title) => _t('$title (صوت)', '$title (audio)');

  // Trim tab
  String get preview => _t('معاينة المقطع', 'Clip preview');
  String get start => _t('البداية', 'Start');
  String get end => _t('النهاية', 'End');
  String duration(String d) => _t('المدة $d', 'Length $d');
  String get saveAs => _t('احفظه كـ', 'Save as');
  String get outVideo => _t('فيديو', 'Video');
  String get outAudio => _t('صوت', 'Audio');
  String get outGif => 'GIF';
  String get outOriginal => _t('الصيغة نفسها', 'Same format');
  String get noSound => _t('بلا صوت', 'No sound');
  String get saveClip => _t('حفظ المقطع', 'Save clip');
  String get keyframeNote => _t(
    'يبدأ مقطع الفيديو من أقرب إطار مفتاحي قبل البداية، ليبقى بجودته نفسها',
    'A video clip starts at the key frame just before the start, to keep its quality',
  );
  String clipTitle(String title, String from, String to) =>
      _t('$title (مقطع $from–$to)', '$title (clip $from–$to)');
  String get badTime => _t('وقت غير صالح', 'Invalid time');

  // Running / results
  String get working => _t('جارٍ التحويل…', 'Converting…');
  String get cancel => _t('إلغاء', 'Cancel');
  String get done =>
      _t('حُفظت النسخة الجديدة في المكتبة', 'The new copy is in your library');
  String get details => _t('التفاصيل', 'Details');
  String get failed => _t('تعذّر التحويل', 'Couldn’t convert this file');
  String get cancelled => _t('أُلغي التحويل', 'Conversion cancelled');
  String get noTool => _t(
    'أداة التحويل غير موجودة. ثبّت النسخة الكاملة من التطبيق، أو ضع ffmpeg.exe في مجلد tools بجانبه.',
    'The conversion tool is missing. Install the full app build, or put ffmpeg.exe in the tools folder next to it.',
  );
  String get noAudioTrack =>
      _t('لا يحتوي هذا الملف على صوت', 'This file has no sound');
  String get reading => _t('جارٍ قراءة الملف…', 'Reading the file…');
  String get unreadable =>
      _t('تعذّرت قراءة هذا الملف', 'Couldn’t read this file');
  String get leaveTitle => _t('إيقاف التحويل؟', 'Stop converting?');
  String get leaveBody => _t(
    'لم ينتهِ التحويل بعد. إن خرجت الآن فسيُلغى.',
    'It isn’t finished. Leaving now cancels it.',
  );
  String get keepGoing => _t('متابعة', 'Keep going');
  String get stop => _t('إيقاف', 'Stop');
}

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class SAr extends S {
  SAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'رفّ';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navLibrary => 'المكتبة';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get navAdd => 'تنزيل';

  @override
  String get heroLine => 'ماذا تريد أن تنزّل اليوم؟';

  @override
  String get linkHint => 'الصق الرابط هنا…';

  @override
  String get linkHintDesktop => 'الصق الرابط هنا…';

  @override
  String get paste => 'لصق';

  @override
  String get download => 'تنزيل';

  @override
  String get notALink => 'هذا ليس رابطًا';

  @override
  String get noLinkShared => 'لم نجد رابطًا فيما شاركته';

  @override
  String get clipboardOffer => 'نسختَ رابطًا قبل قليل، أتريد تنزيله؟';

  @override
  String get dismiss => 'تجاهل';

  @override
  String get sectionDownloading => 'قيد التنزيل';

  @override
  String get sectionRecent => 'أُضيف إلى الرفّ مؤخرًا';

  @override
  String get seeAll => 'عرض الكل';

  @override
  String get emptyHomeShare => 'شارك رابطًا من أي تطبيق واختر رفّ';

  @override
  String get emptyHomeCopy => 'أو انسخ الرابط وسيعرض عليك رفّ تنزيله';

  @override
  String get emptyHomeDesktop => 'الصق بـ Ctrl+V في أي مكان من النافذة';

  @override
  String statusLine(int count, String speed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تنزيل',
      many: '$count تنزيلًا',
      few: '$count تنزيلات',
      two: 'تنزيلان',
      one: 'تنزيل واحد',
      zero: 'لا توجد تنزيلات',
    );
    return '$_temp0 · $speed';
  }

  @override
  String get statusIdle => 'كل شيء محفوظ على جهازك';

  @override
  String progressOf(String done, String total) {
    return '$done من $total';
  }

  @override
  String remaining(String time) {
    return 'المتبقي $time';
  }

  @override
  String get waitingWifi => 'بانتظار شبكة Wi-Fi';

  @override
  String get waitingNetwork => 'بانتظار الاتصال بالإنترنت';

  @override
  String get queued => 'في الانتظار';

  @override
  String get paused => 'متوقف مؤقتًا';

  @override
  String retrying(String n, String time) {
    return 'إعادة المحاولة $n/٣ بعد $time';
  }

  @override
  String get restartedNote => 'لم يسمح الخادم بالاستئناف، فبدأ التنزيل من جديد';

  @override
  String get cantResume => 'لا يمكن استئنافه إذا أوقفته';

  @override
  String serverLimited(String n) {
    return 'سمح الخادم بـ $n أجزاء فقط';
  }

  @override
  String pauseItem(String name) {
    return 'إيقاف $name مؤقتًا';
  }

  @override
  String resumeItem(String name) {
    return 'استئناف $name';
  }

  @override
  String retryItem(String name) {
    return 'إعادة محاولة $name';
  }

  @override
  String get cancel => 'إلغاء';

  @override
  String get moveToTop => 'نقل إلى الأعلى';

  @override
  String get copyLink => 'نسخ الرابط';

  @override
  String get copied => 'تم النسخ';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get resume => 'استئناف';

  @override
  String get pauseAll => 'إيقاف الكل مؤقتًا';

  @override
  String get resumeAll => 'استئناف الكل';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get remove => 'إزالة';

  @override
  String get undo => 'تراجع';

  @override
  String get removed => 'تمت الإزالة';

  @override
  String get ok => 'حسنًا';

  @override
  String get close => 'إغلاق';

  @override
  String get technicalDetails => 'تفاصيل تقنية';

  @override
  String get copy => 'نسخ';

  @override
  String get detailHost => 'المصدر';

  @override
  String get detailFormat => 'الصيغة';

  @override
  String get detailResumable => 'قابل للاستئناف';

  @override
  String get detailRetries => 'المحاولات';

  @override
  String get detailParts => 'الأجزاء';

  @override
  String get detailSize => 'الحجم';

  @override
  String get detailDate => 'تاريخ الإضافة';

  @override
  String get detailLink => 'الرابط';

  @override
  String get yes => 'نعم';

  @override
  String get no => 'لا';

  @override
  String get insecure => 'غير آمن (HTTP)';

  @override
  String partsDone(String total, String done) {
    return '$total أجزاء، اكتمل منها $done';
  }

  @override
  String get partsPausedHint => 'أوقف التنزيل مؤقتًا لتغيير عدد الأجزاء';

  @override
  String get speedLabel => 'السرعة';

  @override
  String get err_noNetwork => 'لا يوجد اتصال بالإنترنت';

  @override
  String get err_timeout => 'الخادم لا يستجيب';

  @override
  String get err_serverError => 'حدثت مشكلة في الخادم';

  @override
  String get err_forbidden =>
      'هذا الرابط يتطلب صلاحية لا تملكها، أو انتهت صلاحيته';

  @override
  String get err_notFound => 'هذا الملف لم يعد موجودًا';

  @override
  String get err_linkExpired => 'انتهت صلاحية هذا الرابط';

  @override
  String get err_notMedia =>
      'هذا الرابط صفحة ويب، ولم نجد فيها فيديو أو صوتًا لتنزيله.';

  @override
  String get err_storageFull => 'لا توجد مساحة كافية على جهازك';

  @override
  String get err_fileTooLarge => 'هذا الملف أكبر مما يدعمه رفّ';

  @override
  String get err_writeFailed => 'تعذّر حفظ الملف';

  @override
  String get err_unknown => 'حدث خطأ ما';

  @override
  String get act_noNetwork => 'سيُستأنف تلقائيًا عند عودة الاتصال';

  @override
  String get act_timeout => 'حاول بعد قليل';

  @override
  String get act_serverError => 'حاول بعد قليل';

  @override
  String get act_forbidden => 'احصل على رابط جديد وحاول مرة أخرى';

  @override
  String get act_notFound => 'احذفه من القائمة';

  @override
  String get act_linkExpired => 'شارك الرابط مرة أخرى';

  @override
  String get act_notMedia => 'احذفه من القائمة';

  @override
  String get act_storageFull => 'أفرغ بعض المساحة وحاول مرة أخرى';

  @override
  String get act_fileTooLarge => 'احذفه من القائمة';

  @override
  String get act_writeFailed => 'حاول مرة أخرى';

  @override
  String get act_unknown => 'حاول مرة أخرى، أو انسخ التفاصيل';

  @override
  String get probing => 'جارٍ التحقق من الرابط…';

  @override
  String get probingSlow => 'يستغرق الأمر بعض الوقت…';

  @override
  String get formatVideo => 'فيديو';

  @override
  String get formatAudio => 'صوت';

  @override
  String get sizeUnknown => 'الحجم غير معروف';

  @override
  String parts(String n) {
    return 'الأجزاء: $n';
  }

  @override
  String get partsHelper =>
      'زيادة الأجزاء تعني غالبًا سرعة أكبر، لكن بعض المواقع تُبطئ التنزيل أو ترفضه إذا كثرت';

  @override
  String get singlePart => 'جزء واحد';

  @override
  String get singlePartSmall => 'جزء واحد · الملف صغير';

  @override
  String get singlePartNoRanges => 'هذا الخادم لا يسمح بالتقسيم';

  @override
  String get alreadyHave => 'هذا الملف موجود لديك مسبقًا';

  @override
  String get open => 'فتح';

  @override
  String get downloadAgain => 'تنزيل مرة أخرى';

  @override
  String get alreadyDownloading => 'قيد التنزيل بالفعل';

  @override
  String meteredConfirm(String size) {
    return 'تنزيل عبر بيانات الجوال ($size)';
  }

  @override
  String get waitForWifi => 'انتظار شبكة Wi-Fi';

  @override
  String get added => 'أُضيف إلى رفّ';

  @override
  String get addedOffline => 'أُضيف، وسيبدأ التنزيل عند عودة الاتصال';

  @override
  String get editName => 'تعديل الاسم';

  @override
  String get libraryEmptyTitle => 'مكتبتك فارغة';

  @override
  String get libraryEmptyBody => 'ستظهر هنا الملفات التي تنزّلها';

  @override
  String get libraryEmptyAction => 'تنزيل أول ملف';

  @override
  String libraryTotals(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملف',
      many: '$count ملفًا',
      few: '$count ملفات',
      two: 'ملفان',
      one: 'ملف واحد',
      zero: 'لا توجد ملفات',
    );
    return '$_temp0 · $size';
  }

  @override
  String noResults(String q) {
    return 'لا توجد نتائج لـ «$q»';
  }

  @override
  String get clearSearch => 'مسح البحث';

  @override
  String get searchAll => 'البحث في الكل';

  @override
  String get noVideos => 'لا توجد مقاطع فيديو بعد';

  @override
  String get noAudio => 'لا توجد ملفات صوتية بعد';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterVideo => 'فيديو';

  @override
  String get filterAudio => 'صوت';

  @override
  String get search => 'بحث';

  @override
  String get searchHint => 'ابحث في مكتبتك';

  @override
  String get sort => 'ترتيب';

  @override
  String get sortDate => 'تاريخ الإضافة';

  @override
  String get sortName => 'الاسم';

  @override
  String get sortSize => 'الحجم';

  @override
  String get sortDuration => 'المدة';

  @override
  String selectedCount(String count) {
    return 'تم تحديد $count';
  }

  @override
  String get fileMissing => 'الملف غير موجود';

  @override
  String get play => 'تشغيل';

  @override
  String get playAsAudio => 'تشغيل كصوت';

  @override
  String get openWith => 'فتح بتطبيق آخر';

  @override
  String get share => 'مشاركة';

  @override
  String get showInFolder => 'فتح المجلد';

  @override
  String get rename => 'إعادة تسمية';

  @override
  String get delete => 'حذف';

  @override
  String moreFor(String name) {
    return 'مزيد من الخيارات لـ $name';
  }

  @override
  String get renameTitle => 'تغيير الاسم';

  @override
  String get nameEmpty => 'الاسم فارغ';

  @override
  String get renameFailed => 'تعذّر تغيير الاسم';

  @override
  String get nameExists => 'يوجد ملف بالاسم نفسه';

  @override
  String get save => 'حفظ';

  @override
  String deleteTitle(String name) {
    return 'حذف $name؟';
  }

  @override
  String get deleteAlsoFile => 'احذف الملف من جهازي أيضًا';

  @override
  String get deleteFailed => 'تعذّر الحذف';

  @override
  String get noPlayer => 'لا يوجد تطبيق يشغّل هذا الملف';

  @override
  String get settingsDownloads => 'التنزيل';

  @override
  String get settingsNetwork => 'التنزيل عبر';

  @override
  String get netAny => 'أي شبكة';

  @override
  String get netWifi => 'Wi-Fi فقط';

  @override
  String get netUnmetered => 'الشبكات غير المحدودة فقط';

  @override
  String get settingsAskLarge =>
      'اسألني قبل تنزيل ملف أكبر من ٢٠٠ م.ب عبر بيانات الجوال';

  @override
  String get settingsConcurrent => 'التنزيلات المتزامنة';

  @override
  String get settingsParts => 'أجزاء التنزيل';

  @override
  String get settingsFormat => 'الصيغة الافتراضية لروابط الفيديو';

  @override
  String get formatAsk => 'اسألني في كل مرة';

  @override
  String get settingsAppearance => 'المظهر';

  @override
  String get themeSystem => 'حسب الجهاز';

  @override
  String get themeDark => 'داكن';

  @override
  String get themeLight => 'فاتح';

  @override
  String get settingsLanguage => 'اللغة';

  @override
  String get langSystem => 'حسب الجهاز';

  @override
  String get settingsAbout => 'حول رفّ';

  @override
  String get aboutPrivacy =>
      'لا يتصل رفّ بالإنترنت إلا للتنزيلات التي تبدؤها أنت، وللتحقق من تحديثات محرّك المواقع كل بضعة أيام.';

  @override
  String aboutVersion(String v) {
    return 'الإصدار $v';
  }

  @override
  String get licenses => 'تراخيص المصادر المفتوحة';

  @override
  String get notifBanner =>
      'الإشعارات معطّلة، لذا لن يظهر تقدّم التنزيل خارج التطبيق';

  @override
  String get closeTitle => 'هناك تنزيلات جارية';

  @override
  String get closeBody => 'إذا خرجت فستتوقف، ثم تُستأنف عند فتح رفّ مجددًا.';

  @override
  String get closeMinimize => 'إبقاؤه في شريط النظام';

  @override
  String get closeQuit => 'الخروج وإيقافها';

  @override
  String get rememberChoice => 'تذكّر اختياري';

  @override
  String get dropHere => 'أفلت الرابط لتنزيله';

  @override
  String get selectToSee => 'اختر ملفًا لعرض تفاصيله';

  @override
  String get nowPlaying => 'قيد التشغيل';

  @override
  String get playerSpeed => 'السرعة';

  @override
  String get sleepTimer => 'مؤقت النوم';

  @override
  String get sleepOff => 'معطّل';

  @override
  String sleepMinutes(String n) {
    return '$n د';
  }

  @override
  String get sleepEndOfTrack => 'نهاية المقطع';

  @override
  String get previous => 'السابق';

  @override
  String get next => 'التالي';

  @override
  String get seekBack => 'رجوع ١٠ ثوانٍ';

  @override
  String get seekForward => 'تقديم ٣٠ ثانية';

  @override
  String get playPause => 'تشغيل أو إيقاف مؤقت';

  @override
  String get n_active => 'التنزيلات الجارية';

  @override
  String get n_done => 'التنزيلات المكتملة';

  @override
  String get n_failed => 'التنزيلات الفاشلة';

  @override
  String n_downloading(String count) {
    return 'جارٍ تنزيل $count ملفات';
  }

  @override
  String get n_completedTitle => 'اكتمل التنزيل';

  @override
  String get n_failedTitle => 'فشل التنزيل';

  @override
  String get n_allPaused => 'التنزيلات متوقفة مؤقتًا';

  @override
  String n_downloadingOf(String running, String count) {
    return 'جارٍ تنزيل $running من $count';
  }

  @override
  String get n_pausedShort => 'متوقف';

  @override
  String n_pausedAt(String percent) {
    return 'توقف عند $percent، ويكمل من حيث توقف';
  }

  @override
  String get n_waitWifiShort => 'بانتظار Wi-Fi';

  @override
  String get n_waitNetShort => 'بانتظار الإنترنت';

  @override
  String get n_waitWifiHint => 'سيكمل تلقائيًا عند الاتصال بشبكة Wi-Fi';

  @override
  String get n_waitNetHint => 'سيكمل تلقائيًا عند عودة الاتصال';

  @override
  String get n_queuedHint => 'يبدأ بعد انتهاء التنزيلات الحالية';

  @override
  String get n_doneShort => 'اكتمل';

  @override
  String get n_failedShort => 'لم يكتمل';

  @override
  String n_doneMany(String count) {
    return 'اكتمل تنزيل $count ملفات';
  }

  @override
  String get n_inLibrary => 'في المكتبة';

  @override
  String get n_openApp => 'افتح رفّ';

  @override
  String get n_openLibrary => 'افتح المكتبة';

  @override
  String get today => 'اليوم';

  @override
  String get yesterday => 'أمس';

  @override
  String daysAgo(String n) {
    return 'منذ $n أيام';
  }

  @override
  String get lockTitle => 'رفّ مقفل';

  @override
  String get lockBody => 'تستمر التنزيلات في الخلفية. افتح القفل لعرض مكتبتك.';

  @override
  String get unlock => 'فتح القفل';

  @override
  String get lockReason => 'افتح قفل رفّ';

  @override
  String get settingsLock => 'القفل بالبصمة';

  @override
  String get settingsLockBody =>
      'يحمي رفّ. تبقى ملفاتك ظاهرة في المعرض وتطبيقات الموسيقى.';

  @override
  String get lockUnavailable => 'يجب تفعيل قفل الشاشة على جهازك أولًا';

  @override
  String get settingsPrivacy => 'الخصوصية';

  @override
  String get settingsPlayback => 'التشغيل';

  @override
  String get settingsLockDesktop => 'القفل بـ Windows Hello';

  @override
  String get lockAfter => 'القفل بعد';

  @override
  String get lockNow => 'فورًا';

  @override
  String get lockMinute => 'دقيقة';

  @override
  String get lockFive => '٥ د';

  @override
  String get unlockHello => 'الفتح بـ Windows Hello';

  @override
  String get unlockFingerprint => 'الفتح بالبصمة';

  @override
  String get settingsLockGroup => 'القفل';

  @override
  String get settingsQuickAdd => 'الإضافة السريعة';

  @override
  String get settingsBubble => 'الفقاعة العائمة';

  @override
  String get settingsBubbleBody => 'زر صغير فوق التطبيقات. اضغطه لتنزيل رابط.';

  @override
  String get bubblePermission =>
      'اسمح لرفّ بـ«الظهور فوق التطبيقات الأخرى»، ثم شغّل الفقاعة مجددًا.';

  @override
  String get settingsTile => 'إضافة إلى الإعدادات السريعة';

  @override
  String get settingsTileBody => 'مربّع «تنزيل رابط» في لوحة الإشعارات.';

  @override
  String get videoFailed => 'تعذّر تشغيل هذا الفيديو هنا.';

  @override
  String get seekForward10 => 'تقديم 10 ثوانٍ';

  @override
  String get skip => 'تخطي';

  @override
  String get onbStart => 'لنبدأ';

  @override
  String get onb1Title => 'رفّك الخاص للصوت والفيديو';

  @override
  String get onb1Body =>
      'ينزّل رفّ الصوت والفيديو من الروابط المباشرة ويحفظها في مكتبة واحدة متاحة دون إنترنت.';

  @override
  String get onb2Title => 'شارك الرابط مع رفّ';

  @override
  String get onb2Body =>
      'من أي تطبيق، اضغط «مشاركة» واختر رفّ، أو الصق الرابط في الشاشة الرئيسية.';

  @override
  String get onb2TitleDesktop => 'الصق، فيصبح على الرفّ';

  @override
  String get onb2BodyDesktop =>
      'انسخ الرابط من أي مكان واضغط Ctrl+V في رفّ، أو اضغط Ctrl+Alt+D من أي تطبيق.';

  @override
  String get onb3Title => 'سرعة أكبر';

  @override
  String get onb3Body =>
      'شغّل الفقاعة العائمة أو أضف مربّع الإعدادات السريعة. يمكنك تغيير ذلك لاحقًا من الإعدادات.';

  @override
  String get onb3BodyDesktop =>
      'أبقِ رفّ في شريط النظام عند إغلاق النافذة لتستمر التنزيلات.';

  @override
  String get onb3KeepTray => 'الإبقاء في شريط النظام عند الإغلاق';

  @override
  String get trayOpen => 'فتح رفّ';

  @override
  String get trayAddLink => 'تنزيل رابط';

  @override
  String get trayQuit => 'الخروج من رفّ';

  @override
  String get err_siteFailed => 'تعذّر جلب الفيديو من هذا الموقع.';

  @override
  String get act_siteFailed =>
      'ربما يكون خاصًا أو محذوفًا. حاول مرة أخرى، أو حدّث محرّك المواقع من الإعدادات.';

  @override
  String get aboutDeveloperLabel => 'المطوّر';

  @override
  String get aboutFree =>
      'مشروع مجاني للجميع. بلا إعلانات، ولا حسابات، ولا تتبّع.';

  @override
  String get siteAudioOnly => 'صوت فقط';

  @override
  String get siteBestVideo => 'فيديو · أعلى جودة';

  @override
  String siteKbps(String n) {
    return '$n ك.ب/ث';
  }

  @override
  String get formatAudioOnly => 'صوت فقط';

  @override
  String get siteEngine => 'التنزيل من المواقع';

  @override
  String get siteEngineBody =>
      'يتيح لرفّ التنزيل من يوتيوب وفيسبوك وإنستغرام وتيك توك وغيرها، ويتحدّث تلقائيًا كل يوم.';

  @override
  String get siteEngineUpdate => 'تحديث';

  @override
  String get siteEngineGet => 'تنزيل';

  @override
  String get siteEngineUpdated => 'تم تحديث محرّك المواقع';

  @override
  String get siteEngineUpToDate => 'محرّك المواقع محدَّث';

  @override
  String get siteEngineFailed => 'تعذّر التحديث. حاول لاحقًا.';

  @override
  String get siteEngineMissing => 'غير مثبّت';

  @override
  String siteEngineVersion(String v) {
    return 'الإصدار $v';
  }

  @override
  String get siteUpdateRetry => 'حدّث محرّك المواقع وحاول مرة أخرى';

  @override
  String get siteEngineBroken => 'متعطّل';

  @override
  String get siteEngineChecking => 'جارٍ التحقق…';

  @override
  String storageLine(String used, String free) {
    return 'رفّ $used · متاح $free';
  }

  @override
  String storageUsed(String used) {
    return 'رفّ $used';
  }

  @override
  String get playingFrom => 'يُشغَّل من';

  @override
  String get fromLibraryAudio => 'المكتبة · صوت';

  @override
  String get fromLibraryVideo => 'المكتبة · فيديو كصوت';

  @override
  String get repeatOne => 'تكرار';

  @override
  String get shuffle => 'عشوائي';

  @override
  String sleepShort(String time) {
    return 'نوم $time';
  }

  @override
  String playerFootnote(String pos) {
    return 'يستمر في الخلفية وعلى شاشة القفل · سيُستأنف من $pos إذا أغلقته';
  }

  @override
  String get minimizePlayer => 'تصغير المشغّل';

  @override
  String positionOf(String pos, String dur) {
    return '$pos من $dur';
  }

  @override
  String downloadedWhen(String when) {
    return 'نُزّل $when';
  }

  @override
  String get continueAsAudio => 'المتابعة كصوت';

  @override
  String get lockControls => 'قفل الشاشة';

  @override
  String get unlockControls => 'اضغط مطولًا لفتح القفل';

  @override
  String get rotate => 'تدوير';

  @override
  String get fillScreen => 'ملء الشاشة';

  @override
  String get fitScreen => 'الحجم الأصلي';

  @override
  String get volume => 'مستوى الصوت';

  @override
  String get brightness => 'السطوع';

  @override
  String seconds10(String sign) {
    return '$sign١٠ ث';
  }

  @override
  String get swipeToClose => 'اسحب للإغلاق';

  @override
  String get failedShort => 'فشل';

  @override
  String get navPlayer => 'المشغّل';

  @override
  String get seekPosition => 'موضع التشغيل';

  @override
  String get checkStep1 => 'جارٍ فتح الرابط…';

  @override
  String get checkStep2 => 'جارٍ قراءة الصفحة…';

  @override
  String get checkStep3 => 'جارٍ البحث عن الجودات المتاحة…';

  @override
  String get checkStep4 => 'أوشكنا على الانتهاء، فبعض المواقع تستغرق وقتًا…';

  @override
  String get checkTip1 => 'يمكنك تنزيل الصوت فقط من أي فيديو.';

  @override
  String get checkTip2 =>
      'شارك الرابط مع رفّ من أي تطبيق، فيبدأ التنزيل مباشرة.';

  @override
  String get checkTip3 => 'يستمر التنزيل حتى لو أغلقت التطبيق.';

  @override
  String get checkTip4 => 'كل ما تنزّله يبقى متاحًا لك دون إنترنت.';

  @override
  String get reportGroup => 'تقارير الأعطال';

  @override
  String get reportNone =>
      'لا توجد مشكلات مسجّلة. إذا توقف التطبيق فجأة، فسيُسجَّل السبب هنا.';

  @override
  String get reportFound =>
      'سُجّل سبب آخر توقف مفاجئ للتطبيق. انسخه وأرسله إلى المطوّر.';

  @override
  String get reportCopy => 'نسخ التقرير';

  @override
  String get reportClear => 'مسح';

  @override
  String get settingsCatcher => 'التقاط الروابط تلقائيًا';

  @override
  String get settingsCatcherBody =>
      'اختياري. في يوتيوب وفيسبوك وإنستغرام: اضغط «مشاركة» ثم «نسخ الرابط»، فيظهر رفّ والرابط بداخله. يتطلب إذن «إمكانية الوصول».';

  @override
  String get settingsCatcherOn =>
      'مفعّل. اضغط «مشاركة» ثم «نسخ الرابط» في أي تطبيق، فيظهر رفّ والرابط بداخله.';

  @override
  String get settingsCatcherHow =>
      'اختر «لاقط الروابط لرفّ» وفعّله. إذا كان مقفلًا: معلومات التطبيق، ثم النقاط الثلاث، ثم «السماح بالإعدادات المقيّدة».';

  @override
  String get browserTitle => 'المتصفح';

  @override
  String get browserHint => 'اكتب عنوان موقع أو كلمة بحث';

  @override
  String get browserStartTitle => 'افتح الموقع وشغّل الفيديو';

  @override
  String get browserStartBody =>
      'فور تشغيل فيديو أو صوت، يُضاء زر التنزيل في الأسفل لتنزّله بضغطة.';

  @override
  String get browserFoundTitle => 'ماذا تريد أن تنزّل؟';

  @override
  String get browserPlaying => 'قيد التشغيل الآن';

  @override
  String get browserVideo => 'فيديو';

  @override
  String get browserAudio => 'صوت';

  @override
  String get browserThisPage => 'هذه الصفحة';

  @override
  String get browserThisPageBody => 'سيبحث رفّ فيها عن الفيديو';

  @override
  String get browserOpenPlayer => 'فتح المشغّل منفصلًا';

  @override
  String get browserOpenPlayerBody =>
      'إذا لم يُلتقط الفيديو، افتحه هنا وشغّله مرة أخرى';

  @override
  String get browserNothing => 'لم يُلتقط شيء بعد. شغّل الفيديو أولًا.';

  @override
  String get navBrowser => 'المتصفح';

  @override
  String get browserHero => 'إلى أين تريد الذهاب؟';

  @override
  String get browserHeroBody => 'افتح أي موقع، وشغّل الفيديو، ونزّله بضغطة.';

  @override
  String get browserQuick => 'مواقع سريعة';

  @override
  String get browserHowTitle => 'كيف يعمل؟';

  @override
  String get browserHowBody =>
      'فور تشغيل فيديو أو صوت في الصفحة، يُضاء زر التنزيل ويأخذ الملف نفسه الذي يُشغَّل.';

  @override
  String get browserPrivateTitle => 'تصفح خاص دائمًا';

  @override
  String get browserPrivateBody =>
      'لا يحفظ رفّ أي سجل. تبقى الصفحة وتسجيل الدخول حتى تغلق التطبيق، ثم يُمسح كل شيء.';

  @override
  String get browserPrivateShort =>
      'تصفح خاص: لا يوجد سجل، ويُمسح كل شيء عند إغلاق التطبيق.';

  @override
  String get browserClearNow => 'امسح الآن';

  @override
  String get browserCleared => 'تم مسح كل شيء';

  @override
  String browserCaught(Object n) {
    return 'تم التقاط $n';
  }

  @override
  String browserPlayingNow(Object name) {
    return 'قيد التشغيل الآن: $name';
  }

  @override
  String get browserDownload => 'تنزيل';

  @override
  String get browserPickHint => 'حدّد ما تريده.';

  @override
  String get browserSelectAll => 'تحديد الكل';

  @override
  String get browserSelectNone => 'إلغاء تحديد الكل';

  @override
  String browserDownloadSelected(Object n) {
    return 'تنزيل المحدد ($n)';
  }

  @override
  String get browserWholePage => 'الصفحة كلها';

  @override
  String get browserMenuTitle => 'خيارات المتصفح';

  @override
  String get browserDesktop => 'وضع سطح المكتب';

  @override
  String get browserDesktopBody => 'للمواقع التي لا تعرض الفيديو على الجوال';

  @override
  String get browserReload => 'إعادة تحميل الصفحة';

  @override
  String get browserCopyPage => 'نسخ رابط الصفحة';

  @override
  String get browserForward => 'للأمام';

  @override
  String get browserFullscreen => 'ملء الشاشة';

  @override
  String get browserExitFullscreen => 'الخروج من ملء الشاشة';

  @override
  String get browserAdBlock => 'مانع الإعلانات';

  @override
  String get browserAdBlockBody =>
      'يحجب الإعلانات والصفحات التي تُفتح تلقائيًا';

  @override
  String browserAdBlocked(Object n) {
    return 'الإعلانات المحجوبة في هذه الصفحة: $n';
  }

  @override
  String get browserPlayInShelf => 'شغّل بمشغّل رف';

  @override
  String get browserBack => 'رجوع';

  @override
  String get browserOptions => 'خيارات';

  @override
  String get browserDownloadVideo => 'تنزيل الفيديو';

  @override
  String get browserDownloadAudio => 'تنزيل الصوت';

  @override
  String get browserCopyLink => 'نسخ الرابط';

  @override
  String get browserOpenLink => 'فتح الرابط';

  @override
  String browserAdded(Object n) {
    return 'أُضيف إلى التنزيلات: $n';
  }

  @override
  String browserAddFailed(Object n) {
    return 'تعذّرت إضافة $n';
  }

  @override
  String get browserStream => 'بث';

  @override
  String get browserImage => 'صورة';

  @override
  String get browserLink => 'رابط';

  @override
  String get browserOpenInShelf => 'فتحها في متصفح رفّ';

  @override
  String get browserGo => 'انتقال';

  @override
  String get greetMorning => 'صباح الخير';

  @override
  String get greetDay => 'طاب يومك';

  @override
  String get greetEvening => 'مساء الخير';

  @override
  String get sidebarCollapse => 'طيّ الشريط الجانبي';

  @override
  String get sidebarExpand => 'توسيع الشريط الجانبي';

  @override
  String get developerName => 'المهندس محمد نور الديب';

  @override
  String get sidebarAddLink => 'تنزيل رابط';

  @override
  String get sidebarBrowse => 'تصفّح';

  @override
  String get developerRole => 'مهندس برمجيات';

  @override
  String get contactMe => 'تواصل معي';

  @override
  String get formatImage => 'صورة';

  @override
  String get formatFile => 'ملف';

  @override
  String get filterFiles => 'ملفات';

  @override
  String get noFiles => 'لا توجد صور أو ملفات بعد';

  @override
  String get browserDownloadImage => 'تنزيل الصورة';

  @override
  String get browserDownloadFile => 'تنزيل الملف';

  @override
  String get storageTitle => 'رفّك';

  @override
  String storageSummary(Object audio, Object count, Object video) {
    return '$count ملف · $video فيديو · $audio صوت';
  }

  @override
  String storageFree(Object free) {
    return 'متاح $free';
  }

  @override
  String storageVideo(Object size) {
    return 'فيديو $size';
  }

  @override
  String storageAudio(Object size) {
    return 'صوت $size';
  }

  @override
  String storageFiles(Object size) {
    return 'صور وملفات $size';
  }

  @override
  String get saveLocation => 'مكان الحفظ';

  @override
  String get designedBy => 'تصميم وتطوير';

  @override
  String madeBy(Object name) {
    return 'صُنع بـ ♥ بواسطة $name';
  }

  @override
  String get aboutAndLicenses => 'حول التطبيق والتراخيص';

  @override
  String get settingsMore => 'المزيد';

  @override
  String get developerInitial => 'م';

  @override
  String get settingsTheme => 'السمة';

  @override
  String get convertToAudio => 'تحويل إلى صوت (نسخة جديدة)';

  @override
  String get convertingToAudio => 'جارٍ استخراج الصوت من الفيديو…';

  @override
  String get convertDone => 'أصبحت النسخة الصوتية في المكتبة';

  @override
  String get convertFailed => 'تعذّر استخراج الصوت من هذا الفيديو';

  @override
  String audioCopyTitle(Object title) {
    return '$title (صوت)';
  }

  @override
  String get saveFolderDefault => 'الافتراضي (منظَّم)';

  @override
  String get saveFolderDefaultBody =>
      'الفيديو في مجلد الأفلام والصوت في مجلد الموسيقى، كلٌّ منهما داخل مجلد Shelf';

  @override
  String get saveFolderCustom => 'مجلد من اختيارك';

  @override
  String get saveFolderCustomDesktop =>
      'اختر أي مجلد على الجهاز، وسيُنشأ إن لم يكن موجودًا';

  @override
  String get saveFolderCustomAndroid =>
      'اكتب اسم المجلد، وسيُنشأ داخل Download إن لم يكن موجودًا';

  @override
  String get saveFolderChoose => 'اختيار هذا المجلد';

  @override
  String get saveFolderChange => 'تغيير';

  @override
  String get saveFolderName => 'اسم المجلد';

  @override
  String get saveFolderCantWrite =>
      'لا يمكن الكتابة في هذا المجلد، اختر مجلدًا آخر';

  @override
  String get saveFolderPerPlatform => 'مجلد لكل منصة';

  @override
  String get saveFolderPerPlatformBody =>
      'يوتيوب في مجلد وإنستغرام في آخر، والفيديو والصوت كلٌّ في مكانه';

  @override
  String get saveFolderNote =>
      'يسري التغيير على التنزيلات القادمة، وتبقى الملفات القديمة في مكانها';

  @override
  String get browserSiteVideo => 'فيديو هذه الصفحة جاهز للتنزيل';

  @override
  String browserTabs(Object n) {
    return 'علامات التبويب ($n)';
  }

  @override
  String get browserNewTab => 'علامة تبويب جديدة';

  @override
  String get browserCloseTab => 'إغلاق علامة التبويب';

  @override
  String get browserStartPage => 'الصفحة الرئيسية';

  @override
  String get browserGoHome => 'العودة إلى الرئيسية';

  @override
  String get siteEngineInstalling => 'جارٍ التنزيل تلقائيًا…';

  @override
  String siteEngineLastCheck(Object when) {
    return 'آخر تحديث تلقائي: $when';
  }

  @override
  String get siteRetry => 'إعادة المحاولة';

  @override
  String get tourSkip => 'تخطي';

  @override
  String get tourBack => 'رجوع';

  @override
  String get tourNext => 'التالي';

  @override
  String get tourDone => 'لنبدأ';

  @override
  String get tourHomeHiTitle => 'أهلًا بك في رفّ';

  @override
  String get tourHomeHiBody =>
      'هنا تحفظ مقاطع الفيديو والأغاني والصور والملفات، وتبقى لديك حتى دون إنترنت. دعني أُريك بسرعة.';

  @override
  String get tourHomeAddTitle => 'ضع الرابط هنا';

  @override
  String get tourHomeAddBody =>
      'الصق أي رابط من يوتيوب أو إنستغرام أو تيك توك أو غيرها واضغط «تنزيل»، ثم اختر الجودة أو الصوت فقط.';

  @override
  String get tourHomeShareTitle => 'أو شاركه مع رفّ';

  @override
  String get tourHomeShareBody =>
      'من أي تطبيق اضغط «مشاركة» واختر رفّ، فيبدأ التنزيل وأنت في مكانك.';

  @override
  String get tourHomeKeysTitle => 'من أي مكان';

  @override
  String get tourHomeKeysBody =>
      'يفتح Ctrl+N نافذة «تنزيل رابط» فورًا، ويلتقط رفّ الرابط إن كان منسوخًا.';

  @override
  String get tourHomeBrowserTitle => 'تصفّح ونزّل';

  @override
  String get tourHomeBrowserBody =>
      'افتح أي موقع داخل رفّ، وعند تشغيل أي فيديو يظهر لك زر التنزيل في الأسفل.';

  @override
  String get tourHomeLibraryTitle => 'مكتبتك';

  @override
  String get tourHomeLibraryBody =>
      'كل ما نزّلته موجود هنا، مرتّبًا إلى فيديو وصوت وملفات، ويعمل في مشغّل رفّ حتى والشاشة مقفلة.';

  @override
  String get tourHomeSettingsTitle => 'كما تحب';

  @override
  String get tourHomeSettingsBody =>
      'من الإعدادات تختار مكان الحفظ والمظهر واللغة وقفل التطبيق.';

  @override
  String get tourLibFilterTitle => 'تصفية بضغطة';

  @override
  String get tourLibFilterBody => 'اختر فيديو أو صوت أو ملفات لعرضها وحدها.';

  @override
  String get tourLibSearchTitle => 'ابحث';

  @override
  String get tourLibSearchBody => 'اكتب أي كلمة من الاسم لتظهر النتيجة فورًا.';

  @override
  String get tourLibSortTitle => 'رتّب';

  @override
  String get tourLibSortBody => 'حسب تاريخ الإضافة أو الاسم أو الحجم.';

  @override
  String get tourLibTouchTitle => 'ضغطة وضغطة مطوّلة';

  @override
  String get tourLibTouchBody =>
      'الضغطة تشغّل الملف. وزر الخيارات بجانبه يحوّل الفيديو إلى صوت، ويغيّر الاسم، ويشارك أو يحذف. والضغطة المطوّلة تحدد أكثر من ملف.';

  @override
  String get tourWebAddressTitle => 'اكتب أو ابحث';

  @override
  String get tourWebAddressBody => 'ضع رابطًا أو أي كلمة للبحث عنها.';

  @override
  String get tourWebQuickTitle => 'مواقعك بضغطة';

  @override
  String get tourWebQuickBody => 'يوتيوب وفيسبوك وإنستغرام وغيرها جاهزة هنا.';

  @override
  String get tourWebCatchTitle => 'شريط التنزيل';

  @override
  String get tourWebCatchBody =>
      'عند تشغيل فيديو أو فتح فيديو يوتيوب، يظهر شريط أخضر في الأسفل. اضغطه واختر الجودة.';

  @override
  String get tourWebHoldTitle => 'صور وملفات';

  @override
  String get tourWebHoldBody =>
      'اضغط مطولًا على صورة أو رابط ملف (مثل rar أو pdf) لتنزيله.';

  @override
  String get tourWebHoldBodyDesk =>
      'انقر بزر الفأرة الأيمن على صورة أو رابط ملف (مثل rar أو pdf) لتنزيله.';

  @override
  String get tourWebTabsTitle => 'علامات التبويب والرجوع';

  @override
  String get tourWebTabsBody =>
      'افتح أكثر من صفحة من زر علامات التبويب في الأعلى، والرجوع من أول صفحة يعيدك إلى هنا.';

  @override
  String get tourWebPrivateTitle => 'خاص دائمًا';

  @override
  String get tourWebPrivateBody =>
      'لا يوجد سجل، ويُمسح كل شيء عند إغلاق التطبيق أو من «امسح الآن».';

  @override
  String get tourPlayerBgTitle => 'يستمر التشغيل';

  @override
  String get tourPlayerBgBody =>
      'أقفل الشاشة أو انتقل إلى تطبيق آخر، وتحكّم من الإشعار وشاشة القفل.';

  @override
  String get tourPlayerChipsTitle => 'السرعة والتكرار والنوم';

  @override
  String get tourPlayerChipsBody =>
      'تحت الأزرار: غيّر السرعة، أو كرّر الأغنية، أو شغّل عشوائيًا، أو اضبط مؤقتًا ليتوقف التشغيل قبل أن تنام.';

  @override
  String get tourPlayerMiniTitle => 'صغّره';

  @override
  String get tourPlayerMiniBody =>
      'اسحب إلى الأسفل ليصبح مشغّلًا صغيرًا أسفل الشاشة وتتابع استخدام التطبيق.';

  @override
  String get tourVideoSeekTitle => 'التقديم والترجيع';

  @override
  String get tourVideoSeekBody =>
      'ضغطتان على اليمين تقدّمان ١٠ ثوانٍ، وضغطتان على اليسار ترجعان. وضغطة واحدة تُظهر الأزرار.';

  @override
  String get tourVideoSwipeTitle => 'الإضاءة والصوت';

  @override
  String get tourVideoSwipeBody =>
      'اسحب إلى الأعلى أو الأسفل: على اليسار للإضاءة، وعلى اليمين للصوت.';

  @override
  String get tourVideoAudioTitle => 'المتابعة بالصوت فقط';

  @override
  String get tourVideoAudioBody =>
      'زر السماعات يتابع الفيديو كصوت من الموضع نفسه، ويستمر في العمل والشاشة مقفلة.';

  @override
  String get tourVideoLockTitle => 'قفل الشاشة';

  @override
  String get tourVideoLockBody =>
      'زر القفل يمنع اللمس الخاطئ، والضغط المطوّل عليه يفتحه.';

  @override
  String get tourReset => 'عرض الشرح من جديد';

  @override
  String get tourResetBody => 'ستشرح كل واجهة نفسها مرة أخرى عند فتحها.';

  @override
  String get tourResetDone => 'سيُعرض الشرح في كل واجهة من جديد';

  @override
  String get navListen => 'استمع';

  @override
  String get listenSub => 'من يوتيوب دون تنزيل، ويستمر والشاشة مطفأة';

  @override
  String get listenSubShort => 'من يوتيوب دون تنزيل';

  @override
  String get listenHint => 'ابحث عن أغنية أو ضع رابطًا';

  @override
  String get listenClear => 'مسح';

  @override
  String get listenRecent => 'استمعت إليها مؤخرًا';

  @override
  String get listenClearRecent => 'مسح';

  @override
  String get listenBgTitle => 'يستمر في الخلفية';

  @override
  String get listenBgBody =>
      'أطفئ الشاشة أو افتح تطبيقًا آخر، وتحكّم من الإشعار وشاشة القفل';

  @override
  String get listenSaveTitle => 'أعجبتك؟ احفظها';

  @override
  String get listenSaveBody =>
      'بضغطة واحدة تُنزَّل إلى المكتبة لتستمع إليها دون إنترنت';

  @override
  String get listenSongs => 'أغانٍ';

  @override
  String get listenPodcasts => 'بودكاست';

  @override
  String get listenLong => 'طويلة +٢٠ د';

  @override
  String get listenPreparing => 'جارٍ تجهيز الصوت…';

  @override
  String get listenPlaying => 'قيد التشغيل';

  @override
  String get listenPaused => 'متوقف مؤقتًا';

  @override
  String get listenSave => 'حفظ في المكتبة';

  @override
  String get listenSaving => 'جارٍ تجهيزها للتنزيل…';

  @override
  String get listenSaved => 'بدأ التنزيل، وستظهر في المكتبة فور اكتماله';

  @override
  String get listenSaveFailed => 'تعذّر حفظها الآن، حاول لاحقًا';

  @override
  String listenTo(Object title) {
    return 'الاستماع إلى $title';
  }

  @override
  String get listenNoResults => 'لم نجد شيئًا';

  @override
  String get listenNoResultsBody => 'جرّب كلمات أخرى أو أزل عوامل التصفية.';

  @override
  String get listenSearchFailed => 'تعذّر البحث الآن';

  @override
  String get listenOffline => 'لا يوجد اتصال بالإنترنت';

  @override
  String get listenOfflineBody =>
      'الاستماع بالبث يتطلب الإنترنت، أما ما حفظته في المكتبة فيعمل كالمعتاد.';

  @override
  String get openLibrary => 'فتح المكتبة';

  @override
  String get listenStreamFailed =>
      'تعذّر تشغيل هذا الصوت. حاول مرة أخرى أو احفظه في المكتبة.';

  @override
  String get listenPaneEmpty => 'اختر شيئًا للاستماع إليه، وسيظهر هنا';

  @override
  String get fromListen => 'استمع · بث من يوتيوب';

  @override
  String get streamFromYoutube => 'بث من يوتيوب';

  @override
  String get tourListenSearchTitle => 'ابحث أو الصق';

  @override
  String get tourListenSearchBody =>
      'اكتب اسم أغنية أو بودكاست، أو الصق رابط يوتيوب، فيعمل دون تنزيل.';

  @override
  String get tourListenBgTitle => 'حتى والشاشة مطفأة';

  @override
  String get tourListenBgBody =>
      'يستمر الصوت في الخلفية، والتحكّم من الإشعار وشاشة القفل.';

  @override
  String get tourListenSaveTitle => 'احفظ ما يعجبك';

  @override
  String get tourListenSaveBody =>
      'زر التنزيل بجانب كل نتيجة أو في المشغّل يحفظها في المكتبة لتستمع إليها دون إنترنت.';

  @override
  String get listenModeLabel => 'ماذا تريد أن تشغّل؟';

  @override
  String get listenModeAudio => 'صوت';

  @override
  String get listenModeVideo => 'فيديو';

  @override
  String get listenSaveVideo => 'حفظ في المكتبة · MP4';

  @override
  String get listenSaveAudio => 'حفظ في المكتبة · MP3';

  @override
  String get listenVideoPreparing => 'جارٍ تجهيز الفيديو…';

  @override
  String get listenVideoFailed => 'تعذّر جلب الفيديو الآن، والصوت ما زال يعمل.';

  @override
  String get listenAlreadySaved => 'محفوظة في المكتبة مسبقًا';

  @override
  String get listenSavingShort => 'جارٍ الحفظ…';

  @override
  String get listenSavedShort => 'قيد التنزيل…';

  @override
  String listenDownloadingShort(String percent) {
    return 'قيد التنزيل · $percent';
  }

  @override
  String get listenInLibraryShort => 'أصبحت في المكتبة';

  @override
  String get listenSaveFailedShort => 'لم يكتمل التنزيل · حاول مرة أخرى';

  @override
  String get listenUpNext => 'التالي';

  @override
  String get listenAutoplay => 'تشغيل تلقائي';

  @override
  String get listenUpNextEmpty => 'جارٍ جلب اقتراحات من يوتيوب…';

  @override
  String get err_botCheck => 'طلب يوتيوب التأكد من أنك لست روبوتًا.';

  @override
  String get act_botCheck =>
      'يحدث هذا غالبًا عند تشغيل VPN. أوقفه أو استثنِ رفّ منه، ثم حاول مرة أخرى. وإذا استمرت المشكلة، فأضف ملف كوكيز يوتيوب من الإعدادات.';

  @override
  String get ytCookies => 'كوكيز يوتيوب';

  @override
  String get ytCookiesBody =>
      'إذا طلب يوتيوب التأكد من أنك لست روبوتًا، فاختر ملف cookies.txt من متصفحك.';

  @override
  String get ytCookiesOn => 'مفعّلة: يستخدم yt-dlp حسابك على يوتيوب.';

  @override
  String get ytCookiesClear => 'مسح';

  @override
  String get ytCookiesBad => 'لا يحتوي هذا الملف على كوكيز يوتيوب.';

  @override
  String get dupTitle => 'نزّلت هذا الملف من قبل';

  @override
  String dupBody(String title) {
    return '«$title» موجود في مكتبتك. هل تريد فتحه أم تنزيله مرة أخرى؟';
  }

  @override
  String get dupReplace => 'استبدال القديم';

  @override
  String get dupKeepBoth => 'تنزيل نسخة أخرى';

  @override
  String get linkCopied => 'تم نسخ الرابط';

  @override
  String get clearText => 'مسح';

  @override
  String get vpnTip =>
      'ملاحظة: إذا كان لديك VPN قيد التشغيل، فقد يرفض يوتيوب التنزيل. إن حدث ذلك فأوقفه أو استثنِ رفّ منه.';

  @override
  String get proxyTitle => 'البروكسي';

  @override
  String get proxyNone => 'تلقائي: لا يوجد بروكسي مفعّل في Windows';

  @override
  String proxyAuto(String p) {
    return 'تلقائي: $p';
  }

  @override
  String proxyManualOn(String p) {
    return 'مُدخل يدويًا: $p';
  }

  @override
  String get proxyHelp =>
      'يستخدم رفّ تلقائيًا البروكسي المضبوط في Windows (v2rayN، Clash، Psiphon…). إذا ظل التنزيل يتعطل، فاكتب عنوان البروكسي هنا، وأفرغ الحقل للعودة إلى الوضع التلقائي. يطبّق المتصفح الداخلي التغيير بعد إغلاق رفّ وإعادة فتحه.';

  @override
  String get proxyAutoButton => 'تلقائي';

  @override
  String get proxySave => 'حفظ';

  @override
  String get proxyBad =>
      'هذا العنوان غير صحيح. مثال: 127.0.0.1:10809 أو socks5://127.0.0.1:10808';

  @override
  String get listenExplore => 'استكشف';

  @override
  String get listenCustomize => 'تخصيص';

  @override
  String listenFromYoutube(String sub) {
    return '$sub · من يوتيوب';
  }

  @override
  String get listenAll => 'الكل';

  @override
  String get listenPlayAll => 'تشغيل الكل';

  @override
  String listenSearchIn(String name) {
    return 'ابحث في $name';
  }

  @override
  String get catSettingsTitle => 'التصنيفات السريعة';

  @override
  String get catSettingsCrumb => 'الإعدادات › استمع';

  @override
  String get catShowTitle => 'إظهار التصنيفات في «استمع»';

  @override
  String get catShowBody => 'أزرار بحث فوري أسفل مربع البحث، وقسم «استكشف»';

  @override
  String get catPickTitle => 'اختر ما يظهر ورتّبه';

  @override
  String catCount(String shown, String total) {
    return '$shown من $total';
  }

  @override
  String get catAddCustom => 'إضافة تصنيف خاص بكلمة بحث';

  @override
  String get catReset => 'استعادة التصنيفات والترتيب الافتراضي';

  @override
  String get catName => 'اسم التصنيف';

  @override
  String get catQuery => 'كلمة البحث';

  @override
  String get catAdd => 'إضافة';

  @override
  String get catNameHint => 'مثال: محاضرات';

  @override
  String get catQueryHint => 'مثال: محاضرات دينية قصيرة';

  @override
  String get settingsListenGroup => 'استمع';

  @override
  String get scheduleButton => 'جدولة';

  @override
  String get whenTitle => 'متى تريد تنزيله؟';

  @override
  String get whenNow => 'الآن';

  @override
  String get whenNowBody => 'يبدأ فورًا كالمعتاد';

  @override
  String get whenTonight => 'الليلة';

  @override
  String whenStarts(String time) {
    return 'يبدأ $time';
  }

  @override
  String get whileCharging => 'أثناء الشحن';

  @override
  String get whenCharger => 'عند وصل الشاحن';

  @override
  String get whenChargerBody => 'يبدأ تلقائيًا عند الشحن';

  @override
  String get whenAt => 'في وقت محدد';

  @override
  String get whenAtBody => 'اختر اليوم والساعة';

  @override
  String get dayToday => 'اليوم';

  @override
  String get dayTomorrow => 'غدًا';

  @override
  String get dayAfter => 'بعد غد';

  @override
  String get timeLabel => 'الساعة';

  @override
  String get periodLabel => 'الفترة';

  @override
  String get periodAm => 'صباحًا';

  @override
  String get periodPm => 'مساءً';

  @override
  String get amShort => 'ص';

  @override
  String get pmShort => 'م';

  @override
  String scheduleConfirm(String when) {
    return 'جدولة التنزيل · $when';
  }

  @override
  String get downloadNow => 'تنزيل الآن';

  @override
  String scheduledDone(String when) {
    return 'جُدول التنزيل · $when';
  }

  @override
  String tonightAt(String time) {
    return 'الليلة $time';
  }

  @override
  String todayAt(String time) {
    return 'اليوم $time';
  }

  @override
  String tomorrowAt(String time) {
    return 'غدًا $time';
  }

  @override
  String dayAfterAt(String time) {
    return 'بعد غد $time';
  }

  @override
  String get timePassed => 'مضى هذا الوقت، فاختر وقتًا لاحقًا.';

  @override
  String get sectionScheduled => 'مجدولة';

  @override
  String get scheduleSettings => 'إعدادات الجدولة';

  @override
  String schedStartsTonight(String time) {
    return 'تبدأ الليلة $time';
  }

  @override
  String get schedStartsCharger => 'تبدأ عند وصل الشاحن';

  @override
  String schedStartsAt(String when) {
    return 'تبدأ $when';
  }

  @override
  String filesCount(int count, String n) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$n ملف',
      few: '$n ملفات',
      two: 'ملفان',
      one: 'ملف واحد',
    );
    return '$_temp0';
  }

  @override
  String get onlyWhileCharging => 'أثناء الشحن فقط';

  @override
  String get onlyWifi => 'عبر Wi‑Fi فقط';

  @override
  String get startNow => 'ابدأ الآن';

  @override
  String get holdCharger => 'ينتظر وصل الشاحن';

  @override
  String get holdWifi => 'ينتظر Wi‑Fi';

  @override
  String capBannerTitle(String size) {
    return 'بلغت حد اليوم ($size)';
  }

  @override
  String capBannerBody(String time) {
    return 'توقفت التنزيلات وستُستأنف غدًا عند $time';
  }

  @override
  String get capOverride => 'تجاوز الحد';

  @override
  String get schedTitle => 'جدولة التنزيل';

  @override
  String get schedSubtitle =>
      'متى تبدأ التنزيلات المؤجَّلة، وكم تستهلك من الإنترنت';

  @override
  String get schedWhenTitle => 'متى يبدأ التنزيل المؤجَّل؟';

  @override
  String get schedNight => 'في الليل';

  @override
  String get schedNightBody => 'عندما يكون الهاتف غير مستخدم عادةً';

  @override
  String get fromLabel => 'من';

  @override
  String get toLabel => 'إلى';

  @override
  String get schedAtBody => 'اختر الساعة التي يبدأ فيها';

  @override
  String get schedConditions => 'شروط التنزيل';

  @override
  String get schedChargingTitle => 'أثناء الشحن فقط';

  @override
  String get schedChargingBody => 'يتوقف إذا فُصل الشاحن، ويُكمل عند إعادته';

  @override
  String get schedWifiTitle => 'عبر Wi‑Fi فقط';

  @override
  String get schedWifiBody => 'لا يستخدم بيانات الهاتف';

  @override
  String get capTitle => 'حد استهلاك الإنترنت';

  @override
  String get capBody => 'عند بلوغه تتوقف التنزيلات وتُستأنف غدًا';

  @override
  String get capNone => 'بلا حد';

  @override
  String get usedToday => 'استُهلك اليوم';

  @override
  String usedOf(String used, String cap) {
    return '$used من $cap';
  }

  @override
  String get exactTitle => 'مواعيد دقيقة';

  @override
  String get exactBody =>
      'ليبدأ التنزيل في دقيقته تمامًا. من دونها قد يتأخر بضع دقائق.';

  @override
  String get exactAllow => 'سماح';

  @override
  String get listPlaylist => 'قائمة تشغيل';

  @override
  String get listChannel => 'قناة';

  @override
  String videosCount(String n) {
    return '$n فيديو';
  }

  @override
  String get tabVideo => 'فيديو';

  @override
  String get tabAudio => 'صوت فقط';

  @override
  String get qualityForAll => 'الدقة لكل الفيديوهات';

  @override
  String get qualityBest => 'الأفضل';

  @override
  String get qualityNote => 'إذا لم تتوفر في فيديو ما، تُختار أقرب دقة إليها';

  @override
  String get listVideos => 'الفيديوهات';

  @override
  String listPicked(String n, String total) {
    return '$n من $total';
  }

  @override
  String get selectAll => 'تحديد الكل';

  @override
  String get selectNone => 'إلغاء التحديد';

  @override
  String get folderByList => 'مجلد باسم القائمة';

  @override
  String folderPath(String name) {
    return 'المكتبة › $name';
  }

  @override
  String get numberFiles => 'ترقيم الملفات بالترتيب';

  @override
  String listDownload(String n, String size) {
    return 'تنزيل $n فيديو · ≈ $size';
  }

  @override
  String listDownloadAudio(String n, String size) {
    return 'تنزيل $n ملف صوتي · ≈ $size';
  }

  @override
  String scopeLatest(String n) {
    return 'أحدث $n';
  }

  @override
  String get scopeMonth => 'آخر شهر';

  @override
  String get scopeAll => 'الكل';

  @override
  String get listReading => 'جارٍ قراءة القائمة…';

  @override
  String listAdded(String n) {
    return 'أُضيف $n إلى التنزيلات';
  }

  @override
  String get listNothing => 'اختر فيديو واحدًا على الأقل';

  @override
  String groupProgress(String done, String total, String size) {
    return '$done من $total · $size';
  }

  @override
  String groupSpeedEta(String speed, String eta) {
    return '$speed · بقي $eta';
  }

  @override
  String groupSeeAll(String n) {
    return 'عرض كل الفيديوهات ($n)';
  }

  @override
  String fallbackNote(String wanted, String got) {
    return 'لم تتوفر $wanted، نُزّلت $got';
  }

  @override
  String get waitingShort => 'في الانتظار';

  @override
  String latestVideos(String n) {
    return 'أحدث $n فيديو';
  }

  @override
  String get groupAll => 'القائمة كاملة';

  @override
  String get groupCancelAll => 'إلغاء الباقي';

  @override
  String get saverTitle => 'توفير البيانات';

  @override
  String get saverSubtitle =>
      'دقة أقل تلقائيًا عند ضعف الاتصال أو على باقة الهاتف';

  @override
  String get saverSwitch => 'وضع توفير البيانات';

  @override
  String saverActiveNow(String why) {
    return 'مفعّل الآن · $why';
  }

  @override
  String get saverIdle => 'جاهز · لا حاجة إليه الآن';

  @override
  String get saverOffState => 'متوقف';

  @override
  String get connNow => 'الاتصال الآن';

  @override
  String get savedMonth => 'وفّرت هذا الشهر';

  @override
  String get connWeak => 'ضعيف';

  @override
  String get connMid => 'متوسط';

  @override
  String get connGood => 'جيد';

  @override
  String get connOffline => 'غير متصل';

  @override
  String get connCellular => 'بيانات الهاتف';

  @override
  String get connWifi => 'Wi‑Fi';

  @override
  String get saverWhen => 'متى يعمل؟';

  @override
  String get saverAuto => 'تلقائيًا';

  @override
  String get saverAutoBody => 'عند ضعف الاتصال أو استخدام بيانات الهاتف';

  @override
  String get saverMobile => 'على بيانات الهاتف فقط';

  @override
  String get saverMobileBody => 'ولا يعمل على Wi‑Fi';

  @override
  String get saverAlways => 'دائمًا';

  @override
  String get saverAlwaysBody => 'حتى على Wi‑Fi السريع';

  @override
  String get saverMax => 'أعلى دقة عند التوفير';

  @override
  String perHour(String size) {
    return '≈ $size/س';
  }

  @override
  String get saverMaxNote =>
      'للمشاهدة والتنزيل معًا. الصوت يُنزَّل بجودة 128k.';

  @override
  String get saverThumbs => 'صور مصغّرة أخف';

  @override
  String get saverThumbsBody => 'في البحث والنتائج';

  @override
  String saverToastWeak(String q) {
    return 'الاتصال ضعيف، فخفّضنا الدقة إلى $q';
  }

  @override
  String saverToastMobile(String q) {
    return 'على بيانات الهاتف، فخفّضنا الدقة إلى $q';
  }

  @override
  String get saverToastBody => 'توفير البيانات · سنرفعها حين يتحسن';

  @override
  String saverPicked(String q) {
    return 'اختار توفير البيانات $q';
  }

  @override
  String get whyWeak => 'اتصال ضعيف';

  @override
  String get whyCellular => 'بيانات الهاتف';

  @override
  String get whyAlways => 'دائمًا';

  @override
  String get catEditTags => 'اقتراحات البحث داخل التصنيف';

  @override
  String get catTagsBody =>
      'تظهر هذه الأزرار أعلى صفحة التصنيف، ويضيف كل زر كلماته إلى البحث. اسحب لإعادة الترتيب.';

  @override
  String get catAddTag => 'إضافة اقتراح';

  @override
  String get catTagLabel => 'اسم الزر';

  @override
  String get catTagLabelHint => 'مثال: ياسر الدوسري';

  @override
  String get catTagWords => 'كلمات البحث (اختياري)';

  @override
  String get catTagWordsHelp => 'إن تركته فارغًا يُستخدم اسم الزر';

  @override
  String get catTagsEmpty => 'لا توجد اقتراحات بعد. أضف أول زر.';

  @override
  String get catTagsReset => 'استعادة الاقتراحات الافتراضية';

  @override
  String get libAudio => 'مكتبتي الصوتية';

  @override
  String get libDevice => 'أغاني على جهازك';

  @override
  String get libVideos => 'الفيديوهات';

  @override
  String get libFiles => 'الملفات';

  @override
  String get libMyPlaylists => 'قوائمي';

  @override
  String get libContinue => 'تابع من حيث توقفت';

  @override
  String get libRecent => 'أُضيف مؤخراً';

  @override
  String get libSeeAll => 'عرض الكل';

  @override
  String get libOnDevice => 'على الجهاز';

  @override
  String libFree(String size) {
    return 'متاح $size';
  }

  @override
  String libLeft(String time) {
    return 'متبقٍ $time';
  }

  @override
  String libClips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقطع',
      many: '$count مقطعًا',
      few: '$count مقاطع',
      two: 'مقطعان',
      one: 'مقطع واحد',
      zero: 'لا مقاطع',
    );
    return '$_temp0';
  }

  @override
  String libVideoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فيديو',
      many: '$count فيديو',
      few: '$count فيديوهات',
      two: 'فيديوهان',
      one: 'فيديو واحد',
      zero: 'لا فيديوهات',
    );
    return '$_temp0';
  }

  @override
  String libSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أغنية',
      many: '$count أغنية',
      few: '$count أغانٍ',
      two: 'أغنيتان',
      one: 'أغنية واحدة',
      zero: 'لا أغانٍ',
    );
    return '$_temp0';
  }

  @override
  String libFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملف',
      many: '$count ملفًا',
      few: '$count ملفات',
      two: 'ملفان',
      one: 'ملف واحد',
      zero: 'لا ملفات',
    );
    return '$_temp0';
  }

  @override
  String get libFromPhone => 'من الهاتف';

  @override
  String get libFromPc => 'من مجلد الموسيقى';

  @override
  String get libPlayAll => 'تشغيل الكل';

  @override
  String get libPlay => 'تشغيل';

  @override
  String get libAudioHeroTitle => 'كل ما حفظته للاستماع';

  @override
  String get libAudioHeroSub => 'يعمل بلا إنترنت · يكمل من حيث توقفت';

  @override
  String get libUnfinished => 'لم أكمله';

  @override
  String get libArtists => 'الفنانون والقرّاء';

  @override
  String get libAllClips => 'كل المقاطع';

  @override
  String get libAllVideos => 'كل الفيديوهات';

  @override
  String get libWatching => 'قيد المشاهدة';

  @override
  String get libUnwatched => 'لم أشاهده';

  @override
  String get libContinueWatching => 'تابع المشاهدة';

  @override
  String get libDeviceHeroTitle => 'موسيقاك الموجودة مسبقاً';

  @override
  String get libDeviceHeroSub =>
      'تُقرأ من الجهاز كما هي · لا تُنسخ ولا تأخذ مساحة';

  @override
  String get libSongsTab => 'الأغاني';

  @override
  String get libArtistsTab => 'الفنانون';

  @override
  String get libAlbums => 'الألبومات';

  @override
  String get libFolders => 'المجلدات';

  @override
  String get libDevicePermTitle => 'اسمح لرف بقراءة أغانيك';

  @override
  String get libDevicePermBody =>
      'لتشغيل الأغاني الموجودة على هاتفك من داخل رف. لا يُنسخ شيء ولا يُرفع.';

  @override
  String get libDeviceAllow => 'السماح';

  @override
  String get libDeviceDenied =>
      'رُفض الإذن. يمكنك السماح به من إعدادات الهاتف ← التطبيقات ← رف ← الأذونات.';

  @override
  String get libDeviceNone => 'لا توجد أغانٍ على الجهاز';

  @override
  String get libNewPlaylist => 'قائمة جديدة';

  @override
  String get libPlaylistName => 'اسم القائمة';

  @override
  String get libCreate => 'إنشاء';

  @override
  String get libAddToPlaylist => 'إضافة إلى قائمة';

  @override
  String get libDone => 'تم';

  @override
  String get libMine => 'أنشأتها أنت';

  @override
  String libFromShelfN(String n) {
    return '$n من الرف';
  }

  @override
  String libFromDeviceN(String n) {
    return '$n من الجهاز';
  }

  @override
  String get libFromShelfTag => 'من الرف';

  @override
  String get libFromDeviceTag => 'من الجهاز';

  @override
  String get libAddSongs => 'إضافة أغانٍ من مكتبتك أو جهازك';

  @override
  String get libDragToReorder => 'اسحب لإعادة الترتيب';

  @override
  String get libRenamePlaylist => 'إعادة تسمية القائمة';

  @override
  String get libDeletePlaylist => 'حذف القائمة';

  @override
  String libDeletePlaylistQ(String name) {
    return 'حذف «$name»؟ الأغاني نفسها تبقى في مكتبتك وعلى جهازك.';
  }

  @override
  String get libRemoveFromPlaylist => 'إزالة من القائمة';

  @override
  String get libPlaylistEmpty =>
      'القائمة فارغة. أضف إليها أغانٍ من مكتبتك أو جهازك.';

  @override
  String get libPickSongs => 'اختر الأغاني';

  @override
  String libAddN(String n) {
    return 'إضافة ($n)';
  }

  @override
  String libPlaylistsSaved(String n) {
    return 'حُفظت في $n من القوائم';
  }

  @override
  String get libEverything => 'كل الملفات';

  @override
  String get libNoContinue => 'لا شيء قيد المتابعة';
}

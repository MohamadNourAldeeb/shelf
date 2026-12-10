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
  String get navAdd => 'نزّل';

  @override
  String get heroLine => 'شو بدك تنزّل اليوم؟';

  @override
  String get linkHint => 'الصق الرابط هون…';

  @override
  String get linkHintDesktop => 'الصق الرابط هون…';

  @override
  String get paste => 'لصق';

  @override
  String get download => 'نزّل';

  @override
  String get notALink => 'هاد مو رابط';

  @override
  String get noLinkShared => 'ما لقينا رابط باللي شاركته';

  @override
  String get clipboardOffer => 'نسخت رابط من شوي، نزّله؟';

  @override
  String get dismiss => 'تجاهل';

  @override
  String get sectionDownloading => 'عم يتنزّل';

  @override
  String get sectionRecent => 'على الرف مؤخراً';

  @override
  String get seeAll => 'عرض الكل';

  @override
  String get emptyHomeShare => 'شارك رابط من أي تطبيق واختار رف';

  @override
  String get emptyHomeCopy => 'أو انسخ الرابط ورف بيعرض عليك تنزيله';

  @override
  String get emptyHomeDesktop => 'الصق بـ Ctrl+V بأي مكان بالنافذة';

  @override
  String statusLine(int count, String speed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تنزيل',
      many: '$count تنزيلاً',
      few: '$count تنزيلات',
      two: 'تنزيلين',
      one: 'تنزيل واحد',
      zero: 'ما في تنزيلات',
    );
    return '$_temp0 · $speed';
  }

  @override
  String get statusIdle => 'كل شي محفوظ على جهازك';

  @override
  String progressOf(String done, String total) {
    return '$done من $total';
  }

  @override
  String remaining(String time) {
    return 'بقي $time';
  }

  @override
  String get waitingWifi => 'بانتظار الـ Wi-Fi';

  @override
  String get waitingNetwork => 'بانتظار الإنترنت';

  @override
  String get queued => 'بالدور';

  @override
  String get paused => 'متوقف';

  @override
  String retrying(String n, String time) {
    return 'بيحاول مرة تانية $n/٣ بعد $time';
  }

  @override
  String get restartedNote => 'السيرفر ما سمح بالإكمال، فبلّش من الأول';

  @override
  String get cantResume => 'ما بيكمّل إذا وقّفته';

  @override
  String serverLimited(String n) {
    return 'السيرفر سمح بـ $n أجزاء بس';
  }

  @override
  String pauseItem(String name) {
    return 'وقّف $name';
  }

  @override
  String resumeItem(String name) {
    return 'كمّل $name';
  }

  @override
  String retryItem(String name) {
    return 'جرّب $name مرة تانية';
  }

  @override
  String get cancel => 'إلغاء';

  @override
  String get moveToTop => 'طلّعه لفوق';

  @override
  String get copyLink => 'انسخ الرابط';

  @override
  String get copied => 'انتسخ';

  @override
  String get pause => 'وقّف';

  @override
  String get resume => 'كمّل';

  @override
  String get pauseAll => 'وقّف الكل';

  @override
  String get resumeAll => 'كمّل الكل';

  @override
  String get retry => 'حاول مرة تانية';

  @override
  String get remove => 'احذف';

  @override
  String get undo => 'تراجع';

  @override
  String get removed => 'انحذف';

  @override
  String get ok => 'تمام';

  @override
  String get close => 'سكّر';

  @override
  String get technicalDetails => 'تفاصيل تقنية';

  @override
  String get copy => 'انسخ';

  @override
  String get detailHost => 'المصدر';

  @override
  String get detailFormat => 'الصيغة';

  @override
  String get detailResumable => 'بيكمّل بعد التوقف';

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
  String get yes => 'إي';

  @override
  String get no => 'لا';

  @override
  String get insecure => 'غير آمن (HTTP)';

  @override
  String partsDone(String total, String done) {
    return '$total أجزاء، خلص منها $done';
  }

  @override
  String get partsPausedHint => 'وقّف التنزيل لتغيّر عدد الأجزاء';

  @override
  String get speedLabel => 'السرعة';

  @override
  String get err_noNetwork => 'ما في إنترنت';

  @override
  String get err_timeout => 'السيرفر ما عم يرد';

  @override
  String get err_serverError => 'صار مشكلة بالسيرفر';

  @override
  String get err_forbidden => 'هالرابط بدو صلاحية ما عندك، أو انتهت صلاحيته';

  @override
  String get err_notFound => 'هالملف ما عاد موجود';

  @override
  String get err_linkExpired => 'هالرابط انتهت صلاحيته';

  @override
  String get err_notMedia =>
      'هالرابط صفحة ويب وما لقينا فيها فيديو أو صوت ننزّله.';

  @override
  String get err_storageFull => 'ما في مساحة كفاية على جهازك';

  @override
  String get err_fileTooLarge => 'هالملف أكبر من اللي بيدعمه رف';

  @override
  String get err_writeFailed => 'ما قدرنا نحفظ الملف';

  @override
  String get err_unknown => 'صار شي غلط';

  @override
  String get act_noNetwork => 'رح يكمّل لحالو لما يرجع النت';

  @override
  String get act_timeout => 'جرّب بعد شوي';

  @override
  String get act_serverError => 'جرّب بعد شوي';

  @override
  String get act_forbidden => 'جيب رابط جديد وجرّب';

  @override
  String get act_notFound => 'احذفه من القائمة';

  @override
  String get act_linkExpired => 'شارك الرابط مرة تانية';

  @override
  String get act_notMedia => 'احذفه من القائمة';

  @override
  String get act_storageFull => 'فضّي مساحة وجرّب';

  @override
  String get act_fileTooLarge => 'احذفه من القائمة';

  @override
  String get act_writeFailed => 'جرّب مرة تانية';

  @override
  String get act_unknown => 'جرّب مرة تانية، أو انسخ التفاصيل';

  @override
  String get probing => 'عم نتأكد من الرابط…';

  @override
  String get probingSlow => 'عم ياخد وقت…';

  @override
  String get formatVideo => 'فيديو';

  @override
  String get formatAudio => 'صوت';

  @override
  String get sizeUnknown => 'الحجم مو معروف';

  @override
  String parts(String n) {
    return 'الأجزاء: $n';
  }

  @override
  String get partsHelper =>
      'أجزاء أكتر = أسرع غالباً، بس بعض المواقع بتبطّئ أو بترفض إذا كترت';

  @override
  String get singlePart => 'جزء واحد';

  @override
  String get singlePartSmall => 'جزء واحد · الملف صغير';

  @override
  String get singlePartNoRanges => 'هالسيرفر ما بيسمح بالتقسيم';

  @override
  String get alreadyHave => 'هالملف عندك من قبل';

  @override
  String get open => 'افتح';

  @override
  String get downloadAgain => 'نزّل مرة تانية';

  @override
  String get alreadyDownloading => 'عم يتنزّل أصلاً';

  @override
  String meteredConfirm(String size) {
    return 'نزّل على بيانات الجوال ($size)';
  }

  @override
  String get waitForWifi => 'استنّى الـ Wi-Fi';

  @override
  String get added => 'انضاف لرف';

  @override
  String get addedOffline => 'انضاف. رح يبلّش لما يرجع النت';

  @override
  String get editName => 'عدّل الاسم';

  @override
  String get libraryEmptyTitle => 'مكتبتك فاضية';

  @override
  String get libraryEmptyBody => 'اللي بتنزّله بيظهر هون';

  @override
  String get libraryEmptyAction => 'نزّل أول ملف';

  @override
  String libraryTotals(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملف',
      many: '$count ملفاً',
      few: '$count ملفات',
      two: 'ملفين',
      one: 'ملف واحد',
      zero: 'ما في ملفات',
    );
    return '$_temp0 · $size';
  }

  @override
  String noResults(String q) {
    return 'ما في نتيجة لـ «$q»';
  }

  @override
  String get clearSearch => 'امسح البحث';

  @override
  String get searchAll => 'ابحث بالكل';

  @override
  String get noVideos => 'ما في فيديوهات لسا';

  @override
  String get noAudio => 'ما في ملفات صوت لسا';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterVideo => 'فيديو';

  @override
  String get filterAudio => 'صوت';

  @override
  String get search => 'بحث';

  @override
  String get searchHint => 'دوّر بمكتبتك';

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
    return '$count محددة';
  }

  @override
  String get fileMissing => 'الملف مو موجود';

  @override
  String get play => 'شغّل';

  @override
  String get playAsAudio => 'شغّل كصوت';

  @override
  String get openWith => 'افتح بتطبيق تاني';

  @override
  String get share => 'مشاركة';

  @override
  String get showInFolder => 'افتح المجلد';

  @override
  String get rename => 'إعادة تسمية';

  @override
  String get delete => 'حذف';

  @override
  String moreFor(String name) {
    return 'خيارات أكتر لـ $name';
  }

  @override
  String get renameTitle => 'غيّر الاسم';

  @override
  String get nameEmpty => 'الاسم فاضي';

  @override
  String get renameFailed => 'ما قدرنا نغيّر الاسم';

  @override
  String get nameExists => 'في ملف بنفس الاسم';

  @override
  String get save => 'احفظ';

  @override
  String deleteTitle(String name) {
    return 'تحذف $name؟';
  }

  @override
  String get deleteAlsoFile => 'احذف الملف من جهازي كمان';

  @override
  String get deleteFailed => 'ما قدرنا نحذف';

  @override
  String get noPlayer => 'ما في تطبيق بيشغّل هالملف';

  @override
  String get settingsDownloads => 'التنزيل';

  @override
  String get settingsNetwork => 'التنزيل على';

  @override
  String get netAny => 'أي شبكة';

  @override
  String get netWifi => 'الـ Wi-Fi بس';

  @override
  String get netUnmetered => 'مو على اتصال محدود';

  @override
  String get settingsAskLarge =>
      'اسألني قبل تنزيل أكبر من ٢٠٠ م.ب على بيانات الجوال';

  @override
  String get settingsConcurrent => 'التنزيلات بنفس الوقت';

  @override
  String get settingsParts => 'أجزاء التنزيل';

  @override
  String get settingsFormat => 'الصيغة الافتراضية لروابط الفيديو';

  @override
  String get formatAsk => 'اسألني كل مرة';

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
  String get settingsAbout => 'حول رف';

  @override
  String get aboutPrivacy =>
      'رفّ ما بيعمل أي اتصال بالإنترنت غير التنزيلات اللي بتبلّشها أنت، وفحص تحديث محرّك المواقع كل كم يوم.';

  @override
  String aboutVersion(String v) {
    return 'النسخة $v';
  }

  @override
  String get licenses => 'تراخيص المصادر المفتوحة';

  @override
  String get notifBanner =>
      'الإشعارات مسكّرة، فما رح يبيّن تقدّم التنزيل برا التطبيق';

  @override
  String get closeTitle => 'في تنزيلات شغّالة';

  @override
  String get closeBody => 'إذا طلعت رح يوقفوا ويكملوا لما ترجع تفتح رف.';

  @override
  String get closeMinimize => 'خلّيه بالتراي';

  @override
  String get closeQuit => 'اطلع ووقّفهم';

  @override
  String get rememberChoice => 'تذكّر اختياري';

  @override
  String get dropHere => 'افلت الرابط لتنزّله';

  @override
  String get selectToSee => 'اختار ملف لتشوف تفاصيله';

  @override
  String get nowPlaying => 'عم يشتغل';

  @override
  String get playerSpeed => 'السرعة';

  @override
  String get sleepTimer => 'مؤقت النوم';

  @override
  String get sleepOff => 'طافي';

  @override
  String sleepMinutes(String n) {
    return '$n د';
  }

  @override
  String get sleepEndOfTrack => 'آخر المقطع';

  @override
  String get previous => 'السابق';

  @override
  String get next => 'التالي';

  @override
  String get seekBack => 'رجوع ١٠ ثواني';

  @override
  String get seekForward => 'قدّام ٣٠ ثانية';

  @override
  String get playPause => 'شغّل أو وقّف';

  @override
  String get n_active => 'التنزيلات الجارية';

  @override
  String get n_done => 'التنزيلات الخالصة';

  @override
  String get n_failed => 'التنزيلات الفاشلة';

  @override
  String n_downloading(String count) {
    return 'عم يتنزّل $count ملفات';
  }

  @override
  String get n_completedTitle => 'خلص التنزيل';

  @override
  String get n_failedTitle => 'فشل التنزيل';

  @override
  String get n_allPaused => 'التنزيلات متوقفة';

  @override
  String get today => 'اليوم';

  @override
  String get yesterday => 'مبارح';

  @override
  String daysAgo(String n) {
    return 'من $n أيام';
  }

  @override
  String get lockTitle => 'رفّ مقفول';

  @override
  String get lockBody => 'التنزيلات عم تكمّل بالخلفية. افتح لتشوف مكتبتك.';

  @override
  String get unlock => 'افتح';

  @override
  String get lockReason => 'افتح رفّ؟';

  @override
  String get settingsLock => 'قفل بالبصمة';

  @override
  String get settingsLockBody =>
      'بيحمي رفّ. ملفاتك بتضل ظاهرة بالاستوديو وتطبيقات الموسيقى.';

  @override
  String get lockUnavailable => 'لازم تفعّل قفل الشاشة على جهازك أول';

  @override
  String get settingsPrivacy => 'الخصوصية';

  @override
  String get settingsPlayback => 'التشغيل';

  @override
  String get settingsLockDesktop => 'قفل بـ Windows Hello';

  @override
  String get lockAfter => 'اقفل بعد';

  @override
  String get lockNow => 'فوراً';

  @override
  String get lockMinute => 'دقيقة';

  @override
  String get lockFive => '٥ د';

  @override
  String get unlockHello => 'افتح بـ Windows Hello';

  @override
  String get unlockFingerprint => 'افتح بالبصمة';

  @override
  String get settingsLockGroup => 'القفل';

  @override
  String get settingsQuickAdd => 'إضافة سريعة';

  @override
  String get settingsBubble => 'الفقاعة العائمة';

  @override
  String get settingsBubbleBody => 'زر صغير فوق التطبيقات. اضغطه لتنزّل رابط.';

  @override
  String get bubblePermission =>
      'اسمح لرفّ بـ«الظهور فوق التطبيقات»، وبعدين شغّل الفقاعة من جديد.';

  @override
  String get settingsTile => 'أضف للإعدادات السريعة';

  @override
  String get settingsTileBody => 'مربّع «نزّل رابط» بستارة الإشعارات.';

  @override
  String get videoFailed => 'ما فينا نشغّل هالفيديو هون.';

  @override
  String get seekForward10 => 'قدّام 10 ثواني';

  @override
  String get skip => 'تخطّي';

  @override
  String get onbStart => 'يلا نبلّش';

  @override
  String get onb1Title => 'رفّك الخاص للصوت والفيديو';

  @override
  String get onb1Body =>
      'رفّ بينزّل الصوت والفيديو من الروابط المباشرة وبيحفظهن بمكتبة وحدة، بلا إنترنت.';

  @override
  String get onb2Title => 'شارك الرابط لرفّ';

  @override
  String get onb2Body =>
      'من أي تطبيق، اضغط مشاركة واختار رفّ. أو الصق الرابط بالشاشة الرئيسية.';

  @override
  String get onb2TitleDesktop => 'الصق وصار عالرف';

  @override
  String get onb2BodyDesktop =>
      'انسخ الرابط من أي مكان، واضغط Ctrl+V برفّ. أو اضغط Ctrl+Alt+D من أي تطبيق.';

  @override
  String get onb3Title => 'زيد السرعة';

  @override
  String get onb3Body =>
      'شغّل الفقاعة العائمة أو ضيف مربّع الإعدادات السريعة. فيك تغيّر هاد بعدين من الإعدادات.';

  @override
  String get onb3BodyDesktop =>
      'خلّي رفّ بالتراي لما تسكّر النافذة، لتضل التنزيلات ماشية.';

  @override
  String get onb3KeepTray => 'خلّيه بالتراي لما سكّر';

  @override
  String get trayOpen => 'افتح رفّ';

  @override
  String get trayAddLink => 'نزّل رابط';

  @override
  String get trayQuit => 'اطلع من رفّ';

  @override
  String get err_siteFailed => 'ما قدرنا نجيب الفيديو من هالموقع.';

  @override
  String get act_siteFailed =>
      'يمكن يكون خاص أو محذوف. جرّب مرة تانية، أو حدّث محرّك المواقع من الإعدادات.';

  @override
  String get aboutDeveloperLabel => 'المطوّر';

  @override
  String get aboutFree =>
      'مشروع مجاني للجميع. بلا إعلانات، بلا حسابات، وبلا تتبّع.';

  @override
  String get siteAudioOnly => 'صوت بس';

  @override
  String get siteBestVideo => 'فيديو · أعلى جودة';

  @override
  String siteKbps(String n) {
    return '$n ك.ب/ث';
  }

  @override
  String get formatAudioOnly => 'صوت بس';

  @override
  String get siteEngine => 'التنزيل من المواقع';

  @override
  String get siteEngineBody =>
      'بيخلّي رفّ ينزّل من يوتيوب وفيسبوك وإنستغرام وتيك توك وغيرهن، وبيتحدّث لحالو كل يوم.';

  @override
  String get siteEngineUpdate => 'حدّث';

  @override
  String get siteEngineGet => 'نزّله';

  @override
  String get siteEngineUpdated => 'تحدّث محرّك المواقع';

  @override
  String get siteEngineUpToDate => 'محرّك المواقع محدّث';

  @override
  String get siteEngineFailed => 'ما قدرنا نحدّث. جرّب بعدين.';

  @override
  String get siteEngineMissing => 'مش منزّل';

  @override
  String siteEngineVersion(String v) {
    return 'النسخة $v';
  }

  @override
  String get siteUpdateRetry => 'حدّث محرّك المواقع وجرّب كمان مرة';

  @override
  String get siteEngineBroken => 'عم يعلّق';

  @override
  String get siteEngineChecking => 'عم نتأكّد…';

  @override
  String storageLine(String used, String free) {
    return 'رف $used · فاضي $free';
  }

  @override
  String storageUsed(String used) {
    return 'رف $used';
  }

  @override
  String get playingFrom => 'عم يشتغل من';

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
    return 'بيكمل بالخلفية وعشاشة القفل · رح يكمّل من $pos إذا سكّرته';
  }

  @override
  String get minimizePlayer => 'صغّر المشغّل';

  @override
  String positionOf(String pos, String dur) {
    return '$pos من $dur';
  }

  @override
  String downloadedWhen(String when) {
    return 'نزّلته $when';
  }

  @override
  String get continueAsAudio => 'كمّل كصوت';

  @override
  String get lockControls => 'قفل الشاشة';

  @override
  String get unlockControls => 'اضغط مطوّل لفتح القفل';

  @override
  String get rotate => 'تدوير';

  @override
  String get fillScreen => 'ملء الشاشة';

  @override
  String get fitScreen => 'حجم أصلي';

  @override
  String get volume => 'الصوت';

  @override
  String get brightness => 'السطوع';

  @override
  String seconds10(String sign) {
    return '$sign١٠ ث';
  }

  @override
  String get swipeToClose => 'اسحب لتسكّر';

  @override
  String get failedShort => 'فشل';

  @override
  String get navPlayer => 'المشغّل';

  @override
  String get seekPosition => 'موضع التشغيل';

  @override
  String get checkStep1 => 'عم نفتح الرابط…';

  @override
  String get checkStep2 => 'عم نقرا الصفحة…';

  @override
  String get checkStep3 => 'عم ندوّر عالجودات المتوفرة…';

  @override
  String get checkStep4 => 'قرّبنا، بعض المواقع بتاخد شوي…';

  @override
  String get checkTip1 => 'فيك تنزّل صوت بس من أي فيديو.';

  @override
  String get checkTip2 => 'شارك الرابط من أي تطبيق عَ رفّ وبينزل دغري.';

  @override
  String get checkTip3 => 'التنزيل بيكمّل لو سكّرت التطبيق.';

  @override
  String get checkTip4 => 'كل شي بينزل بيضل عندك بلا إنترنت.';

  @override
  String get reportGroup => 'تقرير المشاكل';

  @override
  String get reportNone =>
      'ما في مشاكل مسجّلة. إذا التطبيق وقف فجأة، بيتسجّل السبب هون.';

  @override
  String get reportFound =>
      'آخر مرة التطبيق وقف فيها، تسجّل السبب. انسخه وابعته للمطوّر.';

  @override
  String get reportCopy => 'انسخ التقرير';

  @override
  String get reportClear => 'امسح';

  @override
  String get settingsCatcher => 'رف بيلقط الرابط لحاله';

  @override
  String get settingsCatcherBody =>
      'اختياري. بيوتيوب وفيس وإنستا: اكبس مشاركة ثم «نسخ الرابط» وبيطلع رف والرابط جواته. بدو إذن «إمكانية الوصول».';

  @override
  String get settingsCatcherOn =>
      'شغّال. اكبس مشاركة ثم «نسخ الرابط» بأي تطبيق وبيطلع رف والرابط جواته.';

  @override
  String get settingsCatcherHow =>
      'اختار «لاقط الروابط لرفّ» وشغّله. إذا كان مقفول: معلومات التطبيق، النقاط الثلاث، «السماح بالإعدادات المقيّدة».';

  @override
  String get browserTitle => 'المتصفح';

  @override
  String get browserHint => 'اكتب عنوان موقع أو كلمة بحث';

  @override
  String get browserStartTitle => 'افتح الموقع وشغّل الفيديو';

  @override
  String get browserStartBody =>
      'أول ما يشتغل فيديو أو صوت، بيضوي زر التنزيل تحت وبتنزّله بكبسة.';

  @override
  String get browserFoundTitle => 'شو بدك تنزّل؟';

  @override
  String get browserPlaying => 'الشغّال هلق';

  @override
  String get browserVideo => 'فيديو';

  @override
  String get browserAudio => 'صوت';

  @override
  String get browserThisPage => 'هالصفحة';

  @override
  String get browserThisPageBody => 'رف بيدوّر فيها عالفيديو';

  @override
  String get browserOpenPlayer => 'افتح المشغّل لحاله';

  @override
  String get browserOpenPlayerBody =>
      'إذا ما انلقط الفيديو، افتحه هون وشغّله مرة تانية';

  @override
  String get browserNothing => 'لسا ما انلقط شي. شغّل الفيديو أول.';

  @override
  String get navBrowser => 'المتصفح';

  @override
  String get browserHero => 'وين بدك تروح؟';

  @override
  String get browserHeroBody => 'افتح أي موقع، شغّل الفيديو، ونزّله بكبسة.';

  @override
  String get browserQuick => 'مواقع سريعة';

  @override
  String get browserHowTitle => 'كيف بيشتغل؟';

  @override
  String get browserHowBody =>
      'أول ما يشتغل فيديو أو صوت بالصفحة، بيضوي زر التنزيل وبياخد الملف الشغّال نفسه.';

  @override
  String get browserPrivateTitle => 'تصفح خاص دايماً';

  @override
  String get browserPrivateBody =>
      'رف ما بيحفظ سجل. الصفحة وتسجيل الدخول بيضلوا لحد ما تسكّر التطبيق، وبعدها بينمسح كلشي.';

  @override
  String get browserPrivateShort =>
      'تصفح خاص: ما في سجل. كلشي بينمسح لما تسكّر التطبيق.';

  @override
  String get browserClearNow => 'امسح هلق';

  @override
  String get browserCleared => 'انمسح كلشي';

  @override
  String browserCaught(Object n) {
    return 'انلقط $n';
  }

  @override
  String browserPlayingNow(Object name) {
    return 'الشغّال هلق: $name';
  }

  @override
  String get browserDownload => 'نزّل';

  @override
  String get browserPickHint => 'علّم يلي بدك ياه.';

  @override
  String get browserSelectAll => 'اختار الكل';

  @override
  String get browserSelectNone => 'شيل الكل';

  @override
  String browserDownloadSelected(Object n) {
    return 'نزّل المحدد ($n)';
  }

  @override
  String get browserWholePage => 'هالصفحة كلها';

  @override
  String get browserMenuTitle => 'خيارات المتصفح';

  @override
  String get browserDesktop => 'وضع سطح المكتب';

  @override
  String get browserDesktopBody => 'للمواقع يلي ما بتعطي الفيديو عالموبايل';

  @override
  String get browserReload => 'تحديث الصفحة';

  @override
  String get browserCopyPage => 'نسخ رابط الصفحة';

  @override
  String get browserBack => 'رجوع';

  @override
  String get browserOptions => 'خيارات';

  @override
  String get browserDownloadVideo => 'نزّل الفيديو';

  @override
  String get browserDownloadAudio => 'نزّل الصوت';

  @override
  String get browserCopyLink => 'نسخ الرابط';

  @override
  String get browserOpenLink => 'افتح الرابط';

  @override
  String browserAdded(Object n) {
    return 'انضافوا $n للتنزيل';
  }

  @override
  String browserAddFailed(Object n) {
    return '$n ما زبطوا';
  }

  @override
  String get browserStream => 'بث';

  @override
  String get browserImage => 'صورة';

  @override
  String get browserLink => 'رابط';

  @override
  String get browserOpenInShelf => 'افتحها بمتصفح رف';

  @override
  String get browserGo => 'روح';

  @override
  String get greetMorning => 'صباح الخير';

  @override
  String get greetDay => 'نهارك سعيد';

  @override
  String get greetEvening => 'مسا الخير';

  @override
  String get sidebarCollapse => 'صغّر الشريط';

  @override
  String get sidebarExpand => 'كبّر الشريط';

  @override
  String get developerName => 'المهندس محمد نور الديب';

  @override
  String get sidebarAddLink => 'نزّل رابط';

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
  String get noFiles => 'ما في صور أو ملفات لسا';

  @override
  String get browserDownloadImage => 'نزّل الصورة';

  @override
  String get browserDownloadFile => 'نزّل الملف';

  @override
  String get storageTitle => 'رفّك';

  @override
  String storageSummary(Object audio, Object count, Object video) {
    return '$count ملف · $video فيديو · $audio صوت';
  }

  @override
  String storageFree(Object free) {
    return '$free فاضيين';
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
  String get settingsMore => 'أكتر';

  @override
  String get developerInitial => 'م';

  @override
  String get settingsTheme => 'السمة';

  @override
  String get convertToAudio => 'حوّل لصوت (نسخة جديدة)';

  @override
  String get convertingToAudio => 'عم نطلّع الصوت من الفيديو…';

  @override
  String get convertDone => 'صارت نسخة الصوت بالمكتبة';

  @override
  String get convertFailed => 'ما قدرنا نطلّع الصوت من هالفيديو';

  @override
  String audioCopyTitle(Object title) {
    return '$title (صوت)';
  }

  @override
  String get saveFolderDefault => 'الافتراضي (مرتّب)';

  @override
  String get saveFolderDefaultBody =>
      'الفيديو بمجلد الأفلام والصوت بمجلد الموسيقى، كل واحد بمجلد Shelf';

  @override
  String get saveFolderCustom => 'مجلد من اختيارك';

  @override
  String get saveFolderCustomDesktop =>
      'اختار أي مجلد على الجهاز، وإذا مو موجود منعملو';

  @override
  String get saveFolderCustomAndroid =>
      'اكتب اسم المجلد، بينعمل جوّا Download إذا مو موجود';

  @override
  String get saveFolderChoose => 'اختار هالمجلد';

  @override
  String get saveFolderChange => 'غيّر';

  @override
  String get saveFolderName => 'اسم المجلد';

  @override
  String get saveFolderCantWrite => 'ما فينا نكتب بهالمجلد، اختار غيرو';

  @override
  String get saveFolderPerPlatform => 'مجلد لكل منصة';

  @override
  String get saveFolderPerPlatformBody =>
      'يوتيوب لحال وإنستغرام لحال، والفيديو والصوت كل واحد بمكانو';

  @override
  String get saveFolderNote =>
      'التغيير بيمشي عالتنزيلات الجاية، والملفات القديمة بتضل مطرحها';

  @override
  String get browserSiteVideo => 'فيديو هالصفحة جاهز للتنزيل';

  @override
  String browserTabs(Object n) {
    return 'التبويبات ($n)';
  }

  @override
  String get browserNewTab => 'تبويب جديد';

  @override
  String get browserCloseTab => 'سكّر التبويب';

  @override
  String get browserStartPage => 'الصفحة الرئيسية';

  @override
  String get browserGoHome => 'رجوع للرئيسية';

  @override
  String get siteEngineInstalling => 'عم ينزل لحالو…';

  @override
  String siteEngineLastCheck(Object when) {
    return 'آخر تحديث تلقائي: $when';
  }

  @override
  String get siteRetry => 'جرّب مرة تانية';

  @override
  String get tourSkip => 'تخطّي';

  @override
  String get tourBack => 'رجوع';

  @override
  String get tourNext => 'التالي';

  @override
  String get tourDone => 'يلا نبلّش';

  @override
  String get tourHomeHiTitle => 'أهلا فيك برفّ';

  @override
  String get tourHomeHiBody =>
      'هون بتحفظ الفيديوهات والأغاني والصور والملفات، وبتضل عندك حتى بلا نت. خلّيني فرجيك بسرعة.';

  @override
  String get tourHomeAddTitle => 'حط الرابط هون';

  @override
  String get tourHomeAddBody =>
      'الصق أي رابط من يوتيوب أو إنستغرام أو تيك توك أو غيرهن واكبس نزّل. بتختار الجودة، أو صوت بس.';

  @override
  String get tourHomeShareTitle => 'أو شاركو لرفّ';

  @override
  String get tourHomeShareBody =>
      'من أي تطبيق اكبس «مشاركة» واختار رفّ، وبيبلّش التنزيل وإنت مطرحك.';

  @override
  String get tourHomeKeysTitle => 'من أي مكان';

  @override
  String get tourHomeKeysBody =>
      'Ctrl+N بيفتح «نزّل رابط» فورًا، ورفّ بيلقط الرابط إذا كان منسوخ.';

  @override
  String get tourHomeBrowserTitle => 'تصفّح ونزّل';

  @override
  String get tourHomeBrowserBody =>
      'افتح أي موقع جوّا رفّ. أي فيديو بيشتغل بيطلعلك زر تنزيل تحت.';

  @override
  String get tourHomeLibraryTitle => 'مكتبتك';

  @override
  String get tourHomeLibraryBody =>
      'كل شي نزّلتو هون، مرتّب فيديو وصوت وملفات، وبيشتغل بمشغّل رفّ حتى والشاشة مسكّرة.';

  @override
  String get tourHomeSettingsTitle => 'على ذوقك';

  @override
  String get tourHomeSettingsBody =>
      'من الإعدادات بتختار مكان الحفظ والمظهر واللغة وقفل التطبيق.';

  @override
  String get tourLibFilterTitle => 'فلتر بكبسة';

  @override
  String get tourLibFilterBody => 'اختار فيديو أو صوت أو ملفات لتشوفهن لحال.';

  @override
  String get tourLibSearchTitle => 'دوّر';

  @override
  String get tourLibSearchBody => 'اكتب أي كلمة من الاسم وبيطلعلك فورًا.';

  @override
  String get tourLibSortTitle => 'رتّب';

  @override
  String get tourLibSortBody => 'حسب تاريخ الإضافة أو الاسم أو الحجم.';

  @override
  String get tourLibTouchTitle => 'كبسة وكبسة مطوّلة';

  @override
  String get tourLibTouchBody =>
      'كبسة بتشغّل الملف. زر الخيارات جنبو بيحوّل الفيديو لصوت، بيغيّر الاسم، بيشارك أو بيحذف. وكبسة مطوّلة بتحدّد أكتر من واحد.';

  @override
  String get tourWebAddressTitle => 'اكتب أو دوّر';

  @override
  String get tourWebAddressBody => 'حط رابط أو أي كلمة لتدوّر عليها.';

  @override
  String get tourWebQuickTitle => 'مواقعك بكبسة';

  @override
  String get tourWebQuickBody => 'يوتيوب وفيسبوك وإنستغرام وغيرهن جاهزين هون.';

  @override
  String get tourWebCatchTitle => 'شريط التنزيل';

  @override
  String get tourWebCatchBody =>
      'لما يشتغل فيديو أو تفتح فيديو يوتيوب، بيطلع شريط أخضر تحت. اكبسو واختار الجودة.';

  @override
  String get tourWebHoldTitle => 'صور وملفات';

  @override
  String get tourWebHoldBody =>
      'اكبس مطوّل على صورة أو رابط ملف (متل rar أو pdf) لتنزّلو.';

  @override
  String get tourWebHoldBodyDesk =>
      'كليك يمين على صورة أو رابط ملف (متل rar أو pdf) لتنزّلو.';

  @override
  String get tourWebTabsTitle => 'تابات ورجوع';

  @override
  String get tourWebTabsBody =>
      'افتح أكتر من صفحة من زر التابات فوق. ورجوع من أول صفحة بيرجّعك لهون.';

  @override
  String get tourWebPrivateTitle => 'خاص دايمًا';

  @override
  String get tourWebPrivateBody =>
      'ما في سجل، وكل شي بينمسح لما تسكّر التطبيق أو من «امسح هلق».';

  @override
  String get tourPlayerBgTitle => 'بيضل شغّال';

  @override
  String get tourPlayerBgBody =>
      'سكّر الشاشة أو روح لتطبيق تاني، والتحكّم من الإشعار وشاشة القفل.';

  @override
  String get tourPlayerChipsTitle => 'سرعة، تكرار، ونوم';

  @override
  String get tourPlayerChipsBody =>
      'تحت الأزرار: غيّر السرعة، كرّر الغنية، خلّط، أو وقّت ليوقف لحالو قبل ما تنام.';

  @override
  String get tourPlayerMiniTitle => 'صغّرو';

  @override
  String get tourPlayerMiniBody =>
      'اسحب لتحت ليصير مشغّل صغير تحت الشاشة وتكمّل بالتطبيق.';

  @override
  String get tourVideoSeekTitle => 'قدّم ورجّع';

  @override
  String get tourVideoSeekBody =>
      'كبستين عاليمين بتقدّم ١٠ ثواني، وكبستين عالشمال بترجّع. وكبسة وحدة بتبيّن الأزرار.';

  @override
  String get tourVideoSwipeTitle => 'إضاءة وصوت';

  @override
  String get tourVideoSwipeBody =>
      'اسحب لفوق أو لتحت: عالشمال للإضاءة، وعاليمين للصوت.';

  @override
  String get tourVideoAudioTitle => 'كمّل صوت بس';

  @override
  String get tourVideoAudioBody =>
      'زر السمّاعات بيكمّل الفيديو كصوت من نفس المطرح، وبيضل شغّال والشاشة مسكّرة.';

  @override
  String get tourVideoLockTitle => 'قفل الشاشة';

  @override
  String get tourVideoLockBody =>
      'زر القفل بيمنع اللمس بالغلط، وكبسة مطوّلة عليه بتفكّو.';

  @override
  String get tourReset => 'اعرض الشرح من جديد';

  @override
  String get tourResetBody => 'كل واجهة بتشرح حالها مرة تانية أول ما تفتحها.';

  @override
  String get tourResetDone => 'رح ينعرض الشرح بكل واجهة من جديد';

  @override
  String get navListen => 'استمع';

  @override
  String get listenSub => 'من يوتيوب بلا ما تنزّل، وبيكمل والشاشة مطفية';

  @override
  String get listenSubShort => 'من يوتيوب بلا ما تنزّل';

  @override
  String get listenHint => 'دوّر عأغنية أو حط رابط';

  @override
  String get listenClear => 'امسح';

  @override
  String get listenRecent => 'سمعتهن مؤخراً';

  @override
  String get listenClearRecent => 'امسح';

  @override
  String get listenBgTitle => 'بيكمل بالخلفية';

  @override
  String get listenBgBody =>
      'طفّي الشاشة أو افتح تطبيق تاني، وتحكّم من الإشعار وشاشة القفل';

  @override
  String get listenSaveTitle => 'عجبتك؟ احفظها';

  @override
  String get listenSaveBody => 'بكبسة وحدة بتنزل عالمكتبة لتسمعها بلا إنترنت';

  @override
  String get listenSongs => 'أغاني';

  @override
  String get listenPodcasts => 'بودكاست';

  @override
  String get listenLong => 'طويلة +٢٠ د';

  @override
  String get listenPreparing => 'عم يجهز الصوت…';

  @override
  String get listenPlaying => 'عم يشتغل';

  @override
  String get listenPaused => 'موقّف';

  @override
  String get listenSave => 'احفظها بالمكتبة';

  @override
  String get listenSaving => 'عم نجهّزها للتنزيل…';

  @override
  String get listenSaved => 'انضافت للتنزيلات، وبتلاقيها بالمكتبة لما تخلص';

  @override
  String get listenSaveFailed => 'ما قدرنا نحفظها هلق، جرّب بعدين';

  @override
  String listenTo(Object title) {
    return 'استمع لـ $title';
  }

  @override
  String get listenNoResults => 'ما لقينا شي';

  @override
  String get listenNoResultsBody => 'جرّب كلمات تانية أو شيل الفلاتر.';

  @override
  String get listenSearchFailed => 'ما قدرنا ندوّر هلق';

  @override
  String get listenOffline => 'ما في إنترنت';

  @override
  String get listenOfflineBody =>
      'الاستماع بالبث بدو إنترنت. يلي حفظته بالمكتبة بيشتغل عادي.';

  @override
  String get openLibrary => 'افتح المكتبة';

  @override
  String get listenStreamFailed =>
      'ما قدرنا نشغّل هالصوت. جرّب كمان مرة أو احفظو بالمكتبة.';

  @override
  String get listenPaneEmpty => 'اختار شي لتسمعو، وبيبيّن هون';

  @override
  String get fromListen => 'استمع · بث من يوتيوب';

  @override
  String get streamFromYoutube => 'بث من يوتيوب';

  @override
  String get tourListenSearchTitle => 'دوّر أو الصق';

  @override
  String get tourListenSearchBody =>
      'اكتب اسم أغنية أو بودكاست، أو الصق رابط يوتيوب، وبيشتغل بلا تنزيل.';

  @override
  String get tourListenBgTitle => 'والشاشة مطفية';

  @override
  String get tourListenBgBody =>
      'الصوت بيكمل بالخلفية، والتحكّم من الإشعار وشاشة القفل.';

  @override
  String get tourListenSaveTitle => 'احفظ يلي بيعجبك';

  @override
  String get tourListenSaveBody =>
      'زر التنزيل جنب كل نتيجة أو بالمشغّل بيحفظها بالمكتبة لتسمعها بلا نت.';

  @override
  String get listenModeLabel => 'شو بدك تشغّل';

  @override
  String get listenModeAudio => 'صوت';

  @override
  String get listenModeVideo => 'فيديو';

  @override
  String get listenSaveVideo => 'احفظها بالمكتبة · MP4';

  @override
  String get listenSaveAudio => 'احفظها بالمكتبة · MP3';

  @override
  String get listenVideoPreparing => 'عم يجهز الفيديو…';

  @override
  String get listenVideoFailed => 'ما قدرنا نجيب الفيديو هلق. الصوت لسا شغّال.';

  @override
  String get listenAlreadySaved => 'هي محفوظة بالمكتبة من قبل';

  @override
  String get listenSavingShort => 'عم نحفظها…';

  @override
  String get listenSavedShort => 'انحفظت · بالتنزيلات';

  @override
  String get listenUpNext => 'التالي';

  @override
  String get listenAutoplay => 'تشغيل تلقائي';

  @override
  String get listenUpNextEmpty => 'عم نجيب اقتراحات من يوتيوب…';

  @override
  String get err_botCheck => 'يوتيوب طلب يتأكد إنك مو روبوت.';

  @override
  String get act_botCheck =>
      'هاد غالباً بيصير إذا الـ VPN شغّال. طفّيه، أو استثني رف منو، وجرّب كمان مرة. وإذا ضلّ، حط ملف كوكيز يوتيوب من الإعدادات.';

  @override
  String get ytCookies => 'كوكيز يوتيوب';

  @override
  String get ytCookiesBody =>
      'إذا يوتيوب طلب تأكيد إنك مو روبوت، اختار ملف cookies.txt من متصفحك.';

  @override
  String get ytCookiesOn => 'مفعّلة: yt-dlp عم يستعمل حسابك على يوتيوب.';

  @override
  String get ytCookiesClear => 'امسح';

  @override
  String get ytCookiesBad => 'هالملف ما فيه كوكيز يوتيوب.';

  @override
  String get dupTitle => 'هالملف نزّلتو من قبل';

  @override
  String dupBody(String title) {
    return '«$title» موجود بمكتبتك. بدك تفتحو، ولا تنزّلو مرة تانية؟';
  }

  @override
  String get dupReplace => 'استبدل القديم';

  @override
  String get dupKeepBoth => 'نزّل نسخة تانية';

  @override
  String get linkCopied => 'انتسخ الرابط';

  @override
  String get clearText => 'امسح';

  @override
  String get vpnTip =>
      'ملاحظة: إذا عندك VPN شغّال، يوتيوب ممكن يرفض التنزيل. إذا صار هيك طفّيه أو استثني رف منو.';
}

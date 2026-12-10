// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class SEn extends S {
  SEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Shelf';

  @override
  String get navHome => 'Home';

  @override
  String get navLibrary => 'Library';

  @override
  String get navSettings => 'Settings';

  @override
  String get navAdd => 'Download';

  @override
  String get heroLine => 'What do you want to download today?';

  @override
  String get linkHint => 'Paste the link here…';

  @override
  String get linkHintDesktop => 'Paste the link here…';

  @override
  String get paste => 'Paste';

  @override
  String get download => 'Download';

  @override
  String get notALink => 'This isn\'t a link';

  @override
  String get noLinkShared => 'No link in what you shared';

  @override
  String get clipboardOffer => 'You copied a link. Download it?';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get sectionDownloading => 'Downloading';

  @override
  String get sectionRecent => 'Recently on the shelf';

  @override
  String get seeAll => 'See all';

  @override
  String get emptyHomeShare => 'Share a link from any app and choose Shelf';

  @override
  String get emptyHomeCopy =>
      'Or copy the link and Shelf will offer to download it';

  @override
  String get emptyHomeDesktop => 'Paste with Ctrl+V anywhere in the window';

  @override
  String statusLine(int count, String speed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloads',
      one: '1 download',
      zero: 'Nothing downloading',
    );
    return '$_temp0 · $speed';
  }

  @override
  String get statusIdle => 'Everything is saved on your device';

  @override
  String progressOf(String done, String total) {
    return '$done of $total';
  }

  @override
  String remaining(String time) {
    return '$time left';
  }

  @override
  String get waitingWifi => 'Waiting for Wi-Fi';

  @override
  String get waitingNetwork => 'Waiting for the internet';

  @override
  String get queued => 'Waiting its turn';

  @override
  String get paused => 'Paused';

  @override
  String retrying(String n, String time) {
    return 'Retrying $n/3 in $time';
  }

  @override
  String get restartedNote =>
      'The server didn\'t allow resuming, so it restarted';

  @override
  String get cantResume => 'Can\'t resume';

  @override
  String serverLimited(String n) {
    return 'The server allowed only $n parts';
  }

  @override
  String pauseItem(String name) {
    return 'Pause $name';
  }

  @override
  String resumeItem(String name) {
    return 'Resume $name';
  }

  @override
  String retryItem(String name) {
    return 'Retry $name';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get moveToTop => 'Move to top';

  @override
  String get copyLink => 'Copy link';

  @override
  String get copied => 'Copied';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get pauseAll => 'Pause all';

  @override
  String get resumeAll => 'Resume all';

  @override
  String get retry => 'Try again';

  @override
  String get remove => 'Remove';

  @override
  String get undo => 'Undo';

  @override
  String get removed => 'Removed';

  @override
  String get ok => 'OK';

  @override
  String get close => 'Close';

  @override
  String get technicalDetails => 'Technical details';

  @override
  String get copy => 'Copy';

  @override
  String get detailHost => 'Source';

  @override
  String get detailFormat => 'Format';

  @override
  String get detailResumable => 'Resumable';

  @override
  String get detailRetries => 'Retries';

  @override
  String get detailParts => 'Parts';

  @override
  String get detailSize => 'Size';

  @override
  String get detailDate => 'Added';

  @override
  String get detailLink => 'Link';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get insecure => 'Not secure (HTTP)';

  @override
  String partsDone(String total, String done) {
    return '$total parts, $done finished';
  }

  @override
  String get partsPausedHint =>
      'Pause the download to change the number of parts';

  @override
  String get speedLabel => 'Speed';

  @override
  String get err_noNetwork => 'You\'re offline';

  @override
  String get err_timeout => 'The server isn\'t responding';

  @override
  String get err_serverError => 'The server had a problem';

  @override
  String get err_forbidden =>
      'This link needs access you don\'t have, or it expired';

  @override
  String get err_notFound => 'This file is no longer there';

  @override
  String get err_linkExpired => 'This link has expired';

  @override
  String get err_notMedia =>
      'This link is a web page with no audio or video we can download.';

  @override
  String get err_storageFull => 'Not enough space on your device';

  @override
  String get err_fileTooLarge => 'This file is larger than Shelf supports';

  @override
  String get err_writeFailed => 'Couldn\'t save the file';

  @override
  String get err_unknown => 'Something went wrong';

  @override
  String get act_noNetwork => 'It will continue when you\'re back online';

  @override
  String get act_timeout => 'Try again in a bit';

  @override
  String get act_serverError => 'Try again in a bit';

  @override
  String get act_forbidden => 'Get a fresh link, then try again';

  @override
  String get act_notFound => 'Remove it from the list';

  @override
  String get act_linkExpired => 'Share the link again';

  @override
  String get act_notMedia => 'Remove it from the list';

  @override
  String get act_storageFull => 'Free up space, then try again';

  @override
  String get act_fileTooLarge => 'Remove it from the list';

  @override
  String get act_writeFailed => 'Try again';

  @override
  String get act_unknown => 'Try again, or copy the details';

  @override
  String get probing => 'Checking the link…';

  @override
  String get probingSlow => 'Taking a while…';

  @override
  String get formatVideo => 'Video';

  @override
  String get formatAudio => 'Audio';

  @override
  String get sizeUnknown => 'Size unknown';

  @override
  String parts(String n) {
    return 'Parts: $n';
  }

  @override
  String get partsHelper =>
      'More parts is usually faster, but some sites slow down or refuse if there are too many';

  @override
  String get singlePart => 'One part';

  @override
  String get singlePartSmall => 'One part · small file';

  @override
  String get singlePartNoRanges =>
      'This server only allows a single connection';

  @override
  String get alreadyHave => 'You already have this';

  @override
  String get open => 'Open';

  @override
  String get downloadAgain => 'Download again';

  @override
  String get alreadyDownloading => 'Already downloading';

  @override
  String meteredConfirm(String size) {
    return 'Download on mobile data ($size)';
  }

  @override
  String get waitForWifi => 'Wait for Wi-Fi';

  @override
  String get added => 'Added to Shelf';

  @override
  String get addedOffline => 'Added. It will start when you\'re online';

  @override
  String get editName => 'Edit name';

  @override
  String get libraryEmptyTitle => 'Your library is empty';

  @override
  String get libraryEmptyBody => 'What you download shows up here';

  @override
  String get libraryEmptyAction => 'Download your first file';

  @override
  String libraryTotals(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0 · $size';
  }

  @override
  String noResults(String q) {
    return 'No results for “$q”';
  }

  @override
  String get clearSearch => 'Clear search';

  @override
  String get searchAll => 'Search everything';

  @override
  String get noVideos => 'No videos yet';

  @override
  String get noAudio => 'No audio files yet';

  @override
  String get filterAll => 'All';

  @override
  String get filterVideo => 'Video';

  @override
  String get filterAudio => 'Audio';

  @override
  String get search => 'Search';

  @override
  String get searchHint => 'Search your library';

  @override
  String get sort => 'Sort';

  @override
  String get sortDate => 'Date added';

  @override
  String get sortName => 'Name';

  @override
  String get sortSize => 'Size';

  @override
  String get sortDuration => 'Duration';

  @override
  String selectedCount(String count) {
    return '$count selected';
  }

  @override
  String get fileMissing => 'File missing';

  @override
  String get play => 'Play';

  @override
  String get playAsAudio => 'Play as audio';

  @override
  String get openWith => 'Open in another app';

  @override
  String get share => 'Share';

  @override
  String get showInFolder => 'Show in folder';

  @override
  String get rename => 'Rename';

  @override
  String get delete => 'Delete';

  @override
  String moreFor(String name) {
    return 'More options for $name';
  }

  @override
  String get renameTitle => 'Rename';

  @override
  String get nameEmpty => 'The name is empty';

  @override
  String get renameFailed => 'Couldn\'t rename it';

  @override
  String get nameExists => 'A file with this name already exists';

  @override
  String get save => 'Save';

  @override
  String deleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get deleteAlsoFile => 'Also delete the file from my device';

  @override
  String get deleteFailed => 'Couldn\'t delete it';

  @override
  String get noPlayer => 'No app on your device can play this file';

  @override
  String get settingsDownloads => 'Downloads';

  @override
  String get settingsNetwork => 'Download over';

  @override
  String get netAny => 'Any network';

  @override
  String get netWifi => 'Wi-Fi only';

  @override
  String get netUnmetered => 'Not on metered connections';

  @override
  String get settingsAskLarge =>
      'Ask before downloads over 200 MB on mobile data';

  @override
  String get settingsConcurrent => 'Simultaneous downloads';

  @override
  String get settingsParts => 'Download parts';

  @override
  String get settingsFormat => 'Default format for video links';

  @override
  String get formatAsk => 'Ask every time';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get themeSystem => 'Device';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get langSystem => 'Device';

  @override
  String get settingsAbout => 'About Shelf';

  @override
  String get aboutPrivacy =>
      'Shelf makes no network requests except the downloads you start and a check for site engine updates every few days.';

  @override
  String aboutVersion(String v) {
    return 'Version $v';
  }

  @override
  String get licenses => 'Open-source licences';

  @override
  String get notifBanner =>
      'Notifications are off, so download progress won\'t show outside the app';

  @override
  String get closeTitle => 'Downloads in progress';

  @override
  String get closeBody =>
      'If you quit, they\'ll pause and continue when you open Shelf again.';

  @override
  String get closeMinimize => 'Keep in tray';

  @override
  String get closeQuit => 'Quit and pause them';

  @override
  String get rememberChoice => 'Remember my choice';

  @override
  String get dropHere => 'Drop the link to download it';

  @override
  String get selectToSee => 'Select a file to see its details';

  @override
  String get nowPlaying => 'Now playing';

  @override
  String get playerSpeed => 'Speed';

  @override
  String get sleepTimer => 'Sleep timer';

  @override
  String get sleepOff => 'Off';

  @override
  String sleepMinutes(String n) {
    return '$n min';
  }

  @override
  String get sleepEndOfTrack => 'End of track';

  @override
  String get previous => 'Previous';

  @override
  String get next => 'Next';

  @override
  String get seekBack => 'Back 10 seconds';

  @override
  String get seekForward => 'Forward 30 seconds';

  @override
  String get playPause => 'Play or pause';

  @override
  String get n_active => 'Downloads in progress';

  @override
  String get n_done => 'Finished downloads';

  @override
  String get n_failed => 'Failed downloads';

  @override
  String n_downloading(String count) {
    return 'Downloading $count files';
  }

  @override
  String get n_completedTitle => 'Downloaded';

  @override
  String get n_failedTitle => 'Download failed';

  @override
  String get n_allPaused => 'Downloads paused';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String daysAgo(String n) {
    return '$n days ago';
  }

  @override
  String get lockTitle => 'Shelf is locked';

  @override
  String get lockBody =>
      'Downloads keep going in the background. Unlock to see your library.';

  @override
  String get unlock => 'Unlock';

  @override
  String get lockReason => 'Unlock Shelf?';

  @override
  String get settingsLock => 'Lock with fingerprint';

  @override
  String get settingsLockBody =>
      'Protects Shelf. Your files still show in the gallery and music apps.';

  @override
  String get lockUnavailable => 'Set up a screen lock on your device first';

  @override
  String get settingsPrivacy => 'Privacy';

  @override
  String get settingsPlayback => 'Playback';

  @override
  String get settingsLockDesktop => 'Lock with Windows Hello';

  @override
  String get lockAfter => 'Lock after';

  @override
  String get lockNow => 'Immediately';

  @override
  String get lockMinute => '1 min';

  @override
  String get lockFive => '5 min';

  @override
  String get unlockHello => 'Unlock with Windows Hello';

  @override
  String get unlockFingerprint => 'Unlock with fingerprint';

  @override
  String get settingsLockGroup => 'Lock';

  @override
  String get settingsQuickAdd => 'Quick add';

  @override
  String get settingsBubble => 'Floating bubble';

  @override
  String get settingsBubbleBody =>
      'A small button over other apps. Tap it to download a link.';

  @override
  String get bubblePermission =>
      'Allow \"Display over other apps\" for Shelf, then turn the bubble on again.';

  @override
  String get settingsTile => 'Add to Quick Settings';

  @override
  String get settingsTileBody =>
      'A \"Download a link\" tile in the notification shade.';

  @override
  String get videoFailed => 'This video can\'t be played here.';

  @override
  String get seekForward10 => 'Forward 10 seconds';

  @override
  String get skip => 'Skip';

  @override
  String get onbStart => 'Start';

  @override
  String get onb1Title => 'Your own media shelf';

  @override
  String get onb1Body =>
      'Shelf downloads audio and video from direct links and keeps them in one library, offline.';

  @override
  String get onb2Title => 'Share a link to Shelf';

  @override
  String get onb2Body =>
      'In any app, tap Share and pick Shelf. Or paste the link on the home screen.';

  @override
  String get onb2TitleDesktop => 'Paste and it\'s on the shelf';

  @override
  String get onb2BodyDesktop =>
      'Copy a link anywhere, then press Ctrl+V in Shelf. Or press Ctrl+Alt+D from any app.';

  @override
  String get onb3Title => 'Add even faster';

  @override
  String get onb3Body =>
      'Turn on the floating bubble or add the Quick Settings tile. You can change this later in Settings.';

  @override
  String get onb3BodyDesktop =>
      'Keep Shelf in the tray when you close the window, so downloads keep going.';

  @override
  String get onb3KeepTray => 'Keep in tray when closed';

  @override
  String get trayOpen => 'Open Shelf';

  @override
  String get trayAddLink => 'Download a link';

  @override
  String get trayQuit => 'Quit Shelf';

  @override
  String get err_siteFailed => 'We couldn\'t get the video from this site.';

  @override
  String get act_siteFailed =>
      'It may be private or removed. Try again, or update the site engine in Settings.';

  @override
  String get aboutDeveloperLabel => 'Developer';

  @override
  String get aboutFree =>
      'A free project for everyone. No ads, no accounts, no tracking.';

  @override
  String get siteAudioOnly => 'Audio only';

  @override
  String get siteBestVideo => 'Video · best quality';

  @override
  String siteKbps(String n) {
    return '$n kbps';
  }

  @override
  String get formatAudioOnly => 'Audio only';

  @override
  String get siteEngine => 'Site downloads';

  @override
  String get siteEngineBody =>
      'Lets Shelf download from YouTube, Facebook, Instagram, TikTok and more. Update it if a site stops working.';

  @override
  String get siteEngineUpdate => 'Update';

  @override
  String get siteEngineGet => 'Download';

  @override
  String get siteEngineUpdated => 'Site engine updated';

  @override
  String get siteEngineUpToDate => 'Site engine is up to date';

  @override
  String get siteEngineFailed => 'Couldn\'t update. Try again later.';

  @override
  String get siteEngineMissing => 'Not installed';

  @override
  String siteEngineVersion(String v) {
    return 'Version $v';
  }

  @override
  String get siteUpdateRetry => 'Update site engine and try again';

  @override
  String get siteEngineBroken => 'Not working';

  @override
  String get siteEngineChecking => 'Checking…';

  @override
  String storageLine(String used, String free) {
    return 'Shelf $used · $free free';
  }

  @override
  String storageUsed(String used) {
    return 'Shelf $used';
  }

  @override
  String get playingFrom => 'Playing from';

  @override
  String get fromLibraryAudio => 'Library · Audio';

  @override
  String get fromLibraryVideo => 'Library · Video as audio';

  @override
  String get repeatOne => 'Repeat';

  @override
  String get shuffle => 'Shuffle';

  @override
  String sleepShort(String time) {
    return 'Sleep $time';
  }

  @override
  String playerFootnote(String pos) {
    return 'Keeps playing in the background and on the lock screen · resumes from $pos if you close it';
  }

  @override
  String get minimizePlayer => 'Minimize player';

  @override
  String positionOf(String pos, String dur) {
    return '$pos of $dur';
  }

  @override
  String downloadedWhen(String when) {
    return 'Downloaded $when';
  }

  @override
  String get continueAsAudio => 'Continue as audio';

  @override
  String get lockControls => 'Lock screen';

  @override
  String get unlockControls => 'Long-press to unlock';

  @override
  String get rotate => 'Rotate';

  @override
  String get fillScreen => 'Fill screen';

  @override
  String get fitScreen => 'Fit screen';

  @override
  String get volume => 'Volume';

  @override
  String get brightness => 'Brightness';

  @override
  String seconds10(String sign) {
    return '${sign}10 s';
  }

  @override
  String get swipeToClose => 'Swipe to close';

  @override
  String get failedShort => 'Failed';

  @override
  String get navPlayer => 'Player';

  @override
  String get seekPosition => 'Playback position';

  @override
  String get checkStep1 => 'Opening the link…';

  @override
  String get checkStep2 => 'Reading the page…';

  @override
  String get checkStep3 => 'Looking for available qualities…';

  @override
  String get checkStep4 => 'Almost there, some sites take a moment…';

  @override
  String get checkTip1 => 'You can download audio only from any video.';

  @override
  String get checkTip2 =>
      'Share a link from any app to Shelf and it downloads right away.';

  @override
  String get checkTip3 => 'Downloads keep going when you close the app.';

  @override
  String get checkTip4 => 'Everything you download stays with you offline.';

  @override
  String get reportGroup => 'Problem report';

  @override
  String get reportNone =>
      'No problems recorded. If the app stops suddenly, the reason is saved here.';

  @override
  String get reportFound =>
      'The reason was saved the last time the app stopped. Copy it and send it to the developer.';

  @override
  String get reportCopy => 'Copy report';

  @override
  String get reportClear => 'Clear';

  @override
  String get settingsCatcher => 'Shelf catches the link itself';

  @override
  String get settingsCatcherBody =>
      'Optional. In YouTube, Facebook, Instagram: press Share then “Copy link” and Shelf pops up with the link inside. Needs the Accessibility permission.';

  @override
  String get settingsCatcherOn =>
      'On. Press Share then “Copy link” in any app and Shelf pops up with the link inside.';

  @override
  String get settingsCatcherHow =>
      'Choose “Shelf link catcher” and turn it on. If it is locked: App info, the three dots, “Allow restricted settings”.';

  @override
  String get browserTitle => 'Browser';

  @override
  String get browserHint => 'Type a site address or search';

  @override
  String get browserStartTitle => 'Open the site and play the video';

  @override
  String get browserStartBody =>
      'As soon as a video or audio plays, the download button below lights up.';

  @override
  String get browserFoundTitle => 'What do you want to download?';

  @override
  String get browserPlaying => 'Playing now';

  @override
  String get browserVideo => 'Video';

  @override
  String get browserAudio => 'Audio';

  @override
  String get browserThisPage => 'This page';

  @override
  String get browserThisPageBody => 'Shelf looks for the video in it';

  @override
  String get browserOpenPlayer => 'Open the player alone';

  @override
  String get browserOpenPlayerBody =>
      'If the video was not caught, open it here and play it again';

  @override
  String get browserNothing => 'Nothing caught yet. Play the video first.';

  @override
  String get navBrowser => 'Browser';

  @override
  String get browserHero => 'Where to?';

  @override
  String get browserHeroBody =>
      'Open any site, play the video, download it in one tap.';

  @override
  String get browserQuick => 'Quick sites';

  @override
  String get browserHowTitle => 'How does it work?';

  @override
  String get browserHowBody =>
      'As soon as a video or audio plays on the page, the download button lights up and takes the very file that is playing.';

  @override
  String get browserPrivateTitle => 'Always private';

  @override
  String get browserPrivateBody =>
      'Shelf keeps no history. The page and your sign-ins stay until you close the app, then everything is wiped.';

  @override
  String get browserPrivateShort =>
      'Private browsing: no history. Everything is wiped when you close the app.';

  @override
  String get browserClearNow => 'Clear now';

  @override
  String get browserCleared => 'Everything cleared';

  @override
  String browserCaught(Object n) {
    return 'Caught $n';
  }

  @override
  String browserPlayingNow(Object name) {
    return 'Playing now: $name';
  }

  @override
  String get browserDownload => 'Download';

  @override
  String get browserPickHint => 'Tick what you want.';

  @override
  String get browserSelectAll => 'Select all';

  @override
  String get browserSelectNone => 'Clear all';

  @override
  String browserDownloadSelected(Object n) {
    return 'Download selected ($n)';
  }

  @override
  String get browserWholePage => 'This whole page';

  @override
  String get browserMenuTitle => 'Browser options';

  @override
  String get browserDesktop => 'Desktop mode';

  @override
  String get browserDesktopBody => 'For sites that hide the video on phones';

  @override
  String get browserReload => 'Reload page';

  @override
  String get browserCopyPage => 'Copy page link';

  @override
  String get browserBack => 'Back';

  @override
  String get browserOptions => 'Options';

  @override
  String get browserDownloadVideo => 'Download video';

  @override
  String get browserDownloadAudio => 'Download audio';

  @override
  String get browserCopyLink => 'Copy link';

  @override
  String get browserOpenLink => 'Open link';

  @override
  String browserAdded(Object n) {
    return '$n added to downloads';
  }

  @override
  String browserAddFailed(Object n) {
    return '$n did not work';
  }

  @override
  String get browserStream => 'Stream';

  @override
  String get browserImage => 'Image';

  @override
  String get browserLink => 'Link';

  @override
  String get browserOpenInShelf => 'Open in Shelf browser';

  @override
  String get browserGo => 'Go';

  @override
  String get greetMorning => 'Good morning';

  @override
  String get greetDay => 'Good afternoon';

  @override
  String get greetEvening => 'Good evening';

  @override
  String get sidebarCollapse => 'Collapse sidebar';

  @override
  String get sidebarExpand => 'Expand sidebar';

  @override
  String get developerName => 'Eng. Mohamad Nour Aldeeb';

  @override
  String get sidebarAddLink => 'Download a link';

  @override
  String get sidebarBrowse => 'Browse';

  @override
  String get developerRole => 'Software Engineer';

  @override
  String get contactMe => 'Contact me';

  @override
  String get formatImage => 'Image';

  @override
  String get formatFile => 'File';

  @override
  String get filterFiles => 'Files';

  @override
  String get noFiles => 'No pictures or files yet';

  @override
  String get browserDownloadImage => 'Download image';

  @override
  String get browserDownloadFile => 'Download file';

  @override
  String get storageTitle => 'Your shelf';

  @override
  String storageSummary(Object audio, Object count, Object video) {
    return '$count files · $video video · $audio audio';
  }

  @override
  String storageFree(Object free) {
    return '$free free';
  }

  @override
  String storageVideo(Object size) {
    return 'Video $size';
  }

  @override
  String storageAudio(Object size) {
    return 'Audio $size';
  }

  @override
  String storageFiles(Object size) {
    return 'Pictures & files $size';
  }

  @override
  String get saveLocation => 'Saved to';

  @override
  String get designedBy => 'Design & development';

  @override
  String madeBy(Object name) {
    return 'Made with ♥ by $name';
  }

  @override
  String get aboutAndLicenses => 'About & licenses';

  @override
  String get settingsMore => 'More';

  @override
  String get developerInitial => 'M';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get convertToAudio => 'Convert to audio (new copy)';

  @override
  String get convertingToAudio => 'Taking the sound out of the video…';

  @override
  String get convertDone => 'The audio copy is in your library';

  @override
  String get convertFailed => 'Couldn\'t take the sound out of this video';

  @override
  String audioCopyTitle(Object title) {
    return '$title (audio)';
  }

  @override
  String get saveFolderDefault => 'Default (organized)';

  @override
  String get saveFolderDefaultBody =>
      'Video in your Movies folder and audio in Music, each in a Shelf folder';

  @override
  String get saveFolderCustom => 'A folder you choose';

  @override
  String get saveFolderCustomDesktop =>
      'Pick any folder on this computer; it\'s created if missing';

  @override
  String get saveFolderCustomAndroid =>
      'Type a folder name; it\'s created inside Download if missing';

  @override
  String get saveFolderChoose => 'Use this folder';

  @override
  String get saveFolderChange => 'Change';

  @override
  String get saveFolderName => 'Folder name';

  @override
  String get saveFolderCantWrite =>
      'Can\'t write to this folder. Pick another one.';

  @override
  String get saveFolderPerPlatform => 'A folder per platform';

  @override
  String get saveFolderPerPlatformBody =>
      'YouTube apart from Instagram, with video and audio each in its own place';

  @override
  String get saveFolderNote =>
      'Applies to new downloads. Files you already have stay where they are.';
}

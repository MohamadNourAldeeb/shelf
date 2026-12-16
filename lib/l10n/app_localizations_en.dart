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
  String n_downloadingOf(String running, String count) {
    return 'Downloading $running of $count';
  }

  @override
  String get n_pausedShort => 'Paused';

  @override
  String n_pausedAt(String percent) {
    return 'Stopped at $percent. It picks up where it left off';
  }

  @override
  String get n_waitWifiShort => 'Waiting for Wi-Fi';

  @override
  String get n_waitNetShort => 'Waiting for internet';

  @override
  String get n_waitWifiHint => 'Carries on by itself once you\'re on Wi-Fi';

  @override
  String get n_waitNetHint => 'Carries on by itself once you\'re back online';

  @override
  String get n_queuedHint => 'Starts after the current downloads';

  @override
  String get n_doneShort => 'Done';

  @override
  String get n_failedShort => 'Didn\'t finish';

  @override
  String n_doneMany(String count) {
    return '$count downloads finished';
  }

  @override
  String get n_inLibrary => 'In your library';

  @override
  String get n_openApp => 'Open Shelf';

  @override
  String get n_openLibrary => 'Open library';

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
      'Lets Shelf download from YouTube, Facebook, Instagram, TikTok and more. It updates itself every day.';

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
  String get browserForward => 'Forward';

  @override
  String get browserFullscreen => 'Full screen';

  @override
  String get browserExitFullscreen => 'Exit full screen';

  @override
  String get browserAdBlock => 'Ad blocker';

  @override
  String get browserAdBlockBody =>
      'Stops ads and pages that open by themselves';

  @override
  String browserAdBlocked(Object n) {
    return '$n ads blocked on this page';
  }

  @override
  String get browserPlayInShelf => 'Play in Shelf';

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

  @override
  String get browserSiteVideo => 'This page\'s video is ready to download';

  @override
  String browserTabs(Object n) {
    return 'Tabs ($n)';
  }

  @override
  String get browserNewTab => 'New tab';

  @override
  String get browserCloseTab => 'Close tab';

  @override
  String get browserStartPage => 'Start page';

  @override
  String get browserGoHome => 'Back to start page';

  @override
  String get siteEngineInstalling => 'Getting it for you…';

  @override
  String siteEngineLastCheck(Object when) {
    return 'Last automatic update: $when';
  }

  @override
  String get siteRetry => 'Try again';

  @override
  String get tourSkip => 'Skip';

  @override
  String get tourBack => 'Back';

  @override
  String get tourNext => 'Next';

  @override
  String get tourDone => 'Let\'s go';

  @override
  String get tourHomeHiTitle => 'Welcome to Shelf';

  @override
  String get tourHomeHiBody =>
      'Keep videos, songs, pictures and files here, and have them even with no internet. A quick look around.';

  @override
  String get tourHomeAddTitle => 'Paste a link here';

  @override
  String get tourHomeAddBody =>
      'Paste any link from YouTube, Instagram, TikTok and more, then tap Download. Pick a quality, or sound only.';

  @override
  String get tourHomeShareTitle => 'Or share it to Shelf';

  @override
  String get tourHomeShareBody =>
      'In any app, tap Share and pick Shelf. The download starts and you stay where you are.';

  @override
  String get tourHomeKeysTitle => 'From anywhere';

  @override
  String get tourHomeKeysBody =>
      'Ctrl+N opens \"Download a link\" right away, and Shelf picks up a link you copied.';

  @override
  String get tourHomeBrowserTitle => 'Browse and download';

  @override
  String get tourHomeBrowserBody =>
      'Open any site inside Shelf. When a video plays, a download bar shows up at the bottom.';

  @override
  String get tourHomeLibraryTitle => 'Your library';

  @override
  String get tourHomeLibraryBody =>
      'Everything you downloaded, sorted into video, audio and files, and it keeps playing with the screen off.';

  @override
  String get tourHomeSettingsTitle => 'Make it yours';

  @override
  String get tourHomeSettingsBody =>
      'Choose where files go, the look, the language and the app lock in Settings.';

  @override
  String get tourLibFilterTitle => 'Filter in a tap';

  @override
  String get tourLibFilterBody =>
      'Pick video, audio or files to see only those.';

  @override
  String get tourLibSearchTitle => 'Search';

  @override
  String get tourLibSearchBody => 'Type any word from the name.';

  @override
  String get tourLibSortTitle => 'Sort';

  @override
  String get tourLibSortBody => 'By date added, name or size.';

  @override
  String get tourLibTouchTitle => 'Tap and hold';

  @override
  String get tourLibTouchBody =>
      'Tap to play. The options button next to it converts a video to audio, renames, shares or deletes. Hold to select several.';

  @override
  String get tourWebAddressTitle => 'Type or search';

  @override
  String get tourWebAddressBody => 'Enter a link, or any words to search for.';

  @override
  String get tourWebQuickTitle => 'Your sites, one tap away';

  @override
  String get tourWebQuickBody =>
      'YouTube, Facebook, Instagram and more are ready here.';

  @override
  String get tourWebCatchTitle => 'The download bar';

  @override
  String get tourWebCatchBody =>
      'When a video plays, or you open a YouTube video, a green bar shows at the bottom. Tap it and pick a quality.';

  @override
  String get tourWebHoldTitle => 'Pictures and files';

  @override
  String get tourWebHoldBody =>
      'Press and hold a picture or a file link (rar, pdf...) to download it.';

  @override
  String get tourWebHoldBodyDesk =>
      'Right-click a picture or a file link (rar, pdf...) to download it.';

  @override
  String get tourWebTabsTitle => 'Tabs and back';

  @override
  String get tourWebTabsBody =>
      'Open more pages from the tabs button at the top. Back on the first page brings you here.';

  @override
  String get tourWebPrivateTitle => 'Always private';

  @override
  String get tourWebPrivateBody =>
      'No history, and everything is wiped when you close the app or tap \"Clear now\".';

  @override
  String get tourPlayerBgTitle => 'Keeps playing';

  @override
  String get tourPlayerBgBody =>
      'Lock the screen or switch apps; control it from the notification and the lock screen.';

  @override
  String get tourPlayerChipsTitle => 'Speed, repeat and sleep';

  @override
  String get tourPlayerChipsBody =>
      'Below the buttons: change speed, repeat the song, shuffle, or set it to stop on its own.';

  @override
  String get tourPlayerMiniTitle => 'Shrink it';

  @override
  String get tourPlayerMiniBody =>
      'Swipe down to keep a small player at the bottom while you use the app.';

  @override
  String get tourVideoSeekTitle => 'Skip and rewind';

  @override
  String get tourVideoSeekBody =>
      'Double-tap the right side to skip 10 seconds, the left side to go back. One tap shows the controls.';

  @override
  String get tourVideoSwipeTitle => 'Brightness and volume';

  @override
  String get tourVideoSwipeBody =>
      'Swipe up or down: left side for brightness, right side for volume.';

  @override
  String get tourVideoAudioTitle => 'Keep listening';

  @override
  String get tourVideoAudioBody =>
      'The headphones button carries on as sound only from the same spot, even with the screen off.';

  @override
  String get tourVideoLockTitle => 'Lock the screen';

  @override
  String get tourVideoLockBody =>
      'The lock button stops stray touches; press and hold it to unlock.';

  @override
  String get tourReset => 'Show the tips again';

  @override
  String get tourResetBody =>
      'Each screen explains itself again the next time it opens.';

  @override
  String get tourResetDone => 'Every screen will show its tips again';

  @override
  String get navListen => 'Listen';

  @override
  String get listenSub =>
      'From YouTube without downloading, even with the screen off';

  @override
  String get listenSubShort => 'From YouTube without downloading';

  @override
  String get listenHint => 'Search for a song or paste a link';

  @override
  String get listenClear => 'Clear';

  @override
  String get listenRecent => 'Listened lately';

  @override
  String get listenClearRecent => 'Clear';

  @override
  String get listenBgTitle => 'Keeps playing';

  @override
  String get listenBgBody =>
      'Turn the screen off or open another app; control it from the notification and lock screen';

  @override
  String get listenSaveTitle => 'Like it? Keep it';

  @override
  String get listenSaveBody =>
      'One tap saves it to your library to play offline';

  @override
  String get listenSongs => 'Songs';

  @override
  String get listenPodcasts => 'Podcasts';

  @override
  String get listenLong => 'Long, 20+ min';

  @override
  String get listenPreparing => 'Getting the sound ready…';

  @override
  String get listenPlaying => 'Playing';

  @override
  String get listenPaused => 'Paused';

  @override
  String get listenSave => 'Save to library';

  @override
  String get listenSaving => 'Getting it ready to download…';

  @override
  String get listenSaved =>
      'Download started. It will be in your library when it finishes';

  @override
  String get listenSaveFailed => 'Couldn\'t save it now. Try again later.';

  @override
  String listenTo(Object title) {
    return 'Listen to $title';
  }

  @override
  String get listenNoResults => 'Nothing found';

  @override
  String get listenNoResultsBody => 'Try other words or clear the filters.';

  @override
  String get listenSearchFailed => 'Couldn\'t search right now';

  @override
  String get listenOffline => 'No internet';

  @override
  String get listenOfflineBody =>
      'Streaming needs internet. What you saved in the library still plays.';

  @override
  String get openLibrary => 'Open library';

  @override
  String get listenStreamFailed =>
      'Couldn\'t play this one. Try again, or save it to the library.';

  @override
  String get listenPaneEmpty => 'Pick something to listen to and it shows here';

  @override
  String get fromListen => 'Listen · streaming from YouTube';

  @override
  String get streamFromYoutube => 'Streaming from YouTube';

  @override
  String get tourListenSearchTitle => 'Search or paste';

  @override
  String get tourListenSearchBody =>
      'Type a song or podcast, or paste a YouTube link, and it plays without downloading.';

  @override
  String get tourListenBgTitle => 'Even with the screen off';

  @override
  String get tourListenBgBody =>
      'The sound keeps going in the background; control it from the notification and lock screen.';

  @override
  String get tourListenSaveTitle => 'Keep what you like';

  @override
  String get tourListenSaveBody =>
      'The download button next to each result, or in the player, saves it to your library for offline.';

  @override
  String get listenModeLabel => 'What to play';

  @override
  String get listenModeAudio => 'Audio';

  @override
  String get listenModeVideo => 'Video';

  @override
  String get listenSaveVideo => 'Save to library · MP4';

  @override
  String get listenSaveAudio => 'Save to library · MP3';

  @override
  String get listenVideoPreparing => 'Getting the video ready…';

  @override
  String get listenVideoFailed =>
      'Couldn\'t get the video now. The sound keeps playing.';

  @override
  String get listenAlreadySaved => 'It\'s already in your library';

  @override
  String get listenSavingShort => 'Saving…';

  @override
  String get listenSavedShort => 'Downloading…';

  @override
  String listenDownloadingShort(String percent) {
    return 'Downloading · $percent';
  }

  @override
  String get listenInLibraryShort => 'In your library';

  @override
  String get listenSaveFailedShort => 'Download stopped · try again';

  @override
  String get listenUpNext => 'Up next';

  @override
  String get listenAutoplay => 'Autoplay';

  @override
  String get listenUpNextEmpty => 'Getting suggestions from YouTube…';

  @override
  String get err_botCheck => 'YouTube wants to confirm you\'re not a bot.';

  @override
  String get act_botCheck =>
      'This usually happens with a VPN on. Turn it off or exclude Shelf from it, then try again. If it keeps happening, add a YouTube cookies file in Settings.';

  @override
  String get ytCookies => 'YouTube cookies';

  @override
  String get ytCookiesBody =>
      'If YouTube asks to confirm you\'re not a bot, pick a cookies.txt from your browser.';

  @override
  String get ytCookiesOn => 'On: yt-dlp uses your YouTube account.';

  @override
  String get ytCookiesClear => 'Remove';

  @override
  String get ytCookiesBad => 'That file has no YouTube cookies.';

  @override
  String get dupTitle => 'You already downloaded this';

  @override
  String dupBody(String title) {
    return '“$title” is in your library. Open it, or download it again?';
  }

  @override
  String get dupReplace => 'Replace the old one';

  @override
  String get dupKeepBoth => 'Download another copy';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get clearText => 'Clear';

  @override
  String get vpnTip =>
      'Tip: with a VPN on, YouTube may refuse downloads. If that happens, turn it off or exclude Shelf from it.';

  @override
  String get proxyTitle => 'Proxy';

  @override
  String get proxyNone => 'Automatic: no proxy is on in Windows';

  @override
  String proxyAuto(String p) {
    return 'Automatic: $p';
  }

  @override
  String proxyManualOn(String p) {
    return 'Typed: $p';
  }

  @override
  String get proxyHelp =>
      'Shelf follows the proxy set in Windows (v2rayN, Clash, Psiphon…). If downloads still fail, type the proxy address here. Leave it empty to go back to automatic. The in-app browser picks up a change after Shelf restarts.';

  @override
  String get proxyAutoButton => 'Automatic';

  @override
  String get proxySave => 'Save';

  @override
  String get proxyBad =>
      'That address isn\'t valid. Example: 127.0.0.1:10809 or socks5://127.0.0.1:10808';

  @override
  String get listenExplore => 'Explore';

  @override
  String get listenCustomize => 'Customize';

  @override
  String listenFromYoutube(String sub) {
    return '$sub · from YouTube';
  }

  @override
  String get listenAll => 'All';

  @override
  String get listenPlayAll => 'Play all';

  @override
  String listenSearchIn(String name) {
    return 'Search in $name';
  }

  @override
  String get catSettingsTitle => 'Quick categories';

  @override
  String get catSettingsCrumb => 'Settings › Listen';

  @override
  String get catShowTitle => 'Show categories in Listen';

  @override
  String get catShowBody =>
      'Instant-search chips under the search box, and the Explore section';

  @override
  String get catPickTitle => 'Choose what shows and its order';

  @override
  String catCount(String shown, String total) {
    return '$shown of $total';
  }

  @override
  String get catAddCustom => 'Add your own category by search term';

  @override
  String get catReset => 'Restore default categories and order';

  @override
  String get catName => 'Category name';

  @override
  String get catQuery => 'Search term';

  @override
  String get catAdd => 'Add';

  @override
  String get catNameHint => 'e.g. Lectures';

  @override
  String get catQueryHint => 'e.g. short lectures';

  @override
  String get settingsListenGroup => 'Listen';

  @override
  String get scheduleButton => 'Schedule';

  @override
  String get whenTitle => 'When do you want it?';

  @override
  String get whenNow => 'Now';

  @override
  String get whenNowBody => 'Starts right away, as usual';

  @override
  String get whenTonight => 'Tonight';

  @override
  String whenStarts(String time) {
    return 'Starts $time';
  }

  @override
  String get whileCharging => 'while charging';

  @override
  String get whenCharger => 'When charging';

  @override
  String get whenChargerBody => 'Starts on its own when you plug in';

  @override
  String get whenAt => 'At a set time';

  @override
  String get whenAtBody => 'Pick the day and time';

  @override
  String get dayToday => 'Today';

  @override
  String get dayTomorrow => 'Tomorrow';

  @override
  String get dayAfter => 'Day after';

  @override
  String get timeLabel => 'Time';

  @override
  String get periodLabel => 'Period';

  @override
  String get periodAm => 'AM';

  @override
  String get periodPm => 'PM';

  @override
  String get amShort => 'AM';

  @override
  String get pmShort => 'PM';

  @override
  String scheduleConfirm(String when) {
    return 'Schedule download · $when';
  }

  @override
  String get downloadNow => 'Download now';

  @override
  String scheduledDone(String when) {
    return 'Scheduled · $when';
  }

  @override
  String tonightAt(String time) {
    return 'Tonight $time';
  }

  @override
  String todayAt(String time) {
    return 'Today $time';
  }

  @override
  String tomorrowAt(String time) {
    return 'Tomorrow $time';
  }

  @override
  String dayAfterAt(String time) {
    return 'Day after tomorrow $time';
  }

  @override
  String get timePassed => 'That time has passed. Pick a later one.';

  @override
  String get sectionScheduled => 'Scheduled';

  @override
  String get scheduleSettings => 'Schedule settings';

  @override
  String schedStartsTonight(String time) {
    return 'Starts tonight $time';
  }

  @override
  String get schedStartsCharger => 'Starts when charging';

  @override
  String schedStartsAt(String when) {
    return 'Starts $when';
  }

  @override
  String filesCount(int count, String n) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$n files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get onlyWhileCharging => 'while charging only';

  @override
  String get onlyWifi => 'Wi‑Fi only';

  @override
  String get startNow => 'Start now';

  @override
  String get holdCharger => 'Waiting for the charger';

  @override
  String get holdWifi => 'Waiting for Wi‑Fi';

  @override
  String capBannerTitle(String size) {
    return 'Today\'s limit reached ($size)';
  }

  @override
  String capBannerBody(String time) {
    return 'Downloads stopped and go on tomorrow at $time';
  }

  @override
  String get capOverride => 'Ignore limit';

  @override
  String get schedTitle => 'Download schedule';

  @override
  String get schedSubtitle =>
      'When deferred downloads start, and how much data they use';

  @override
  String get schedWhenTitle => 'When do deferred downloads start?';

  @override
  String get schedNight => 'At night';

  @override
  String get schedNightBody => 'When the phone is usually not in use';

  @override
  String get fromLabel => 'From';

  @override
  String get toLabel => 'To';

  @override
  String get schedAtBody => 'Pick the hour it starts';

  @override
  String get schedConditions => 'Download conditions';

  @override
  String get schedChargingTitle => 'While charging only';

  @override
  String get schedChargingBody =>
      'Stops if the charger is unplugged and goes on when it is back';

  @override
  String get schedWifiTitle => 'Wi‑Fi only';

  @override
  String get schedWifiBody => 'Doesn\'t use mobile data';

  @override
  String get capTitle => 'Data limit';

  @override
  String get capBody => 'When reached, downloads stop and go on tomorrow';

  @override
  String get capNone => 'No limit';

  @override
  String get usedToday => 'Used today';

  @override
  String usedOf(String used, String cap) {
    return '$used of $cap';
  }

  @override
  String get exactTitle => 'Exact start times';

  @override
  String get exactBody =>
      'Lets a download start on the minute. Without it, it may start a few minutes late.';

  @override
  String get exactAllow => 'Allow';

  @override
  String get listPlaylist => 'Playlist';

  @override
  String get listChannel => 'Channel';

  @override
  String videosCount(String n) {
    return '$n videos';
  }

  @override
  String get tabVideo => 'Video';

  @override
  String get tabAudio => 'Audio only';

  @override
  String get qualityForAll => 'Quality for every video';

  @override
  String get qualityBest => 'Best';

  @override
  String get qualityNote =>
      'If a video doesn\'t have it, the closest quality is used';

  @override
  String get listVideos => 'Videos';

  @override
  String listPicked(String n, String total) {
    return '$n of $total';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get selectNone => 'Clear';

  @override
  String get folderByList => 'Folder named after the list';

  @override
  String folderPath(String name) {
    return 'Library › $name';
  }

  @override
  String get numberFiles => 'Number the files in order';

  @override
  String listDownload(String n, String size) {
    return 'Download $n videos · ≈ $size';
  }

  @override
  String listDownloadAudio(String n, String size) {
    return 'Download $n audio files · ≈ $size';
  }

  @override
  String scopeLatest(String n) {
    return 'Latest $n';
  }

  @override
  String get scopeMonth => 'Last month';

  @override
  String get scopeAll => 'All';

  @override
  String get listReading => 'Reading the list…';

  @override
  String listAdded(String n) {
    return '$n added to downloads';
  }

  @override
  String get listNothing => 'Pick at least one video';

  @override
  String groupProgress(String done, String total, String size) {
    return '$done of $total · $size';
  }

  @override
  String groupSpeedEta(String speed, String eta) {
    return '$speed · $eta left';
  }

  @override
  String groupSeeAll(String n) {
    return 'Show all videos ($n)';
  }

  @override
  String fallbackNote(String wanted, String got) {
    return '$wanted missing, got $got';
  }

  @override
  String get waitingShort => 'Waiting';

  @override
  String latestVideos(String n) {
    return 'Latest $n videos';
  }

  @override
  String get groupAll => 'Whole list';

  @override
  String get groupCancelAll => 'Cancel the rest';

  @override
  String get saverTitle => 'Data saver';

  @override
  String get saverSubtitle =>
      'Lower quality on its own on a weak connection or a mobile plan';

  @override
  String get saverSwitch => 'Data saver mode';

  @override
  String saverActiveNow(String why) {
    return 'On now · $why';
  }

  @override
  String get saverIdle => 'Ready · not needed now';

  @override
  String get saverOffState => 'Off';

  @override
  String get connNow => 'Connection now';

  @override
  String get savedMonth => 'Saved this month';

  @override
  String get connWeak => 'Weak';

  @override
  String get connMid => 'Fair';

  @override
  String get connGood => 'Good';

  @override
  String get connOffline => 'Offline';

  @override
  String get connCellular => 'Mobile data';

  @override
  String get connWifi => 'Wi‑Fi';

  @override
  String get saverWhen => 'When does it work?';

  @override
  String get saverAuto => 'Automatically';

  @override
  String get saverAutoBody => 'On a weak connection or on mobile data';

  @override
  String get saverMobile => 'On mobile data only';

  @override
  String get saverMobileBody => 'Not on Wi‑Fi';

  @override
  String get saverAlways => 'Always';

  @override
  String get saverAlwaysBody => 'Even on fast Wi‑Fi';

  @override
  String get saverMax => 'Highest quality while saving';

  @override
  String perHour(String size) {
    return '≈ $size/h';
  }

  @override
  String get saverMaxNote =>
      'For watching and downloading. Audio downloads at 128k.';

  @override
  String get saverThumbs => 'Lighter thumbnails';

  @override
  String get saverThumbsBody => 'In search and results';

  @override
  String saverToastWeak(String q) {
    return 'Weak connection, so we lowered the quality to $q';
  }

  @override
  String saverToastMobile(String q) {
    return 'On mobile data, so we lowered the quality to $q';
  }

  @override
  String get saverToastBody => 'Data saver · we\'ll raise it when it improves';

  @override
  String saverPicked(String q) {
    return 'Data saver chose $q';
  }

  @override
  String get whyWeak => 'weak connection';

  @override
  String get whyCellular => 'mobile data';

  @override
  String get whyAlways => 'always';

  @override
  String get catEditTags => 'Suggestions inside the category';

  @override
  String get catTagsBody =>
      'These chips show at the top of the category; each adds its words to the search. Drag to reorder.';

  @override
  String get catAddTag => 'Add a suggestion';

  @override
  String get catTagLabel => 'Chip name';

  @override
  String get catTagLabelHint => 'e.g. Yasser Al-Dosari';

  @override
  String get catTagWords => 'Search words (optional)';

  @override
  String get catTagWordsHelp => 'Left empty, the chip name is used';

  @override
  String get catTagsEmpty => 'No suggestions yet. Add the first chip.';

  @override
  String get catTagsReset => 'Restore default suggestions';

  @override
  String get libAudio => 'My audio';

  @override
  String get libDevice => 'Songs on this device';

  @override
  String get libVideos => 'Videos';

  @override
  String get libFiles => 'Files';

  @override
  String get libMyPlaylists => 'My playlists';

  @override
  String get libContinue => 'Pick up where you left off';

  @override
  String get libRecent => 'Recently added';

  @override
  String get libSeeAll => 'See all';

  @override
  String get libOnDevice => 'On this device';

  @override
  String libFree(String size) {
    return '$size free';
  }

  @override
  String libLeft(String time) {
    return '$time left';
  }

  @override
  String libClips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips',
      one: '1 clip',
    );
    return '$_temp0';
  }

  @override
  String libVideoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
    );
    return '$_temp0';
  }

  @override
  String libSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String libFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get libFromPhone => 'on the phone';

  @override
  String get libFromPc => 'in your Music folder';

  @override
  String get libPlayAll => 'Play all';

  @override
  String get libPlay => 'Play';

  @override
  String get libAudioHeroTitle => 'Everything you saved to listen to';

  @override
  String get libAudioHeroSub => 'Works offline · picks up where you stopped';

  @override
  String get libUnfinished => 'Not finished';

  @override
  String get libArtists => 'Artists';

  @override
  String get libAllClips => 'All clips';

  @override
  String get libAllVideos => 'All videos';

  @override
  String get libWatching => 'Watching';

  @override
  String get libUnwatched => 'Not watched';

  @override
  String get libContinueWatching => 'Continue watching';

  @override
  String get libDeviceHeroTitle => 'The music already on your device';

  @override
  String get libDeviceHeroSub => 'Played where it is · nothing is copied';

  @override
  String get libSongsTab => 'Songs';

  @override
  String get libArtistsTab => 'Artists';

  @override
  String get libAlbums => 'Albums';

  @override
  String get libFolders => 'Folders';

  @override
  String get libDevicePermTitle => 'Let Shelf read your songs';

  @override
  String get libDevicePermBody =>
      'To play the songs already on your phone inside Shelf. Nothing is copied or uploaded.';

  @override
  String get libDeviceAllow => 'Allow';

  @override
  String get libDeviceDenied =>
      'Permission denied. You can allow it in the phone\'s Settings › Apps › Shelf › Permissions.';

  @override
  String get libDeviceNone => 'No songs found on this device';

  @override
  String get libNewPlaylist => 'New playlist';

  @override
  String get libPlaylistName => 'Playlist name';

  @override
  String get libCreate => 'Create';

  @override
  String get libAddToPlaylist => 'Add to playlist';

  @override
  String get libDone => 'Done';

  @override
  String get libMine => 'Made by you';

  @override
  String libFromShelfN(String n) {
    return '$n from Shelf';
  }

  @override
  String libFromDeviceN(String n) {
    return '$n from the device';
  }

  @override
  String get libFromShelfTag => 'in Shelf';

  @override
  String get libFromDeviceTag => 'on the device';

  @override
  String get libAddSongs => 'Add songs from your library or device';

  @override
  String get libDragToReorder => 'Drag to reorder';

  @override
  String get libRenamePlaylist => 'Rename playlist';

  @override
  String get libDeletePlaylist => 'Delete playlist';

  @override
  String libDeletePlaylistQ(String name) {
    return 'Delete “$name”? The songs themselves stay in your library and on your device.';
  }

  @override
  String get libRemoveFromPlaylist => 'Remove from playlist';

  @override
  String get libPlaylistEmpty =>
      'This playlist is empty. Add songs from your library or device.';

  @override
  String get libPickSongs => 'Pick songs';

  @override
  String libAddN(String n) {
    return 'Add ($n)';
  }

  @override
  String libPlaylistsSaved(String n) {
    return 'Saved to $n playlists';
  }

  @override
  String get libEverything => 'All files';

  @override
  String get libNoContinue => 'Nothing in progress';
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of S
/// returned by `S.of(context)`.
///
/// Applications need to include `S.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: S.localizationsDelegates,
///   supportedLocales: S.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the S.supportedLocales
/// property.
abstract class S {
  S(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static S of(BuildContext context) {
    return Localizations.of<S>(context, S)!;
  }

  static const LocalizationsDelegate<S> delegate = _SDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Shelf'**
  String get appName;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navAdd.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get navAdd;

  /// No description provided for @heroLine.
  ///
  /// In en, this message translates to:
  /// **'What do you want to download today?'**
  String get heroLine;

  /// No description provided for @linkHint.
  ///
  /// In en, this message translates to:
  /// **'Paste the link here…'**
  String get linkHint;

  /// No description provided for @linkHintDesktop.
  ///
  /// In en, this message translates to:
  /// **'Paste the link here…'**
  String get linkHintDesktop;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @notALink.
  ///
  /// In en, this message translates to:
  /// **'This isn\'t a link'**
  String get notALink;

  /// No description provided for @noLinkShared.
  ///
  /// In en, this message translates to:
  /// **'No link in what you shared'**
  String get noLinkShared;

  /// No description provided for @clipboardOffer.
  ///
  /// In en, this message translates to:
  /// **'You copied a link. Download it?'**
  String get clipboardOffer;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @sectionDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get sectionDownloading;

  /// No description provided for @sectionRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently on the shelf'**
  String get sectionRecent;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @emptyHomeShare.
  ///
  /// In en, this message translates to:
  /// **'Share a link from any app and choose Shelf'**
  String get emptyHomeShare;

  /// No description provided for @emptyHomeCopy.
  ///
  /// In en, this message translates to:
  /// **'Or copy the link and Shelf will offer to download it'**
  String get emptyHomeCopy;

  /// No description provided for @emptyHomeDesktop.
  ///
  /// In en, this message translates to:
  /// **'Paste with Ctrl+V anywhere in the window'**
  String get emptyHomeDesktop;

  /// No description provided for @statusLine.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing downloading} =1{1 download} other{{count} downloads}} · {speed}'**
  String statusLine(int count, String speed);

  /// No description provided for @statusIdle.
  ///
  /// In en, this message translates to:
  /// **'Everything is saved on your device'**
  String get statusIdle;

  /// No description provided for @progressOf.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String progressOf(String done, String total);

  /// No description provided for @remaining.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String remaining(String time);

  /// No description provided for @waitingWifi.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi'**
  String get waitingWifi;

  /// No description provided for @waitingNetwork.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the internet'**
  String get waitingNetwork;

  /// No description provided for @queued.
  ///
  /// In en, this message translates to:
  /// **'Waiting its turn'**
  String get queued;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @retrying.
  ///
  /// In en, this message translates to:
  /// **'Retrying {n}/3 in {time}'**
  String retrying(String n, String time);

  /// No description provided for @restartedNote.
  ///
  /// In en, this message translates to:
  /// **'The server didn\'t allow resuming, so it restarted'**
  String get restartedNote;

  /// No description provided for @cantResume.
  ///
  /// In en, this message translates to:
  /// **'Can\'t resume'**
  String get cantResume;

  /// No description provided for @serverLimited.
  ///
  /// In en, this message translates to:
  /// **'The server allowed only {n} parts'**
  String serverLimited(String n);

  /// No description provided for @pauseItem.
  ///
  /// In en, this message translates to:
  /// **'Pause {name}'**
  String pauseItem(String name);

  /// No description provided for @resumeItem.
  ///
  /// In en, this message translates to:
  /// **'Resume {name}'**
  String resumeItem(String name);

  /// No description provided for @retryItem.
  ///
  /// In en, this message translates to:
  /// **'Retry {name}'**
  String retryItem(String name);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @moveToTop.
  ///
  /// In en, this message translates to:
  /// **'Move to top'**
  String get moveToTop;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @pauseAll.
  ///
  /// In en, this message translates to:
  /// **'Pause all'**
  String get pauseAll;

  /// No description provided for @resumeAll.
  ///
  /// In en, this message translates to:
  /// **'Resume all'**
  String get resumeAll;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @removed.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get removed;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @technicalDetails.
  ///
  /// In en, this message translates to:
  /// **'Technical details'**
  String get technicalDetails;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @detailHost.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get detailHost;

  /// No description provided for @detailFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get detailFormat;

  /// No description provided for @detailResumable.
  ///
  /// In en, this message translates to:
  /// **'Resumable'**
  String get detailResumable;

  /// No description provided for @detailRetries.
  ///
  /// In en, this message translates to:
  /// **'Retries'**
  String get detailRetries;

  /// No description provided for @detailParts.
  ///
  /// In en, this message translates to:
  /// **'Parts'**
  String get detailParts;

  /// No description provided for @detailSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get detailSize;

  /// No description provided for @detailDate.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get detailDate;

  /// No description provided for @detailLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get detailLink;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @insecure.
  ///
  /// In en, this message translates to:
  /// **'Not secure (HTTP)'**
  String get insecure;

  /// No description provided for @partsDone.
  ///
  /// In en, this message translates to:
  /// **'{total} parts, {done} finished'**
  String partsDone(String total, String done);

  /// No description provided for @partsPausedHint.
  ///
  /// In en, this message translates to:
  /// **'Pause the download to change the number of parts'**
  String get partsPausedHint;

  /// No description provided for @speedLabel.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speedLabel;

  /// No description provided for @err_noNetwork.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get err_noNetwork;

  /// No description provided for @err_timeout.
  ///
  /// In en, this message translates to:
  /// **'The server isn\'t responding'**
  String get err_timeout;

  /// No description provided for @err_serverError.
  ///
  /// In en, this message translates to:
  /// **'The server had a problem'**
  String get err_serverError;

  /// No description provided for @err_forbidden.
  ///
  /// In en, this message translates to:
  /// **'This link needs access you don\'t have, or it expired'**
  String get err_forbidden;

  /// No description provided for @err_notFound.
  ///
  /// In en, this message translates to:
  /// **'This file is no longer there'**
  String get err_notFound;

  /// No description provided for @err_linkExpired.
  ///
  /// In en, this message translates to:
  /// **'This link has expired'**
  String get err_linkExpired;

  /// No description provided for @err_notMedia.
  ///
  /// In en, this message translates to:
  /// **'This link is a web page with no audio or video we can download.'**
  String get err_notMedia;

  /// No description provided for @err_storageFull.
  ///
  /// In en, this message translates to:
  /// **'Not enough space on your device'**
  String get err_storageFull;

  /// No description provided for @err_fileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file is larger than Shelf supports'**
  String get err_fileTooLarge;

  /// No description provided for @err_writeFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the file'**
  String get err_writeFailed;

  /// No description provided for @err_unknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get err_unknown;

  /// No description provided for @act_noNetwork.
  ///
  /// In en, this message translates to:
  /// **'It will continue when you\'re back online'**
  String get act_noNetwork;

  /// No description provided for @act_timeout.
  ///
  /// In en, this message translates to:
  /// **'Try again in a bit'**
  String get act_timeout;

  /// No description provided for @act_serverError.
  ///
  /// In en, this message translates to:
  /// **'Try again in a bit'**
  String get act_serverError;

  /// No description provided for @act_forbidden.
  ///
  /// In en, this message translates to:
  /// **'Get a fresh link, then try again'**
  String get act_forbidden;

  /// No description provided for @act_notFound.
  ///
  /// In en, this message translates to:
  /// **'Remove it from the list'**
  String get act_notFound;

  /// No description provided for @act_linkExpired.
  ///
  /// In en, this message translates to:
  /// **'Share the link again'**
  String get act_linkExpired;

  /// No description provided for @act_notMedia.
  ///
  /// In en, this message translates to:
  /// **'Remove it from the list'**
  String get act_notMedia;

  /// No description provided for @act_storageFull.
  ///
  /// In en, this message translates to:
  /// **'Free up space, then try again'**
  String get act_storageFull;

  /// No description provided for @act_fileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Remove it from the list'**
  String get act_fileTooLarge;

  /// No description provided for @act_writeFailed.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get act_writeFailed;

  /// No description provided for @act_unknown.
  ///
  /// In en, this message translates to:
  /// **'Try again, or copy the details'**
  String get act_unknown;

  /// No description provided for @probing.
  ///
  /// In en, this message translates to:
  /// **'Checking the link…'**
  String get probing;

  /// No description provided for @probingSlow.
  ///
  /// In en, this message translates to:
  /// **'Taking a while…'**
  String get probingSlow;

  /// No description provided for @formatVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get formatVideo;

  /// No description provided for @formatAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get formatAudio;

  /// No description provided for @sizeUnknown.
  ///
  /// In en, this message translates to:
  /// **'Size unknown'**
  String get sizeUnknown;

  /// No description provided for @parts.
  ///
  /// In en, this message translates to:
  /// **'Parts: {n}'**
  String parts(String n);

  /// No description provided for @partsHelper.
  ///
  /// In en, this message translates to:
  /// **'More parts is usually faster, but some sites slow down or refuse if there are too many'**
  String get partsHelper;

  /// No description provided for @singlePart.
  ///
  /// In en, this message translates to:
  /// **'One part'**
  String get singlePart;

  /// No description provided for @singlePartSmall.
  ///
  /// In en, this message translates to:
  /// **'One part · small file'**
  String get singlePartSmall;

  /// No description provided for @singlePartNoRanges.
  ///
  /// In en, this message translates to:
  /// **'This server only allows a single connection'**
  String get singlePartNoRanges;

  /// No description provided for @alreadyHave.
  ///
  /// In en, this message translates to:
  /// **'You already have this'**
  String get alreadyHave;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @downloadAgain.
  ///
  /// In en, this message translates to:
  /// **'Download again'**
  String get downloadAgain;

  /// No description provided for @alreadyDownloading.
  ///
  /// In en, this message translates to:
  /// **'Already downloading'**
  String get alreadyDownloading;

  /// No description provided for @meteredConfirm.
  ///
  /// In en, this message translates to:
  /// **'Download on mobile data ({size})'**
  String meteredConfirm(String size);

  /// No description provided for @waitForWifi.
  ///
  /// In en, this message translates to:
  /// **'Wait for Wi-Fi'**
  String get waitForWifi;

  /// No description provided for @added.
  ///
  /// In en, this message translates to:
  /// **'Added to Shelf'**
  String get added;

  /// No description provided for @addedOffline.
  ///
  /// In en, this message translates to:
  /// **'Added. It will start when you\'re online'**
  String get addedOffline;

  /// No description provided for @editName.
  ///
  /// In en, this message translates to:
  /// **'Edit name'**
  String get editName;

  /// No description provided for @libraryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your library is empty'**
  String get libraryEmptyTitle;

  /// No description provided for @libraryEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'What you download shows up here'**
  String get libraryEmptyBody;

  /// No description provided for @libraryEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Download your first file'**
  String get libraryEmptyAction;

  /// No description provided for @libraryTotals.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}} · {size}'**
  String libraryTotals(int count, String size);

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results for “{q}”'**
  String noResults(String q);

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @searchAll.
  ///
  /// In en, this message translates to:
  /// **'Search everything'**
  String get searchAll;

  /// No description provided for @noVideos.
  ///
  /// In en, this message translates to:
  /// **'No videos yet'**
  String get noVideos;

  /// No description provided for @noAudio.
  ///
  /// In en, this message translates to:
  /// **'No audio files yet'**
  String get noAudio;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get filterVideo;

  /// No description provided for @filterAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get filterAudio;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search your library'**
  String get searchHint;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @sortDate.
  ///
  /// In en, this message translates to:
  /// **'Date added'**
  String get sortDate;

  /// No description provided for @sortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortName;

  /// No description provided for @sortSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get sortSize;

  /// No description provided for @sortDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get sortDuration;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(String count);

  /// No description provided for @fileMissing.
  ///
  /// In en, this message translates to:
  /// **'File missing'**
  String get fileMissing;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @playAsAudio.
  ///
  /// In en, this message translates to:
  /// **'Play as audio'**
  String get playAsAudio;

  /// No description provided for @openWith.
  ///
  /// In en, this message translates to:
  /// **'Open in another app'**
  String get openWith;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @showInFolder.
  ///
  /// In en, this message translates to:
  /// **'Show in folder'**
  String get showInFolder;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @moreFor.
  ///
  /// In en, this message translates to:
  /// **'More options for {name}'**
  String moreFor(String name);

  /// No description provided for @renameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get renameTitle;

  /// No description provided for @nameEmpty.
  ///
  /// In en, this message translates to:
  /// **'The name is empty'**
  String get nameEmpty;

  /// No description provided for @renameFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t rename it'**
  String get renameFailed;

  /// No description provided for @nameExists.
  ///
  /// In en, this message translates to:
  /// **'A file with this name already exists'**
  String get nameExists;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @deleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteTitle(String name);

  /// No description provided for @deleteAlsoFile.
  ///
  /// In en, this message translates to:
  /// **'Also delete the file from my device'**
  String get deleteAlsoFile;

  /// No description provided for @deleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete it'**
  String get deleteFailed;

  /// No description provided for @noPlayer.
  ///
  /// In en, this message translates to:
  /// **'No app on your device can play this file'**
  String get noPlayer;

  /// No description provided for @settingsDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get settingsDownloads;

  /// No description provided for @settingsNetwork.
  ///
  /// In en, this message translates to:
  /// **'Download over'**
  String get settingsNetwork;

  /// No description provided for @netAny.
  ///
  /// In en, this message translates to:
  /// **'Any network'**
  String get netAny;

  /// No description provided for @netWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi only'**
  String get netWifi;

  /// No description provided for @netUnmetered.
  ///
  /// In en, this message translates to:
  /// **'Not on metered connections'**
  String get netUnmetered;

  /// No description provided for @settingsAskLarge.
  ///
  /// In en, this message translates to:
  /// **'Ask before downloads over 200 MB on mobile data'**
  String get settingsAskLarge;

  /// No description provided for @settingsConcurrent.
  ///
  /// In en, this message translates to:
  /// **'Simultaneous downloads'**
  String get settingsConcurrent;

  /// No description provided for @settingsParts.
  ///
  /// In en, this message translates to:
  /// **'Download parts'**
  String get settingsParts;

  /// No description provided for @settingsFormat.
  ///
  /// In en, this message translates to:
  /// **'Default format for video links'**
  String get settingsFormat;

  /// No description provided for @formatAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask every time'**
  String get formatAsk;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get themeSystem;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @langSystem.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get langSystem;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About Shelf'**
  String get settingsAbout;

  /// No description provided for @aboutPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Shelf makes no network requests except the downloads you start and a check for site engine updates every few days.'**
  String get aboutPrivacy;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {v}'**
  String aboutVersion(String v);

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get licenses;

  /// No description provided for @notifBanner.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off, so download progress won\'t show outside the app'**
  String get notifBanner;

  /// No description provided for @closeTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloads in progress'**
  String get closeTitle;

  /// No description provided for @closeBody.
  ///
  /// In en, this message translates to:
  /// **'If you quit, they\'ll pause and continue when you open Shelf again.'**
  String get closeBody;

  /// No description provided for @closeMinimize.
  ///
  /// In en, this message translates to:
  /// **'Keep in tray'**
  String get closeMinimize;

  /// No description provided for @closeQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit and pause them'**
  String get closeQuit;

  /// No description provided for @rememberChoice.
  ///
  /// In en, this message translates to:
  /// **'Remember my choice'**
  String get rememberChoice;

  /// No description provided for @dropHere.
  ///
  /// In en, this message translates to:
  /// **'Drop the link to download it'**
  String get dropHere;

  /// No description provided for @selectToSee.
  ///
  /// In en, this message translates to:
  /// **'Select a file to see its details'**
  String get selectToSee;

  /// No description provided for @nowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now playing'**
  String get nowPlaying;

  /// No description provided for @playerSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get playerSpeed;

  /// No description provided for @sleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get sleepTimer;

  /// No description provided for @sleepOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get sleepOff;

  /// No description provided for @sleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String sleepMinutes(String n);

  /// No description provided for @sleepEndOfTrack.
  ///
  /// In en, this message translates to:
  /// **'End of track'**
  String get sleepEndOfTrack;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @seekBack.
  ///
  /// In en, this message translates to:
  /// **'Back 10 seconds'**
  String get seekBack;

  /// No description provided for @seekForward.
  ///
  /// In en, this message translates to:
  /// **'Forward 30 seconds'**
  String get seekForward;

  /// No description provided for @playPause.
  ///
  /// In en, this message translates to:
  /// **'Play or pause'**
  String get playPause;

  /// No description provided for @n_active.
  ///
  /// In en, this message translates to:
  /// **'Downloads in progress'**
  String get n_active;

  /// No description provided for @n_done.
  ///
  /// In en, this message translates to:
  /// **'Finished downloads'**
  String get n_done;

  /// No description provided for @n_failed.
  ///
  /// In en, this message translates to:
  /// **'Failed downloads'**
  String get n_failed;

  /// No description provided for @n_downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {count} files'**
  String n_downloading(String count);

  /// No description provided for @n_completedTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get n_completedTitle;

  /// No description provided for @n_failedTitle.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get n_failedTitle;

  /// No description provided for @n_allPaused.
  ///
  /// In en, this message translates to:
  /// **'Downloads paused'**
  String get n_allPaused;

  /// No description provided for @n_downloadingOf.
  ///
  /// In en, this message translates to:
  /// **'Downloading {running} of {count}'**
  String n_downloadingOf(String running, String count);

  /// No description provided for @n_pausedShort.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get n_pausedShort;

  /// No description provided for @n_pausedAt.
  ///
  /// In en, this message translates to:
  /// **'Stopped at {percent}. It picks up where it left off'**
  String n_pausedAt(String percent);

  /// No description provided for @n_waitWifiShort.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi'**
  String get n_waitWifiShort;

  /// No description provided for @n_waitNetShort.
  ///
  /// In en, this message translates to:
  /// **'Waiting for internet'**
  String get n_waitNetShort;

  /// No description provided for @n_waitWifiHint.
  ///
  /// In en, this message translates to:
  /// **'Carries on by itself once you\'re on Wi-Fi'**
  String get n_waitWifiHint;

  /// No description provided for @n_waitNetHint.
  ///
  /// In en, this message translates to:
  /// **'Carries on by itself once you\'re back online'**
  String get n_waitNetHint;

  /// No description provided for @n_queuedHint.
  ///
  /// In en, this message translates to:
  /// **'Starts after the current downloads'**
  String get n_queuedHint;

  /// No description provided for @n_doneShort.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get n_doneShort;

  /// No description provided for @n_failedShort.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t finish'**
  String get n_failedShort;

  /// No description provided for @n_doneMany.
  ///
  /// In en, this message translates to:
  /// **'{count} downloads finished'**
  String n_doneMany(String count);

  /// No description provided for @n_inLibrary.
  ///
  /// In en, this message translates to:
  /// **'In your library'**
  String get n_inLibrary;

  /// No description provided for @n_openApp.
  ///
  /// In en, this message translates to:
  /// **'Open Shelf'**
  String get n_openApp;

  /// No description provided for @n_openLibrary.
  ///
  /// In en, this message translates to:
  /// **'Open library'**
  String get n_openLibrary;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} days ago'**
  String daysAgo(String n);

  /// No description provided for @lockTitle.
  ///
  /// In en, this message translates to:
  /// **'Shelf is locked'**
  String get lockTitle;

  /// No description provided for @lockBody.
  ///
  /// In en, this message translates to:
  /// **'Downloads keep going in the background. Unlock to see your library.'**
  String get lockBody;

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @lockReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock Shelf?'**
  String get lockReason;

  /// No description provided for @settingsLock.
  ///
  /// In en, this message translates to:
  /// **'Lock with fingerprint'**
  String get settingsLock;

  /// No description provided for @settingsLockBody.
  ///
  /// In en, this message translates to:
  /// **'Protects Shelf. Your files still show in the gallery and music apps.'**
  String get settingsLockBody;

  /// No description provided for @lockUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Set up a screen lock on your device first'**
  String get lockUnavailable;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacy;

  /// No description provided for @settingsPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get settingsPlayback;

  /// No description provided for @settingsLockDesktop.
  ///
  /// In en, this message translates to:
  /// **'Lock with Windows Hello'**
  String get settingsLockDesktop;

  /// No description provided for @lockAfter.
  ///
  /// In en, this message translates to:
  /// **'Lock after'**
  String get lockAfter;

  /// No description provided for @lockNow.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get lockNow;

  /// No description provided for @lockMinute.
  ///
  /// In en, this message translates to:
  /// **'1 min'**
  String get lockMinute;

  /// No description provided for @lockFive.
  ///
  /// In en, this message translates to:
  /// **'5 min'**
  String get lockFive;

  /// No description provided for @unlockHello.
  ///
  /// In en, this message translates to:
  /// **'Unlock with Windows Hello'**
  String get unlockHello;

  /// No description provided for @unlockFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint'**
  String get unlockFingerprint;

  /// No description provided for @settingsLockGroup.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get settingsLockGroup;

  /// No description provided for @settingsQuickAdd.
  ///
  /// In en, this message translates to:
  /// **'Quick add'**
  String get settingsQuickAdd;

  /// No description provided for @settingsBubble.
  ///
  /// In en, this message translates to:
  /// **'Floating bubble'**
  String get settingsBubble;

  /// No description provided for @settingsBubbleBody.
  ///
  /// In en, this message translates to:
  /// **'A small button over other apps. Tap it to download a link.'**
  String get settingsBubbleBody;

  /// No description provided for @bubblePermission.
  ///
  /// In en, this message translates to:
  /// **'Allow \"Display over other apps\" for Shelf, then turn the bubble on again.'**
  String get bubblePermission;

  /// No description provided for @settingsTile.
  ///
  /// In en, this message translates to:
  /// **'Add to Quick Settings'**
  String get settingsTile;

  /// No description provided for @settingsTileBody.
  ///
  /// In en, this message translates to:
  /// **'A \"Download a link\" tile in the notification shade.'**
  String get settingsTileBody;

  /// No description provided for @videoFailed.
  ///
  /// In en, this message translates to:
  /// **'This video can\'t be played here.'**
  String get videoFailed;

  /// No description provided for @seekForward10.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get seekForward10;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @onbStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get onbStart;

  /// No description provided for @onb1Title.
  ///
  /// In en, this message translates to:
  /// **'Your own media shelf'**
  String get onb1Title;

  /// No description provided for @onb1Body.
  ///
  /// In en, this message translates to:
  /// **'Shelf downloads audio and video from direct links and keeps them in one library, offline.'**
  String get onb1Body;

  /// No description provided for @onb2Title.
  ///
  /// In en, this message translates to:
  /// **'Share a link to Shelf'**
  String get onb2Title;

  /// No description provided for @onb2Body.
  ///
  /// In en, this message translates to:
  /// **'In any app, tap Share and pick Shelf. Or paste the link on the home screen.'**
  String get onb2Body;

  /// No description provided for @onb2TitleDesktop.
  ///
  /// In en, this message translates to:
  /// **'Paste and it\'s on the shelf'**
  String get onb2TitleDesktop;

  /// No description provided for @onb2BodyDesktop.
  ///
  /// In en, this message translates to:
  /// **'Copy a link anywhere, then press Ctrl+V in Shelf. Or press Ctrl+Alt+D from any app.'**
  String get onb2BodyDesktop;

  /// No description provided for @onb3Title.
  ///
  /// In en, this message translates to:
  /// **'Add even faster'**
  String get onb3Title;

  /// No description provided for @onb3Body.
  ///
  /// In en, this message translates to:
  /// **'Turn on the floating bubble or add the Quick Settings tile. You can change this later in Settings.'**
  String get onb3Body;

  /// No description provided for @onb3BodyDesktop.
  ///
  /// In en, this message translates to:
  /// **'Keep Shelf in the tray when you close the window, so downloads keep going.'**
  String get onb3BodyDesktop;

  /// No description provided for @onb3KeepTray.
  ///
  /// In en, this message translates to:
  /// **'Keep in tray when closed'**
  String get onb3KeepTray;

  /// No description provided for @trayOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Shelf'**
  String get trayOpen;

  /// No description provided for @trayAddLink.
  ///
  /// In en, this message translates to:
  /// **'Download a link'**
  String get trayAddLink;

  /// No description provided for @trayQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit Shelf'**
  String get trayQuit;

  /// No description provided for @err_siteFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t get the video from this site.'**
  String get err_siteFailed;

  /// No description provided for @act_siteFailed.
  ///
  /// In en, this message translates to:
  /// **'It may be private or removed. Try again, or update the site engine in Settings.'**
  String get act_siteFailed;

  /// No description provided for @aboutDeveloperLabel.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get aboutDeveloperLabel;

  /// No description provided for @aboutFree.
  ///
  /// In en, this message translates to:
  /// **'A free project for everyone. No ads, no accounts, no tracking.'**
  String get aboutFree;

  /// No description provided for @siteAudioOnly.
  ///
  /// In en, this message translates to:
  /// **'Audio only'**
  String get siteAudioOnly;

  /// No description provided for @siteBestVideo.
  ///
  /// In en, this message translates to:
  /// **'Video · best quality'**
  String get siteBestVideo;

  /// No description provided for @siteKbps.
  ///
  /// In en, this message translates to:
  /// **'{n} kbps'**
  String siteKbps(String n);

  /// No description provided for @formatAudioOnly.
  ///
  /// In en, this message translates to:
  /// **'Audio only'**
  String get formatAudioOnly;

  /// No description provided for @siteEngine.
  ///
  /// In en, this message translates to:
  /// **'Site downloads'**
  String get siteEngine;

  /// No description provided for @siteEngineBody.
  ///
  /// In en, this message translates to:
  /// **'Lets Shelf download from YouTube, Facebook, Instagram, TikTok and more. It updates itself every day.'**
  String get siteEngineBody;

  /// No description provided for @siteEngineUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get siteEngineUpdate;

  /// No description provided for @siteEngineGet.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get siteEngineGet;

  /// No description provided for @siteEngineUpdated.
  ///
  /// In en, this message translates to:
  /// **'Site engine updated'**
  String get siteEngineUpdated;

  /// No description provided for @siteEngineUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Site engine is up to date'**
  String get siteEngineUpToDate;

  /// No description provided for @siteEngineFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update. Try again later.'**
  String get siteEngineFailed;

  /// No description provided for @siteEngineMissing.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get siteEngineMissing;

  /// No description provided for @siteEngineVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {v}'**
  String siteEngineVersion(String v);

  /// No description provided for @siteUpdateRetry.
  ///
  /// In en, this message translates to:
  /// **'Update site engine and try again'**
  String get siteUpdateRetry;

  /// No description provided for @siteEngineBroken.
  ///
  /// In en, this message translates to:
  /// **'Not working'**
  String get siteEngineBroken;

  /// No description provided for @siteEngineChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get siteEngineChecking;

  /// No description provided for @storageLine.
  ///
  /// In en, this message translates to:
  /// **'Shelf {used} · {free} free'**
  String storageLine(String used, String free);

  /// No description provided for @storageUsed.
  ///
  /// In en, this message translates to:
  /// **'Shelf {used}'**
  String storageUsed(String used);

  /// No description provided for @playingFrom.
  ///
  /// In en, this message translates to:
  /// **'Playing from'**
  String get playingFrom;

  /// No description provided for @fromLibraryAudio.
  ///
  /// In en, this message translates to:
  /// **'Library · Audio'**
  String get fromLibraryAudio;

  /// No description provided for @fromLibraryVideo.
  ///
  /// In en, this message translates to:
  /// **'Library · Video as audio'**
  String get fromLibraryVideo;

  /// No description provided for @repeatOne.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeatOne;

  /// No description provided for @shuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shuffle;

  /// No description provided for @sleepShort.
  ///
  /// In en, this message translates to:
  /// **'Sleep {time}'**
  String sleepShort(String time);

  /// No description provided for @playerFootnote.
  ///
  /// In en, this message translates to:
  /// **'Keeps playing in the background and on the lock screen · resumes from {pos} if you close it'**
  String playerFootnote(String pos);

  /// No description provided for @minimizePlayer.
  ///
  /// In en, this message translates to:
  /// **'Minimize player'**
  String get minimizePlayer;

  /// No description provided for @positionOf.
  ///
  /// In en, this message translates to:
  /// **'{pos} of {dur}'**
  String positionOf(String pos, String dur);

  /// No description provided for @downloadedWhen.
  ///
  /// In en, this message translates to:
  /// **'Downloaded {when}'**
  String downloadedWhen(String when);

  /// No description provided for @continueAsAudio.
  ///
  /// In en, this message translates to:
  /// **'Continue as audio'**
  String get continueAsAudio;

  /// No description provided for @lockControls.
  ///
  /// In en, this message translates to:
  /// **'Lock screen'**
  String get lockControls;

  /// No description provided for @unlockControls.
  ///
  /// In en, this message translates to:
  /// **'Long-press to unlock'**
  String get unlockControls;

  /// No description provided for @rotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get rotate;

  /// No description provided for @fillScreen.
  ///
  /// In en, this message translates to:
  /// **'Fill screen'**
  String get fillScreen;

  /// No description provided for @fitScreen.
  ///
  /// In en, this message translates to:
  /// **'Fit screen'**
  String get fitScreen;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @seconds10.
  ///
  /// In en, this message translates to:
  /// **'{sign}10 s'**
  String seconds10(String sign);

  /// No description provided for @swipeToClose.
  ///
  /// In en, this message translates to:
  /// **'Swipe to close'**
  String get swipeToClose;

  /// No description provided for @failedShort.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failedShort;

  /// No description provided for @navPlayer.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get navPlayer;

  /// No description provided for @seekPosition.
  ///
  /// In en, this message translates to:
  /// **'Playback position'**
  String get seekPosition;

  /// No description provided for @checkStep1.
  ///
  /// In en, this message translates to:
  /// **'Opening the link…'**
  String get checkStep1;

  /// No description provided for @checkStep2.
  ///
  /// In en, this message translates to:
  /// **'Reading the page…'**
  String get checkStep2;

  /// No description provided for @checkStep3.
  ///
  /// In en, this message translates to:
  /// **'Looking for available qualities…'**
  String get checkStep3;

  /// No description provided for @checkStep4.
  ///
  /// In en, this message translates to:
  /// **'Almost there, some sites take a moment…'**
  String get checkStep4;

  /// No description provided for @checkTip1.
  ///
  /// In en, this message translates to:
  /// **'You can download audio only from any video.'**
  String get checkTip1;

  /// No description provided for @checkTip2.
  ///
  /// In en, this message translates to:
  /// **'Share a link from any app to Shelf and it downloads right away.'**
  String get checkTip2;

  /// No description provided for @checkTip3.
  ///
  /// In en, this message translates to:
  /// **'Downloads keep going when you close the app.'**
  String get checkTip3;

  /// No description provided for @checkTip4.
  ///
  /// In en, this message translates to:
  /// **'Everything you download stays with you offline.'**
  String get checkTip4;

  /// No description provided for @reportGroup.
  ///
  /// In en, this message translates to:
  /// **'Problem report'**
  String get reportGroup;

  /// No description provided for @reportNone.
  ///
  /// In en, this message translates to:
  /// **'No problems recorded. If the app stops suddenly, the reason is saved here.'**
  String get reportNone;

  /// No description provided for @reportFound.
  ///
  /// In en, this message translates to:
  /// **'The reason was saved the last time the app stopped. Copy it and send it to the developer.'**
  String get reportFound;

  /// No description provided for @reportCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get reportCopy;

  /// No description provided for @reportClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get reportClear;

  /// No description provided for @settingsCatcher.
  ///
  /// In en, this message translates to:
  /// **'Shelf catches the link itself'**
  String get settingsCatcher;

  /// No description provided for @settingsCatcherBody.
  ///
  /// In en, this message translates to:
  /// **'Optional. In YouTube, Facebook, Instagram: press Share then “Copy link” and Shelf pops up with the link inside. Needs the Accessibility permission.'**
  String get settingsCatcherBody;

  /// No description provided for @settingsCatcherOn.
  ///
  /// In en, this message translates to:
  /// **'On. Press Share then “Copy link” in any app and Shelf pops up with the link inside.'**
  String get settingsCatcherOn;

  /// No description provided for @settingsCatcherHow.
  ///
  /// In en, this message translates to:
  /// **'Choose “Shelf link catcher” and turn it on. If it is locked: App info, the three dots, “Allow restricted settings”.'**
  String get settingsCatcherHow;

  /// No description provided for @browserTitle.
  ///
  /// In en, this message translates to:
  /// **'Browser'**
  String get browserTitle;

  /// No description provided for @browserHint.
  ///
  /// In en, this message translates to:
  /// **'Type a site address or search'**
  String get browserHint;

  /// No description provided for @browserStartTitle.
  ///
  /// In en, this message translates to:
  /// **'Open the site and play the video'**
  String get browserStartTitle;

  /// No description provided for @browserStartBody.
  ///
  /// In en, this message translates to:
  /// **'As soon as a video or audio plays, the download button below lights up.'**
  String get browserStartBody;

  /// No description provided for @browserFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'What do you want to download?'**
  String get browserFoundTitle;

  /// No description provided for @browserPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing now'**
  String get browserPlaying;

  /// No description provided for @browserVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get browserVideo;

  /// No description provided for @browserAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get browserAudio;

  /// No description provided for @browserThisPage.
  ///
  /// In en, this message translates to:
  /// **'This page'**
  String get browserThisPage;

  /// No description provided for @browserThisPageBody.
  ///
  /// In en, this message translates to:
  /// **'Shelf looks for the video in it'**
  String get browserThisPageBody;

  /// No description provided for @browserOpenPlayer.
  ///
  /// In en, this message translates to:
  /// **'Open the player alone'**
  String get browserOpenPlayer;

  /// No description provided for @browserOpenPlayerBody.
  ///
  /// In en, this message translates to:
  /// **'If the video was not caught, open it here and play it again'**
  String get browserOpenPlayerBody;

  /// No description provided for @browserNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing caught yet. Play the video first.'**
  String get browserNothing;

  /// No description provided for @navBrowser.
  ///
  /// In en, this message translates to:
  /// **'Browser'**
  String get navBrowser;

  /// No description provided for @browserHero.
  ///
  /// In en, this message translates to:
  /// **'Where to?'**
  String get browserHero;

  /// No description provided for @browserHeroBody.
  ///
  /// In en, this message translates to:
  /// **'Open any site, play the video, download it in one tap.'**
  String get browserHeroBody;

  /// No description provided for @browserQuick.
  ///
  /// In en, this message translates to:
  /// **'Quick sites'**
  String get browserQuick;

  /// No description provided for @browserHowTitle.
  ///
  /// In en, this message translates to:
  /// **'How does it work?'**
  String get browserHowTitle;

  /// No description provided for @browserHowBody.
  ///
  /// In en, this message translates to:
  /// **'As soon as a video or audio plays on the page, the download button lights up and takes the very file that is playing.'**
  String get browserHowBody;

  /// No description provided for @browserPrivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Always private'**
  String get browserPrivateTitle;

  /// No description provided for @browserPrivateBody.
  ///
  /// In en, this message translates to:
  /// **'Shelf keeps no history. The page and your sign-ins stay until you close the app, then everything is wiped.'**
  String get browserPrivateBody;

  /// No description provided for @browserPrivateShort.
  ///
  /// In en, this message translates to:
  /// **'Private browsing: no history. Everything is wiped when you close the app.'**
  String get browserPrivateShort;

  /// No description provided for @browserClearNow.
  ///
  /// In en, this message translates to:
  /// **'Clear now'**
  String get browserClearNow;

  /// No description provided for @browserCleared.
  ///
  /// In en, this message translates to:
  /// **'Everything cleared'**
  String get browserCleared;

  /// No description provided for @browserCaught.
  ///
  /// In en, this message translates to:
  /// **'Caught {n}'**
  String browserCaught(Object n);

  /// No description provided for @browserPlayingNow.
  ///
  /// In en, this message translates to:
  /// **'Playing now: {name}'**
  String browserPlayingNow(Object name);

  /// No description provided for @browserDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get browserDownload;

  /// No description provided for @browserPickHint.
  ///
  /// In en, this message translates to:
  /// **'Tick what you want.'**
  String get browserPickHint;

  /// No description provided for @browserSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get browserSelectAll;

  /// No description provided for @browserSelectNone.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get browserSelectNone;

  /// No description provided for @browserDownloadSelected.
  ///
  /// In en, this message translates to:
  /// **'Download selected ({n})'**
  String browserDownloadSelected(Object n);

  /// No description provided for @browserWholePage.
  ///
  /// In en, this message translates to:
  /// **'This whole page'**
  String get browserWholePage;

  /// No description provided for @browserMenuTitle.
  ///
  /// In en, this message translates to:
  /// **'Browser options'**
  String get browserMenuTitle;

  /// No description provided for @browserDesktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop mode'**
  String get browserDesktop;

  /// No description provided for @browserDesktopBody.
  ///
  /// In en, this message translates to:
  /// **'For sites that hide the video on phones'**
  String get browserDesktopBody;

  /// No description provided for @browserReload.
  ///
  /// In en, this message translates to:
  /// **'Reload page'**
  String get browserReload;

  /// No description provided for @browserCopyPage.
  ///
  /// In en, this message translates to:
  /// **'Copy page link'**
  String get browserCopyPage;

  /// No description provided for @browserForward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get browserForward;

  /// No description provided for @browserFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get browserFullscreen;

  /// No description provided for @browserExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get browserExitFullscreen;

  /// No description provided for @browserAdBlock.
  ///
  /// In en, this message translates to:
  /// **'Ad blocker'**
  String get browserAdBlock;

  /// No description provided for @browserAdBlockBody.
  ///
  /// In en, this message translates to:
  /// **'Stops ads and pages that open by themselves'**
  String get browserAdBlockBody;

  /// No description provided for @browserAdBlocked.
  ///
  /// In en, this message translates to:
  /// **'{n} ads blocked on this page'**
  String browserAdBlocked(Object n);

  /// No description provided for @browserPlayInShelf.
  ///
  /// In en, this message translates to:
  /// **'Play in Shelf'**
  String get browserPlayInShelf;

  /// No description provided for @browserBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get browserBack;

  /// No description provided for @browserOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get browserOptions;

  /// No description provided for @browserDownloadVideo.
  ///
  /// In en, this message translates to:
  /// **'Download video'**
  String get browserDownloadVideo;

  /// No description provided for @browserDownloadAudio.
  ///
  /// In en, this message translates to:
  /// **'Download audio'**
  String get browserDownloadAudio;

  /// No description provided for @browserCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get browserCopyLink;

  /// No description provided for @browserOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get browserOpenLink;

  /// No description provided for @browserAdded.
  ///
  /// In en, this message translates to:
  /// **'{n} added to downloads'**
  String browserAdded(Object n);

  /// No description provided for @browserAddFailed.
  ///
  /// In en, this message translates to:
  /// **'{n} did not work'**
  String browserAddFailed(Object n);

  /// No description provided for @browserStream.
  ///
  /// In en, this message translates to:
  /// **'Stream'**
  String get browserStream;

  /// No description provided for @browserImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get browserImage;

  /// No description provided for @browserLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get browserLink;

  /// No description provided for @browserOpenInShelf.
  ///
  /// In en, this message translates to:
  /// **'Open in Shelf browser'**
  String get browserOpenInShelf;

  /// No description provided for @browserGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get browserGo;

  /// No description provided for @greetMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetMorning;

  /// No description provided for @greetDay.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetDay;

  /// No description provided for @greetEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetEvening;

  /// No description provided for @sidebarCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse sidebar'**
  String get sidebarCollapse;

  /// No description provided for @sidebarExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand sidebar'**
  String get sidebarExpand;

  /// No description provided for @developerName.
  ///
  /// In en, this message translates to:
  /// **'Eng. Mohamad Nour Aldeeb'**
  String get developerName;

  /// No description provided for @sidebarAddLink.
  ///
  /// In en, this message translates to:
  /// **'Download a link'**
  String get sidebarAddLink;

  /// No description provided for @sidebarBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get sidebarBrowse;

  /// No description provided for @developerRole.
  ///
  /// In en, this message translates to:
  /// **'Software Engineer'**
  String get developerRole;

  /// No description provided for @contactMe.
  ///
  /// In en, this message translates to:
  /// **'Contact me'**
  String get contactMe;

  /// No description provided for @formatImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get formatImage;

  /// No description provided for @formatFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get formatFile;

  /// No description provided for @filterFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filterFiles;

  /// No description provided for @noFiles.
  ///
  /// In en, this message translates to:
  /// **'No pictures or files yet'**
  String get noFiles;

  /// No description provided for @browserDownloadImage.
  ///
  /// In en, this message translates to:
  /// **'Download image'**
  String get browserDownloadImage;

  /// No description provided for @browserDownloadFile.
  ///
  /// In en, this message translates to:
  /// **'Download file'**
  String get browserDownloadFile;

  /// No description provided for @storageTitle.
  ///
  /// In en, this message translates to:
  /// **'Your shelf'**
  String get storageTitle;

  /// No description provided for @storageSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} files · {video} video · {audio} audio'**
  String storageSummary(Object audio, Object count, Object video);

  /// No description provided for @storageFree.
  ///
  /// In en, this message translates to:
  /// **'{free} free'**
  String storageFree(Object free);

  /// No description provided for @storageVideo.
  ///
  /// In en, this message translates to:
  /// **'Video {size}'**
  String storageVideo(Object size);

  /// No description provided for @storageAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio {size}'**
  String storageAudio(Object size);

  /// No description provided for @storageFiles.
  ///
  /// In en, this message translates to:
  /// **'Pictures & files {size}'**
  String storageFiles(Object size);

  /// No description provided for @saveLocation.
  ///
  /// In en, this message translates to:
  /// **'Saved to'**
  String get saveLocation;

  /// No description provided for @designedBy.
  ///
  /// In en, this message translates to:
  /// **'Design & development'**
  String get designedBy;

  /// No description provided for @madeBy.
  ///
  /// In en, this message translates to:
  /// **'Made with ♥ by {name}'**
  String madeBy(Object name);

  /// No description provided for @aboutAndLicenses.
  ///
  /// In en, this message translates to:
  /// **'About & licenses'**
  String get aboutAndLicenses;

  /// No description provided for @settingsMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get settingsMore;

  /// No description provided for @developerInitial.
  ///
  /// In en, this message translates to:
  /// **'M'**
  String get developerInitial;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @convertToAudio.
  ///
  /// In en, this message translates to:
  /// **'Convert to audio (new copy)'**
  String get convertToAudio;

  /// No description provided for @convertingToAudio.
  ///
  /// In en, this message translates to:
  /// **'Taking the sound out of the video…'**
  String get convertingToAudio;

  /// No description provided for @convertDone.
  ///
  /// In en, this message translates to:
  /// **'The audio copy is in your library'**
  String get convertDone;

  /// No description provided for @convertFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t take the sound out of this video'**
  String get convertFailed;

  /// No description provided for @audioCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'{title} (audio)'**
  String audioCopyTitle(Object title);

  /// No description provided for @saveFolderDefault.
  ///
  /// In en, this message translates to:
  /// **'Default (organized)'**
  String get saveFolderDefault;

  /// No description provided for @saveFolderDefaultBody.
  ///
  /// In en, this message translates to:
  /// **'Video in your Movies folder and audio in Music, each in a Shelf folder'**
  String get saveFolderDefaultBody;

  /// No description provided for @saveFolderCustom.
  ///
  /// In en, this message translates to:
  /// **'A folder you choose'**
  String get saveFolderCustom;

  /// No description provided for @saveFolderCustomDesktop.
  ///
  /// In en, this message translates to:
  /// **'Pick any folder on this computer; it\'s created if missing'**
  String get saveFolderCustomDesktop;

  /// No description provided for @saveFolderCustomAndroid.
  ///
  /// In en, this message translates to:
  /// **'Type a folder name; it\'s created inside Download if missing'**
  String get saveFolderCustomAndroid;

  /// No description provided for @saveFolderChoose.
  ///
  /// In en, this message translates to:
  /// **'Use this folder'**
  String get saveFolderChoose;

  /// No description provided for @saveFolderChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get saveFolderChange;

  /// No description provided for @saveFolderName.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get saveFolderName;

  /// No description provided for @saveFolderCantWrite.
  ///
  /// In en, this message translates to:
  /// **'Can\'t write to this folder. Pick another one.'**
  String get saveFolderCantWrite;

  /// No description provided for @saveFolderPerPlatform.
  ///
  /// In en, this message translates to:
  /// **'A folder per platform'**
  String get saveFolderPerPlatform;

  /// No description provided for @saveFolderPerPlatformBody.
  ///
  /// In en, this message translates to:
  /// **'YouTube apart from Instagram, with video and audio each in its own place'**
  String get saveFolderPerPlatformBody;

  /// No description provided for @saveFolderNote.
  ///
  /// In en, this message translates to:
  /// **'Applies to new downloads. Files you already have stay where they are.'**
  String get saveFolderNote;

  /// No description provided for @browserSiteVideo.
  ///
  /// In en, this message translates to:
  /// **'This page\'s video is ready to download'**
  String get browserSiteVideo;

  /// No description provided for @browserTabs.
  ///
  /// In en, this message translates to:
  /// **'Tabs ({n})'**
  String browserTabs(Object n);

  /// No description provided for @browserNewTab.
  ///
  /// In en, this message translates to:
  /// **'New tab'**
  String get browserNewTab;

  /// No description provided for @browserCloseTab.
  ///
  /// In en, this message translates to:
  /// **'Close tab'**
  String get browserCloseTab;

  /// No description provided for @browserStartPage.
  ///
  /// In en, this message translates to:
  /// **'Start page'**
  String get browserStartPage;

  /// No description provided for @browserGoHome.
  ///
  /// In en, this message translates to:
  /// **'Back to start page'**
  String get browserGoHome;

  /// No description provided for @siteEngineInstalling.
  ///
  /// In en, this message translates to:
  /// **'Getting it for you…'**
  String get siteEngineInstalling;

  /// No description provided for @siteEngineLastCheck.
  ///
  /// In en, this message translates to:
  /// **'Last automatic update: {when}'**
  String siteEngineLastCheck(Object when);

  /// No description provided for @siteRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get siteRetry;

  /// No description provided for @tourSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get tourSkip;

  /// No description provided for @tourBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get tourBack;

  /// No description provided for @tourNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get tourNext;

  /// No description provided for @tourDone.
  ///
  /// In en, this message translates to:
  /// **'Let\'s go'**
  String get tourDone;

  /// No description provided for @tourHomeHiTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Shelf'**
  String get tourHomeHiTitle;

  /// No description provided for @tourHomeHiBody.
  ///
  /// In en, this message translates to:
  /// **'Keep videos, songs, pictures and files here, and have them even with no internet. A quick look around.'**
  String get tourHomeHiBody;

  /// No description provided for @tourHomeAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste a link here'**
  String get tourHomeAddTitle;

  /// No description provided for @tourHomeAddBody.
  ///
  /// In en, this message translates to:
  /// **'Paste any link from YouTube, Instagram, TikTok and more, then tap Download. Pick a quality, or sound only.'**
  String get tourHomeAddBody;

  /// No description provided for @tourHomeShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Or share it to Shelf'**
  String get tourHomeShareTitle;

  /// No description provided for @tourHomeShareBody.
  ///
  /// In en, this message translates to:
  /// **'In any app, tap Share and pick Shelf. The download starts and you stay where you are.'**
  String get tourHomeShareBody;

  /// No description provided for @tourHomeKeysTitle.
  ///
  /// In en, this message translates to:
  /// **'From anywhere'**
  String get tourHomeKeysTitle;

  /// No description provided for @tourHomeKeysBody.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+N opens \"Download a link\" right away, and Shelf picks up a link you copied.'**
  String get tourHomeKeysBody;

  /// No description provided for @tourHomeBrowserTitle.
  ///
  /// In en, this message translates to:
  /// **'Browse and download'**
  String get tourHomeBrowserTitle;

  /// No description provided for @tourHomeBrowserBody.
  ///
  /// In en, this message translates to:
  /// **'Open any site inside Shelf. When a video plays, a download bar shows up at the bottom.'**
  String get tourHomeBrowserBody;

  /// No description provided for @tourHomeLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your library'**
  String get tourHomeLibraryTitle;

  /// No description provided for @tourHomeLibraryBody.
  ///
  /// In en, this message translates to:
  /// **'Everything you downloaded, sorted into video, audio and files, and it keeps playing with the screen off.'**
  String get tourHomeLibraryBody;

  /// No description provided for @tourHomeSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Make it yours'**
  String get tourHomeSettingsTitle;

  /// No description provided for @tourHomeSettingsBody.
  ///
  /// In en, this message translates to:
  /// **'Choose where files go, the look, the language and the app lock in Settings.'**
  String get tourHomeSettingsBody;

  /// No description provided for @tourLibFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter in a tap'**
  String get tourLibFilterTitle;

  /// No description provided for @tourLibFilterBody.
  ///
  /// In en, this message translates to:
  /// **'Pick video, audio or files to see only those.'**
  String get tourLibFilterBody;

  /// No description provided for @tourLibSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get tourLibSearchTitle;

  /// No description provided for @tourLibSearchBody.
  ///
  /// In en, this message translates to:
  /// **'Type any word from the name.'**
  String get tourLibSearchBody;

  /// No description provided for @tourLibSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get tourLibSortTitle;

  /// No description provided for @tourLibSortBody.
  ///
  /// In en, this message translates to:
  /// **'By date added, name or size.'**
  String get tourLibSortBody;

  /// No description provided for @tourLibTouchTitle.
  ///
  /// In en, this message translates to:
  /// **'Tap and hold'**
  String get tourLibTouchTitle;

  /// No description provided for @tourLibTouchBody.
  ///
  /// In en, this message translates to:
  /// **'Tap to play. The options button next to it converts a video to audio, renames, shares or deletes. Hold to select several.'**
  String get tourLibTouchBody;

  /// No description provided for @tourWebAddressTitle.
  ///
  /// In en, this message translates to:
  /// **'Type or search'**
  String get tourWebAddressTitle;

  /// No description provided for @tourWebAddressBody.
  ///
  /// In en, this message translates to:
  /// **'Enter a link, or any words to search for.'**
  String get tourWebAddressBody;

  /// No description provided for @tourWebQuickTitle.
  ///
  /// In en, this message translates to:
  /// **'Your sites, one tap away'**
  String get tourWebQuickTitle;

  /// No description provided for @tourWebQuickBody.
  ///
  /// In en, this message translates to:
  /// **'YouTube, Facebook, Instagram and more are ready here.'**
  String get tourWebQuickBody;

  /// No description provided for @tourWebCatchTitle.
  ///
  /// In en, this message translates to:
  /// **'The download bar'**
  String get tourWebCatchTitle;

  /// No description provided for @tourWebCatchBody.
  ///
  /// In en, this message translates to:
  /// **'When a video plays, or you open a YouTube video, a green bar shows at the bottom. Tap it and pick a quality.'**
  String get tourWebCatchBody;

  /// No description provided for @tourWebHoldTitle.
  ///
  /// In en, this message translates to:
  /// **'Pictures and files'**
  String get tourWebHoldTitle;

  /// No description provided for @tourWebHoldBody.
  ///
  /// In en, this message translates to:
  /// **'Press and hold a picture or a file link (rar, pdf...) to download it.'**
  String get tourWebHoldBody;

  /// No description provided for @tourWebHoldBodyDesk.
  ///
  /// In en, this message translates to:
  /// **'Right-click a picture or a file link (rar, pdf...) to download it.'**
  String get tourWebHoldBodyDesk;

  /// No description provided for @tourWebTabsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tabs and back'**
  String get tourWebTabsTitle;

  /// No description provided for @tourWebTabsBody.
  ///
  /// In en, this message translates to:
  /// **'Open more pages from the tabs button at the top. Back on the first page brings you here.'**
  String get tourWebTabsBody;

  /// No description provided for @tourWebPrivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Always private'**
  String get tourWebPrivateTitle;

  /// No description provided for @tourWebPrivateBody.
  ///
  /// In en, this message translates to:
  /// **'No history, and everything is wiped when you close the app or tap \"Clear now\".'**
  String get tourWebPrivateBody;

  /// No description provided for @tourPlayerBgTitle.
  ///
  /// In en, this message translates to:
  /// **'Keeps playing'**
  String get tourPlayerBgTitle;

  /// No description provided for @tourPlayerBgBody.
  ///
  /// In en, this message translates to:
  /// **'Lock the screen or switch apps; control it from the notification and the lock screen.'**
  String get tourPlayerBgBody;

  /// No description provided for @tourPlayerChipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Speed, repeat and sleep'**
  String get tourPlayerChipsTitle;

  /// No description provided for @tourPlayerChipsBody.
  ///
  /// In en, this message translates to:
  /// **'Below the buttons: change speed, repeat the song, shuffle, or set it to stop on its own.'**
  String get tourPlayerChipsBody;

  /// No description provided for @tourPlayerMiniTitle.
  ///
  /// In en, this message translates to:
  /// **'Shrink it'**
  String get tourPlayerMiniTitle;

  /// No description provided for @tourPlayerMiniBody.
  ///
  /// In en, this message translates to:
  /// **'Swipe down to keep a small player at the bottom while you use the app.'**
  String get tourPlayerMiniBody;

  /// No description provided for @tourVideoSeekTitle.
  ///
  /// In en, this message translates to:
  /// **'Skip and rewind'**
  String get tourVideoSeekTitle;

  /// No description provided for @tourVideoSeekBody.
  ///
  /// In en, this message translates to:
  /// **'Double-tap the right side to skip 10 seconds, the left side to go back. One tap shows the controls.'**
  String get tourVideoSeekBody;

  /// No description provided for @tourVideoSwipeTitle.
  ///
  /// In en, this message translates to:
  /// **'Brightness and volume'**
  String get tourVideoSwipeTitle;

  /// No description provided for @tourVideoSwipeBody.
  ///
  /// In en, this message translates to:
  /// **'Swipe up or down: left side for brightness, right side for volume.'**
  String get tourVideoSwipeBody;

  /// No description provided for @tourVideoAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep listening'**
  String get tourVideoAudioTitle;

  /// No description provided for @tourVideoAudioBody.
  ///
  /// In en, this message translates to:
  /// **'The headphones button carries on as sound only from the same spot, even with the screen off.'**
  String get tourVideoAudioBody;

  /// No description provided for @tourVideoLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Lock the screen'**
  String get tourVideoLockTitle;

  /// No description provided for @tourVideoLockBody.
  ///
  /// In en, this message translates to:
  /// **'The lock button stops stray touches; press and hold it to unlock.'**
  String get tourVideoLockBody;

  /// No description provided for @tourReset.
  ///
  /// In en, this message translates to:
  /// **'Show the tips again'**
  String get tourReset;

  /// No description provided for @tourResetBody.
  ///
  /// In en, this message translates to:
  /// **'Each screen explains itself again the next time it opens.'**
  String get tourResetBody;

  /// No description provided for @tourResetDone.
  ///
  /// In en, this message translates to:
  /// **'Every screen will show its tips again'**
  String get tourResetDone;

  /// No description provided for @navListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get navListen;

  /// No description provided for @listenSub.
  ///
  /// In en, this message translates to:
  /// **'From YouTube without downloading, even with the screen off'**
  String get listenSub;

  /// No description provided for @listenSubShort.
  ///
  /// In en, this message translates to:
  /// **'From YouTube without downloading'**
  String get listenSubShort;

  /// No description provided for @listenHint.
  ///
  /// In en, this message translates to:
  /// **'Search for a song or paste a link'**
  String get listenHint;

  /// No description provided for @listenClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get listenClear;

  /// No description provided for @listenRecent.
  ///
  /// In en, this message translates to:
  /// **'Listened lately'**
  String get listenRecent;

  /// No description provided for @listenClearRecent.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get listenClearRecent;

  /// No description provided for @listenBgTitle.
  ///
  /// In en, this message translates to:
  /// **'Keeps playing'**
  String get listenBgTitle;

  /// No description provided for @listenBgBody.
  ///
  /// In en, this message translates to:
  /// **'Turn the screen off or open another app; control it from the notification and lock screen'**
  String get listenBgBody;

  /// No description provided for @listenSaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Like it? Keep it'**
  String get listenSaveTitle;

  /// No description provided for @listenSaveBody.
  ///
  /// In en, this message translates to:
  /// **'One tap saves it to your library to play offline'**
  String get listenSaveBody;

  /// No description provided for @listenSongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get listenSongs;

  /// No description provided for @listenPodcasts.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get listenPodcasts;

  /// No description provided for @listenLong.
  ///
  /// In en, this message translates to:
  /// **'Long, 20+ min'**
  String get listenLong;

  /// No description provided for @listenPreparing.
  ///
  /// In en, this message translates to:
  /// **'Getting the sound ready…'**
  String get listenPreparing;

  /// No description provided for @listenPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get listenPlaying;

  /// No description provided for @listenPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get listenPaused;

  /// No description provided for @listenSave.
  ///
  /// In en, this message translates to:
  /// **'Save to library'**
  String get listenSave;

  /// No description provided for @listenSaving.
  ///
  /// In en, this message translates to:
  /// **'Getting it ready to download…'**
  String get listenSaving;

  /// No description provided for @listenSaved.
  ///
  /// In en, this message translates to:
  /// **'Download started. It will be in your library when it finishes'**
  String get listenSaved;

  /// No description provided for @listenSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save it now. Try again later.'**
  String get listenSaveFailed;

  /// No description provided for @listenTo.
  ///
  /// In en, this message translates to:
  /// **'Listen to {title}'**
  String listenTo(Object title);

  /// No description provided for @listenNoResults.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get listenNoResults;

  /// No description provided for @listenNoResultsBody.
  ///
  /// In en, this message translates to:
  /// **'Try other words or clear the filters.'**
  String get listenNoResultsBody;

  /// No description provided for @listenSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t search right now'**
  String get listenSearchFailed;

  /// No description provided for @listenOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet'**
  String get listenOffline;

  /// No description provided for @listenOfflineBody.
  ///
  /// In en, this message translates to:
  /// **'Streaming needs internet. What you saved in the library still plays.'**
  String get listenOfflineBody;

  /// No description provided for @openLibrary.
  ///
  /// In en, this message translates to:
  /// **'Open library'**
  String get openLibrary;

  /// No description provided for @listenStreamFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t play this one. Try again, or save it to the library.'**
  String get listenStreamFailed;

  /// No description provided for @listenPaneEmpty.
  ///
  /// In en, this message translates to:
  /// **'Pick something to listen to and it shows here'**
  String get listenPaneEmpty;

  /// No description provided for @fromListen.
  ///
  /// In en, this message translates to:
  /// **'Listen · streaming from YouTube'**
  String get fromListen;

  /// No description provided for @streamFromYoutube.
  ///
  /// In en, this message translates to:
  /// **'Streaming from YouTube'**
  String get streamFromYoutube;

  /// No description provided for @tourListenSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search or paste'**
  String get tourListenSearchTitle;

  /// No description provided for @tourListenSearchBody.
  ///
  /// In en, this message translates to:
  /// **'Type a song or podcast, or paste a YouTube link, and it plays without downloading.'**
  String get tourListenSearchBody;

  /// No description provided for @tourListenBgTitle.
  ///
  /// In en, this message translates to:
  /// **'Even with the screen off'**
  String get tourListenBgTitle;

  /// No description provided for @tourListenBgBody.
  ///
  /// In en, this message translates to:
  /// **'The sound keeps going in the background; control it from the notification and lock screen.'**
  String get tourListenBgBody;

  /// No description provided for @tourListenSaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep what you like'**
  String get tourListenSaveTitle;

  /// No description provided for @tourListenSaveBody.
  ///
  /// In en, this message translates to:
  /// **'The download button next to each result, or in the player, saves it to your library for offline.'**
  String get tourListenSaveBody;

  /// No description provided for @listenModeLabel.
  ///
  /// In en, this message translates to:
  /// **'What to play'**
  String get listenModeLabel;

  /// No description provided for @listenModeAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get listenModeAudio;

  /// No description provided for @listenModeVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get listenModeVideo;

  /// No description provided for @listenSaveVideo.
  ///
  /// In en, this message translates to:
  /// **'Save to library · MP4'**
  String get listenSaveVideo;

  /// No description provided for @listenSaveAudio.
  ///
  /// In en, this message translates to:
  /// **'Save to library · MP3'**
  String get listenSaveAudio;

  /// No description provided for @listenVideoPreparing.
  ///
  /// In en, this message translates to:
  /// **'Getting the video ready…'**
  String get listenVideoPreparing;

  /// No description provided for @listenVideoFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get the video now. The sound keeps playing.'**
  String get listenVideoFailed;

  /// No description provided for @listenAlreadySaved.
  ///
  /// In en, this message translates to:
  /// **'It\'s already in your library'**
  String get listenAlreadySaved;

  /// No description provided for @listenSavingShort.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get listenSavingShort;

  /// No description provided for @listenSavedShort.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get listenSavedShort;

  /// No description provided for @listenDownloadingShort.
  ///
  /// In en, this message translates to:
  /// **'Downloading · {percent}'**
  String listenDownloadingShort(String percent);

  /// No description provided for @listenInLibraryShort.
  ///
  /// In en, this message translates to:
  /// **'In your library'**
  String get listenInLibraryShort;

  /// No description provided for @listenSaveFailedShort.
  ///
  /// In en, this message translates to:
  /// **'Download stopped · try again'**
  String get listenSaveFailedShort;

  /// No description provided for @listenUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get listenUpNext;

  /// No description provided for @listenAutoplay.
  ///
  /// In en, this message translates to:
  /// **'Autoplay'**
  String get listenAutoplay;

  /// No description provided for @listenUpNextEmpty.
  ///
  /// In en, this message translates to:
  /// **'Getting suggestions from YouTube…'**
  String get listenUpNextEmpty;

  /// No description provided for @err_botCheck.
  ///
  /// In en, this message translates to:
  /// **'YouTube wants to confirm you\'re not a bot.'**
  String get err_botCheck;

  /// No description provided for @act_botCheck.
  ///
  /// In en, this message translates to:
  /// **'This usually happens with a VPN on. Turn it off or exclude Shelf from it, then try again. If it keeps happening, add a YouTube cookies file in Settings.'**
  String get act_botCheck;

  /// No description provided for @ytCookies.
  ///
  /// In en, this message translates to:
  /// **'YouTube cookies'**
  String get ytCookies;

  /// No description provided for @ytCookiesBody.
  ///
  /// In en, this message translates to:
  /// **'If YouTube asks to confirm you\'re not a bot, pick a cookies.txt from your browser.'**
  String get ytCookiesBody;

  /// No description provided for @ytCookiesOn.
  ///
  /// In en, this message translates to:
  /// **'On: yt-dlp uses your YouTube account.'**
  String get ytCookiesOn;

  /// No description provided for @ytCookiesClear.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get ytCookiesClear;

  /// No description provided for @ytCookiesBad.
  ///
  /// In en, this message translates to:
  /// **'That file has no YouTube cookies.'**
  String get ytCookiesBad;

  /// No description provided for @dupTitle.
  ///
  /// In en, this message translates to:
  /// **'You already downloaded this'**
  String get dupTitle;

  /// No description provided for @dupBody.
  ///
  /// In en, this message translates to:
  /// **'“{title}” is in your library. Open it, or download it again?'**
  String dupBody(String title);

  /// No description provided for @dupReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace the old one'**
  String get dupReplace;

  /// No description provided for @dupKeepBoth.
  ///
  /// In en, this message translates to:
  /// **'Download another copy'**
  String get dupKeepBoth;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @clearText.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearText;

  /// No description provided for @vpnTip.
  ///
  /// In en, this message translates to:
  /// **'Tip: with a VPN on, YouTube may refuse downloads. If that happens, turn it off or exclude Shelf from it.'**
  String get vpnTip;

  /// No description provided for @proxyTitle.
  ///
  /// In en, this message translates to:
  /// **'Proxy'**
  String get proxyTitle;

  /// No description provided for @proxyNone.
  ///
  /// In en, this message translates to:
  /// **'Automatic: no proxy is on in Windows'**
  String get proxyNone;

  /// No description provided for @proxyAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic: {p}'**
  String proxyAuto(String p);

  /// No description provided for @proxyManualOn.
  ///
  /// In en, this message translates to:
  /// **'Typed: {p}'**
  String proxyManualOn(String p);

  /// No description provided for @proxyHelp.
  ///
  /// In en, this message translates to:
  /// **'Shelf follows the proxy set in Windows (v2rayN, Clash, Psiphon…). If downloads still fail, type the proxy address here. Leave it empty to go back to automatic. The in-app browser picks up a change after Shelf restarts.'**
  String get proxyHelp;

  /// No description provided for @proxyAutoButton.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get proxyAutoButton;

  /// No description provided for @proxySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get proxySave;

  /// No description provided for @proxyBad.
  ///
  /// In en, this message translates to:
  /// **'That address isn\'t valid. Example: 127.0.0.1:10809 or socks5://127.0.0.1:10808'**
  String get proxyBad;

  /// No description provided for @listenExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get listenExplore;

  /// No description provided for @listenCustomize.
  ///
  /// In en, this message translates to:
  /// **'Customize'**
  String get listenCustomize;

  /// No description provided for @listenFromYoutube.
  ///
  /// In en, this message translates to:
  /// **'{sub} · from YouTube'**
  String listenFromYoutube(String sub);

  /// No description provided for @listenAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get listenAll;

  /// No description provided for @listenPlayAll.
  ///
  /// In en, this message translates to:
  /// **'Play all'**
  String get listenPlayAll;

  /// No description provided for @listenSearchIn.
  ///
  /// In en, this message translates to:
  /// **'Search in {name}'**
  String listenSearchIn(String name);

  /// No description provided for @catSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick categories'**
  String get catSettingsTitle;

  /// No description provided for @catSettingsCrumb.
  ///
  /// In en, this message translates to:
  /// **'Settings › Listen'**
  String get catSettingsCrumb;

  /// No description provided for @catShowTitle.
  ///
  /// In en, this message translates to:
  /// **'Show categories in Listen'**
  String get catShowTitle;

  /// No description provided for @catShowBody.
  ///
  /// In en, this message translates to:
  /// **'Instant-search chips under the search box, and the Explore section'**
  String get catShowBody;

  /// No description provided for @catPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what shows and its order'**
  String get catPickTitle;

  /// No description provided for @catCount.
  ///
  /// In en, this message translates to:
  /// **'{shown} of {total}'**
  String catCount(String shown, String total);

  /// No description provided for @catAddCustom.
  ///
  /// In en, this message translates to:
  /// **'Add your own category by search term'**
  String get catAddCustom;

  /// No description provided for @catReset.
  ///
  /// In en, this message translates to:
  /// **'Restore default categories and order'**
  String get catReset;

  /// No description provided for @catName.
  ///
  /// In en, this message translates to:
  /// **'Category name'**
  String get catName;

  /// No description provided for @catQuery.
  ///
  /// In en, this message translates to:
  /// **'Search term'**
  String get catQuery;

  /// No description provided for @catAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get catAdd;

  /// No description provided for @catNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Lectures'**
  String get catNameHint;

  /// No description provided for @catQueryHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. short lectures'**
  String get catQueryHint;

  /// No description provided for @settingsListenGroup.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get settingsListenGroup;

  /// No description provided for @scheduleButton.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get scheduleButton;

  /// No description provided for @whenTitle.
  ///
  /// In en, this message translates to:
  /// **'When do you want it?'**
  String get whenTitle;

  /// No description provided for @whenNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get whenNow;

  /// No description provided for @whenNowBody.
  ///
  /// In en, this message translates to:
  /// **'Starts right away, as usual'**
  String get whenNowBody;

  /// No description provided for @whenTonight.
  ///
  /// In en, this message translates to:
  /// **'Tonight'**
  String get whenTonight;

  /// No description provided for @whenStarts.
  ///
  /// In en, this message translates to:
  /// **'Starts {time}'**
  String whenStarts(String time);

  /// No description provided for @whileCharging.
  ///
  /// In en, this message translates to:
  /// **'while charging'**
  String get whileCharging;

  /// No description provided for @whenCharger.
  ///
  /// In en, this message translates to:
  /// **'When charging'**
  String get whenCharger;

  /// No description provided for @whenChargerBody.
  ///
  /// In en, this message translates to:
  /// **'Starts on its own when you plug in'**
  String get whenChargerBody;

  /// No description provided for @whenAt.
  ///
  /// In en, this message translates to:
  /// **'At a set time'**
  String get whenAt;

  /// No description provided for @whenAtBody.
  ///
  /// In en, this message translates to:
  /// **'Pick the day and time'**
  String get whenAtBody;

  /// No description provided for @dayToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dayToday;

  /// No description provided for @dayTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get dayTomorrow;

  /// No description provided for @dayAfter.
  ///
  /// In en, this message translates to:
  /// **'Day after'**
  String get dayAfter;

  /// No description provided for @timeLabel.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get timeLabel;

  /// No description provided for @periodLabel.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get periodLabel;

  /// No description provided for @periodAm.
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get periodAm;

  /// No description provided for @periodPm.
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get periodPm;

  /// No description provided for @amShort.
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get amShort;

  /// No description provided for @pmShort.
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get pmShort;

  /// No description provided for @scheduleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Schedule download · {when}'**
  String scheduleConfirm(String when);

  /// No description provided for @downloadNow.
  ///
  /// In en, this message translates to:
  /// **'Download now'**
  String get downloadNow;

  /// No description provided for @scheduledDone.
  ///
  /// In en, this message translates to:
  /// **'Scheduled · {when}'**
  String scheduledDone(String when);

  /// No description provided for @tonightAt.
  ///
  /// In en, this message translates to:
  /// **'Tonight {time}'**
  String tonightAt(String time);

  /// No description provided for @todayAt.
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String todayAt(String time);

  /// No description provided for @tomorrowAt.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow {time}'**
  String tomorrowAt(String time);

  /// No description provided for @dayAfterAt.
  ///
  /// In en, this message translates to:
  /// **'Day after tomorrow {time}'**
  String dayAfterAt(String time);

  /// No description provided for @timePassed.
  ///
  /// In en, this message translates to:
  /// **'That time has passed. Pick a later one.'**
  String get timePassed;

  /// No description provided for @sectionScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get sectionScheduled;

  /// No description provided for @scheduleSettings.
  ///
  /// In en, this message translates to:
  /// **'Schedule settings'**
  String get scheduleSettings;

  /// No description provided for @schedStartsTonight.
  ///
  /// In en, this message translates to:
  /// **'Starts tonight {time}'**
  String schedStartsTonight(String time);

  /// No description provided for @schedStartsCharger.
  ///
  /// In en, this message translates to:
  /// **'Starts when charging'**
  String get schedStartsCharger;

  /// No description provided for @schedStartsAt.
  ///
  /// In en, this message translates to:
  /// **'Starts {when}'**
  String schedStartsAt(String when);

  /// No description provided for @filesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{n} files}}'**
  String filesCount(int count, String n);

  /// No description provided for @onlyWhileCharging.
  ///
  /// In en, this message translates to:
  /// **'while charging only'**
  String get onlyWhileCharging;

  /// No description provided for @onlyWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi‑Fi only'**
  String get onlyWifi;

  /// No description provided for @startNow.
  ///
  /// In en, this message translates to:
  /// **'Start now'**
  String get startNow;

  /// No description provided for @holdCharger.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the charger'**
  String get holdCharger;

  /// No description provided for @holdWifi.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi‑Fi'**
  String get holdWifi;

  /// No description provided for @capBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Today\'s limit reached ({size})'**
  String capBannerTitle(String size);

  /// No description provided for @capBannerBody.
  ///
  /// In en, this message translates to:
  /// **'Downloads stopped and go on tomorrow at {time}'**
  String capBannerBody(String time);

  /// No description provided for @capOverride.
  ///
  /// In en, this message translates to:
  /// **'Ignore limit'**
  String get capOverride;

  /// No description provided for @schedTitle.
  ///
  /// In en, this message translates to:
  /// **'Download schedule'**
  String get schedTitle;

  /// No description provided for @schedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When deferred downloads start, and how much data they use'**
  String get schedSubtitle;

  /// No description provided for @schedWhenTitle.
  ///
  /// In en, this message translates to:
  /// **'When do deferred downloads start?'**
  String get schedWhenTitle;

  /// No description provided for @schedNight.
  ///
  /// In en, this message translates to:
  /// **'At night'**
  String get schedNight;

  /// No description provided for @schedNightBody.
  ///
  /// In en, this message translates to:
  /// **'When the phone is usually not in use'**
  String get schedNightBody;

  /// No description provided for @fromLabel.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromLabel;

  /// No description provided for @toLabel.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toLabel;

  /// No description provided for @schedAtBody.
  ///
  /// In en, this message translates to:
  /// **'Pick the hour it starts'**
  String get schedAtBody;

  /// No description provided for @schedConditions.
  ///
  /// In en, this message translates to:
  /// **'Download conditions'**
  String get schedConditions;

  /// No description provided for @schedChargingTitle.
  ///
  /// In en, this message translates to:
  /// **'While charging only'**
  String get schedChargingTitle;

  /// No description provided for @schedChargingBody.
  ///
  /// In en, this message translates to:
  /// **'Stops if the charger is unplugged and goes on when it is back'**
  String get schedChargingBody;

  /// No description provided for @schedWifiTitle.
  ///
  /// In en, this message translates to:
  /// **'Wi‑Fi only'**
  String get schedWifiTitle;

  /// No description provided for @schedWifiBody.
  ///
  /// In en, this message translates to:
  /// **'Doesn\'t use mobile data'**
  String get schedWifiBody;

  /// No description provided for @capTitle.
  ///
  /// In en, this message translates to:
  /// **'Data limit'**
  String get capTitle;

  /// No description provided for @capBody.
  ///
  /// In en, this message translates to:
  /// **'When reached, downloads stop and go on tomorrow'**
  String get capBody;

  /// No description provided for @capNone.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get capNone;

  /// No description provided for @usedToday.
  ///
  /// In en, this message translates to:
  /// **'Used today'**
  String get usedToday;

  /// No description provided for @usedOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {cap}'**
  String usedOf(String used, String cap);

  /// No description provided for @exactTitle.
  ///
  /// In en, this message translates to:
  /// **'Exact start times'**
  String get exactTitle;

  /// No description provided for @exactBody.
  ///
  /// In en, this message translates to:
  /// **'Lets a download start on the minute. Without it, it may start a few minutes late.'**
  String get exactBody;

  /// No description provided for @exactAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get exactAllow;

  /// No description provided for @listPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get listPlaylist;

  /// No description provided for @listChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel'**
  String get listChannel;

  /// No description provided for @videosCount.
  ///
  /// In en, this message translates to:
  /// **'{n} videos'**
  String videosCount(String n);

  /// No description provided for @tabVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get tabVideo;

  /// No description provided for @tabAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio only'**
  String get tabAudio;

  /// No description provided for @qualityForAll.
  ///
  /// In en, this message translates to:
  /// **'Quality for every video'**
  String get qualityForAll;

  /// No description provided for @qualityBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get qualityBest;

  /// No description provided for @qualityNote.
  ///
  /// In en, this message translates to:
  /// **'If a video doesn\'t have it, the closest quality is used'**
  String get qualityNote;

  /// No description provided for @listVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get listVideos;

  /// No description provided for @listPicked.
  ///
  /// In en, this message translates to:
  /// **'{n} of {total}'**
  String listPicked(String n, String total);

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @selectNone.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get selectNone;

  /// No description provided for @folderByList.
  ///
  /// In en, this message translates to:
  /// **'Folder named after the list'**
  String get folderByList;

  /// No description provided for @folderPath.
  ///
  /// In en, this message translates to:
  /// **'Library › {name}'**
  String folderPath(String name);

  /// No description provided for @numberFiles.
  ///
  /// In en, this message translates to:
  /// **'Number the files in order'**
  String get numberFiles;

  /// No description provided for @listDownload.
  ///
  /// In en, this message translates to:
  /// **'Download {n} videos · ≈ {size}'**
  String listDownload(String n, String size);

  /// No description provided for @listDownloadAudio.
  ///
  /// In en, this message translates to:
  /// **'Download {n} audio files · ≈ {size}'**
  String listDownloadAudio(String n, String size);

  /// No description provided for @scopeLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest {n}'**
  String scopeLatest(String n);

  /// No description provided for @scopeMonth.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get scopeMonth;

  /// No description provided for @scopeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get scopeAll;

  /// No description provided for @listReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the list…'**
  String get listReading;

  /// No description provided for @listAdded.
  ///
  /// In en, this message translates to:
  /// **'{n} added to downloads'**
  String listAdded(String n);

  /// No description provided for @listNothing.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one video'**
  String get listNothing;

  /// No description provided for @groupProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} · {size}'**
  String groupProgress(String done, String total, String size);

  /// No description provided for @groupSpeedEta.
  ///
  /// In en, this message translates to:
  /// **'{speed} · {eta} left'**
  String groupSpeedEta(String speed, String eta);

  /// No description provided for @groupSeeAll.
  ///
  /// In en, this message translates to:
  /// **'Show all videos ({n})'**
  String groupSeeAll(String n);

  /// No description provided for @fallbackNote.
  ///
  /// In en, this message translates to:
  /// **'{wanted} missing, got {got}'**
  String fallbackNote(String wanted, String got);

  /// No description provided for @waitingShort.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get waitingShort;

  /// No description provided for @latestVideos.
  ///
  /// In en, this message translates to:
  /// **'Latest {n} videos'**
  String latestVideos(String n);

  /// No description provided for @groupAll.
  ///
  /// In en, this message translates to:
  /// **'Whole list'**
  String get groupAll;

  /// No description provided for @groupCancelAll.
  ///
  /// In en, this message translates to:
  /// **'Cancel the rest'**
  String get groupCancelAll;

  /// No description provided for @saverTitle.
  ///
  /// In en, this message translates to:
  /// **'Data saver'**
  String get saverTitle;

  /// No description provided for @saverSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lower quality on its own on a weak connection or a mobile plan'**
  String get saverSubtitle;

  /// No description provided for @saverSwitch.
  ///
  /// In en, this message translates to:
  /// **'Data saver mode'**
  String get saverSwitch;

  /// No description provided for @saverActiveNow.
  ///
  /// In en, this message translates to:
  /// **'On now · {why}'**
  String saverActiveNow(String why);

  /// No description provided for @saverIdle.
  ///
  /// In en, this message translates to:
  /// **'Ready · not needed now'**
  String get saverIdle;

  /// No description provided for @saverOffState.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get saverOffState;

  /// No description provided for @connNow.
  ///
  /// In en, this message translates to:
  /// **'Connection now'**
  String get connNow;

  /// No description provided for @savedMonth.
  ///
  /// In en, this message translates to:
  /// **'Saved this month'**
  String get savedMonth;

  /// No description provided for @connWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get connWeak;

  /// No description provided for @connMid.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get connMid;

  /// No description provided for @connGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get connGood;

  /// No description provided for @connOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get connOffline;

  /// No description provided for @connCellular.
  ///
  /// In en, this message translates to:
  /// **'Mobile data'**
  String get connCellular;

  /// No description provided for @connWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi‑Fi'**
  String get connWifi;

  /// No description provided for @saverWhen.
  ///
  /// In en, this message translates to:
  /// **'When does it work?'**
  String get saverWhen;

  /// No description provided for @saverAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatically'**
  String get saverAuto;

  /// No description provided for @saverAutoBody.
  ///
  /// In en, this message translates to:
  /// **'On a weak connection or on mobile data'**
  String get saverAutoBody;

  /// No description provided for @saverMobile.
  ///
  /// In en, this message translates to:
  /// **'On mobile data only'**
  String get saverMobile;

  /// No description provided for @saverMobileBody.
  ///
  /// In en, this message translates to:
  /// **'Not on Wi‑Fi'**
  String get saverMobileBody;

  /// No description provided for @saverAlways.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get saverAlways;

  /// No description provided for @saverAlwaysBody.
  ///
  /// In en, this message translates to:
  /// **'Even on fast Wi‑Fi'**
  String get saverAlwaysBody;

  /// No description provided for @saverMax.
  ///
  /// In en, this message translates to:
  /// **'Highest quality while saving'**
  String get saverMax;

  /// No description provided for @perHour.
  ///
  /// In en, this message translates to:
  /// **'≈ {size}/h'**
  String perHour(String size);

  /// No description provided for @saverMaxNote.
  ///
  /// In en, this message translates to:
  /// **'For watching and downloading. Audio downloads at 128k.'**
  String get saverMaxNote;

  /// No description provided for @saverThumbs.
  ///
  /// In en, this message translates to:
  /// **'Lighter thumbnails'**
  String get saverThumbs;

  /// No description provided for @saverThumbsBody.
  ///
  /// In en, this message translates to:
  /// **'In search and results'**
  String get saverThumbsBody;

  /// No description provided for @saverToastWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak connection, so we lowered the quality to {q}'**
  String saverToastWeak(String q);

  /// No description provided for @saverToastMobile.
  ///
  /// In en, this message translates to:
  /// **'On mobile data, so we lowered the quality to {q}'**
  String saverToastMobile(String q);

  /// No description provided for @saverToastBody.
  ///
  /// In en, this message translates to:
  /// **'Data saver · we\'ll raise it when it improves'**
  String get saverToastBody;

  /// No description provided for @saverPicked.
  ///
  /// In en, this message translates to:
  /// **'Data saver chose {q}'**
  String saverPicked(String q);

  /// No description provided for @whyWeak.
  ///
  /// In en, this message translates to:
  /// **'weak connection'**
  String get whyWeak;

  /// No description provided for @whyCellular.
  ///
  /// In en, this message translates to:
  /// **'mobile data'**
  String get whyCellular;

  /// No description provided for @whyAlways.
  ///
  /// In en, this message translates to:
  /// **'always'**
  String get whyAlways;

  /// No description provided for @catEditTags.
  ///
  /// In en, this message translates to:
  /// **'Suggestions inside the category'**
  String get catEditTags;

  /// No description provided for @catTagsBody.
  ///
  /// In en, this message translates to:
  /// **'These chips show at the top of the category; each adds its words to the search. Drag to reorder.'**
  String get catTagsBody;

  /// No description provided for @catAddTag.
  ///
  /// In en, this message translates to:
  /// **'Add a suggestion'**
  String get catAddTag;

  /// No description provided for @catTagLabel.
  ///
  /// In en, this message translates to:
  /// **'Chip name'**
  String get catTagLabel;

  /// No description provided for @catTagLabelHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Yasser Al-Dosari'**
  String get catTagLabelHint;

  /// No description provided for @catTagWords.
  ///
  /// In en, this message translates to:
  /// **'Search words (optional)'**
  String get catTagWords;

  /// No description provided for @catTagWordsHelp.
  ///
  /// In en, this message translates to:
  /// **'Left empty, the chip name is used'**
  String get catTagWordsHelp;

  /// No description provided for @catTagsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No suggestions yet. Add the first chip.'**
  String get catTagsEmpty;

  /// No description provided for @catTagsReset.
  ///
  /// In en, this message translates to:
  /// **'Restore default suggestions'**
  String get catTagsReset;

  /// No description provided for @libAudio.
  ///
  /// In en, this message translates to:
  /// **'My audio'**
  String get libAudio;

  /// No description provided for @libDevice.
  ///
  /// In en, this message translates to:
  /// **'Songs on this device'**
  String get libDevice;

  /// No description provided for @libVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get libVideos;

  /// No description provided for @libFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get libFiles;

  /// No description provided for @libMyPlaylists.
  ///
  /// In en, this message translates to:
  /// **'My playlists'**
  String get libMyPlaylists;

  /// No description provided for @libContinue.
  ///
  /// In en, this message translates to:
  /// **'Pick up where you left off'**
  String get libContinue;

  /// No description provided for @libRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get libRecent;

  /// No description provided for @libSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get libSeeAll;

  /// No description provided for @libOnDevice.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get libOnDevice;

  /// No description provided for @libFree.
  ///
  /// In en, this message translates to:
  /// **'{size} free'**
  String libFree(String size);

  /// No description provided for @libLeft.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String libLeft(String time);

  /// No description provided for @libClips.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 clip} other{{count} clips}}'**
  String libClips(int count);

  /// No description provided for @libVideoCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 video} other{{count} videos}}'**
  String libVideoCount(int count);

  /// No description provided for @libSongs.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}}'**
  String libSongs(int count);

  /// No description provided for @libFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String libFileCount(int count);

  /// No description provided for @libFromPhone.
  ///
  /// In en, this message translates to:
  /// **'on the phone'**
  String get libFromPhone;

  /// No description provided for @libFromPc.
  ///
  /// In en, this message translates to:
  /// **'in your Music folder'**
  String get libFromPc;

  /// No description provided for @libPlayAll.
  ///
  /// In en, this message translates to:
  /// **'Play all'**
  String get libPlayAll;

  /// No description provided for @libPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get libPlay;

  /// No description provided for @libAudioHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Everything you saved to listen to'**
  String get libAudioHeroTitle;

  /// No description provided for @libAudioHeroSub.
  ///
  /// In en, this message translates to:
  /// **'Works offline · picks up where you stopped'**
  String get libAudioHeroSub;

  /// No description provided for @libUnfinished.
  ///
  /// In en, this message translates to:
  /// **'Not finished'**
  String get libUnfinished;

  /// No description provided for @libArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get libArtists;

  /// No description provided for @libAllClips.
  ///
  /// In en, this message translates to:
  /// **'All clips'**
  String get libAllClips;

  /// No description provided for @libAllVideos.
  ///
  /// In en, this message translates to:
  /// **'All videos'**
  String get libAllVideos;

  /// No description provided for @libWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get libWatching;

  /// No description provided for @libUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Not watched'**
  String get libUnwatched;

  /// No description provided for @libContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get libContinueWatching;

  /// No description provided for @libDeviceHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'The music already on your device'**
  String get libDeviceHeroTitle;

  /// No description provided for @libDeviceHeroSub.
  ///
  /// In en, this message translates to:
  /// **'Played where it is · nothing is copied'**
  String get libDeviceHeroSub;

  /// No description provided for @libSongsTab.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get libSongsTab;

  /// No description provided for @libArtistsTab.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get libArtistsTab;

  /// No description provided for @libAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get libAlbums;

  /// No description provided for @libFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get libFolders;

  /// No description provided for @libDevicePermTitle.
  ///
  /// In en, this message translates to:
  /// **'Let Shelf read your songs'**
  String get libDevicePermTitle;

  /// No description provided for @libDevicePermBody.
  ///
  /// In en, this message translates to:
  /// **'To play the songs already on your phone inside Shelf. Nothing is copied or uploaded.'**
  String get libDevicePermBody;

  /// No description provided for @libDeviceAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get libDeviceAllow;

  /// No description provided for @libDeviceDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission denied. You can allow it in the phone\'s Settings › Apps › Shelf › Permissions.'**
  String get libDeviceDenied;

  /// No description provided for @libDeviceNone.
  ///
  /// In en, this message translates to:
  /// **'No songs found on this device'**
  String get libDeviceNone;

  /// No description provided for @libNewPlaylist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get libNewPlaylist;

  /// No description provided for @libPlaylistName.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get libPlaylistName;

  /// No description provided for @libCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get libCreate;

  /// No description provided for @libAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get libAddToPlaylist;

  /// No description provided for @libDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get libDone;

  /// No description provided for @libMine.
  ///
  /// In en, this message translates to:
  /// **'Made by you'**
  String get libMine;

  /// No description provided for @libFromShelfN.
  ///
  /// In en, this message translates to:
  /// **'{n} from Shelf'**
  String libFromShelfN(String n);

  /// No description provided for @libFromDeviceN.
  ///
  /// In en, this message translates to:
  /// **'{n} from the device'**
  String libFromDeviceN(String n);

  /// No description provided for @libFromShelfTag.
  ///
  /// In en, this message translates to:
  /// **'in Shelf'**
  String get libFromShelfTag;

  /// No description provided for @libFromDeviceTag.
  ///
  /// In en, this message translates to:
  /// **'on the device'**
  String get libFromDeviceTag;

  /// No description provided for @libAddSongs.
  ///
  /// In en, this message translates to:
  /// **'Add songs from your library or device'**
  String get libAddSongs;

  /// No description provided for @libDragToReorder.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder'**
  String get libDragToReorder;

  /// No description provided for @libRenamePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Rename playlist'**
  String get libRenamePlaylist;

  /// No description provided for @libDeletePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get libDeletePlaylist;

  /// No description provided for @libDeletePlaylistQ.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”? The songs themselves stay in your library and on your device.'**
  String libDeletePlaylistQ(String name);

  /// No description provided for @libRemoveFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get libRemoveFromPlaylist;

  /// No description provided for @libPlaylistEmpty.
  ///
  /// In en, this message translates to:
  /// **'This playlist is empty. Add songs from your library or device.'**
  String get libPlaylistEmpty;

  /// No description provided for @libPickSongs.
  ///
  /// In en, this message translates to:
  /// **'Pick songs'**
  String get libPickSongs;

  /// No description provided for @libAddN.
  ///
  /// In en, this message translates to:
  /// **'Add ({n})'**
  String libAddN(String n);

  /// No description provided for @libPlaylistsSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to {n} playlists'**
  String libPlaylistsSaved(String n);

  /// No description provided for @libEverything.
  ///
  /// In en, this message translates to:
  /// **'All files'**
  String get libEverything;

  /// No description provided for @libNoContinue.
  ///
  /// In en, this message translates to:
  /// **'Nothing in progress'**
  String get libNoContinue;
}

class _SDelegate extends LocalizationsDelegate<S> {
  const _SDelegate();

  @override
  Future<S> load(Locale locale) {
    return SynchronousFuture<S>(lookupS(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_SDelegate old) => false;
}

S lookupS(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return SAr();
    case 'en':
      return SEn();
  }

  throw FlutterError(
    'S.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

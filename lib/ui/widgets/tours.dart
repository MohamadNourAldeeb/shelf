import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'tour.dart';

/// What each screen says the first time it opens (George, 0.4.1).

List<TourStep> homeTour(S l) => [
  TourStep(
    icon: Icons.waving_hand_rounded,
    title: l.tourHomeHiTitle,
    body: l.tourHomeHiBody,
  ),
  TourStep(
    anchor: 'home.add',
    icon: Icons.link_rounded,
    title: l.tourHomeAddTitle,
    body: l.tourHomeAddBody,
  ),
  TourStep(
    icon: Platform.isWindows ? Icons.keyboard_rounded : Icons.ios_share_rounded,
    title: Platform.isWindows ? l.tourHomeKeysTitle : l.tourHomeShareTitle,
    body: Platform.isWindows ? l.tourHomeKeysBody : l.tourHomeShareBody,
  ),
  TourStep(
    anchor: 'nav.browser',
    icon: Icons.public_rounded,
    title: l.tourHomeBrowserTitle,
    body: l.tourHomeBrowserBody,
  ),
  TourStep(
    anchor: 'nav.library',
    icon: Icons.video_library_rounded,
    title: l.tourHomeLibraryTitle,
    body: l.tourHomeLibraryBody,
  ),
  TourStep(
    anchor: 'nav.settings',
    icon: Icons.tune_rounded,
    title: l.tourHomeSettingsTitle,
    body: l.tourHomeSettingsBody,
  ),
];

List<TourStep> libraryTour(S l) => [
  TourStep(
    anchor: 'library.filters',
    icon: Icons.filter_list_rounded,
    title: l.tourLibFilterTitle,
    body: l.tourLibFilterBody,
  ),
  TourStep(
    anchor: 'library.search',
    icon: Icons.search_rounded,
    title: l.tourLibSearchTitle,
    body: l.tourLibSearchBody,
  ),
  TourStep(
    anchor: 'library.sort',
    icon: Icons.sort_rounded,
    title: l.tourLibSortTitle,
    body: l.tourLibSortBody,
  ),
  TourStep(
    icon: Icons.touch_app_rounded,
    title: l.tourLibTouchTitle,
    body: l.tourLibTouchBody,
  ),
];

List<TourStep> browserTour(S l) => [
  TourStep(
    anchor: 'browser.address',
    icon: Icons.travel_explore_rounded,
    title: l.tourWebAddressTitle,
    body: l.tourWebAddressBody,
  ),
  TourStep(
    anchor: 'browser.quick',
    icon: Icons.apps_rounded,
    title: l.tourWebQuickTitle,
    body: l.tourWebQuickBody,
  ),
  TourStep(
    icon: Icons.download_rounded,
    title: l.tourWebCatchTitle,
    body: l.tourWebCatchBody,
  ),
  TourStep(
    icon: Platform.isWindows ? Icons.mouse_rounded : Icons.touch_app_rounded,
    title: l.tourWebHoldTitle,
    body: Platform.isWindows ? l.tourWebHoldBodyDesk : l.tourWebHoldBody,
  ),
  TourStep(
    icon: Icons.tab_rounded,
    title: l.tourWebTabsTitle,
    body: l.tourWebTabsBody,
  ),
  TourStep(
    icon: Icons.verified_user_outlined,
    title: l.tourWebPrivateTitle,
    body: l.tourWebPrivateBody,
  ),
];

List<TourStep> playerTour(S l) => [
  TourStep(
    icon: Icons.headphones_rounded,
    title: l.tourPlayerBgTitle,
    body: l.tourPlayerBgBody,
  ),
  TourStep(
    icon: Icons.bedtime_rounded,
    title: l.tourPlayerChipsTitle,
    body: l.tourPlayerChipsBody,
  ),
  TourStep(
    icon: Icons.keyboard_arrow_down_rounded,
    title: l.tourPlayerMiniTitle,
    body: l.tourPlayerMiniBody,
  ),
];

List<TourStep> videoTour(S l) => [
  TourStep(
    icon: Icons.touch_app_rounded,
    title: l.tourVideoSeekTitle,
    body: l.tourVideoSeekBody,
  ),
  if (!Platform.isWindows)
    TourStep(
      icon: Icons.swap_vert_rounded,
      title: l.tourVideoSwipeTitle,
      body: l.tourVideoSwipeBody,
    ),
  TourStep(
    icon: Icons.headphones_rounded,
    title: l.tourVideoAudioTitle,
    body: l.tourVideoAudioBody,
  ),
  if (!Platform.isWindows)
    TourStep(
      icon: Icons.lock_outline_rounded,
      title: l.tourVideoLockTitle,
      body: l.tourVideoLockBody,
    ),
];

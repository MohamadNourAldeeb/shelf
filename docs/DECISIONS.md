# Coding decisions and open gaps

architecture.md, risks.md and roadmap.md were not written, so these calls
were made in code. Each one is easy to revisit.

## Decisions

| # | Decision | Why |
|---|---|---|
| C1 | **One Dart download engine for both platforms** (requirements open question 6). Native code only for what Dart can't do. | One implementation to test. The engine runs on plain `dart:io` `HttpClient`, so no HTTP dependency. |
| C2 | **Android background = foreground service (`dataSync`) + the cached Flutter engine** from audio_service. The Dart engine keeps running after the activity is gone; the service only owns the ongoing notification. | No second engine in Kotlin. Android 15+ gives `dataSync` a daily budget; on timeout the service pauses everything cleanly (`onTimeout`). A user-initiated data transfer job is the follow-up if the budget becomes a problem. |
| C3 | **Partial data in app-private storage, then copied into MediaStore** (`Music/Shelf`, `Movies/Shelf`) through a pending entry, and the partial deleted. | Simple and robust under scoped storage. Cost: a finished file briefly needs 2× its size at the moment of publishing. Writing straight into the pending MediaStore entry is the optimisation if that matters. |
| C4 | **Windows: `.part` next to the final file**, renamed on completion. Music/Videos folders are read from the registry (User Shell Folders), so OneDrive-redirected folders work. | Section 3A. |
| C5 | **SQLite via sqflite** (sqflite_common_ffi on Windows). Tables: `items` (queue + library in one table, state column), `segments` (parts, cascade delete), `settings` (key/value). WAL mode. Schema in `lib/data/database.dart`. | Boring, fast for 2,000+ rows, survives process death. |
| C6 | **State with `ChangeNotifier` + `ListenableBuilder`**, no state-management package. | Zero dependency; the app has three controllers (engine, library, player). |
| C7 | **Player: just_audio + audio_service** (Android media notification, lock screen, headset buttons) and **just_audio_media_kit** on Windows. Next/previous follow the visible library order; speed, sleep timer, resume position are stored. Videos open in the default player and have **"Play as audio"** for background listening. | George asked for background audio with a media notification. |
| C8 | **App lock with local_auth** (fingerprint/face/device PIN; Windows Hello). Lock after: immediately / 1 min (default) / 5 min. With the lock on: `FLAG_SECURE` and notification names hidden on the lock screen. | George's request, design §6B. `MainActivity` is a `FlutterFragmentActivity` for this. |
| C9 | **Sizes formatted in Dart** (decimal units, Arabic unit names م.ب) instead of the OS formatter (design X10). Digits follow the OS numbering system (Android ICU `NumberingSystem`, Windows `NumShape`). | Synchronous formatting inside lists; same output on both platforms. |
| C10 | **Package name `app.shelf.android`** (requirements open question 1 proposal). | Permanent once installed: change it before the first install if you prefer another. |
| C11 | **Cairo** bundled as 4 static weights (400/500/600/700, ~370 KB total) instead of the variable font. | The variable file wasn't reachable from this environment; size is within budget. Swap later without code changes. |
| C12 | **window_manager 0.7 legacy API** for the custom title bar, close interception and taskbar progress. | The new native API is very fresh; the legacy one is the documented 0.5-compatible path. |
| C13 | The background is the glow + dot grid from design §5.1 (`lib/core/theme/background.dart`). | Approved by George (design X15). |
| C14 | Logo: the approved "books" mark (`assets/logo/mark.svg`, drawn with flutter_svg). Launcher icons (Android adaptive + monochrome, Windows `.ico`) are generated from it. | Approved by George (design X15). |
| C15 | **minSdk 31 (Android 12+)**. | George's choice. Avoids API guards in the Kotlin and storage code. |
| C16 | **Release signing**: `android/app/build.gradle.kts` reads `key.properties` from `SHELF_KEY_PROPERTIES` or `/mnt/project-files/signing/key.properties`; falls back to debug signing only if missing. The keystore and passwords are never in the source or a zip. | George's build brief: same applicationId and key for every build so updates install over the old app. |
| C17 | **The add sheet over other apps runs in its own small Flutter engine** (`OverlayActivity`, Dart entry `overlayMain`) with only sqflite + path_provider registered. It writes the item to the shared database and wakes the main engine (`ShelfBridge.ensureMainEngine`, headless if the app is closed), which downloads it. Share, open-with, the Quick Settings tile and the bubble all open it. | The user stays in the app they were in (design O1). Not registering audio_service in the overlay engine keeps the main player untouched. |

| C18 | **In-app video player with video_player** (ExoPlayer on Android, video_player_win on Windows). Resume position, ±10 s, double-tap seek, speed, "open in another app". | Official plugin, no extra native libraries on Android (media_kit video would add ~20 MB). |
| C19 | **Windows quick add = the main window**, brought up by the tray menu or the global shortcut **Ctrl+Alt+D**, with the add sheet open and the clipboard link filled in. No separate always-on-top window yet. Closing with "keep in tray" hides the window; the tray icon stays. | Flutter multi-window is still experimental. Same result in one step. |
| C20 | **Windows media keys** are registered as global hotkeys only while Shelf is playing, then released. Toasts via local_notifier with Open / Show in folder / Retry actions. | No SMTC package without a Rust toolchain at build time. Holding the keys only during playback leaves them to other players otherwise. |

| C21 | **Site links via yt-dlp** (pulled forward from Phase 2 at George's request). Android: youtubedl-android 0.18.1 (bundled Python, yt-dlp, ffmpeg; `useLegacyPackaging` so they run from nativeLibraryDir; arm64 + armv7 only). Windows: `yt-dlp.exe` from the app folder, PATH, or downloaded from the official GitHub release via Settings; ffmpeg optional. Known hosts go straight to yt-dlp; other pages fall back to it when the probe says "not media". yt-dlp also does the download (into `partials/site-<id>/`), then the file is published like any other. The sheet offers qualities (H.264+AAC preferred, merged to MP4) and "audio only" (M4A). Settings → "Site downloads" updates yt-dlp. | Site streams expire and are split into video and audio; yt-dlp handles that and keeps up with site changes. |
| C23 | **yt-dlp stays current on its own** (0.3.1): at start, if not checked for 3 days, Shelf updates yt-dlp from the official GitHub release; after a site failure it updates once and retries. The add sheet shows yt-dlp's raw error with a copy button and "update and try again". Requests use a persistent `--cache-dir` and `--remote-components ejs:github`. | 0.3.0 failed on YouTube and Facebook: youtubedl-android 0.18.1 bundles yt-dlp 2025.11.12 (Python 3.12), over a year old by now, and sites change often. |
| C24 | **R8 minification is off** for release (0.3.2). | With it on, 0.3.1 failed at yt-dlp init with `NoClassDefFoundError: bw` on George's phone. The app's code is Dart (AOT), so shrinking Java/Kotlin saves little. |
| C22 | **About shows the developer, Mohamad Nour Aldeeb (محمد نور الديب)**, and that Shelf is free for everyone, with no ads. | George's request. |

## Not done yet (next steps)

Android
- "Audio only" extraction from a direct video (FR-43, *should*): needs a native MediaExtractor/MediaMuxer step.
- Save a copy via SAF (FR-42, *should*).
- Auto-resume after reboot (boot receiver). Today the queue resumes when the app next opens.
- Real thumbnails (video frame / album art). Tiles use the coloured type icon.

Windows
- A separate always-on-top quick-add window (today the main window opens with the sheet, C19). SMTC panel (title in the Windows volume flyout).
- Drag-and-drop of links onto the window.
- Network change detection and metered flag (currently assumed unmetered; offline is detected when a download fails).

Both
- The full "drop onto the shelf" choreography (§6.4.1): today the sheet shows the springy check and closes.
- Measure APK and installer size against the budgets (NFR-2).

## Build status

- `flutter analyze`: no issues. `flutter test`: 34 tests pass (engine against a local HTTP server, helpers, UI smoke tests in Arabic/English × phone/desktop × dark/light).
- The Android APK was **not** built here: the cloud environment's network policy blocks the Android SDK download host (dl.google.com). Kotlin code is therefore uncompiled. The Windows build needs a Windows machine (or a Windows CI runner).

## C25 · NewPipeExtractor as the fast path for YouTube (0.3.3)
George asked for a second, faster download library next to yt-dlp. On
Android, YouTube links are resolved by NewPipeExtractor v0.27.1 (JitPack, its
official home; the repository is limited to that group). `FastEngine.kt`
answers in the `yt-dlp -J` JSON shape, so Dart is unchanged. Downloads use 4
connections with 4 MB ranged requests and resume from a chunk list; H.264 +
AAC are joined with Android's MediaMuxer (no ffmpeg run). Heights that only
exist in VP9/AV1, other sites, and any error fall back to yt-dlp. The reason
for the last fallback shows in Settings → Problem report. Needs core library
desugaring (`desugar_jdk_libs_nio`) because minSdk is 31.

## C26 · 0.3.3 design pass
Home, player, mini player, video player and the bottom bar were rebuilt
from the approved canvas (Main, Player, Library, Video, Notifications).
Departures: the raised circle in the bottom bar slides to the pressed item
(George's request); the video player adds volume by vertical swipe, fill
screen and a volume button that the mockup doesn't show (his request);
brightness swipe is not included. Media notification buttons are −10 s,
play/pause, +10 s; cover art is a generated colour tile so Android tints it.
`StaggerIn` now plays on every visit (700 ms, emphasized curve).

## C27 · Problem report
Kotlin `CrashLog` (last uncaught exception) and Dart `ErrorLog` (last
uncaught Dart error) are kept on the device only and shown in Settings with
copy and clear. Nothing is sent.

## C28 · 0.3.4 fixes from George's problem report (Android 16, HyperOS)
- OverlayActivity.onDestroy: engine destroy is guarded (it was already
  detached: "FlutterJNI is not attached to native").
- VideoScreen: the repository is looked up in didChangeDependencies, not in
  dispose (inherited widgets can't be read while unmounting).
- Downloads notification: shown at once (FOREGROUND_SERVICE_IMMEDIATE),
  removed with the service when nothing is left (it stayed at the last
  percent), settled again 800 ms later. The service holds a partial wake
  lock and a Wi-Fi lock while downloads are active, so they keep going with
  the app in the background.
- File names: quotes are dropped and a leading "_" or space is removed.

## C29 · 0.3.5 and 0.3.6 (George, 9 Dec)

- Leaving a video: the player is paused and disposed first, and the app goes
  back to portrait. In 0.3.3 an exception in dispose left the sound playing
  and the app sideways.
- Bottom bar: the circle sits on the current page (Home at start) and only
  hops to Download for a moment when pressed.
- Share sheet: a sharing shortcut (res/xml/shortcuts.xml, ShareShortcut.kt)
  so Android can show رف in the top row. Android decides the ranking.
- Link catcher (LinkCatcherService.kt): an optional accessibility service.
  When "Copy link" is pressed in any app it opens the add sheet, which takes
  the link from the clipboard. When the bubble is tapped it reads the
  browser address bar and opens the
  add sheet with that link. Off until turned on in Android settings. It does
  not work in apps that show no address (YouTube, Facebook): there he shares
  to رف. The bubble itself stays off by default.

## C30 · 0.4.0 (George, 10 Dec)

- In-app browser (Android) is the middle tab: private sessions wiped when
  the app starts again, desktop mode, caught video/audio list with "download
  all" or a pick list, long press on a video, picture or link to download it.
- New kinds `image` and `file` (schema v3 rebuilds `items` and `segments`;
  segments are copied before items is dropped so the cascade never fires).
  Pictures go to Pictures/Shelf, other files to Download/Shelf. A pasted link
  is accepted when its extension or type is a known file (zip, rar, pdf,
  apk...); from the browser's long press any type except a web page.
- Covers: a site download's thumbnail is saved (support/covers/<id>.img) and
  written into MP4/M4A (`covr`) and MP3 (ID3 APIC) in Dart, so it works the
  same for NewPipe, yt-dlp and desktop. WebP is asked for as JPEG on YouTube;
  other formats keep the file as it is.
- Audio: picking another song starts it from 0; the same paused song
  continues. "Continue as audio" from a video still resumes.
- Desktop sidebar: floating card, collapses to icons (Ctrl+B, remembered),
  Ctrl+N downloads a link, settings at the bottom (Ctrl+,).
- Home header: greeting and download status, no logo.
- Desktop browser (Windows): webview_windows (WebView2). BrowserSession now
  drives a WebEngine (Android: webview_flutter; Windows: WebView2 with its
  profile folder deleted at every start, so it stays private). Right click
  does what the phone's long press does. Ctrl+T opens it; page full screen
  turns the window full screen. Needs the WebView2 runtime (built into
  Windows 11 and current Windows 10); without it the page area stays empty.
- "Open in Shelf's browser" on the add sheet's error, also from a share in
  another app (overlay starts MainActivity with `shelf-browse:<url>`).

### C30 additions (0.4.0, later batch)
- Settings redesigned into grouped cards (storage card, developer card, pills).
- Tapping a finished download's notification opens it in Shelf's own player (ACTION_PLAY → `shelf-play:<id>`).
- Shelf appears in "open with" for video/* and audio/* (VIEW filter → `shelf-file:<mime>|<uri>`), played as a transient item.
- "Convert to audio (new copy)": Android uses MediaExtractor + MediaMuxer (no re-encode; AAC→m4a, Opus→ogg); Windows uses ffmpeg. The video stays; the copy gets its own normalized URL (`#audio`) and the video's cover.
- Save folders: default is Movies/Shelf/<Platform>, Music/Shelf/<Platform> (Windows: Videos\Shelf\<Platform>, Music\Shelf\<Platform>). A chosen folder on Android is a name under Download (the only place MediaStore lets every kind share one folder, no SAF); on Windows any folder via file_selector, created if missing. "Folder per platform" can be turned off. Applies to new downloads only.

### C31 (0.4.1+14): browser fixes from George
- Address bar: when not typing it shows the site in bold, then the path ending in "…", instead of a long link cut mid-way.
- Back on a tab's first page goes to the browser's start page (the page is stopped with about:blank, which never shows as an address). Back again leaves the browser. Tapping the browser button while in it also goes to the start page.
- Tabs: up to 8, each with its own web view, history and caught list. Tab button with count in the top bar, a sheet to switch, close, open a new one, or go home. "Open in Shelf" opens a new tab when the current one is busy. Ctrl+T in the browser opens a new tab on Windows.
- YouTube and other known sites stream through blob: addresses, so nothing was caught. A video page of a known site (watch, shorts, reel, status...) now shows the download bar for the page link itself, which goes through the site engine. SPA page changes are reported by the page script ("here") so the address and title stay right.
- yt-dlp updates itself (George: the button looked odd): at start and every 6 hours while open, once a day at most; a computer without it fetches it on first run. The settings row shows the version and the last automatic update, with no button. The add sheet's error button is now a plain "Try again" (it still updates quietly before retrying).
- Crash fix (report from 0.3.7): MainActivity now extends AudioServiceFragmentActivity, so the shared engine is not destroyed with the activity; audio_service destroying it a second time when its service stopped crashed with "FlutterJNI is not attached to native".
- Crash fix (report from 0.3.7): the clipboard hint asks for the URL score only once classification is complete (it threw "Classification not complete"); the Dart side also swallows a PlatformException there.
- First-run tours (George): each screen (home, library, browser, audio player, video player) explains itself once with a spotlight card walk (lib/ui/widgets/tour.dart, contents in tours.dart). Anchors are TourAnchor widgets; a step whose anchor is not on screen shows a centred card. Seen flags are `tour.<id>` settings; Settings › Appearance › "Show the tips again" resets them. Widget tests set `Tour.enabled = false`.

### C32 (0.4.1+14): «استمع», YouTube without downloading (George)
- New tab between Home and the browser: search YouTube (Android: NewPipe SearchInfo, falling back to yt-dlp `ytsearch20:`; Windows: yt-dlp) or paste a link, and play the sound straight from the stream with the screen off (audio_service). Nothing is stored: stream items are transient (`Item.stream`), the "listened lately" row keeps 12 ids in settings `listenRecent`.
- Stream choice: best sound-only https stream, m4a first, else the smallest muxed one. HLS/DASH manifests are skipped. siteInfo answers are cached 20 minutes so switching sound and picture is quick.
- «صوت | فيديو» switch under the player header (phone) and in the desktop pane. Sound is the default. Video picks a muxed https stream (720p and MP4 preferred) and opens Shelf's video player on it from the current position; closing it, or "continue as audio", carries on as sound from where the picture got to. While watching, the save button saves MP4 (≤1080p); from the sound side it saves the audio.
- Navigation unified (design canvas): phone bar is Home · Listen · [browser FAB] · Library · Settings on every screen, header settings icons removed. Windows sidebar: Home Ctrl+1, Library Ctrl+2, Listen Ctrl+3, Browser Ctrl+T, Settings Ctrl+, pinned at the bottom, Ctrl+B collapses. Ctrl+3 used to open Settings.
- Settings tiles now decide "pills under the title" from the tile's own width, so the two-column desktop settings no longer overflow.
- Crash fix (Windows report from George): yt-dlp output is read with a lenient UTF-8 decoder and yt-dlp runs with PYTHONIOENCODING=utf-8 / PYTHONUTF8=1, so a console code-page byte no longer throws.

### C33 (0.4.2+15): Windows fixes after the first Windows run
- Desktop only (George: "everything sits in the middle"): Home and Settings use the whole window width on Windows; phones and tablets keep their 880/720 columns. The add sheet opens as a centred dialog on Windows; phones keep the bottom sheet.
- Windows: reading a link now gives up after 75 s with the normal timeout error and a retry, instead of "almost there" forever.
- Windows single instance + browser extension: `shelf.exe --add <base64url JSON {url,title,quality,pageUrl,referrer}>` (or a plain link). A second launch connects to the running Shelf on a loopback port named in `instance.json` (app data, with a random token; only an "ok" reply counts) and exits; the running window comes to the front and treats the link as pasted. At start Shelf registers the extension's native host itself (writes app.shelf.bridge.json in app data, HKCU NativeMessagingHosts keys for Chrome and Edge) when shelf_bridge.exe ships next to shelf.exe. `quality` is not used yet: the add sheet's own default applies.
- «استمع» save fix (George, 0.4.1: no feedback, "failed", five copies): saves are guarded per song and kind while one is running, the button shows a spinner then "Saved", "already downloading"/"already in library" are reported as such instead of "failed".
- «استمع» video switch: when Android's NewPipe answer has no picture-and-sound stream, the video asks yt-dlp (`siteInfo(full: true)`, skipping NewPipe) before giving up.
- «استمع» suggestions and autoplay: NewPipe's related videos come in the info answer as `shelf_related`; with yt-dlp (Windows) a search for channel + title stands in. "Up next" sits in the desktop pane and, on phones, under the player one scroll down (George), with an autoplay switch (on by default, setting `listenAutoplay`). At the end of a streamed song the queue continues, then the first suggestion not heard in this run; autoplay off stops there. Next works past the queue too.

### C34 (0.4.3+16): YouTube's bot check on Windows
- yt-dlp runs with `--encoding utf-8` as well as the UTF-8 environment.
- "Sign in to confirm you're not a bot" is its own error (ErrorCode.botCheck) with a clear message instead of the raw yt-dlp text.
- Cookies for yt-dlp, in this order: `yt-cookies.txt` in app data (from Settings › YouTube cookies on Windows, or sent by the browser extension in `--add` as `cookies` text or a `cookiesFile` path), else a browser remembered from an earlier success. With neither, a bot check retries once each with `--cookies-from-browser` firefox, edge, chrome, brave and remembers the first that works (Chrome/Edge often can't be read on Windows; Firefox can).

### C35 (0.4.3+16): phone fixes after 0.4.2 (George)
- Home shows each item's picture (saved cover, else the site thumbnail while downloading) in "On the shelf lately" and on download cards (`ItemPicture`), with the duration on the picture.
- The video player pauses any song that is playing when it opens; «استمع» resumes it after, as before.
- The streamed player's top save icon is gone; the big animated save button is the one.
- Android browser: only the tab on screen has a live web view, built at full size before it loads. A view first built while hidden (Offstage) loaded pages at desktop width, and every open tab kept its page running, which slowed the phone and YouTube reading. Windows keeps all tabs mounted. Phones use the WebView's own mobile UA; the desktop UA is applied only when "desktop site" is turned on.
- Listen header sits below the status bar (SliverSafeArea).
- Browser address: tapping it while a page is open selects the whole link; while typing, copy / paste / clear buttons show (phone).
- Duplicates (George: never download twice silently): YouTube links match by video id whatever the link form (youtu.be, m., shorts, live, music), besides the normalized URL. A completed duplicate opens a prompt: Open / Replace the old one / Download another copy / Cancel, in the add sheet and in «استمع» save. "Replace" deletes the old item and file only when the new download completes (`replaceOnDone` setting), so a failed download never loses it.
- Windows VPN hint (George): the bot-check message says it usually comes from a VPN (turn it off or exclude Shelf, else cookies), and the first YouTube link on Windows shows a one-time VPN tip in the add sheet (`tip.vpn`). Phones unchanged.

### C36 (0.4.5+18): browser regression fix
- 0.4.3/0.4.4 showed an empty page on Android: building only the current tab's WebViewWidget (re-creating the platform view for a controller) left it blank. Back to every started tab mounted, with Offstage only for tabs not on screen; the tab on screen is never Offstage, even under the start page, so it is laid out at full size before it loads. Android web views also set useWideViewPort(false) from the start, so phones get the mobile layout unless "desktop site" is on.

### C37 (0.4.5+18): Listen endless results
- George asked for paging on «استمع». Search returns NewPipe's next page as `shelf_next` (url/id/ids/cookies/body as JSON, body base64); `siteSearch(query, next:)` hands it back and FastEngine.searchMore calls SearchInfo.getMoreItems. When yt-dlp answers (no token, and always on Windows) it asks `ytsearch{have+20}` again and keeps only new ids. The list asks for more four rows before its end, shows a small spinner, never repeats an id, stops quietly on an error, and caps at 200.

### C38 (0.4.6): Windows behind a proxy (George: nothing connects with the proxy on, the phone works)
- Cause: Dart's HttpClient ignores the Windows proxy settings (it reads only `http_proxy`/`https_proxy` env vars, which proxy apps don't set), so the probe, direct downloads, covers and the first yt-dlp install went direct and failed where the direct route is blocked. The phone worked because its downloads run in Kotlin and phone proxy apps are VPNs.
- `lib/core/net_proxy.dart` (desktop): reads HKCU Internet Settings (`ProxyEnable`/`ProxyServer`/`ProxyOverride`, both `host:port` and `http=…;https=…;socks=…`), else the first proxy named in the `AutoConfigURL` PAC, else env vars; re-read every 20 s. A typed proxy in Settings › Proxy (`host:port`, `http://`, `socks5://`, optional `user:pass@`) wins; empty = automatic.
- Used by: every HttpClient (HttpOverrides.global; `PROXY h:p; DIRECT` so a stopped proxy app doesn't cut Shelf off; localhost and ProxyOverride bypass), yt-dlp (`--proxy`, also for `-U`), yt-dlp's ffmpeg (`http_proxy` env), libmpv in-process (`http_proxy` set through SetEnvironmentVariableW and `_wputenv_s` in ucrtbase/msvcrt, best effort), WebView2 (`--proxy-server` only for a typed proxy; it follows Windows by itself; applies after restart).
- Limits: Dart and ffmpeg can't use a SOCKS-only proxy (yt-dlp can); PAC rules are not run, only the first proxy is taken. New dependency: `ffi` (was transitive).

### C39: browser controls (George: full screen, bigger controls, reload by the address, tap the address to edit)
- Address bar: the TextField now always stays in the tree (under the tidy site/path label, at opacity 0), so tapping the address focuses it and brings the keyboard up with the whole link selected. Before, the label replaced the field, `requestFocus()` hit a node attached to nothing, and the tap did nothing. The whole pill (shield icon, padding) starts editing; it is 48 high and the text 15 px.
- Reload is a round button right next to the address (out of the ⋮ menu). It hides on phones while typing, to give the field room.
- Phones (< 600 wide): a 56 px toolbar under the page with big buttons: back, forward (new `WebEngine.goForward`), full screen, tabs, ⋮. Hidden while typing. Wide windows keep everything in one top row.
- Full screen (`BrowserSession.pageFull`): only the page; the address bar, toolbar, the shell's bottom bar, mini player, sidebar and Windows caption go away; Android goes immersive, Windows full screen. A small dark button at the top corner, Back, or leaving the tab ends it. The ⋮ menu has "Full screen" in place of "Reload".
- White start page fix (George's screenshot): after a site, going back to the browser's home left the tab's view on about:blank, which is white and showed through the see-through start page, so the light headings vanished. The tab's view is now wrapped in `Opacity(opacity: t.blank ? 0 : 1)`: still laid out at full size (C36), but painting nothing while the tab is on the start page.

### C40: «شاهد من يوتيوب» on Home (George: watch YouTube without downloading, every quality, after searching)
- Home has a "Watch YouTube" section under «عالرف مؤخراً» (George: the paste box stays as it was) (`lib/ui/watch/watch_screen.dart`): a search box that opens a search page (same search and endless paging as «استمع», `ListenService.searchPage/searchMore`; a pasted link plays at once) and a row of the last 12 watched (setting `watchRecent`).
- Every quality: above 360p YouTube sends picture and sound as two files. On Android, `lib/watch/watch.dart` writes a small DASH description (MPD) naming the picture stream and the original sound track to the cache, and video_player's ExoPlayer plays it (`VideoScreen(dash: true)` → `VideoFormat.dash`). ExoPlayer needs each file's header and seek-index byte ranges; neither NewPipe nor yt-dlp gives them, so the first 64 KB of each file is read once and parsed (MP4 `moov`/`sidx`, WebM Tracks/Cues). Codec order: H.264 up to 1080p, VP9 above, AV1 last. If no index is found the best picture-and-sound file plays instead.
- The quality button in the video player's header opens a sheet; the new quality starts from the same second, and the choice is remembered (setting `watchQuality`, default 1080p). "Continue as audio" carries on as a streamed song.
- Windows: video_player_win can't join two streams, so the desktop offers only the picture-and-sound files for now (usually 360p). All qualities there would need media_kit video (libmpv).
- Strings are inline Arabic/English in watch_screen.dart (not yet in the .arb files) to avoid clashing with other work on the l10n files.
- Download bar (George): swipe it sideways or down and it shrinks to a small round download button at the bottom corner (with the caught count); a tap brings the whole bar back.
- No empty band above the phone bottom bar in the browser (George): the shell's Scaffold uses `extendBody` on the browser tab, so the page runs through the see-through band where the centre button rises (`kNavBarLift`, common.dart). The phone toolbar now ends right at the bar, with back and forward on one side, tabs and ⋮ on the other, and the middle left clear for the centre button; full screen moved to the top row next to reload. With the mini player showing, the browser stops above it as before.
- Layout again (George: no buttons under the page): the phone toolbar is gone. Top row on every size: back, the address with reload inside it, tabs, ⋮ (wide windows add forward after back). ⋮ holds forward (phones) and full screen. The page runs all the way down to the bottom bar; the download bar and its small button sit above the bar's centre button.

### C40: ad blocker in the in-app browser (George)
- Android: `AdBlock.kt` wraps the WebViewClient that webview_flutter set (found with `WebViewFlutterAndroidExternalApi.getWebView(engine, webViewIdentifier)`, retried for 2 s while the view is being made). Every callback is passed on to the plugin's client unchanged; only `shouldInterceptRequest` (empty answer) and `shouldOverrideUrlLoading` (main frame to an ad host is cancelled, which stops pop-unders and redirect ads) check the host first. A host matches if it or any parent domain is on the list.
- List: `android/app/src/main/assets/adblock_hosts.txt`, 90,776 hosts from StevenBlack unified hosts (MIT) + AdAway (CC BY 3.0), fetched 15 Dec 2026, loaded once in the background on first use. Video and social sites the app works with (youtube, googlevideo, fbcdn, tiktok, twimg, vimeo, dailymotion, soundcloud...) are never on it. Refresh by re-downloading both lists.
- Both platforms: a small CSS hides boxes that only ever mean ads (adsbygoogle, GPT slots, Taboola/Outbrain). Windows has no request blocking yet (webview_windows exposes no request filter).
- Not covered: YouTube's in-video ads (same servers as the video).
- On by default (setting `adBlock`); ⋮ › "Ad blocker" switch, with how many requests were blocked on the page; switching reloads the page.

### C41: «شاهد من يوتيوب» v2 (design boards Watch*, approved by George 15 Dec; spec in shelf/brand/screens/watch-v2/SPEC.md)
- Home: header row, hero card «ماذا تريد أن تشاهد؟» with a real search field (a link plays, text searches), the default-quality segmented control (تلقائي / 720p / 1080p / 4K, setting `watchQuality`, `auto` = تلقائي), the last 3 searches (`watchSearches`), and «متابعة المشاهدة» (history `watchRecent` now keeps position and best height; cards show «متبقٍ N د», a resume bar and a 4K/HD badge).
- Results: «أفضل نتيجة» card, rows with avatar letter, views and age. FastEngine search rows now carry `view_count` and `timestamp` (yt-dlp's flat search already has `view_count`). Filters: الكل, 4K (searches "<query> 4K": NewPipe has no quality filter), طويلة ≥ 20 min, قصيرة < 4 min. «قنوات» from the board is left out: results are videos only. Per-result 4K/HD badges are only shown for watched videos, since a search row doesn't say which qualities a video has.
- Player: new portrait `WatchPlayerScreen` (video 16:9 on top with its own controls, buffered seek bar, quality pill; under it the stream note, title, channel, «تنزيل إلى الرف», «الصوت فقط», quality, «التالي» with autoplay). Full screen opens the existing VideoScreen from the same second. PiP from the board is left out (needs native Activity work).
- «تلقائي»: one MPD with every split height of the main codec family; ExoPlayer switches by speed. The pill shows «تلقائي · 720p».
- Quality sheet: ≈ size per hour from tbr (picture + sound), «موصى بها» on 1080p, «توفير البيانات» on 144p, «اعتمادها للفيديوهات القادمة» switch (on by default).

### C42: picture in picture (George: the video keeps playing in a small window after leaving the app)
- Android only. `MainActivity` has `supportsPictureInPicture`; `Pip.kt` owns a separate channel `app.shelf/pip` (kept out of ShelfBridge). While a video player is on screen (the Watch player and VideoScreen, so Listen's video and library videos too) Dart arms it with the video's shape (`lib/platform/pip.dart`), and Android 12+ enters PiP on its own when Home is pressed (`setAutoEnterEnabled`). The small window has −10 s, play/pause, +10 s (RemoteActions → a not-exported broadcast → `pipAction`). In PiP the screen draws only the picture. The Watch player also has a PiP button in its top bar. Leaving the player disarms it.
- Closing the small window stops the activity, and video_player pauses on `paused`, so no sound is left playing.
- Kotlin is uncompiled here (no Android SDK in this environment).

### C43: home-screen widgets (George, 15 Dec; board shelf/brand/screens/widgets/widgets-board.png, approved)
- Two Android widgets, each resizable from 2×2 to 4×2 with a layout per size (`RemoteViews(Map<SizeF, RemoteViews>)`), light and dark from `values`/`values-night` `widget_colors.xml`. Code in `ShelfWidgets.kt` (`PlayerWidget`, `DownloadsWidget`), layouts `res/layout/widget_*.xml`, info `res/xml/widget_*_info.xml`. No new permission, no background work of their own (`updatePeriodMillis` 0).
- «يُشغَّل الآن»: cover (saved cover, else the stream's thumbnail, fetched once into the cache; else the brand placeholder), title, source, progress with times (4×2), play/pause and next (next hides when there is none). Fed from `PlayerController._pushWidget` → `AndroidBridge.updateNowPlaying` → bridge method `nowPlaying`, on every state/item change and every 15 s while playing; the widget extrapolates the position between pushes.
- «التنزيلات»: the running item (else the first in the queue), percent, sizes/speed (`ActiveDownload.percentText/metaText/kind`, new optional fields), pause or resume, the next item with its own small bar (4×2), a ring on 2×2. Amber bar and «متوقف مؤقتًا» chip when not running. Fed from `DownloadService.update` (throttled to 1.5 s unless the queue's shape changes).
- Buttons are broadcasts to the provider, forwarded as notification actions (`playPause`, `next`, `pause`, `resume` handled in `shell.dart`). The last state is kept in preferences with the process id; after the process dies the widget shows it as paused and its buttons open the app.
- Widget labels are Android string resources (`widget_strings.xml`, Arabic default, `values-en`), so they follow the phone language; digits follow the same.

### C44: sturdier resume (George, 15 Dec: "think more about how resume works, if there are problems")
- If-Range only with a strong validator: a strong ETag, else Last-Modified, else none (`ifRangeValidator`). A weak ETag (`W/"…"`) never matches, so servers answered 200 and every resume restarted.
- A restart (200 to a ranged request, or the RangeIgnored path) takes the new answer's size, ETag, Last-Modified and Accept-Ranges (`_adoptFullResponse`). Before, the old size failed the end check ("Size mismatch") and the old ETag made every later resume restart again. A 200 to a part is no longer drained (the body is the whole file); the client is closed at once.
- 416 on a part that isn't finished, or on a one-connection resume short of the end, means the file on the server changed: start over instead of failing.
- One connection tries `Range` even when the probe saw no `Accept-Ranges` header; a 206 sets `acceptRanges`, a 200 restarts as before.
- Bytes count as saved only after fsync: each connection forces its writes to storage every 8 MB or 5 s and at the end (`_pump` → `onSynced`). Segments are persisted from `durableSegments`, one-connection downloads keep a side file `<partial>.sync` with the synced length (deleted on finish/cancel). After a power cut or reboot the download goes on from data that is really on storage, never from zeros the cache didn't write. Pause waits (≤ 3 s, `ActiveTransfer.stopped`) for the connections to sync, so a pause keeps every byte.
- Going from one connection to several keeps the bytes already saved: they become one finished segment and only the rest is split (`planSegments(done:)`).
- Expired signed links: a 403 or 410 after data came (`linkExpired`) probes the link the user added once more. Same size and validators → continue from the new address with every byte kept; different file → start over. If the original link fails too, the item fails as before (`_refreshLink`).
- Retries: the three quick retries count from zero again whenever the download moved forward since the last failure, so drops spread over a long download (Wi-Fi hand-offs) no longer fail it for good.
- Fast YouTube engine: each 4 MB chunk is fsynced before it is listed in `<file>.temp`, and a torn last line of that list is ignored. A fresh page read (expired links, or none saved) overwrites `info.json`, so the next resume starts from working links.
- yt-dlp: output template is `%(id)s.%(format_id)s.%(ext)s`, so if a fresh page read picks another format, `--continue` can't append it to the old format's `.part`. Downloads that were half done under the old name start over once.
- Tests: `test/resume_test.dart` (weak ETag, file changed while paused, ranges not advertised, 416, expired signed link, one → several parts, stale sync mark).
- Not changed (needs a decision, overlaps scheduling): after a reboot or the process being killed, downloads restart only when the app opens; Android 15's dataSync timeout pauses everything as user-paused. Storage full still fails the item (Retry keeps the bytes).

### C45: convert and trim (George, 15 Dec; design new-features/ConvertAudio.png, ConvertTrim.png)
- The item sheet's «تحويل إلى صوت (نسخة جديدة)» button is now «تحويل وقص» (videos and songs), opening `lib/ui/convert/convert_screen.dart`. The result is always a new library item (own key `#audio-…` / `#clip-…`); the original stays unless «حذف الفيديو بعد التحويل» is on.
- «تحويل إلى صوت»: MP3 (libmp3lame) or M4A (AAC) at 128k/192k/320k with ≈ size, or the video's own sound copied with no re-encode (the third box shows its codec, e.g. AAC or OPUS, not always "OPUS" as on the board). «إضافة الغلاف والعنوان» writes the title tag and the saved cover (Dart `embedCover`, MP3/M4A).
- «قص مقطع»: preview (video_player) that plays only the chosen part, LTR filmstrip (10 frames) with two handles and a playhead, start/end fields (mm:ss.s, Arabic digits accepted), duration pill. Saved as: video (streams copied: same quality, takes seconds, but the start moves back to the key frame before it; a note says so), MP3 192k, or GIF (12 fps, ≤ 480 px, palette, no sound). Songs: MP3 or the same format.
- Engine: ffmpeg, one run per job, built in Dart (`lib/convert/convert_jobs.dart`) and run by `MediaTool` (`lib/convert/media_tool.dart`), kept apart from PlatformBridge so its fakes don't change. Progress from `-progress pipe:1`; cancel stops the process.
  - Android: the ffmpeg youtubedl-android already ships (`libffmpeg.so`, full 7.1 build with lame/x264/opus), so the app grows by nothing. `MediaTool.kt` on its own channel `app.shelf/media` (one line in `ShelfBridge.attach`). Input is the MediaStore file's own path (Android 11+ lets the app read what it saved), else a temporary copy in the cache. Frames from MediaMetadataRetriever.
  - Windows: a small static ffmpeg built only for these jobs (`tools/build_ffmpeg.sh`: decoders H.264/HEVC/VP8/VP9/MPEG-4 + AAC/Opus/Vorbis/MP3/FLAC/AC-3, encoders lame/AAC/GIF/MJPEG, stream copy), 8.7 MB, needs only system DLLs. The Windows workflow builds it on Ubuntu with mingw-w64 (cached by the script's hash) and puts it in `tools\ffmpeg.exe` next to the app. Lookup: `tools\ffmpeg.exe`, then `ffmpeg.exe` next to the app, then PATH. AV1 videos can't be read by this small build (Shelf prefers H.264 downloads).
- Texts are in `lib/convert/convert_strings.dart` (فصحى + English), not in the .arb files, so this could land while other work was editing them; move them when convenient.
- Tests: `test/convert_test.dart` runs every job through a real ffmpeg (skipped without one; passed here with both the small build and a full one), `test/convert_ui_test.dart` renders both tabs (ar/en, 360/390/1280 px) and saves through a fake ffmpeg. Screens: `test/shots/convert_*.png`. MediaTool.kt was compiled against android.jar + youtubedl-android 0.18.1; the app itself was not built for Android or Windows here.

### C46: download scheduling, whole playlists and channels, data saver (George, 15 Dec; spec shelf/brand/screens/new-features/SPEC.md)
- Schema v4: `items.schedule` (TEXT), `items.group_id`, `items.note`, new table `groups` (one row per playlist/channel added). No new DownloadState (the states table has a CHECK): a scheduled item is `queued` with `schedule` set (`night`, `charge`, `at:<ms>`), and becomes `go:<origin>` once its trigger came, so its conditions still hold it after that (`lib/engine/schedule.dart`).
- Scheduling rules: the night window (default 1:00–7:00, may cross midnight), "while charging only", "Wi‑Fi only", the daily data cap (500 MB/1/2/5 GB/no limit, counted per local day from bytes the engine received), exact start time. A running item that stops matching its conditions (charger out, Wi‑Fi gone, window ended) goes back to queued, keeping its bytes. The cap applies to every download, not only scheduled ones; «تجاوز الحد» lifts it for today, and «ابدأ الآن» on a row lifts both its schedule and the cap.
- Asking when: the add sheet keeps «تنزيل» (now) and adds «جدولة» beside it, which opens «متى تريد تنزيله؟» (الآن / الليلة / عند وصل الشاحن / في وقت محدد with day pills and time). Deviation from the board, which shows the question after every paste: asking every time slows the common case.
- Waking up (Android, `Wake.kt`): the engine computes the next moment that matters (`nextWake`) and the bridge sets one alarm: exact with SCHEDULE_EXACT_ALARM (asked once, the first time «في وقت محدد» is picked), else inexact `setAndAllowWhileIdle`. "When charging" and "Wi‑Fi only" use JobScheduler jobs (requiresCharging / unmetered, persisted) rather than WorkManager, so no new dependency. Alarms are set again on BOOT_COMPLETED, and if downloads were going on before the reboot (`resume` flag), Shelf starts again and carries on with them (the gap left open in C44). A wake starts the headless engine (`ShelfBridge.ensureMainEngine`) and its foreground service. Limit: Android 12+ may refuse a foreground service started from a JobScheduler wake; then the download starts the next time the app opens. The exact-alarm path is allowed. Android 15's dataSync timeout (6 h/day) is unchanged: a long night of downloads may be paused by the system.
- Charging: Android `ACTION_POWER_CONNECTED/DISCONNECTED` while the app runs, Windows `GetSystemPowerStatus` (ffi, polled each minute).
- Playlists and channels: a YouTube `/playlist?list=` or SoundCloud `/sets/` link, or a channel (`/@name`, `/channel/…`, `/c/…`, `/user/…`), opens the list screen instead of one video. Read with `yt-dlp -J --flat-playlist` (Android: SiteEngine `sitePlaylist`; Windows: site engine `playlist`), up to 1000 entries; a channel reads its Videos tab, scope أحدث ٥٠ / آخر شهر (dates from `youtubetab:approximate_date`) / الكل. Deleted and private videos are skipped.
- One quality for all (الأفضل/1080/720/480/360 or audio only). Each video is read when its turn comes and gets the closest quality at or below the chosen one; the row notes «لم تتوفر 720p، نُزّلت 480p». Size before adding is an estimate from duration × bitrate per quality (≈).
- «مجلد باسم القائمة» saves into `<platform>/<list name>` (Downloads/Shelf/YouTube/…; Windows a subfolder), «ترقيم الملفات بالترتيب» names files `01 - title` (width grows with the list).
- Home: «مجدولة (n)» section (summary card, rows with «ابدأ الآن», amber cap banner), one card per list (percent, x من n, speed/ETA, rows, «عرض كل الفيديوهات»), a compact row for a list still waiting. Pause/resume/cancel act on the whole list.
- Data saver (`lib/app/data_saver.dart`): on/off, mode (تلقائيًا = weak link or mobile data, على بيانات الهاتف فقط, دائمًا), highest quality 360/480/720 with data per hour, lighter thumbnails (YouTube `mqdefault` instead of `hqdefault`), «وفّرت هذا الشهر» (bytes saved against 720p, kept per month). A weak link is under 1.5 Mbps from `NetworkCapabilities.linkDownstreamBandwidthKbps`. It lowers the add sheet's default quality, the list screen's quality, and the Watch player's stream (`ListenService.maxVideoHeight`). The player toast is `DataSaverToast` (`lib/ui/widgets/data_saver_toast.dart`), for the Watch player to show.
- Deviation: the connection line shows Wi‑Fi / mobile data and its strength, not "4G": the network generation needs READ_PHONE_STATE, which a downloader shouldn't ask for.
- Permissions added: SCHEDULE_EXACT_ALARM, RECEIVE_BOOT_COMPLETED (ACCESS_NETWORK_STATE was already there).
- Tests: `test/schedule_playlist_test.dart` (window, triggers, conditions, cap and override, next wake, list URLs and parsing, numbered names, folder, quality fallback, engine: scheduled wait + start now, charger start, playlist added and downloaded at 480p into the list folder, schema 3 → 4, weak link).
- Data saver (other thread's DataSaver): the Watch player starts at `saver.cap()` when it is on and shows `DataSaverToast` for 10 s with a button back to the normal quality; thumbnails go through `saver.thumb`.

### C47: «حديث اليوم» and Windows desktop widgets (George, 15 Dec; boards shelf/brand/screens/widgets/hadith-widget.png and windows-widgets.png, approved)
- Text is never generated. 64 short hadiths from Sahih al-Bukhari only, matn copied verbatim from the fawazahmed0/hadith-api edition (sunnah.com origin, Fath al-Bari numbering, checked against the number shown). Muslim was left out: that edition's numbers do not match the usual ones. The list is `assets/hadith/bukhari.json` (built by shelf/code/hadith-draft/build.py), one file for Android and Windows.
- Hadith of the day = days since 1970-01-01 in local time mod 64, the same on the phone and the PC. «حديث آخر» only moves the card, not the widget.
- Android: `HadithWidget.kt` (AppWidgetProvider, 2×2 and 4×2), offline, no permission. A new hadith at midnight via one inexact `AlarmManager.set` (no exact-alarm permission), plus time, zone and language changes and a 3-hour fallback. Tapping opens `HadithActivity`, a native sheet (copy, share, another), so MainActivity and the Flutter start-up are untouched. Settings › Widgets turns the widget on and off by enabling or disabling the receiver component (`setHadithWidget`); on by default. Hijri date from ICU islamic-umalqura.
- Windows: each widget is its own small Shelf process (`shelf.exe --widget hadith|player`), frameless, off the taskbar, dragged anywhere, position remembered. They talk to the main window over a loopback socket with a random token (`widgets.json`, like SingleInstance) and close when Shelf quits. Chosen over the Windows 11 Widgets Board (needs MSIX packaging and a COM provider) and over desktop_multi_window (no new plugin, and window_manager works as usual in each process). Turned on from Settings › Desktop widgets or the tray; off by default. 📌 keeps them above other windows; ✕ turns one off. The player has a full and a small size; double-click opens Shelf. No share button on Windows (copy only), and the plain date instead of the hijri one (no Umm al-Qura calendar in Dart).

- C43 (Watch): smaller tinted action buttons; «مشاركة» moved from the top bar to the actions row under the video; dragging the video down (or the minimise button) hands the playing controller to `WatchMini`, a root-overlay mini player docked above the bottom bar (tap to expand without reloading, × or swipe to stop and save the position; it arms PiP and pauses when the audio player starts).

### C41: browser polish (George, 15 Dec afternoon)
- Pull to refresh: a page script (`_puller` in browser_session.dart) watches one-finger drags that start while the page and every scrolled box under the finger are at the very top. Sideways swipes and normal scrolling never count. The pull (0..1 over 160 px) drives a round reload sign that follows the finger down (`BrowserSession.pull`); letting go at full pull reloads the tab.
- Forward is back in the top row next to back, on every size (hidden while typing). It's no longer in ⋮.
- Browser sheets had two drag handles (the theme's `showDragHandle` plus our own `_Grabber`); `_Grabber` is gone. The ⋮ sheet is scroll-controlled and scrolls, padded by the bottom view inset, so the private-browsing card is never cut off.
- Address while typing (George's screenshot, large system font): the collapsed TextField clipped the lower half of the link. The field is now dense with zero padding (not collapsed), the label stack doesn't clip, the shield hides while typing, and copy / paste / clear are 38 px wide, so the link gets most of the bar. The download bar grows with big fonts (min height 64, one-line headline) instead of overflowing.
- Search from the address bar goes to Google (George asked why it wasn't); it was DuckDuckGo.

- C44 (players): press and hold the right half of the video plays at 2× until release, with a «2×» pill (`HoldToSpeed` in lib/ui/player/hold_speed.dart), in the Watch player and in VideoScreen (library and Listen videos). The previous speed comes back on release.

### C42: play browser videos in Shelf's player (George)
- The download bar has a round ▶ next to "Download". A YouTube page opens in «شاهد» (`openWatch`), with its qualities, mini player and saving. A video the page plays (caught mp4/m3u8/mpd, not sound) opens in `VideoScreen` with `streamUrl` = that link and the page as Referer/Origin. The page's own video and audio are paused first.
- `VideoScreen` gains `onDownload` (a download button in place of the other save button, which here sends that very link with its page to the add sheet, so what played is what downloads) and `sourceLabel` (the site, instead of "YouTube").
- Not yet: other known site pages (Facebook, TikTok... with no caught file) have no ▶. Cookies aren't passed (webview_flutter can't read them), so a site that needs them for the file itself won't play.

### C43: cleaner download list in the browser (George: many choices, half don't work)
- Each caught link is checked once in the background (GET of the first 2 bytes, the page as Referer, a phone UA, 8 s). An error answer, a web page, a "playlist" that isn't one, or a file under 150 KB (previews, thumbnail clips, ad clips) is marked `bad` and left out of the list, the count on the bar and the nav badge. No answer at all keeps it (slow sites).
- The same file under another token or byte range (same host + path) is kept once: the newest link.
- The list shows playing first, then biggest first, with the size.
- Fix (0.5.2 log, Android 16): ffmpeg's stderr was read on a plain thread; Android closes a finished or destroyed process's pipes from its own thread, so that reader threw InterruptedIOException, uncaught, which closed the whole app. stderr now goes to a cache file (`media-err-<id>.txt`, read for the error message, then deleted), and the progress reader treats a closed pipe as the end. Success, failure and cancel are decided by the exit code and the cancel flag, as before.

### C44: browser video download and quality (George, 0.5.3: the player's download did nothing; ▶ always played the last one; sizes unknown and downloads hanging; same clip several times)
- Player download: the player for a caught video now closes first, then the add sheet opens for that link (it was opening under the player).
- ▶ on the caught bar: one video plays straight away; several open the list, and each row has its own ▶.
- Caught links are checked, probed and downloaded with the in-app browser's cookies and user agent (CookieManager / WebSettings through the bridge, kept in RequestHints per link) besides the page as Referer. Many hosts answered the app's own UA or a cookieless request with a stalled or refused stream, which looked like "downloading" with nothing moving.
- Probe: a HEAD answer without a length now falls through to the ranged GET, which reads the size from Content-Range.
- Quality: the height is read from the page (videoHeight, the source's size/res/label attributes) or from the link (…_720p, /1080/). The list shows "720p" with the size; links that differ only by quality are grouped together, best first.

- C45 (players): `HoldToSpeed` also scrubs on a sideways drag (the full width is 2 minutes, or the whole video when shorter; live seeks every 160 ms, with a «+0:15 · 1:23 / 10:00» pill, and the controls show so the seek bar moves along) and, in the Watch player, takes double taps: right +10 s, left −10 s. VideoScreen's existing double tap now also uses the physical sides (right is forward in Arabic too), matching the LTR seek bar.
- Revised (George, 0.5.5: the button still threw him out of the player): the player stays open and keeps playing; the add sheet (quality choice, then download) opens over it on the same navigator. video_screen no longer pauses before calling onDownload.

- C46 (Watch, 0.5.5): «تنزيل» in the player and the result menus opens the add sheet (all qualities, sound only) instead of saving the playing quality at once. Under the video there are three equal buttons, تنزيل · الصوت فقط · مشاركة, with no sideways scroll; the quality button left that row because the pill on the video already does it. Drag-down minimise runs on an AnimationController: the finger moves a transform without rebuilding the page, the page shrinks toward the bottom end with rounded corners, and letting go eases it to the mini player or back.
- Revised again (George, 0.5.6: the button did nothing): the real cause was the shell. A wide video turns the phone to landscape, the shell switches to its rail layout, and the browser screen (no GlobalKey) is built anew, so the old screen's `context` and `mounted` were dead and the sheet never opened (and in 0.5.5 the player only closed). onDownload now gets the player's own context and opens the add sheet from it.

- C47 (Watch, 0.5.7): full screen from the Watch player reuses the playing controller (`VideoScreen.controller`), so it does not reload or restart, and leaves it playing on close. Full screen has the quality pill again; `onQuality` now returns the new controller and label so full screen switches in place (the Watch player waits 1 s before disposing the old one). `showAddSheet(choose: true)` always shows the quality choice, even with a default format set in Settings; the Watch «تنزيل» uses it.

- C48 (Watch, 0.5.7): under the video: two-line title that opens on tap, one quiet line with views · age, a «بثّ دون تنزيل» chip and a quality chip (always visible, opens the quality sheet), the channel on its own line, then the app's own buttons: FilledButton «تنزيل», OutlinedButton «الصوت فقط» and «مشاركة», equal widths. The Watch player now starts in didChangeDependencies (it read services in initState, a debug assertion).

### C47: whole-list download visible inside the app (George, 16 Dec: «ما موضحة بقلب التطبيق واذا بدي استخدما من التطبيق كمان»)
- New screen «تنزيل قائمة أو قناة» (`lib/ui/add/list_finder.dart`): search by name with tabs قوائم التشغيل | القنوات, or paste a link; each result's «تنزيل» opens the usual list screen (pick videos, one quality). Search: `PlatformBridge.siteListSearch` (Android: NewPipe search with the "playlists"/"channels" filter, `FastEngine.searchLists`; fallback and Windows: yt-dlp reading YouTube's results page with its type filter, `listSearchUrl`). Parsing in `lib/engine/list_search.dart`.
- Entry points: a pill «تنزيل قائمة أو قناة كاملة» under Home's link field; «قوائم وقنوات» chip after the filters in «شاهد» search (same words); «فيديوهات القناة» beside the channel name in the Watch player (from `channel_url`, now also in FastEngine's page read); a link to it under the add sheet's link field; a playlist/channel link typed into «شاهد» opens the list screen instead of a text search.
- «شاهد» search (George, 16 Dec: «بالمشاهدة يكون في تاب للقوائم»): tabs فيديوهات | قوائم التشغيل | القنوات above the results (the filter chips stay on the videos tab, the «قوائم وقنوات» chip is gone); each playlist or channel row has «تنزيل», which opens the list screen. Results are cached per query and tab.
- A video link opened from a playlist (`watch?v=…&list=…`) shows «هذا الفيديو من قائمة تشغيل · تنزيل القائمة كلها» in the add sheet, and the default-format shortcut waits so it can be seen. Mixes (RD…), Watch later and Liked are not offered (they can't be read whole).
- Texts inline (فصحى + English) like the Watch screen, not in the .arb files. Tests: `test/list_finder_test.dart` (parsing, URL filters, video-in-playlist, Home button → search → channels at 360 and 1280 px, ar/en). Kotlin compiled (`compileDebugKotlin`); no APK built here (combined 0.5.7 build).

- C49 (Watch, 0.5.7): search back button at the start (right in Arabic). Drag-to-minimise rewritten: the page's top edge follows the finger and the page shrinks toward the mini player; release uses a near-critical spring with the finger's velocity (flick or past ~40 % projected → mini, else back), a new touch catches it mid-spring, and the mini player grows in. Loop button (repeat_one, on the controller, so mini/full screen loop too, kept across quality changes) and a sleep timer (`WatchSleep`: 15/30/45/60 min or end of video; badge shows minutes left; follows quality changes; cancelled when the video closes).

- C50 (Watch, 0.5.7): the three buttons under the video keep their words on one line (FittedBox scaleDown, text scale capped at 1.15 there); «الصوت فقط» wrapped onto two lines on George's phone.

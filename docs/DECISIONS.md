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

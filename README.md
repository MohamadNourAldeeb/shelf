# رف (Shelf)

Offline-first media downloader and local library. One Flutter codebase, two
builds: **Android** (12+) and **Windows** (10/11 x64). Arabic first, English
second. No backend, no accounts, no analytics.

Specs: `requirements.md` and `design.md` in the project files (`shelf/`).
Calls made while coding, and what is not done yet: [`docs/DECISIONS.md`](docs/DECISIONS.md).

## Layout

```
lib/
  main.dart                 wiring: DB → settings → bridge → engine → UI
  app/                      ShelfApp (theme, locale, digits), services, library state, composed strings
  core/                     url helpers, Arabic search normalisation, number formatting, theme tokens
  data/                     SQLite schema, Item/Segment models, repository, settings
  engine/                   probe, segmented transfer, download queue/scheduler, error codes
  extractor/                Phase 2 extension point (Extractor interface)
  platform/                 PlatformBridge + Android and desktop implementations
  player/                   just_audio + audio_service background player
  ui/                       shell (nav bar / rail / sidebar), home, library, settings, add sheet, detail, player, lock
  l10n/app_ar.arb, app_en.arb
android/app/src/main/kotlin/app/shelf/shelf/
  MainActivity.kt           share intents, cached engine (audio_service), FragmentActivity (local_auth)
  ShelfBridge.kt            method channel: MediaStore, open/share, network, clipboard, digits, FLAG_SECURE
  DownloadService.kt        foreground service that keeps downloads alive
  Notifications.kt          progress / completed / failed notifications
test/                       31 tests: core helpers, engine against a local HTTP server, UI smoke tests
```

## Commands

```
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter build apk --release --split-per-abi     # Android
flutter build windows --release                 # Windows (on a Windows machine)
```

The download engine tests start a real HTTP server on 127.0.0.1 and check
4-part downloads, pause/resume with Range, restart after process death,
server push-back (503 on extra connections), 404 handling, duplicates and
offline adds.

import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf/app/app.dart';
import 'package:shelf/app/library_controller.dart';
import 'package:shelf/app/services.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/data/settings.dart';
import 'package:shelf/engine/download_engine.dart';
import 'package:shelf/listen/categories.dart';
import 'package:shelf/listen/listen.dart';
import 'package:shelf/player/player_controller.dart';
import 'package:shelf/ui/home/home_screen.dart';
import 'package:shelf/ui/library/library_screen.dart';
import 'package:shelf/ui/player/player_screen.dart';
import 'package:shelf/ui/settings/settings_screen.dart';
import 'package:shelf/ui/splash/splash.dart';

import 'helpers.dart';

import 'package:shelf/ui/widgets/tour.dart';
import 'package:shelf/ui/listen/listen_screen.dart';

/// Renders every main screen in Arabic and English, phone and desktop
/// widths, light and dark, and fails on any layout or build error.
void main() {
  Tour.enabled = false;
  SplashGate.enabled = false;
  late Directory tmp;
  late Services services;

  Future<void> boot(
    WidgetTester tester, {
    required AppLanguage lang,
    required Size size,
    ThemeMode theme = ThemeMode.dark,
    bool withData = true,
    bool onboarded = true,
  }) async {
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('shelf_ui');
      final db = await openShelfDatabase(path: '${tmp.path}/ui.db');
      final settings = await Settings.load(db);
      settings.language = lang;
      settings.themeMode = theme;
      settings.onboarded = onboarded;
      final repo = ItemRepository(db);
      final bridge = FakeBridge(tmp);
      final engine = DownloadEngine(
        repo: repo,
        settings: settings,
        bridge: bridge,
      );
      if (withData) {
        final now = DateTime.now();
        final f = File('${tmp.path}/x.mp3')..writeAsBytesSync([1, 2, 3]);
        for (var i = 0; i < 4; i++) {
          await repo.insert(
            Item(
              url: 'https://example.com/محاضرة-$i.mp3',
              normalizedUrl: 'https://example.com/$i',
              title: i.isEven ? 'محاضرة الفيزياء $i' : 'Lecture $i',
              extension: i.isEven ? 'mp3' : 'mp4',
              kind: i.isEven ? MediaKind.audio : MediaKind.video,
              state: DownloadState.completed,
              totalBytes: 27400000,
              downloadedBytes: 27400000,
              mediaRef: f.path,
              durationMs: 754000,
              createdAt: now,
              completedAt: now.subtract(Duration(days: i)),
              queueOrder: i.toDouble(),
            ),
          );
        }
        await repo.insert(
          Item(
            url: 'https://example.com/fail.mp4',
            normalizedUrl: 'https://example.com/fail.mp4',
            title: 'failed one',
            extension: 'mp4',
            kind: MediaKind.video,
            state: DownloadState.failed,
            errorCode: null,
            createdAt: now,
            queueOrder: 10,
          ),
        );
        await repo.insert(
          Item(
            url: 'https://example.com/p.mp4',
            normalizedUrl: 'https://example.com/p.mp4',
            title: 'paused one',
            extension: 'mp4',
            kind: MediaKind.video,
            state: DownloadState.paused,
            totalBytes: 100000000,
            downloadedBytes: 40000000,
            createdAt: now,
            queueOrder: 11,
          ),
        );
      }
      await engine.init();
      final library = LibraryController(
        repo: repo,
        settings: settings,
        bridge: bridge,
        engine: engine,
      );
      await library.refresh();
      services = Services.app(
        repo: repo,
        settings: settings,
        bridge: bridge,
        engine: engine,
        player: PlayerController(
          repo: repo,
          bridge: bridge,
          settings: settings,
        ),
        library: library,
      );
      // Library v2 reads «قوائمي» on start; let that finish off the fake clock.
      await services.playlists.refresh();
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(ShelfApp(services: services));
    await tester.pump(const Duration(milliseconds: 500));
  }

  tearDown(() async {
    services.engine.dispose();
  });

  for (final lang in [AppLanguage.ar, AppLanguage.en]) {
    for (final (name, size) in [
      ('phone', const Size(400, 860)),
      ('desktop', const Size(1280, 800)),
    ]) {
      for (final theme in [ThemeMode.dark, ThemeMode.light]) {
        testWidgets(
          'home, library, settings render · ${lang.name} · $name · ${theme.name}',
          (tester) async {
            await boot(tester, lang: lang, size: size, theme: theme);
            final e0 = tester.takeException();
            if (e0 != null) debugDumpApp();
            expect(e0, isNull);
            expect(find.byType(HomeScreen), findsOneWidget);

            // Library
            final libLabel = lang == AppLanguage.ar ? 'المكتبة' : 'Library';
            await tester.tap(find.text(libLabel).first);
            await tester.pump(const Duration(milliseconds: 600));
            expect(tester.takeException(), isNull);
            expect(
              find.textContaining(
                lang == AppLanguage.ar ? 'محاضرة' : 'Lecture',
              ),
              findsWidgets,
            );

            // Settings
            // Settings sits in the bottom bar and the sidebar alike now.
            await tester.tap(
              name == 'desktop'
                  ? find
                        .text(lang == AppLanguage.ar ? 'الإعدادات' : 'Settings')
                        .first
                  : find
                        .text(lang == AppLanguage.ar ? 'الإعدادات' : 'Settings')
                        .last,
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 600));
            expect(tester.takeException(), isNull);
            expect(find.byType(SettingsScreen), findsWidgets);
            expect(
              find.text(
                lang == AppLanguage.ar ? 'التنزيل عبر' : 'Download over',
              ),
              findsWidgets,
            );

            // Listen (YouTube without downloading)
            await tester.tap(
              find.text(lang == AppLanguage.ar ? 'استمع' : 'Listen').first,
            );
            await tester.pump(const Duration(milliseconds: 600));
            expect(tester.takeException(), isNull);
            expect(find.byType(ListenScreen), findsOneWidget);
            tester.view.reset();
          },
        );
      }
    }
  }

  // Screenshots for eyeballing against the design: SHELF_SHOTS=1 flutter test --update-goldens
  testWidgets('screenshots', skip: Platform.environment['SHELF_SHOTS'] == null, (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final w in ['400', '500', '600', '700']) {
        final l = FontLoader('Cairo')
          ..addFont(
            File('assets/fonts/Cairo-$w.ttf')
                .readAsBytes()
                .then((b) => b.buffer.asByteData()),
          );
        await l.load();
      }
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          File(
            '${Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter-sdk'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          ).readAsBytes().then((b) => b.buffer.asByteData()),
        );
      await icons.load();
    });
    await boot(tester, lang: AppLanguage.ar, size: const Size(400, 860));
    await tester.pump(const Duration(seconds: 2));
    await expectLater(
      find.byType(ShelfApp),
      matchesGoldenFile('shots/home.png'),
    );
    // The first-run tour, two steps in.
    Tour.enabled = true;
    await tester.tap(find.text('المكتبة').first);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(ShelfApp),
      matchesGoldenFile('shots/tour_library.png'),
    );
    await tester.tapAt(const Offset(200, 600));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(ShelfApp),
      matchesGoldenFile('shots/tour_library2.png'),
    );
    await tester.tap(find.text('تخطي').last);
    await tester.pump(const Duration(seconds: 1));
    Tour.enabled = false;
    SplashGate.enabled = false;
    await tester.tap(find.text('الرئيسية').first);
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('المكتبة').first);
    await tester.pump(const Duration(seconds: 2));
    await expectLater(
      find.byType(ShelfApp),
      matchesGoldenFile('shots/library.png'),
    );
    await tester.tap(find.text('الإعدادات').last);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(ShelfApp),
      matchesGoldenFile('shots/settings.png'),
    );
    tester.view.reset();
  });

  for (final (name, size) in [
    ('small phone', const Size(360, 640)),
    ('phone', const Size(400, 860)),
    ('desktop', const Size(1280, 800)),
  ]) {
    testWidgets('streamed player with the sound | video switch · $name', (
      tester,
    ) async {
      await boot(tester, lang: AppLanguage.ar, size: size);
      services.player.debugShow(
        Item(
          url: 'https://www.youtube.com/watch?v=abcdefghijk',
          normalizedUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
          title: 'فيروز - يا أنا يا أنا',
          extension: 'm4a',
          kind: MediaKind.audio,
          state: DownloadState.completed,
          createdAt: DateTime.now(),
          queueOrder: 0,
          stream: true,
          artist: 'Fairuz Official',
        ),
      );
      services.listen.related.value = [
        for (var i = 0; i < 4; i++)
          ListenResult(
            id: 'abcdefghij$i',
            title: 'فيروز - أغنية مقترحة $i',
            channel: 'Fairuz Official',
            url: 'https://www.youtube.com/watch?v=abcdefghij$i',
            seconds: 200 + i,
          ),
      ];
      if (name == 'desktop') {
        await tester.tap(find.text('استمع').first);
      } else {
        unawaited(
          Navigator.of(tester.element(find.byType(HomeScreen)))
              .push(MaterialPageRoute(builder: (_) => const PlayerScreen())),
        );
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.takeException(), isNull);
      expect(find.byType(ListenModeSwitch), findsOneWidget);
      expect(find.text('فيديو'), findsWidgets);
      expect(find.text('حفظ في المكتبة · MP3'), findsWidgets);
      if (Platform.environment['SHELF_SHOTS'] != null) {
        await expectLater(
          find.byType(ShelfApp),
          matchesGoldenFile(
            'shots/listen_player_${name.replaceAll(' ', '_')}.png',
          ),
        );
      }
      if (name == 'phone') {
        await tester.drag(
          find.byType(SingleChildScrollView).last,
          const Offset(0, -500),
        );
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        expect(find.byType(ListenSuggestions), findsOneWidget);
        if (Platform.environment['SHELF_SHOTS'] != null) {
          await expectLater(
            find.byType(ShelfApp),
            matchesGoldenFile('shots/listen_upnext.png'),
          );
        }
      }
      tester.view.reset();
    });
  }

  testWidgets('streamed player: pulling down from the cover minimizes it', (
    tester,
  ) async {
    await boot(tester, lang: AppLanguage.ar, size: const Size(400, 860));
    services.player.debugShow(
      Item(
        url: 'https://www.youtube.com/watch?v=abcdefghijk',
        normalizedUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
        title: 'فيروز - يا أنا يا أنا',
        extension: 'm4a',
        kind: MediaKind.audio,
        state: DownloadState.completed,
        createdAt: DateTime.now(),
        queueOrder: 0,
        stream: true,
        artist: 'Fairuz Official',
      ),
    );
    unawaited(
      Navigator.of(tester.element(find.byType(HomeScreen)))
          .push(MaterialPageRoute(builder: (_) => const PlayerScreen())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(PlayerScreen), findsOneWidget);
    await tester.dragFrom(const Offset(200, 330), const Offset(0, 320));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(PlayerScreen), findsNothing);
    expect(tester.takeException(), isNull);
    tester.view.reset();
  });

  testWidgets('streamed player: up next rises in, controls stay on top', (
    tester,
  ) async {
    await boot(tester, lang: AppLanguage.ar, size: const Size(400, 860));
    if (Platform.environment['SHELF_SHOTS'] != null) {
      await tester.runAsync(() async {
        for (final w in ['400', '500', '600', '700']) {
          final l = FontLoader('Cairo')
            ..addFont(
              File('assets/fonts/Cairo-$w.ttf')
                  .readAsBytes()
                  .then((b) => b.buffer.asByteData()),
            );
          await l.load();
        }
        final icons = FontLoader('MaterialIcons')
          ..addFont(
            File(
              '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytes().then((b) => b.buffer.asByteData()),
          );
        await icons.load();
      });
    }
    services.player.debugShow(
      Item(
        url: 'https://www.youtube.com/watch?v=abcdefghijk',
        normalizedUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
        title: 'فيروز - يا أنا يا أنا',
        extension: 'm4a',
        kind: MediaKind.audio,
        state: DownloadState.completed,
        createdAt: DateTime.now(),
        queueOrder: 0,
        stream: true,
        artist: 'Fairuz Official',
      ),
    );
    services.listen.related.value = [
      for (var i = 0; i < 8; i++)
        ListenResult(
          id: 'abcdefghij$i',
          title: 'فيروز - أغنية مقترحة $i',
          channel: 'Fairuz Official',
          url: 'https://www.youtube.com/watch?v=abcdefghij$i',
          seconds: 200 + i,
        ),
    ];
    unawaited(
      Navigator.of(tester.element(find.byType(HomeScreen)))
          .push(MaterialPageRoute(builder: (_) => const PlayerScreen())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    // Before scrolling, the up-next rows are hidden (they rise in later).
    final row0 = find.text('فيروز - أغنية مقترحة 0');
    double opacityOf(Finder f) => tester
        .widget<AnimatedOpacity>(
          find.ancestor(of: f, matching: find.byType(AnimatedOpacity)).first,
        )
        .opacity;
    expect(opacityOf(row0), 0);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -600),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(opacityOf(row0), 1);
    // The small bar on top: a second play button beside the big one.
    expect(find.byTooltip('تشغيل أو إيقاف مؤقت'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    if (Platform.environment['SHELF_SHOTS'] != null) {
      await expectLater(
        find.byType(ShelfApp),
        matchesGoldenFile('shots/listen_upnext_pinned.png'),
      );
    }
    tester.view.reset();
  });

  testWidgets('back from any tab goes Home, not out of the app', (
    tester,
  ) async {
    await boot(tester, lang: AppLanguage.en, size: const Size(400, 860));
    await tester.tap(find.text('Library').first);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(LibraryScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(LibraryScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.reset();
  });

  testWidgets('Listen categories: explore, open one, settings, turn off', (
    tester,
  ) async {
    await boot(
      tester,
      lang: AppLanguage.ar,
      size: const Size(400, 860),
      withData: false,
    );
    final bridge = services.bridge as FakeBridge;
    bridge.searchJson = jsonEncode({
      'shelf_search': [
        for (var i = 0; i < 6; i++)
          {
            'id': 'vid${i.toString().padLeft(8, '0')}',
            'title': 'سورة $i',
            'channel': 'عبد الباسط عبد الصمد',
            'url': 'https://www.youtube.com/watch?v=vid$i',
            'duration': 1200,
          },
      ],
    });
    Future<void> shot(String name) async {
      if (Platform.environment['SHELF_SHOTS'] == null) return;
      await expectLater(
        find.byType(ShelfApp),
        matchesGoldenFile('shots/$name.png'),
      );
    }

    if (Platform.environment['SHELF_SHOTS'] != null) {
      await tester.runAsync(() async {
        for (final w in ['400', '500', '600', '700']) {
          final l = FontLoader('Cairo')
            ..addFont(
              File('assets/fonts/Cairo-$w.ttf')
                  .readAsBytes()
                  .then((b) => b.buffer.asByteData()),
            );
          await l.load();
        }
        final icons = FontLoader('MaterialIcons')
          ..addFont(
            File(
              '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytes().then((b) => b.buffer.asByteData()),
          );
        await icons.load();
      });
    }
    // The tab in the bottom bar (the Listen screen's own title says it too).
    final tab = find
        .text('استمع')
        .evaluate()
        .map((e) => e.renderObject as RenderBox)
        .where((b) => b.hasSize && b.localToGlobal(Offset.zero).dy > 760)
        .first;
    await tester.tapAt(tab.localToGlobal(tab.size.center(Offset.zero)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('استكشف'), findsOneWidget);
    expect(find.text('سورة البقرة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot('listen_categories');

    await tester.ensureVisible(find.text('القرآن الكريم'));
    await tester.pump();
    await tester.tap(find.text('القرآن الكريم'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('تشغيل الكل'), findsOneWidget);
    expect(find.text('سورة 0'), findsOneWidget);
    expect(bridge.lastSearchQuery, 'تلاوة القرآن الكريم');
    await tester.ensureVisible(find.text('عبد الباسط عبد الصمد').first);
    await tester.pump();
    await tester.tap(find.text('عبد الباسط عبد الصمد').first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(bridge.lastSearchQuery, 'تلاوة القرآن الكريم عبد الباسط عبد الصمد');
    expect(tester.takeException(), isNull);
    await shot('listen_category');

    // Back to the tab, then «تخصيص».
    await tester.tap(find.byTooltip('رجوع').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('استكشف'), findsOneWidget);
    await tester.tap(find.text('تخصيص'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('التصنيفات السريعة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot('listen_category_settings');

    // Hide one, then turn them all off.
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(CategoryPrefs(services.settings).hidden, contains('quran'));
    // Tags inside a category: add one, it shows in the category.
    final p0 = CategoryPrefs(services.settings);
    final quran = p0.byId('quran')!;
    p0.setTags('quran', [
      ...quran.filters,
      CategoryFilter.own('ياسر الدوسري', ''),
    ]);
    expect(p0.byId('quran')!.filters.last.words, 'ياسر الدوسري');
    expect(p0.tagsEdited('quran'), isTrue);
    await tester.tap(find.byTooltip('اقتراحات البحث داخل التصنيف').first);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('إضافة اقتراح'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot('listen_category_tags');
    await tester.tap(find.byTooltip('رجوع').first);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    // Built-in categories can be deleted too, and come back on reset.
    await tester.tap(find.byTooltip('حذف').first);
    await tester.pump();
    final prefs = CategoryPrefs(services.settings);
    expect(prefs.all.any((c) => c.id == 'quran'), isFalse);
    prefs.resetOrder();
    await tester.pump();
    expect(prefs.all.length, defaultCategories.length);
    expect(prefs.hidden, isEmpty);
    expect(prefs.tagsEdited('quran'), isFalse);
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    expect(CategoryPrefs(services.settings).enabled, isFalse);
    // Let the settings writes reach the database.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.tap(find.byTooltip('رجوع').first);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('استكشف'), findsNothing);
    expect(find.text('سورة البقرة'), findsNothing);
    tester.view.reset();
  });

  testWidgets('Listen loads 20 more as the list nears its end', (tester) async {
    await boot(
      tester,
      lang: AppLanguage.en,
      size: const Size(400, 860),
      withData: false,
    );
    final bridge = services.bridge as FakeBridge;
    String page(int from, int n, {String? next}) => jsonEncode({
      'shelf_search': [
        for (var i = from; i < from + n; i++)
          {
            'id': 'vid${i.toString().padLeft(8, '0')}',
            'title': 'Song $i',
            'channel': 'Ch',
            'url': 'https://www.youtube.com/watch?v=vid$i',
            'duration': 200,
          },
      ],
      'shelf_next': ?next,
    });
    bridge.searchJson = page(0, 20, next: 'p2');
    // The second page repeats one id; it must show once.
    bridge.searchMoreJson = page(19, 21);
    await tester.tap(find.text('Listen').first);
    await tester.pump(const Duration(milliseconds: 600));
    final box = find.descendant(
      of: find.byType(ListenScreen),
      matching: find.byType(TextField),
    );
    await tester.enterText(box, 'q');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Song 0'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Song 39'),
      find.byType(CustomScrollView).first,
      const Offset(0, -400),
      maxIteration: 60,
    );
    expect(bridge.lastSearchNext, 'p2');
    expect(find.text('Song 19'), findsNothing); // scrolled past, not doubled
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    tester.view.reset();
  });

  testWidgets('empty state and invalid link error', (tester) async {
    await boot(
      tester,
      lang: AppLanguage.ar,
      size: const Size(400, 860),
      withData: false,
    );
    expect(find.text('الصق بـ Ctrl+V في أي مكان من النافذة'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'not a link');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.download_rounded).first);
    await tester.pump();
    expect(find.text('هذا ليس رابطًا'), findsOneWidget);
    tester.view.reset();
  });

  for (final (name, size) in [
    ('phone', const Size(400, 860)),
    ('desktop', const Size(1280, 800)),
  ]) {
    testWidgets('onboarding: three steps, then home · $name', (tester) async {
      await boot(
        tester,
        lang: AppLanguage.ar,
        size: size,
        withData: false,
        onboarded: false,
      );
      expect(find.text('رفّك الخاص للصوت والفيديو'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('التالي'));
        for (var f = 0; f < 10; f++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(tester.takeException(), isNull);
      }
      expect(find.text('سرعة أكبر'), findsOneWidget);
      await tester.tap(find.text('لنبدأ'));
      for (var f = 0; f < 10; f++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(services.settings.onboarded, isTrue);
      expect(find.byType(HomeScreen), findsOneWidget);
      tester.view.reset();
    });
  }
}

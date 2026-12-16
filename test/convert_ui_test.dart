import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf/app/app.dart';
import 'package:shelf/app/library_controller.dart';
import 'package:shelf/app/services.dart';
import 'package:shelf/convert/media_tool.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/data/settings.dart';
import 'package:shelf/engine/download_engine.dart';
import 'package:shelf/player/player_controller.dart';
import 'package:shelf/ui/convert/convert_screen.dart';
import 'package:shelf/ui/home/home_screen.dart';
import 'package:shelf/ui/widgets/tour.dart';

import 'helpers.dart';

/// «تحويل وقص» screen (0.4.6): renders both tabs in both languages and
/// widths, and saves a new library item through a fake ffmpeg.
class FakeMediaTool implements MediaTool {
  final runs = <List<String>>[];
  bool fail = false;

  @override
  Future<bool> available() async => true;

  @override
  Future<MediaInfo?> info(String mediaRef) async => MediaInfo(
    durationMs: mediaRef.endsWith('.mp3') ? 754000 : 1450000,
    width: mediaRef.endsWith('.mp3') ? null : 1920,
    height: mediaRef.endsWith('.mp3') ? null : 1080,
    videoCodec: mediaRef.endsWith('.mp3') ? null : 'h264',
    audioCodec: mediaRef.endsWith('.mp3') ? 'mp3' : 'aac',
    audioBitrate: 128000,
    bytes: 310000000,
  );

  @override
  Future<List<Uint8List?>> frames(
    String mediaRef,
    List<int> atMs, {
    int width = 160,
  }) async => List.filled(atMs.length, null);

  @override
  Future<void> run(
    int id,
    String mediaRef,
    List<String> args, {
    void Function(Duration done)? onProgress,
  }) async {
    runs.add(args);
    onProgress?.call(const Duration(seconds: 5));
    if (fail) throw MediaToolException('boom');
    File(args.last).writeAsBytesSync(List.filled(2048, 7));
  }

  @override
  Future<void> cancel(int id) async {}
}

void main() {
  Tour.enabled = false;
  late Directory tmp;
  late Services services;
  late FakeMediaTool tool;
  late Item video, song;

  Future<void> boot(WidgetTester tester, AppLanguage lang, Size size) async {
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('shelf_convert_ui');
      final db = await openShelfDatabase(path: '${tmp.path}/ui.db');
      final settings = await Settings.load(db);
      settings.language = lang;
      settings.onboarded = true;
      final repo = ItemRepository(db);
      final bridge = FakeBridge(tmp);
      final engine = DownloadEngine(
        repo: repo,
        settings: settings,
        bridge: bridge,
      );
      final now = DateTime.now();
      Item make(String name, MediaKind kind, String ext) {
        final f = File('${tmp.path}/$name.$ext')..writeAsBytesSync([1, 2, 3]);
        return Item(
          url: 'https://example.com/$name.$ext',
          normalizedUrl: 'https://example.com/$name.$ext',
          title: name,
          extension: ext,
          kind: kind,
          state: DownloadState.completed,
          totalBytes: 310000000,
          downloadedBytes: 310000000,
          mediaRef: f.path,
          durationMs: 1450000,
          createdAt: now,
          completedAt: now,
          queueOrder: 0,
        );
      }

      video = await repo.insert(
        make('أمسية عود · تقاسيم', MediaKind.video, 'mp4'),
      );
      song = await repo.insert(make('محاضرة', MediaKind.audio, 'mp3'));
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
    });
    tool = FakeMediaTool();
    MediaTool.instance = tool;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(ShelfApp(services: services));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> open(WidgetTester tester, Item item, {bool trim = false}) async {
    openConvert(tester.element(find.byType(HomeScreen)), item, trim: trim);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Layout errors from this screen fail the test; ones from the screens
  /// under it (Home at 360 px with the test font) are not this test's to judge.
  Future<void> guardErrors(
    WidgetTester tester,
    Future<void> Function() body,
  ) async {
    final orig = FlutterError.onError;
    final mine = <String>[];
    FlutterError.onError = (d) {
      final text = d.toString();
      if (text.contains('lib/ui/convert/') || !text.contains('lib/ui/')) {
        mine.add(text.length > 3000 ? text.substring(0, 3000) : text);
      }
    };
    try {
      await body();
    } finally {
      FlutterError.onError = orig;
    }
    expect(mine, isEmpty, reason: mine.join('\n'));
  }

  /// Lets real file work (the fake ffmpeg, publish, the database) finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  tearDown(() => services.engine.dispose());

  for (final lang in [AppLanguage.ar, AppLanguage.en]) {
    for (final (name, size) in [
      ('phone', const Size(390, 844)),
      ('small phone', const Size(360, 640)),
      ('desktop', const Size(1280, 800)),
    ]) {
      testWidgets('both tabs render · ${lang.name} · $name', (tester) async {
        await boot(tester, lang, size);
        await guardErrors(tester, () async {
          for (final item in [video, song]) {
            await open(tester, item);
            expect(find.byType(ConvertScreen), findsOneWidget);
            expect(find.text('MP3'), findsWidgets);
            await tester.tap(find.byIcon(Icons.content_cut_rounded).first);
            await tester.pump(const Duration(milliseconds: 500));
            final start = find.text(
              lang == AppLanguage.ar ? 'البداية' : 'Start',
            );
            await tester.scrollUntilVisible(
              start,
              200,
              scrollable: find.byType(Scrollable).last,
            );
            expect(start, findsOneWidget);
            Navigator.of(tester.element(find.byType(ConvertScreen))).pop();
            await tester.pump(const Duration(milliseconds: 500));
          }
        });
        tester.view.reset();
      });
    }
  }

  testWidgets('convert saves a new MP3 and keeps the video', (tester) async {
    await boot(tester, AppLanguage.ar, const Size(390, 844));
    await open(tester, video);
    await tester.tap(find.textContaining('تحويل إلى MP3'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(
      tool.runs.single,
      containsAllInOrder(['-c:a', 'libmp3lame', '-b:a', '192k']),
    );
    final items = await tester.runAsync(() => services.repo.library());
    final copy = items!
        .where((i) => i.normalizedUrl.endsWith('#audio-mp3-192'))
        .single;
    expect(copy.kind, MediaKind.audio);
    expect(copy.extension, 'mp3');
    expect(copy.title, contains('(صوت)'));
    expect(items.any((i) => i.id == video.id), isTrue);
    expect(find.byType(ConvertScreen), findsNothing);
    tester.view.reset();
  });

  testWidgets('trim saves a GIF part', (tester) async {
    await boot(tester, AppLanguage.ar, const Size(390, 844));
    await open(tester, video, trim: true);
    // End at 00:20.0.
    await tester.scrollUntilVisible(
      find.byType(TextField).last,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(find.byType(TextField).last, '00:20.0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('GIF'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('GIF'));
    await tester.pump();
    await tester.tap(find.textContaining('حفظ المقطع'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    final args = tool.runs.single;
    expect(args.last, endsWith('.gif'));
    expect(args[args.indexOf('-t') + 1], '20.000');
    final items = await tester.runAsync(() => services.repo.library());
    final gif = items!.where((i) => i.extension == 'gif').single;
    expect(gif.kind, MediaKind.image);
    expect(gif.title, contains('00.00.0–00.20.0'));
    tester.view.reset();
  });

  testWidgets('a failure keeps the screen and says so', (tester) async {
    await boot(tester, AppLanguage.ar, const Size(390, 844));
    await open(tester, song);
    tool.fail = true;
    await tester.tap(find.textContaining('تحويل إلى MP3'));
    await settle(tester);
    expect(find.byType(ConvertScreen), findsOneWidget);
    expect(find.text('تعذّر التحويل'), findsOneWidget);
    tester.view.reset();
  });

  // SHELF_SHOTS=1 flutter test --update-goldens test/convert_ui_test.dart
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
            '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          ).readAsBytes().then((b) => b.buffer.asByteData()),
        );
      await icons.load();
    });
    final w = double.parse(Platform.environment['SHOT_W'] ?? '390');
    await boot(
      tester,
      Platform.environment['SHOT_EN'] != null ? AppLanguage.en : AppLanguage.ar,
      Size(w, double.parse(Platform.environment['SHOT_H'] ?? '844')),
    );
    await open(tester, video);
    await expectLater(
      find.byType(ShelfApp),
      matchesGoldenFile('shots/convert_audio.png'),
    );
    await tester.tap(find.byIcon(Icons.content_cut_rounded).first);
    await tester.pump(const Duration(milliseconds: 500));
    if (find.byType(TextField).evaluate().isNotEmpty) {
      await tester.enterText(find.byType(TextField).first, '05:18.4');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, '14:28.0');
      await tester.testTextInput.receiveAction(TextInputAction.done);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(ShelfApp),
      matchesGoldenFile('shots/convert_trim.png'),
    );
    tester.view.reset();
  });
}

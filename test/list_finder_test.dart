import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf/app/app.dart';
import 'package:shelf/app/library_controller.dart';
import 'package:shelf/app/services.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/settings.dart';
import 'package:shelf/engine/download_engine.dart';
import 'package:shelf/engine/list_search.dart';
import 'package:shelf/player/player_controller.dart';
import 'package:shelf/ui/add/list_finder.dart';
import 'package:shelf/ui/splash/splash.dart';
import 'package:shelf/ui/watch/watch_screen.dart';
import 'package:shelf/ui/widgets/tour.dart';

import 'helpers.dart';

const _playlists = '''
{"entries": [
  {"_type": "url", "ie_key": "YoutubeTab", "url": "https://www.youtube.com/playlist?list=PLabcdefghij",
   "title": "دورة الفيزياء كاملة", "channel": "أكاديمية", "playlist_count": 42,
   "thumbnails": [{"url": "//127.0.0.1:9/a.jpg"}]},
  {"_type": "url", "url": "https://www.youtube.com/watch?v=aaaaaaaaaaa", "title": "a video"},
  {"_type": "url", "url": "https://www.youtube.com/@academy", "title": "أكاديمية", "channel_follower_count": 1200}
]}''';

void main() {
  group('list search', () {
    test('keeps only the asked kind', () {
      final p = parseListSearch(_playlists, channels: false);
      expect(p.single.title, 'دورة الفيزياء كاملة');
      expect(p.single.videos, 42);
      expect(p.single.owner, 'أكاديمية');
      expect(p.single.thumb, 'https://127.0.0.1:9/a.jpg');
      final ch = parseListSearch(_playlists, channels: true);
      expect(ch.single.url, 'https://www.youtube.com/@academy');
      expect(ch.single.subscribers, 1200);
      expect(parseListSearch('not json', channels: true), isEmpty);
    });

    test('search url uses YouTube type filters', () {
      expect(
        listSearchUrl('فيزياء', channels: true),
        contains('sp=EgIQAg%3D%3D'),
      );
      expect(listSearchUrl('x', channels: false), contains('EgIQAw'));
    });

    test('a video opened from a playlist', () {
      expect(
        playlistOfVideo(
          'https://www.youtube.com/watch?v=aaaaaaaaaaa&list=PLabcdefghij&index=3',
        ),
        'https://www.youtube.com/playlist?list=PLabcdefghij',
      );
      expect(
        playlistOfVideo('https://youtu.be/aaaaaaaaaaa?list=PLabcdefghij'),
        isNotNull,
      );
      // Mixes and private lists can't be read whole.
      expect(
        playlistOfVideo(
          'https://www.youtube.com/watch?v=aaaaaaaaaaa&list=RDaaaaaaaaaaa',
        ),
        isNull,
      );
      expect(
        playlistOfVideo('https://www.youtube.com/watch?v=aaaaaaaaaaa&list=WL'),
        isNull,
      );
      expect(
        playlistOfVideo('https://www.youtube.com/watch?v=aaaaaaaaaaa'),
        isNull,
      );
      expect(
        playlistOfVideo('https://www.youtube.com/playlist?list=PLabcdefghij'),
        isNull,
      );
    });
  });

  group('finder screen', () {
    Tour.enabled = false;
    SplashGate.enabled = false;
    late Directory tmp;
    late Services services;
    late FakeBridge bridge;

    Future<void> boot(WidgetTester tester, AppLanguage lang, Size size) async {
      await tester.runAsync(() async {
        tmp = await Directory.systemTemp.createTemp('shelf_lists');
        final db = await openShelfDatabase(path: '${tmp.path}/ui.db');
        final settings = await Settings.load(db);
        settings.language = lang;
        settings.onboarded = true;
        final repo = ItemRepository(db);
        bridge = FakeBridge(tmp)..listSearchJson = _playlists;
        final engine = DownloadEngine(
          repo: repo,
          settings: settings,
          bridge: bridge,
        );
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
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(ShelfApp(services: services));
      await tester.pump(const Duration(milliseconds: 500));
    }

    tearDown(() => services.engine.dispose());

    for (final lang in [AppLanguage.ar, AppLanguage.en]) {
      for (final (name, size) in [
        ('phone', const Size(360, 760)),
        ('desktop', const Size(1280, 800)),
      ]) {
        testWidgets('Home button opens it, search lists · $name ${lang.name}', (
          tester,
        ) async {
          await boot(tester, lang, size);
          final button = find.byKey(const ValueKey('home.lists'));
          expect(button, findsOneWidget);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(find.byType(ListFinderScreen), findsOneWidget);
          await tester.enterText(
            find.byKey(const ValueKey('listFinderField')),
            'فيزياء',
          );
          await tester.testTextInput.receiveAction(TextInputAction.search);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('دورة الفيزياء كاملة'), findsOneWidget);
          expect(find.text('a video'), findsNothing);
          // Channels.
          await tester.tap(
            find.text(lang == AppLanguage.ar ? 'القنوات' : 'Channels'),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('أكاديمية'), findsOneWidget);
          expect(tester.takeException(), isNull);
          tester.view.reset();
        });
      }
    }

    testWidgets('«شاهد» search has playlists and channels tabs', (
      tester,
    ) async {
      await boot(tester, AppLanguage.ar, const Size(360, 760));
      bridge.searchJson =
          '{"shelf_search":[{"id":"aaaaaaaaaaa","title":"درس","channel":"x",'
          '"duration":60,"url":"https://www.youtube.com/watch?v=aaaaaaaaaaa"}]}';
      openWatchSearch(
        tester.element(find.byType(Scaffold).first),
        query: 'فيزياء',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('درس'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('watch.tab1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('دورة الفيزياء كاملة'), findsOneWidget);
      expect(find.byType(ListHitRow), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('watch.tab2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('أكاديمية'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('watch.tab0')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('درس'), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.reset();
    });
  });
}

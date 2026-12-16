import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/data/database.dart';
import 'package:shelf/data/item_repository.dart';
import 'package:shelf/data/models.dart';
import 'package:shelf/data/playlists.dart';

// «قوائمي» (0.5.8): playlists mix downloaded songs and songs on the device.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('shelf_pl');
  });
  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  Item song(int i, {DownloadState state = DownloadState.completed}) => Item(
    url: 'https://example.com/$i.mp3',
    normalizedUrl: 'https://example.com/$i',
    title: 'Song $i',
    extension: 'mp3',
    kind: MediaKind.audio,
    state: state,
    totalBytes: 1000,
    downloadedBytes: 1000,
    mediaRef: '${tmp.path}/$i.mp3',
    durationMs: 60000,
    createdAt: DateTime.now(),
    queueOrder: i.toDouble(),
  );

  test('create, add both kinds, dedupe, reorder, remove, cascade', () async {
    final db = await openShelfDatabase(path: '${tmp.path}/p.db');
    final items = ItemRepository(db);
    final repo = PlaylistRepository(db);
    final itemA = await items.insert(song(1));
    final itemB = await items.insert(song(2));
    final pending = (await items.insert(song(3, state: DownloadState.paused)))
        .id;
    final a = itemA.id;
    final b = itemB.id;
    const dev = DeviceSong(
      uri: 'content://media/external/audio/media/7',
      title: 'On the phone',
      artist: 'Someone',
      durationMs: 30000,
    );

    final id = await repo.create('  Road  ');
    await repo.add(id, itemA);
    await repo.add(id, dev.toItem());
    await repo.add(id, itemB);
    await repo.add(id, itemA); // already there
    await repo.add(id, dev.toItem()); // already there

    var list = (await repo.all()).single;
    expect(list.name, 'Road');
    expect(list.count, 3);
    expect(list.fromShelf, 2);
    expect(list.fromDevice, 1);
    expect(list.durationMs, 150000);

    var e = await repo.entries(id);
    expect(e.map((x) => x.item.title), ['Song 1', 'On the phone', 'Song 2']);
    expect(e[1].fromDevice, isTrue);
    expect(e[1].item.id, isNull);
    expect(e[1].item.mediaRef, dev.uri);
    expect(await repo.listsWith(itemId: a), {id});
    expect(await repo.listsWith(uri: dev.uri), {id});
    expect(await repo.listsWith(itemId: pending), isEmpty);

    await repo.reorder(id, [e[2].id, e[0].id, e[1].id]);
    e = await repo.entries(id);
    expect(e.map((x) => x.item.title), ['Song 2', 'Song 1', 'On the phone']);

    await repo.remove(id, dev.toItem());
    // Deleting a downloaded song takes it out of every list.
    await db.delete('items', where: 'id = ?', whereArgs: [b]);
    e = await repo.entries(id);
    expect(e.map((x) => x.item.title), ['Song 1']);

    await repo.delete(id);
    expect(await repo.all(), isEmpty);
    expect(await db.query('playlist_entries'), isEmpty);
    await db.close();
  });

  test('a v4 database gains playlists and keeps its items', () async {
    final path = '${tmp.path}/old.db';
    final db = await openShelfDatabase(path: path);
    await ItemRepository(db).insert(song(1));
    await db.close();
    // Step the file back to v4 without the new tables, then reopen.
    final raw = await openShelfDatabase(path: path);
    await raw.execute('DROP TABLE playlist_entries');
    await raw.execute('DROP TABLE playlists');
    await raw.execute('PRAGMA user_version = 4');
    await raw.close();

    final again = await openShelfDatabase(path: path);
    expect(
      (await again.rawQuery('PRAGMA user_version')).single.values.first,
      schemaVersion,
    );
    expect((await again.query('items')).single['title'], 'Song 1');
    final repo = PlaylistRepository(again);
    final id = await repo.create('New');
    expect((await repo.all()).single.id, id);
    await again.close();
  });
}

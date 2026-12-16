import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// A song that was already on the device before رف (0.5.8, «أغاني على
/// جهازك»): read from MediaStore on Android, the Music folder on Windows.
/// Nothing is copied; [uri] is a content:// uri or a file path.
class DeviceSong {
  const DeviceSong({
    required this.uri,
    required this.title,
    this.artist,
    this.album,
    this.durationMs,
    this.bytes,
    this.folder,
    this.mime,
  });

  final String uri;
  final String title;
  final String? artist;
  final String? album;
  final int? durationMs;
  final int? bytes;

  /// The folder it sits in, e.g. Music, WhatsApp Audio, Download.
  final String? folder;
  final String? mime;

  static DeviceSong fromMap(Map<dynamic, dynamic> m) => DeviceSong(
    uri: m['uri'] as String,
    title: (m['title'] as String?)?.trim().isNotEmpty == true
        ? (m['title'] as String).trim()
        : _nameOf(m['uri'] as String),
    artist: _clean(m['artist'] as String?),
    album: _clean(m['album'] as String?),
    durationMs: (m['duration'] as num?)?.toInt(),
    bytes: (m['size'] as num?)?.toInt(),
    folder: _clean(m['folder'] as String?),
    mime: m['mime'] as String?,
  );

  /// Android writes «`<unknown>`» for a missing artist or album.
  static String? _clean(String? v) {
    final t = v?.trim();
    if (t == null || t.isEmpty || t == '<unknown>') return null;
    return t;
  }

  static String _nameOf(String uri) {
    final name = uri.split(RegExp(r'[\\/]')).last;
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  String get extension {
    final name = uri.split(RegExp(r'[\\/]')).last;
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(dot + 1).toLowerCase() : '';
  }

  /// An item the player can take. It has no id: the player tells it apart
  /// by its uri, and nothing about it is stored in the items table.
  Item toItem() => Item(
    url: uri,
    normalizedUrl: uri,
    title: title,
    extension: extension,
    mime: mime,
    kind: MediaKind.audio,
    state: DownloadState.completed,
    totalBytes: bytes,
    mediaRef: uri,
    durationMs: durationMs,
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    queueOrder: 0,
    artist: artist,
  );
}

/// One of the user's own playlists, with what the Library shows of it.
class Playlist {
  Playlist({
    required this.id,
    required this.name,
    required this.count,
    required this.durationMs,
    required this.fromShelf,
    required this.fromDevice,
    required this.covers,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final int count;
  final int durationMs;
  final int fromShelf;
  final int fromDevice;

  /// The first four entries, for the cover mosaic: an item id (its saved
  /// cover) or null, and a title for the tint.
  final List<({int? itemId, String title})> covers;
  final DateTime updatedAt;
}

/// One song in a playlist.
class PlaylistEntry {
  PlaylistEntry({
    required this.id,
    required this.position,
    required this.item,
    required this.fromDevice,
  });

  final int id;
  final double position;

  /// The library item, or a device song made into an item.
  final Item item;
  final bool fromDevice;
}

class PlaylistRepository {
  PlaylistRepository(this.db);

  final Database db;

  Future<List<Playlist>> all() async {
    final lists = await db.query('playlists', orderBy: 'updated_at DESC');
    if (lists.isEmpty) return [];
    final stats = await db.rawQuery(
      'SELECT e.playlist_id AS p, COUNT(*) AS n, '
      'SUM(COALESCE(i.duration_ms, e.duration_ms, 0)) AS d, '
      'SUM(CASE WHEN e.item_id IS NULL THEN 1 ELSE 0 END) AS dev '
      'FROM playlist_entries e LEFT JOIN items i ON i.id = e.item_id '
      'GROUP BY e.playlist_id',
    );
    final byId = {for (final r in stats) r['p'] as int: r};
    final covers = await db.rawQuery(
      'SELECT playlist_id AS p, item_id, title FROM playlist_entries '
      'ORDER BY playlist_id, position',
    );
    final coverMap = <int, List<({int? itemId, String title})>>{};
    for (final r in covers) {
      final l = coverMap.putIfAbsent(r['p'] as int, () => []);
      if (l.length < 4) {
        l.add((itemId: r['item_id'] as int?, title: r['title'] as String));
      }
    }
    return [
      for (final r in lists)
        () {
          final id = r['id'] as int;
          final st = byId[id];
          final n = (st?['n'] as int?) ?? 0;
          final dev = (st?['dev'] as num?)?.toInt() ?? 0;
          return Playlist(
            id: id,
            name: r['name'] as String,
            count: n,
            durationMs: (st?['d'] as num?)?.toInt() ?? 0,
            fromShelf: n - dev,
            fromDevice: dev,
            covers: coverMap[id] ?? const [],
            updatedAt: DateTime.fromMillisecondsSinceEpoch(
              r['updated_at'] as int,
            ),
          );
        }(),
    ];
  }

  Future<int> create(String name) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return db.insert('playlists', {
      'name': name.trim(),
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> rename(int id, String name) => db.update(
    'playlists',
    {'name': name.trim(), 'updated_at': DateTime.now().millisecondsSinceEpoch},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> delete(int id) =>
      db.delete('playlists', where: 'id = ?', whereArgs: [id]);

  Future<void> _touch(DatabaseExecutor ex, int id) => ex.update(
    'playlists',
    {'updated_at': DateTime.now().millisecondsSinceEpoch},
    where: 'id = ?',
    whereArgs: [id],
  );

  /// Entries in order. Library items that are no longer completed (deleted
  /// rows cascade away on their own) are left out.
  Future<List<PlaylistEntry>> entries(int playlistId) async {
    final rows = await db.rawQuery(
      'SELECT e.id AS e_id, e.position AS e_pos, e.uri AS e_uri, '
      'e.title AS e_title, e.artist AS e_artist, e.duration_ms AS e_dur, '
      'i.* FROM playlist_entries e LEFT JOIN items i ON i.id = e.item_id '
      'WHERE e.playlist_id = ? ORDER BY e.position',
      [playlistId],
    );
    final out = <PlaylistEntry>[];
    for (final r in rows) {
      final dev = r['e_uri'] != null && r['id'] == null;
      if (!dev && r['id'] == null) continue;
      if (!dev && r['state'] != 'completed') continue;
      out.add(
        PlaylistEntry(
          id: r['e_id'] as int,
          position: (r['e_pos'] as num).toDouble(),
          fromDevice: dev,
          item: dev
              ? DeviceSong(
                  uri: r['e_uri'] as String,
                  title: r['e_title'] as String,
                  artist: r['e_artist'] as String?,
                  durationMs: r['e_dur'] as int?,
                ).toItem()
              : Item.fromRow(r),
        ),
      );
    }
    return out;
  }

  /// Which of [playlistIds] already hold this song.
  Future<Set<int>> listsWith({int? itemId, String? uri}) async {
    final rows = await db.query(
      'playlist_entries',
      columns: ['playlist_id'],
      where: itemId != null ? 'item_id = ?' : 'uri = ? AND item_id IS NULL',
      whereArgs: [itemId ?? uri],
    );
    return {for (final r in rows) r['playlist_id'] as int};
  }

  /// Adds [item] at the end, unless the list already has it.
  Future<void> add(int playlistId, Item item) => db.transaction((txn) async {
    final has = await txn.query(
      'playlist_entries',
      where: item.id != null
          ? 'playlist_id = ? AND item_id = ?'
          : 'playlist_id = ? AND uri = ? AND item_id IS NULL',
      whereArgs: [playlistId, item.id ?? item.mediaRef],
      limit: 1,
    );
    if (has.isNotEmpty) return;
    final m = await txn.rawQuery(
      'SELECT MAX(position) AS m FROM playlist_entries WHERE playlist_id = ?',
      [playlistId],
    );
    final pos = ((m.first['m'] as num?)?.toDouble() ?? 0) + 1;
    await txn.insert('playlist_entries', {
      'playlist_id': playlistId,
      'position': pos,
      'item_id': item.id,
      'uri': item.id == null ? item.mediaRef : null,
      'title': item.title,
      'artist': item.artist,
      'duration_ms': item.durationMs,
    });
    await _touch(txn, playlistId);
  });

  /// Takes [item] out of the list.
  Future<void> remove(int playlistId, Item item) => db.transaction((txn) async {
    await txn.delete(
      'playlist_entries',
      where: item.id != null
          ? 'playlist_id = ? AND item_id = ?'
          : 'playlist_id = ? AND uri = ? AND item_id IS NULL',
      whereArgs: [playlistId, item.id ?? item.mediaRef],
    );
    await _touch(txn, playlistId);
  });

  /// Writes the new order after a drag.
  Future<void> reorder(int playlistId, List<int> entryIds) =>
      db.transaction((txn) async {
        for (var i = 0; i < entryIds.length; i++) {
          await txn.update(
            'playlist_entries',
            {'position': i + 1.0},
            where: 'id = ? AND playlist_id = ?',
            whereArgs: [entryIds[i], playlistId],
          );
        }
        await _touch(txn, playlistId);
      });
}

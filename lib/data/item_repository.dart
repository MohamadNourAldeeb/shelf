import 'package:sqflite/sqflite.dart';

import '../core/text.dart';
import '../core/urls.dart';
import 'models.dart';

enum LibrarySort { dateAdded, name, size, duration }

/// files covers pictures and regular files (0.4.0).
enum LibraryFilter { all, audio, video, files }

/// All reads and writes of items and segments.
class ItemRepository {
  ItemRepository(this.db);

  final Database db;

  Map<String, Object?> _row(Item item) =>
      {...item.toRow(), 'title_norm': normalizeForSearch(item.title)}
        ..remove(item.id == null ? 'id' : '');

  Future<Item> insert(Item item) async {
    item.id = await db.insert('items', _row(item));
    return item;
  }

  Future<void> update(Item item) =>
      db.update('items', _row(item), where: 'id = ?', whereArgs: [item.id]);

  /// Cheap progress write (FR-15) for a running item and its parts, in one
  /// transaction so the two never disagree after a crash.
  Future<void> saveProgress(Item item, List<Segment> segments) =>
      db.transaction((txn) async {
        await txn.update(
          'items',
          {
            'downloaded_bytes': item.downloadedBytes,
            'total_bytes': item.totalBytes,
          },
          where: 'id = ?',
          whereArgs: [item.id],
        );
        for (final s in segments) {
          if (s.id == null) continue;
          await txn.update(
            'segments',
            {'downloaded': s.downloaded, 'end_byte': s.end},
            where: 'id = ?',
            whereArgs: [s.id],
          );
        }
      });

  Future<void> delete(int id) =>
      db.delete('items', where: 'id = ?', whereArgs: [id]);

  Future<Item?> byId(int id) async {
    final rows = await db.query('items', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Item.fromRow(rows.first);
  }

  /// Everything in the queue view (FR-11): not completed, not cancelled.
  Future<List<Item>> queue() async {
    final rows = await db.query(
      'items',
      where: "state NOT IN ('completed','cancelled')",
      orderBy: 'queue_order ASC',
    );
    return rows.map(Item.fromRow).toList();
  }

  /// Duplicate check (FR-8): returns the newest item with this URL that is
  /// either in the queue or in the library.
  Future<Item?> findByNormalizedUrl(String normalized) async {
    final rows = await db.query(
      'items',
      where: "normalized_url = ? AND state <> 'cancelled'",
      whereArgs: [normalized],
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : Item.fromRow(rows.first);
  }

  /// The newest item of YouTube video [id], whatever its link looked like.
  Future<Item?> findByYoutubeId(String id) async {
    final rows = await db.query(
      'items',
      where:
          "state <> 'cancelled' AND (normalized_url LIKE ? OR "
          'normalized_url LIKE ? OR normalized_url LIKE ? OR '
          'normalized_url LIKE ?)',
      whereArgs: ['%v=$id%', '%youtu.be/$id%', '%/shorts/$id%', '%/live/$id%'],
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : Item.fromRow(rows.first);
  }

  /// A finished download of [url] (same link, or the same YouTube video),
  /// sound first: «استمع» plays it from the phone instead of the internet
  /// (George, 0.5.x).
  Future<Item?> findSaved(String url, {String? youtubeId}) async {
    final rows = await db.query(
      'items',
      where:
          "state = 'completed' AND media_ref IS NOT NULL AND "
          '(normalized_url = ? OR normalized_url LIKE ? OR '
          'normalized_url LIKE ? OR normalized_url LIKE ? OR '
          'normalized_url LIKE ?)',
      whereArgs: [
        normalizeUrl(url),
        if (youtubeId != null) ...[
          '%v=$youtubeId%',
          '%youtu.be/$youtubeId%',
          '%/shorts/$youtubeId%',
          '%/live/$youtubeId%',
        ] else ...[
          '\u0000',
          '\u0000',
          '\u0000',
          '\u0000',
        ],
      ],
      orderBy: "CASE kind WHEN 'audio' THEN 0 ELSE 1 END, id DESC",
      limit: 1,
    );
    return rows.isEmpty ? null : Item.fromRow(rows.first);
  }

  // ---- playlists and channels (0.5) --------------------------------------

  Future<DownloadGroup> insertGroup(DownloadGroup g) async {
    g.id = await db.insert('groups', g.toRow()..remove('id'));
    return g;
  }

  Future<List<DownloadGroup>> groups() async => (await db.query(
    'groups',
    orderBy: 'id ASC',
  )).map(DownloadGroup.fromRow).toList();

  /// Done with a group once none of its items is left in the queue.
  Future<void> deleteGroup(int id) =>
      db.delete('groups', where: 'id = ?', whereArgs: [id]);

  /// All items of a group, finished ones too, in their list order.
  Future<List<Item>> groupItems(int groupId) async => (await db.query(
    'items',
    where: "group_id = ? AND state <> 'cancelled'",
    whereArgs: [groupId],
    orderBy: 'queue_order ASC',
  )).map(Item.fromRow).toList();

  /// Finished videos per group: count and bytes.
  Future<Map<int, ({int count, int bytes})>> groupDoneTotals() async {
    final rows = await db.rawQuery(
      "SELECT group_id AS g, COUNT(*) AS n, SUM(COALESCE(total_bytes, 0)) AS b "
      "FROM items WHERE state = 'completed' AND group_id IS NOT NULL "
      'GROUP BY group_id',
    );
    return {
      for (final r in rows)
        r['g'] as int: (count: r['n'] as int, bytes: (r['b'] as num).toInt()),
    };
  }

  Future<double> nextQueueOrder() async {
    final r = await db.rawQuery('SELECT MAX(queue_order) AS m FROM items');
    return ((r.first['m'] as num?)?.toDouble() ?? 0) + 1;
  }

  Future<double> topQueueOrder() async {
    final r = await db.rawQuery(
      "SELECT MIN(queue_order) AS m FROM items WHERE state NOT IN ('completed','cancelled')",
    );
    return ((r.first['m'] as num?)?.toDouble() ?? 1) - 1;
  }

  /// Library (FR-32…FR-35). Search runs on the normalised title column.
  Future<List<Item>> library({
    String query = '',
    LibrarySort sort = LibrarySort.dateAdded,
    LibraryFilter filter = LibraryFilter.all,
    int? limit,
  }) async {
    final where = <String>["state = 'completed'"];
    final args = <Object>[];
    if (filter == LibraryFilter.files) {
      where.add("kind IN ('image','file')");
    } else if (filter != LibraryFilter.all) {
      where.add('kind = ?');
      args.add(filter.name);
    }
    final q = normalizeForSearch(query);
    if (q.isNotEmpty) {
      where.add("title_norm LIKE ? ESCAPE '\\'");
      args.add(
        '%${q.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_')}%',
      );
    }
    final orderBy = switch (sort) {
      LibrarySort.dateAdded => 'completed_at DESC',
      // Name order is refined with locale collation in Dart (FR-34).
      LibrarySort.name => 'title_norm ASC',
      LibrarySort.size => 'total_bytes DESC',
      LibrarySort.duration => 'duration_ms DESC',
    };
    final rows = await db.query(
      'items',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: orderBy,
      limit: limit,
    );
    return rows.map(Item.fromRow).toList();
  }

  Future<({int count, int bytes})> libraryTotals() async {
    final r = await db.rawQuery(
      "SELECT COUNT(*) AS c, COALESCE(SUM(total_bytes),0) AS b FROM items WHERE state = 'completed'",
    );
    return (count: r.first['c'] as int, bytes: (r.first['b'] as num).toInt());
  }

  /// Library count and size per kind, for the storage card in settings.
  Future<Map<MediaKind, ({int count, int bytes})>> kindTotals() async {
    final r = await db.rawQuery(
      "SELECT kind, COUNT(*) AS c, COALESCE(SUM(total_bytes),0) AS b FROM items WHERE state = 'completed' GROUP BY kind",
    );
    return {
      for (final row in r)
        MediaKind.values.byName(row['kind'] as String): (
          count: row['c'] as int,
          bytes: (row['b'] as num).toInt(),
        ),
    };
  }

  Future<List<Segment>> segments(int itemId) async {
    final rows = await db.query(
      'segments',
      where: 'item_id = ?',
      whereArgs: [itemId],
      orderBy: 'start_byte',
    );
    return rows.map(Segment.fromRow).toList();
  }

  /// Replaces all parts of an item (new plan, work stealing, re-split).
  Future<void> replaceSegments(int itemId, List<Segment> segments) =>
      db.transaction((txn) async {
        await txn.delete('segments', where: 'item_id = ?', whereArgs: [itemId]);
        for (final s in segments) {
          s.id = await txn.insert('segments', s.toRow()..remove('id'));
        }
      });

  Future<void> savePosition(int itemId, int positionMs) => db.update(
    'items',
    {'position_ms': positionMs},
    where: 'id = ?',
    whereArgs: [itemId],
  );
}

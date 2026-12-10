import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

/// Schema version. Bump and add a step to [_migrate] for every change.
const schemaVersion = 3;

/// The whole schema. Every download is one row in `items` from the moment it
/// is added; completed rows are the library. Parts live in `segments`.
const schemaV1 = <String>[
  '''
  CREATE TABLE items (
    id               INTEGER PRIMARY KEY AUTOINCREMENT,
    url              TEXT    NOT NULL,
    normalized_url   TEXT    NOT NULL,
    final_url        TEXT,
    title            TEXT    NOT NULL CHECK (length(trim(title)) > 0),
    title_norm       TEXT    NOT NULL,
    extension        TEXT    NOT NULL,
    mime             TEXT,
    kind             TEXT    NOT NULL CHECK (kind IN ('audio','video')),
    state            TEXT    NOT NULL CHECK (state IN ('queued','waitingForNetwork','running','paused','failed','completed','cancelled')),
    total_bytes      INTEGER CHECK (total_bytes IS NULL OR total_bytes >= 0),
    downloaded_bytes INTEGER NOT NULL DEFAULT 0 CHECK (downloaded_bytes >= 0),
    accept_ranges    INTEGER NOT NULL DEFAULT 0,
    etag             TEXT,
    last_modified    TEXT,
    parts_requested  INTEGER NOT NULL DEFAULT 4 CHECK (parts_requested IN (1,2,4,8)),
    parts_limit      INTEGER,
    partial_path     TEXT,
    media_ref        TEXT,
    error_code       TEXT,
    error_detail     TEXT,
    retry_count      INTEGER NOT NULL DEFAULT 0,
    duration_ms      INTEGER,
    created_at       INTEGER NOT NULL,
    completed_at     INTEGER,
    queue_order      REAL    NOT NULL,
    restarted        INTEGER NOT NULL DEFAULT 0,
    position_ms      INTEGER NOT NULL DEFAULT 0,
    probed           INTEGER NOT NULL DEFAULT 1,
    CHECK (state <> 'completed' OR media_ref IS NOT NULL)
  )''',
  // Queue screen: everything not completed, in FIFO order.
  'CREATE INDEX idx_items_queue ON items(state, queue_order)',
  // Duplicate check on add (FR-8).
  'CREATE INDEX idx_items_url ON items(normalized_url)',
  // Library default sort (FR-34).
  'CREATE INDEX idx_items_completed ON items(completed_at DESC) WHERE state = \'completed\'',
  '''
  CREATE TABLE segments (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id     INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
    start_byte  INTEGER NOT NULL CHECK (start_byte >= 0),
    end_byte    INTEGER NOT NULL CHECK (end_byte >= start_byte - 1),
    downloaded  INTEGER NOT NULL DEFAULT 0 CHECK (downloaded >= 0)
  )''',
  'CREATE INDEX idx_segments_item ON segments(item_id)',
  '''
  CREATE TABLE settings (
    key   TEXT PRIMARY KEY,
    value TEXT NOT NULL
  )''',
];

Future<Database> openShelfDatabase({String? path}) async {
  final DatabaseFactory factory;
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    ffi.sqfliteFfiInit();
    factory = ffi.databaseFactoryFfi;
  } else {
    factory = databaseFactory;
  }
  final dbPath =
      path ?? p.join((await getApplicationSupportDirectory()).path, 'shelf.db');
  return factory.openDatabase(
    dbPath,
    options: OpenDatabaseOptions(
      version: schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        // WAL survives process death mid-write without corrupting (NFR-11).
        await db.rawQuery('PRAGMA journal_mode = WAL');
      },
      onCreate: (db, version) async {
        final batch = db.batch();
        for (final sql in [...schemaV1, ...schemaV2, ...schemaV3]) {
          batch.execute(sql);
        }
        await batch.commit(noResult: true);
      },
      onUpgrade: _migrate,
    ),
  );
}

/// v2 (0.3.0): site links downloaded by yt-dlp.
const schemaV2 = <String>[
  'ALTER TABLE items ADD COLUMN extractor TEXT',
  'ALTER TABLE items ADD COLUMN format_id TEXT',
];

/// v3 (0.4.0): `kind` also takes 'image' and 'file'. SQLite cannot change a
/// CHECK in place, so both tables are rebuilt. segments is copied first and
/// dropped before items, so the ON DELETE CASCADE never fires; the renames
/// then point segments back at items.
const schemaV3 = <String>[
  '''
  CREATE TABLE items_v3 (
    id               INTEGER PRIMARY KEY AUTOINCREMENT,
    url              TEXT    NOT NULL,
    normalized_url   TEXT    NOT NULL,
    final_url        TEXT,
    title            TEXT    NOT NULL CHECK (length(trim(title)) > 0),
    title_norm       TEXT    NOT NULL,
    extension        TEXT    NOT NULL,
    mime             TEXT,
    kind             TEXT    NOT NULL CHECK (kind IN ('audio','video','image','file')),
    state            TEXT    NOT NULL CHECK (state IN ('queued','waitingForNetwork','running','paused','failed','completed','cancelled')),
    total_bytes      INTEGER CHECK (total_bytes IS NULL OR total_bytes >= 0),
    downloaded_bytes INTEGER NOT NULL DEFAULT 0 CHECK (downloaded_bytes >= 0),
    accept_ranges    INTEGER NOT NULL DEFAULT 0,
    etag             TEXT,
    last_modified    TEXT,
    parts_requested  INTEGER NOT NULL DEFAULT 4 CHECK (parts_requested IN (1,2,4,8)),
    parts_limit      INTEGER,
    partial_path     TEXT,
    media_ref        TEXT,
    error_code       TEXT,
    error_detail     TEXT,
    retry_count      INTEGER NOT NULL DEFAULT 0,
    duration_ms      INTEGER,
    created_at       INTEGER NOT NULL,
    completed_at     INTEGER,
    queue_order      REAL    NOT NULL,
    restarted        INTEGER NOT NULL DEFAULT 0,
    position_ms      INTEGER NOT NULL DEFAULT 0,
    probed           INTEGER NOT NULL DEFAULT 1,
    extractor        TEXT,
    format_id        TEXT,
    thumb_url        TEXT,
    CHECK (state <> 'completed' OR media_ref IS NOT NULL)
  )''',
  'INSERT INTO items_v3 (id, url, normalized_url, final_url, title, title_norm, extension, mime, kind, state, total_bytes, '
      'downloaded_bytes, accept_ranges, etag, last_modified, parts_requested, parts_limit, partial_path, media_ref, error_code, '
      'error_detail, retry_count, duration_ms, created_at, completed_at, queue_order, restarted, position_ms, probed, extractor, format_id) '
      'SELECT id, url, normalized_url, final_url, title, title_norm, extension, mime, kind, state, total_bytes, '
      'downloaded_bytes, accept_ranges, etag, last_modified, parts_requested, parts_limit, partial_path, media_ref, error_code, '
      'error_detail, retry_count, duration_ms, created_at, completed_at, queue_order, restarted, position_ms, probed, extractor, format_id FROM items',
  '''
  CREATE TABLE segments_v3 (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id     INTEGER NOT NULL REFERENCES items_v3(id) ON DELETE CASCADE,
    start_byte  INTEGER NOT NULL CHECK (start_byte >= 0),
    end_byte    INTEGER NOT NULL CHECK (end_byte >= start_byte - 1),
    downloaded  INTEGER NOT NULL DEFAULT 0 CHECK (downloaded >= 0)
  )''',
  'INSERT INTO segments_v3 SELECT id, item_id, start_byte, end_byte, downloaded FROM segments',
  'DROP TABLE segments',
  'DROP TABLE items',
  'ALTER TABLE items_v3 RENAME TO items',
  'ALTER TABLE segments_v3 RENAME TO segments',
  'CREATE INDEX idx_items_queue ON items(state, queue_order)',
  'CREATE INDEX idx_items_url ON items(normalized_url)',
  'CREATE INDEX idx_items_completed ON items(completed_at DESC) WHERE state = \'completed\'',
  'CREATE INDEX idx_segments_item ON segments(item_id)',
];

Future<void> _migrate(Database db, int from, int to) async {
  if (from < 2) {
    for (final sql in schemaV2) {
      await db.execute(sql);
    }
  }
  if (from < 3) {
    for (final sql in schemaV3) {
      await db.execute(sql);
    }
  }
}

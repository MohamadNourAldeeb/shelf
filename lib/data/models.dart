import '../engine/errors.dart';

/// FR-11. Stored as the enum name.
enum DownloadState {
  queued,
  waitingForNetwork,
  running,
  paused,
  failed,
  completed,
  cancelled;

  bool get isActive =>
      this == running || this == queued || this == waitingForNetwork;
  bool get inQueue => this != completed && this != cancelled;
}

/// image and file came with the in-app browser (0.4.0): pictures and any
/// other file the user asks for (rar, zip, pdf, apk...).
enum MediaKind {
  audio,
  video,
  image,
  file;

  bool get isMedia => this == audio || this == video;
}

/// One download, from the moment it is added until it is removed.
/// Completed items are the library (FR-32).
class Item {
  Item({
    this.id,
    required this.url,
    required this.normalizedUrl,
    this.finalUrl,
    required this.title,
    required this.extension,
    this.mime,
    required this.kind,
    required this.state,
    this.totalBytes,
    this.downloadedBytes = 0,
    this.acceptRanges = false,
    this.etag,
    this.lastModified,
    this.partsRequested = 4,
    this.partsLimit,
    this.partialPath,
    this.mediaRef,
    this.errorCode,
    this.errorDetail,
    this.retryCount = 0,
    this.durationMs,
    required this.createdAt,
    this.completedAt,
    required this.queueOrder,
    this.restarted = false,
    this.positionMs = 0,
    this.probed = true,
    this.extractor,
    this.formatId,
    this.thumbUrl,
    this.artist,
    this.stream = false,
    this.schedule,
    this.groupId,
    this.note,
  });

  /// Scheduled download (0.5): `night`, `charge`, `at:<epoch ms>`, or `go`
  /// once its time came (then only the schedule conditions apply). Null for
  /// an ordinary download. See engine/schedule.dart.
  String? schedule;

  /// The playlist or channel this item was added with (0.5).
  int? groupId;

  /// A short fact shown on the row, e.g. the quality that was used when the
  /// chosen one was missing (`fallback:720:480`).
  String? note;

  /// Listen tab (0.4.1): played from YouTube without downloading. Never
  /// stored; [mediaRef] is filled with the stream address when it plays.
  final bool stream;

  /// Channel name for a streamed item (not stored).
  String? artist;

  int? id;
  final String url;
  final String normalizedUrl;
  String? finalUrl;
  String title;
  String extension;
  String? mime;
  MediaKind kind;
  DownloadState state;
  int? totalBytes;
  int downloadedBytes;
  bool acceptRanges;
  String? etag;
  String? lastModified;
  int partsRequested;

  /// Set when the server pushed back on parallel connections (FR-50).
  int? partsLimit;

  /// App-private (Android) or `.part` next to the final file (Windows).
  String? partialPath;

  /// `content://` URI on Android, absolute file path on Windows.
  String? mediaRef;
  ErrorCode? errorCode;
  String? errorDetail;
  int retryCount;
  int? durationMs;
  final DateTime createdAt;
  DateTime? completedAt;
  double queueOrder;
  bool restarted;
  int positionMs;

  /// False when the link was added offline and has not been probed yet (NFR-7).
  bool probed;

  /// Null for a direct media link (the Dart engine downloads it). 'ytdlp'
  /// for a site link (YouTube, Facebook, …): yt-dlp downloads it.
  String? extractor;

  /// yt-dlp format selector chosen in the add sheet (e.g. a quality).
  String? formatId;

  /// The site's thumbnail, made the file's cover when it finishes (0.4.0).
  String? thumbUrl;

  bool get isSite => extractor != null;

  String get fileName => extension.isEmpty ? title : '$title.$extension';
  String get host => Uri.tryParse(finalUrl ?? url)?.host ?? '';
  bool get isInsecure => Uri.tryParse(url)?.scheme == 'http';
  double? get fraction => totalBytes == null || totalBytes == 0
      ? null
      : downloadedBytes / totalBytes!;

  Map<String, Object?> toRow() => {
    'id': id,
    'url': url,
    'normalized_url': normalizedUrl,
    'final_url': finalUrl,
    'title': title,
    'extension': extension,
    'mime': mime,
    'kind': kind.name,
    'state': state.name,
    'total_bytes': totalBytes,
    'downloaded_bytes': downloadedBytes,
    'accept_ranges': acceptRanges ? 1 : 0,
    'etag': etag,
    'last_modified': lastModified,
    'parts_requested': partsRequested,
    'parts_limit': partsLimit,
    'partial_path': partialPath,
    'media_ref': mediaRef,
    'error_code': errorCode?.name,
    'error_detail': errorDetail,
    'retry_count': retryCount,
    'duration_ms': durationMs,
    'created_at': createdAt.millisecondsSinceEpoch,
    'completed_at': completedAt?.millisecondsSinceEpoch,
    'queue_order': queueOrder,
    'restarted': restarted ? 1 : 0,
    'position_ms': positionMs,
    'probed': probed ? 1 : 0,
    'extractor': extractor,
    'format_id': formatId,
    'thumb_url': thumbUrl,
    'schedule': schedule,
    'group_id': groupId,
    'note': note,
  };

  static Item fromRow(Map<String, Object?> r) => Item(
    id: r['id'] as int,
    url: r['url'] as String,
    normalizedUrl: r['normalized_url'] as String,
    finalUrl: r['final_url'] as String?,
    title: r['title'] as String,
    extension: r['extension'] as String,
    mime: r['mime'] as String?,
    kind: MediaKind.values.byName(r['kind'] as String),
    state: DownloadState.values.byName(r['state'] as String),
    totalBytes: r['total_bytes'] as int?,
    downloadedBytes: r['downloaded_bytes'] as int,
    acceptRanges: r['accept_ranges'] == 1,
    etag: r['etag'] as String?,
    lastModified: r['last_modified'] as String?,
    partsRequested: r['parts_requested'] as int,
    partsLimit: r['parts_limit'] as int?,
    partialPath: r['partial_path'] as String?,
    mediaRef: r['media_ref'] as String?,
    errorCode: r['error_code'] == null
        ? null
        : ErrorCode.values.asNameMap()[r['error_code']] ?? ErrorCode.unknown,
    errorDetail: r['error_detail'] as String?,
    retryCount: r['retry_count'] as int,
    durationMs: r['duration_ms'] as int?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
    completedAt: r['completed_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(r['completed_at'] as int),
    queueOrder: (r['queue_order'] as num).toDouble(),
    restarted: r['restarted'] == 1,
    positionMs: r['position_ms'] as int,
    probed: r['probed'] == 1,
    extractor: r['extractor'] as String?,
    formatId: r['format_id'] as String?,
    thumbUrl: r['thumb_url'] as String?,
    schedule: r['schedule'] as String?,
    groupId: r['group_id'] as int?,
    note: r['note'] as String?,
  );
}

/// A playlist or channel added in one go (0.5): its videos are ordinary
/// items that point here with [Item.groupId].
class DownloadGroup {
  DownloadGroup({
    this.id,
    required this.url,
    required this.title,
    required this.channel,
    required this.isChannel,
    required this.audioOnly,
    this.height,
    required this.folder,
    required this.numbered,
    required this.total,
    this.thumbUrl,
    this.thumbs = const [],
    required this.createdAt,
  });

  int? id;
  final String url;
  final String title;
  final String? channel;
  final bool isChannel;
  final bool audioOnly;

  /// The quality chosen for every video; null = the best.
  final int? height;
  final bool folder;
  final bool numbered;

  /// Videos picked when it was added.
  final int total;
  final String? thumbUrl;

  /// Up to three thumbnails for the cover collage.
  final List<String> thumbs;
  final DateTime createdAt;

  Map<String, Object?> toRow() => {
    'id': id,
    'url': url,
    'title': title,
    'channel': channel,
    'is_channel': isChannel ? 1 : 0,
    'audio_only': audioOnly ? 1 : 0,
    'height': height,
    'folder': folder ? 1 : 0,
    'numbered': numbered ? 1 : 0,
    'total': total,
    'thumb_url': thumbUrl,
    'thumbs': thumbs.join('\n'),
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  static DownloadGroup fromRow(Map<String, Object?> r) => DownloadGroup(
    id: r['id'] as int,
    url: r['url'] as String,
    title: r['title'] as String,
    channel: r['channel'] as String?,
    isChannel: r['is_channel'] == 1,
    audioOnly: r['audio_only'] == 1,
    height: r['height'] as int?,
    folder: r['folder'] == 1,
    numbered: r['numbered'] == 1,
    total: r['total'] as int,
    thumbUrl: r['thumb_url'] as String?,
    thumbs: ((r['thumbs'] as String?) ?? '')
        .split('\n')
        .where((t) => t.isNotEmpty)
        .toList(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
  );
}

/// One part of a segmented download (FR-46…FR-51). `end` is inclusive.
class Segment {
  Segment({
    this.id,
    required this.itemId,
    required this.start,
    required this.end,
    this.downloaded = 0,
  });

  int? id;
  final int itemId;
  final int start;
  int end;
  int downloaded;

  int get length => end - start + 1;
  int get remaining => length - downloaded;
  int get nextByte => start + downloaded;
  bool get done => remaining <= 0;

  Map<String, Object?> toRow() => {
    'id': id,
    'item_id': itemId,
    'start_byte': start,
    'end_byte': end,
    'downloaded': downloaded,
  };

  static Segment fromRow(Map<String, Object?> r) => Segment(
    id: r['id'] as int,
    itemId: r['item_id'] as int,
    start: r['start_byte'] as int,
    end: r['end_byte'] as int,
    downloaded: r['downloaded'] as int,
  );
}

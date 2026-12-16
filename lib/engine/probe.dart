import '../core/request_hints.dart';

import 'dart:async';
import 'dart:io';

import '../core/urls.dart';
import '../data/models.dart';
import 'errors.dart';

/// What the server told us about a URL before queueing it (FR-6).
class ProbeResult {
  ProbeResult({
    required this.finalUrl,
    required this.contentType,
    required this.totalBytes,
    required this.acceptRanges,
    required this.etag,
    required this.lastModified,
    required this.title,
    required this.extension,
    required this.kind,
  });

  final String finalUrl;
  final String? contentType;
  final int? totalBytes;
  final bool acceptRanges;
  final String? etag;
  final String? lastModified;
  final String title;
  final String extension;
  final MediaKind kind;

  /// FR-47: segmenting needs ranges, a known size, and at least 4 MB.
  bool get canSegment =>
      acceptRanges && totalBytes != null && totalBytes! >= minSegmentedSize;
}

const minSegmentedSize = 4 * 1000 * 1000;
const maxFileSize = 8 * 1000 * 1000 * 1000; // FR-28 FILE_TOO_LARGE

const _mimeToExtension = {
  'video/mp4': 'mp4',
  'video/webm': 'webm',
  'video/x-matroska': 'mkv',
  'video/quicktime': 'mov',
  'video/3gpp': '3gp',
  'video/x-m4v': 'm4v',
  'audio/mpeg': 'mp3',
  'audio/mp3': 'mp3',
  'audio/mp4': 'm4a',
  'audio/x-m4a': 'm4a',
  'audio/aac': 'aac',
  'audio/ogg': 'ogg',
  'audio/opus': 'opus',
  'audio/webm': 'webm',
  'audio/flac': 'flac',
  'audio/x-flac': 'flac',
  'audio/wav': 'wav',
  'audio/x-wav': 'wav',
};

const _fileMimeToExtension = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/gif': 'gif',
  'image/webp': 'webp',
  'image/avif': 'avif',
  'image/bmp': 'bmp',
  'image/svg+xml': 'svg',
  'image/heic': 'heic',
  'application/zip': 'zip',
  'application/x-zip-compressed': 'zip',
  'application/vnd.rar': 'rar',
  'application/x-rar-compressed': 'rar',
  'application/x-7z-compressed': '7z',
  'application/gzip': 'gz',
  'application/x-tar': 'tar',
  'application/pdf': 'pdf',
  'application/epub+zip': 'epub',
  'application/vnd.android.package-archive': 'apk',
  'application/x-msdownload': 'exe',
  'application/x-bittorrent': 'torrent',
  'text/plain': 'txt',
  'text/csv': 'csv',
};

String mimeForExtension(String ext, MediaKind kind) {
  for (final e in _mimeToExtension.entries) {
    if (e.value == ext && e.key.startsWith(kind.name)) return e.key;
  }
  for (final e in _fileMimeToExtension.entries) {
    if (e.value == ext) return e.key;
  }
  return switch (kind) {
    MediaKind.audio => 'audio/*',
    MediaKind.video => 'video/*',
    MediaKind.image => 'image/*',
    MediaKind.file => 'application/octet-stream',
  };
}

bool _isWebPage(String? type) =>
    type == 'text/html' || type == 'application/xhtml+xml';

typedef HttpClientFactory = HttpClient Function();

HttpClient defaultHttpClient() => HttpClient()
  ..connectionTimeout = const Duration(seconds: 10)
  ..idleTimeout = const Duration(seconds: 15)
  ..userAgent = 'Shelf/1.0';

/// Runs the HEAD probe, falling back to a one-byte ranged GET when HEAD is
/// rejected. Throws [DownloadException] with [ErrorCode.notMedia] when the
/// URL is not audio or video (FR-7, FR-30).
Future<ProbeResult> probeUrl(
  String url, {
  HttpClientFactory clientFactory = defaultHttpClient,
  DateTime? now,
}) async {
  final client = clientFactory();
  try {
    HttpClientResponse response;
    var fromRangedGet = false;
    try {
      response = await _send(client, 'HEAD', url);
      if (response.statusCode >= 400) {
        await response.drain<void>();
        throw _HeadRejected();
      }
      // A HEAD with no size (common for links caught in the browser):
      // a one-byte range usually says the whole size in Content-Range.
      if (response.headers.contentLength < 0 &&
          !_isWebPage(response.headers.contentType?.mimeType.toLowerCase())) {
        await response.drain<void>().catchError((_) {});
        throw _HeadRejected();
      }
    } on _HeadRejected {
      response = await _send(client, 'GET', url, range: 'bytes=0-0');
      fromRangedGet = true;
    }
    final status = response.statusCode;
    if (status >= 400) {
      await response.drain<void>().catchError((_) {});
      throw errorForStatus(
        status,
        resumed: false,
        retryAfter: response.headers.value('retry-after'),
        url: url,
      );
    }
    final headers = response.headers;
    final finalUri = response.redirects.isEmpty
        ? Uri.parse(url)
        : _resolveRedirects(Uri.parse(url), response.redirects);
    final contentType = headers.contentType?.mimeType.toLowerCase();

    int? total;
    var acceptRanges =
        headers
            .value(HttpHeaders.acceptRangesHeader)
            ?.toLowerCase()
            .contains('bytes') ??
        false;
    if (fromRangedGet && status == 206) {
      acceptRanges = true;
      final range = headers.value(HttpHeaders.contentRangeHeader);
      final slash = range?.lastIndexOf('/') ?? -1;
      if (range != null && slash >= 0) {
        total = int.tryParse(range.substring(slash + 1));
      }
    } else if (!fromRangedGet || status == 200) {
      total = headers.contentLength >= 0 ? headers.contentLength : null;
    }
    if (fromRangedGet) {
      // Abort the body; we only needed the headers.
      unawaited(response.drain<void>().catchError((_) {}));
    }

    // FR-7 acceptance rule.
    final ext = urlExtension(finalUri).isNotEmpty
        ? urlExtension(finalUri)
        : urlExtension(Uri.parse(url));
    // 0.4.0: pictures and regular files too (zip, rar, pdf, apk...). A web
    // page is never a download.
    final disposition = headers.value('content-disposition');
    final dispositionName = fileNameFromContentDisposition(disposition);
    final anyFile = RequestHints.anyFileAllowed(url);
    MediaKind? kind;
    if (!_isWebPage(contentType)) {
      if (contentType != null && contentType.startsWith('audio/')) {
        kind = MediaKind.audio;
      }
      if (contentType != null && contentType.startsWith('video/')) {
        kind = MediaKind.video;
      }
      if (contentType != null && contentType.startsWith('image/')) {
        kind = MediaKind.image;
      }
      if (kind == null && dispositionName != null) {
        kind = kindForExtension(splitExtension(dispositionName).$2);
      }
      if (kind == null &&
          (contentType == null ||
              contentType == 'application/octet-stream' ||
              contentType == 'binary/octet-stream')) {
        kind = kindForExtension(ext);
      }
      kind ??= _fileMimeToExtension.containsKey(contentType)
          ? MediaKind.file
          : null;
      if (kind == null &&
          (anyFile ||
              (disposition?.toLowerCase().contains('attachment') ?? false))) {
        kind = MediaKind.file;
      }
    }
    if (kind == null) {
      throw DownloadException(
        ErrorCode.notMedia,
        'Content-Type: ${contentType ?? 'none'} · $finalUri',
      );
    }
    if (total != null && total > maxFileSize) {
      throw DownloadException(ErrorCode.fileTooLarge, 'Content-Length: $total');
    }

    // FR-9 file name.
    final rawName = dispositionName ?? fileNameFromUrl(finalUri);
    var (base, nameExt) = rawName == null ? ('', '') : splitExtension(rawName);
    base = sanitizeBaseName(base);
    if (base.isEmpty) base = defaultTitle(now ?? DateTime.now());
    String extension;
    if (kind.isMedia) {
      extension = mediaExtensions.contains(nameExt) ? nameExt : ext;
      if (!mediaExtensions.contains(extension)) {
        extension =
            _mimeToExtension[contentType] ??
            (kind == MediaKind.audio ? 'mp3' : 'mp4');
      }
    } else {
      final safe = RegExp(r'^[a-z0-9]{1,8}$');
      extension = safe.hasMatch(nameExt)
          ? nameExt
          : (safe.hasMatch(ext)
                ? ext
                : (_fileMimeToExtension[contentType] ?? 'bin'));
    }

    return ProbeResult(
      finalUrl: finalUri.toString(),
      contentType: contentType,
      totalBytes: total,
      acceptRanges: acceptRanges,
      etag: headers.value(HttpHeaders.etagHeader),
      lastModified: headers.value(HttpHeaders.lastModifiedHeader),
      title: base,
      extension: extension,
      kind: kind,
    );
  } catch (e) {
    throw errorForException(e);
  } finally {
    client.close(force: true);
  }
}

String defaultTitle(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'Shelf_${t.year}${two(t.month)}${two(t.day)}_${two(t.hour)}${two(t.minute)}${two(t.second)}';
}

class _HeadRejected implements Exception {}

Future<HttpClientResponse> _send(
  HttpClient client,
  String method,
  String url, {
  String? range,
}) async {
  final request = await client
      .openUrl(method, Uri.parse(url))
      .timeout(const Duration(seconds: 15));
  request.followRedirects = true;
  request.maxRedirects = 10;
  final referer = RequestHints.refererFor(url);
  if (referer != null) {
    request.headers.set(HttpHeaders.refererHeader, referer);
    request.headers.set(
      HttpHeaders.userAgentHeader,
      RequestHints.agentFor(url),
    );
  }
  final cookies = RequestHints.cookiesFor(url);
  if (cookies != null) request.headers.set(HttpHeaders.cookieHeader, cookies);
  if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);
  return request.close().timeout(const Duration(seconds: 15));
}

Uri _resolveRedirects(Uri start, List<RedirectInfo> redirects) {
  var current = start;
  for (final r in redirects) {
    current = current.resolveUri(r.location);
  }
  return current;
}

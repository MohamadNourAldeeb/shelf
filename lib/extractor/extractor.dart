/// Phase 2 extension point (requirements D1, US-20…US-23).
///
/// Phase 1 only has [DirectMediaExtractor], which wraps the HEAD probe. In
/// Phase 2 a `YtDlpExtractor` (youtubedl-android on Android, yt-dlp.exe on
/// Windows) implements the same interface. The add sheet asks the registry
/// for the first extractor that [Extractor.canHandle]s a URL, shows its
/// formats, and hands the chosen [MediaFormat] to the engine.
library;

import '../data/models.dart';
import '../engine/probe.dart';

/// One downloadable variant of a link.
class MediaFormat {
  const MediaFormat({
    required this.id,
    required this.kind,
    required this.extension,
    required this.url,
    this.totalBytes,
    this.label,
    this.height,
    this.bitrateKbps,
    this.acceptRanges = false,
    this.headers = const {},
  });

  final String id;
  final MediaKind kind;
  final String extension;

  /// Direct URL to download. Platform formats may expire.
  final String url;
  final int? totalBytes;

  /// e.g. "1080p · MP4" or "128 kbps".
  final String? label;
  final int? height;
  final int? bitrateKbps;
  final bool acceptRanges;
  final Map<String, String> headers;
}

class Extraction {
  const Extraction({
    required this.title,
    required this.formats,
    this.thumbnailUrl,
    this.durationMs,
    this.sourceSite,
    this.infoJson,
  });
  final String title;
  final List<MediaFormat> formats;
  final String? thumbnailUrl;
  final int? durationMs;
  final String? sourceSite;

  /// yt-dlp's full answer for a single video, reused by the download so
  /// the page isn't read twice (much faster start).
  final String? infoJson;
}

abstract interface class Extractor {
  /// Cheap check, no network.
  bool canHandle(Uri uri);

  /// Resolves the link into formats. Throws DownloadException on failure.
  Future<Extraction> extract(Uri uri);
}

/// Phase 1: a direct media URL has exactly one format.
class DirectMediaExtractor implements Extractor {
  const DirectMediaExtractor();

  @override
  bool canHandle(Uri uri) => uri.scheme == 'http' || uri.scheme == 'https';

  @override
  Future<Extraction> extract(Uri uri) async {
    final r = await probeUrl(uri.toString());
    return Extraction(
      title: r.title,
      formats: [
        MediaFormat(
          id: 'direct',
          kind: r.kind,
          extension: r.extension,
          url: r.finalUrl,
          totalBytes: r.totalBytes,
          acceptRanges: r.acceptRanges,
        ),
      ],
    );
  }
}

/// Ordered list; Phase 2 inserts the platform extractor before the direct one.
const List<Extractor> extractors = [DirectMediaExtractor()];

/// URL helpers for adding links (FR-1, FR-2, FR-8, FR-9).
library;

import '../data/models.dart';

final RegExp _urlPattern = RegExp(
  r'''https?://[^\s<>"'«»]+''',
  caseSensitive: false,
);

/// Trailing characters that are almost always punctuation around a link in
/// chat text, not part of it.
const _trailingPunctuation = '.,;:!?)]}،؛؟';

/// Returns the first http(s) URL in [text], or null (FR-2).
String? extractFirstUrl(String text) {
  final match = _urlPattern.firstMatch(text);
  if (match == null) return null;
  var url = match.group(0)!;
  while (url.isNotEmpty && _trailingPunctuation.contains(url[url.length - 1])) {
    url = url.substring(0, url.length - 1);
  }
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return null;
  return url;
}

/// True when [value] is a single http(s) URL with a host (FR-1).
bool isHttpUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

/// Normalises a URL for duplicate detection (FR-8): lowercase scheme and
/// host, fragment removed. Path and query are kept as-is because they are
/// case-sensitive on most servers.
/// The video id of a YouTube link (watch, youtu.be, shorts, live, embed),
/// so the same video is found whatever form its link took.
String? youtubeId(String url) {
  final m = RegExp(
    r'(?:youtube(?:-nocookie)?\.com/(?:watch\?(?:.*&)?v=|shorts/|live/|embed/)|youtu\.be/)([\w-]{11})',
  ).firstMatch(url);
  return m?.group(1);
}

String normalizeUrl(String url) {
  final uri = Uri.parse(url.trim());
  return uri
      .replace(scheme: uri.scheme.toLowerCase(), host: uri.host.toLowerCase())
      .removeFragment()
      .toString();
}

const audioExtensions = {
  'mp3',
  'm4a',
  'aac',
  'opus',
  'ogg',
  'oga',
  'flac',
  'wav',
};
const videoExtensions = {'mp4', 'm4v', 'mkv', 'webm', 'mov', '3gp'};
const mediaExtensions = {...audioExtensions, ...videoExtensions};
const imageExtensions = {
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'bmp',
  'avif',
  'heic',
  'svg',
};

/// Regular files the app takes even from a pasted link (anything else needs
/// an explicit "download" from the browser).
const fileExtensions = {
  'zip', 'rar', '7z', 'tar', 'gz', 'tgz', 'bz2', 'xz', 'iso', //
  'pdf',
  'epub',
  'doc',
  'docx',
  'xls',
  'xlsx',
  'ppt',
  'pptx',
  'txt',
  'csv',
  'srt',
  'vtt',
  'apk',
  'apks',
  'xapk',
  'exe',
  'msi',
  'dmg',
  'deb',
  'jar',
  'torrent',
  'json',
  'xml',
};

/// Kind for a bare extension, or null when it is unknown.
MediaKind? kindForExtension(String ext) {
  if (audioExtensions.contains(ext)) return MediaKind.audio;
  if (videoExtensions.contains(ext)) return MediaKind.video;
  if (imageExtensions.contains(ext)) return MediaKind.image;
  if (fileExtensions.contains(ext)) return MediaKind.file;
  return null;
}

/// Lowercase extension of the last path segment, without the dot, or ''.
String urlExtension(Uri uri) {
  final segment = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
  final dot = segment.lastIndexOf('.');
  if (dot < 0 || dot == segment.length - 1) return '';
  return segment.substring(dot + 1).toLowerCase();
}

const _invalidFileNameChars = r'\/:*?"<>|';

/// Makes [name] safe for every file system we write to (FR-9):
/// invalid characters become `_`, control characters are dropped, and the
/// result is capped at 120 characters. Arabic and other Unicode is kept as-is
/// (FR-10).
String sanitizeBaseName(String name) {
  final buffer = StringBuffer();
  for (final rune in name.runes) {
    final ch = String.fromCharCode(rune);
    if (rune < 0x20 || rune == 0x7f) continue;
    // Quotes around a title are just dropped ("name" → name).
    if (ch == '"') continue;
    buffer.write(_invalidFileNameChars.contains(ch) ? '_' : ch);
  }
  var result = buffer.toString().trim();
  // No stray underscore or space at the start (from a leading symbol).
  result = result.replaceFirst(RegExp(r'^[_\s]+'), '');
  // Windows rejects names that end with a dot or space.
  while (result.endsWith('.') || result.endsWith(' ')) {
    result = result.substring(0, result.length - 1);
  }
  final runes = result.runes.toList();
  if (runes.length > 120) result = String.fromCharCodes(runes.take(120)).trim();
  return result;
}

/// Splits `name.ext` into its base name and lowercase extension.
(String base, String ext) splitExtension(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot <= 0 || dot == fileName.length - 1) return (fileName, '');
  return (
    fileName.substring(0, dot),
    fileName.substring(dot + 1).toLowerCase(),
  );
}

/// Parses a Content-Disposition header and returns its file name, preferring
/// the RFC 5987 `filename*=` form, which is how servers send Arabic names.
String? fileNameFromContentDisposition(String? header) {
  if (header == null) return null;
  final star = RegExp(
    r"filename\*\s*=\s*([^']*)'[^']*'([^;]+)",
    caseSensitive: false,
  ).firstMatch(header);
  if (star != null) {
    try {
      return Uri.decodeComponent(star.group(2)!.trim().replaceAll('"', ''));
    } catch (_) {
      /* fall through to the plain form */
    }
  }
  final plain = RegExp(
    r'filename\s*=\s*("([^"]*)"|[^;]+)',
    caseSensitive: false,
  ).firstMatch(header);
  if (plain != null) {
    final value = (plain.group(2) ?? plain.group(1)!).trim();
    return value.isEmpty ? null : value;
  }
  return null;
}

/// Last URL path segment, URL-decoded, or null.
String? fileNameFromUrl(Uri uri) {
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) return null;
  try {
    return Uri.decodeComponent(segments.last);
  } catch (_) {
    return segments.last;
  }
}

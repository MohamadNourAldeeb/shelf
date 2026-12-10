/// Text helpers: Arabic search normalisation (FR-33) and bidi isolates (NFR-9).
library;

final RegExp _tashkeel = RegExp('[ؐ-ًؚ-ٰٟۖ-ۭ]');

/// Normalises Arabic (and Latin) text for search:
/// أ إ آ ٱ → ا, ة → ه, ى → ي, tashkeel and tatweel removed, lowercased.
String normalizeForSearch(String input) {
  return input
      .replaceAll(_tashkeel, '')
      .replaceAll('ـ', '') // tatweel
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .toLowerCase()
      .trim();
}

/// Wraps [text] in a first-strong isolate (FSI … PDI) so a Latin file name
/// or URL inside an Arabic sentence keeps its own direction.
String isolate(String text) => '\u2068$text\u2069';

/// Wraps [text] in a left-to-right isolate (LRI … PDI): URLs, paths, durations.
String ltrIsolate(String text) => '\u2066$text\u2069';

/// Finds [query] in [title] after normalising both, and returns the
/// [start, end) range in the original title, or null. Used to highlight the
/// matched part of a library title.
(int, int)? findNormalizedMatch(String title, String query) {
  final q = normalizeForSearch(query);
  if (q.isEmpty) return null;
  // Build the normalised title while tracking which original index each
  // normalised character came from.
  final map = <int>[];
  final buffer = StringBuffer();
  for (var i = 0; i < title.length; i++) {
    final n = normalizeForSearch(title[i]);
    for (var k = 0; k < n.length; k++) {
      buffer.write(n[k]);
      map.add(i);
    }
  }
  final normalized = buffer.toString();
  final at = normalized.indexOf(q);
  if (at < 0) return null;
  return (map[at], map[at + q.length - 1] + 1);
}

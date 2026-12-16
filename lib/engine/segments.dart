import '../data/models.dart';

/// Smallest part we ever create by splitting (FR-49).
const minPartBytes = 1000 * 1000;

/// Global cap on open connections across all downloads (FR-52).
const maxTotalConnections = 16;

/// Splits [total] bytes into [parts] contiguous segments (FR-46).
///
/// When [done] bytes at the start of the file are already on disk (a
/// download that ran over one connection before), they become one finished
/// segment and only the rest is split, so nothing is fetched twice.
List<Segment> planSegments({
  required int itemId,
  required int total,
  required int parts,
  int done = 0,
}) {
  final result = <Segment>[];
  var from = 0;
  if (done > 0 && done < total) {
    result.add(Segment(itemId: itemId, start: 0, end: done - 1, downloaded: done));
    from = done;
  }
  final left = total - from;
  final count = parts.clamp(1, 64);
  final size = left ~/ count;
  if (size < 1) {
    result.add(Segment(itemId: itemId, start: from, end: total - 1));
    return result;
  }
  for (var i = 0; i < count; i++) {
    final start = from + i * size;
    final end = i == count - 1 ? total - 1 : from + (i + 1) * size - 1;
    result.add(Segment(itemId: itemId, start: start, end: end));
  }
  return result;
}

/// Work stealing (FR-49): splits the segment with the most bytes left in
/// half and returns the new second half, or null when nothing is worth
/// splitting. The split segment keeps its first half and continues.
Segment? stealWork(List<Segment> segments, {required Set<Segment> busy}) {
  Segment? largest;
  for (final s in segments) {
    if (!busy.contains(s)) continue;
    if (largest == null || s.remaining > largest.remaining) largest = s;
  }
  if (largest == null || largest.remaining < 2 * minPartBytes) return null;
  final half = largest.remaining ~/ 2;
  final newStart = largest.nextByte + (largest.remaining - half);
  final stolen = Segment(
    itemId: largest.itemId,
    start: newStart,
    end: largest.end,
  );
  largest.end = newStart - 1;
  return stolen;
}

/// Re-plans the remaining bytes over a new number of parts when the user
/// changes parts while paused (FR-48). Finished bytes are kept.
List<Segment> replanRemaining(List<Segment> current, {required int parts}) {
  final open = current.where((s) => !s.done).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  final done = current.where((s) => s.done).toList();
  if (open.isEmpty) return current;
  // Keep each open segment's progress; split the biggest ones until we have
  // the requested count, or merge nothing (merging would discard nothing but
  // gains nothing either, so fewer parts just means fewer workers).
  final result = [...open];
  while (result.length < parts) {
    result.sort((a, b) => b.remaining.compareTo(a.remaining));
    final biggest = result.first;
    if (biggest.remaining < 2 * minPartBytes) break;
    final half = biggest.remaining ~/ 2;
    final newStart = biggest.nextByte + (biggest.remaining - half);
    result.add(
      Segment(itemId: biggest.itemId, start: newStart, end: biggest.end),
    );
    biggest.end = newStart - 1;
  }
  return [...done, ...result]..sort((a, b) => a.start.compareTo(b.start));
}

/// How many parts a download may open right now (FR-47, FR-50, FR-52).
int effectiveParts({
  required int requested,
  required int? serverLimit,
  required bool canSegment,
  required int connectionsInUse,
}) {
  if (!canSegment) return 1;
  var parts = requested;
  if (serverLimit != null && serverLimit < parts) parts = serverLimit;
  final free = maxTotalConnections - connectionsInUse;
  if (free < parts) parts = free;
  return parts < 1 ? 1 : parts;
}

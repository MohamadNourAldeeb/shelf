import 'dart:io';

import '../app/services.dart';
import '../core/save_folders.dart';
import '../data/models.dart';
import '../engine/cover_art.dart';
import 'convert_jobs.dart';
import 'media_tool.dart';

/// Runs one convert/trim job on [source] and adds the result to the library
/// as a new item (the source is never changed). Returns the new item.
///
/// [build] gets the output path without extension. [key] tells the copy
/// apart from its source in the library (`#audio`, `#clip-…`), so adding the
/// source's link again still finds the source.
Future<Item> convertAndSave({
  required Services services,
  required MediaTool tool,
  required Item source,
  required int jobId,
  required MediaJob Function(String outBase) build,
  required String title,
  required MediaKind kind,
  required String key,
  int? durationMs,
  bool embedCoverArt = true,
  void Function(Duration done)? onProgress,
}) async {
  final s = services;
  final dir = await s.bridge.partialsDir();
  await dir.create(recursive: true);
  final outBase =
      '${dir.path}/convert_${source.id}_${DateTime.now().millisecondsSinceEpoch}';
  final job = build(outBase);
  final out = File(job.args.last);
  try {
    await tool.run(jobId, source.mediaRef!, job.args, onProgress: onProgress);
    if (!await out.exists()) throw MediaToolException('no output');

    final coverPath = source.id == null ? null : Covers.pathFor(source.id!);
    final hasCover =
        coverPath != null && source.id != null && Covers.has(source.id!);
    if (embedCoverArt && hasCover && (job.ext == 'mp3' || job.ext == 'm4a')) {
      try {
        await embedCover(out, job.ext, await File(coverPath).readAsBytes());
      } catch (_) {} // the sound matters more than the picture
    }

    final bytes = await out.length();
    final ref = await s.bridge.publish(
      partialPath: out.path,
      fileName: '$title.${job.ext}',
      mime: job.mime,
      kind: kind,
      root: s.settings.saveRoot,
      platform: s.settings.perPlatform ? platformFolder(source.url) : null,
    );
    final now = DateTime.now();
    final item = await s.repo.insert(
      Item(
        url: source.url,
        normalizedUrl: '${source.normalizedUrl}#$key',
        finalUrl: source.finalUrl,
        title: title,
        extension: job.ext,
        mime: job.mime,
        kind: kind,
        state: DownloadState.completed,
        totalBytes: bytes,
        downloadedBytes: bytes,
        mediaRef: ref,
        durationMs: kind == MediaKind.image ? null : durationMs,
        createdAt: now,
        completedAt: now,
        queueOrder: 0,
      ),
    );
    if (hasCover && kind != MediaKind.image) {
      await Covers.save(item.id!, await File(coverPath).readAsBytes());
    }
    await s.library.refresh();
    return item;
  } finally {
    // Left over after a failure or a cancel (publish moved it otherwise).
    try {
      if (await out.exists()) await out.delete();
    } catch (_) {}
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/strings.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../l10n/app_localizations.dart';
import '../detail/download_detail.dart';
import '../widgets/common.dart';

/// One item in the Downloads section (design S1). Tap → S4.
class DownloadRow extends StatelessWidget {
  const DownloadRow({super.key, required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final live = s.engine.live(item.id!);
    final wifiOnly = s.settings.networkPolicy == NetworkPolicy.unmeteredOnly;
    final meta = l.downloadMeta(item, live, f, wifiOnly: wifiOnly);
    final failed = item.state == DownloadState.failed;
    final running = item.state == DownloadState.running;
    final metaColor = switch (item.state) {
      DownloadState.failed => c.error,
      DownloadState.paused => c.info,
      DownloadState.waitingForNetwork || DownloadState.queued => c.warning,
      _ => live?.retryAt != null ? c.warning : c.textMuted,
    };
    final barColor = switch (item.state) {
      DownloadState.paused => c.info,
      DownloadState.failed => c.error,
      DownloadState.waitingForNetwork => c.progress.withValues(alpha: 0.4),
      _ => c.progress,
    };
    final fraction = item.fraction;

    final (
      IconData icon,
      String tip,
      VoidCallback action,
    ) = switch (item.state) {
      DownloadState.running ||
      DownloadState.queued ||
      DownloadState.waitingForNetwork => (
        Icons.pause_rounded,
        l.pauseItem(item.fileName),
        () => s.engine.pause(item.id!),
      ),
      DownloadState.paused => (
        Icons.play_arrow_rounded,
        l.resumeItem(item.fileName),
        () => s.engine.resume(item.id!),
      ),
      _ => (
        Icons.refresh_rounded,
        l.retryItem(item.fileName),
        () => s.engine.retry(item.id!),
      ),
    };

    final semanticsValue = fraction == null
        ? meta
        : '${f.percent(fraction)}, $meta';

    Widget row = ShelfCard(
      onTap: () => openDownloadDetail(context, item),
      onLongPress: () => showDownloadMenu(context, item),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            MediaTile(kind: item.kind, host: item.host, failed: failed),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                value: semanticsValue,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyLarge,
                    ),
                    const SizedBox(height: 6),
                    if (!failed)
                      Row(
                        children: [
                          Expanded(
                            child: ShelfProgressBar(
                              value: fraction,
                              color: barColor,
                              running: running && live?.retryAt == null,
                            ),
                          ),
                          if (fraction != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              f.percent(fraction),
                              style: context.text.labelMedium!.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (failed) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: c.errorDot,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (item.state == DownloadState.waitingForNetwork) ...[
                          Icon(
                            Icons.wifi_off_rounded,
                            size: 14,
                            color: c.warning,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            meta,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall!.copyWith(
                              color: metaColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            if (failed && !(item.errorCode?.canRetry ?? true))
              IconButton(
                tooltip: l.remove,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => s.engine.cancel(item.id!),
              )
            else
              IconButton(tooltip: tip, icon: Icon(icon), onPressed: action),
          ],
        ),
      ),
    );

    // Desktop: right-click opens the same menu (§10.3).
    if (s.bridge.isDesktop) {
      row = GestureDetector(
        onSecondaryTap: () => showDownloadMenu(context, item),
        child: row,
      );
    }
    return ShakeOnFail(active: failed, child: row);
  }
}

/// Long-press / right-click menu for a download.
Future<void> showDownloadMenu(BuildContext context, Item item) async {
  final s = context.services;
  final l = S.of(context);
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (item.state == DownloadState.queued)
            ListTile(
              leading: const Icon(Icons.vertical_align_top_rounded),
              title: Text(l.moveToTop),
              onTap: () => Navigator.pop(ctx, 'top'),
            ),
          ListTile(
            leading: const Icon(Icons.link_rounded),
            title: Text(l.copyLink),
            onTap: () => Navigator.pop(ctx, 'copy'),
          ),
          ListTile(
            leading: const Icon(Icons.close_rounded),
            title: Text(l.cancel),
            onTap: () => Navigator.pop(ctx, 'cancel'),
          ),
        ],
      ),
    ),
  );
  switch (choice) {
    case 'top':
      await s.engine.moveToTop(item.id!);
    case 'copy':
      await Clipboard.setData(ClipboardData(text: item.url));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.copied)));
      }
    case 'cancel':
      await s.engine.cancel(item.id!);
  }
}

/// Compact finished row for "Recent downloads" (64 high).
class RecentRow extends StatelessWidget {
  const RecentRow({super.key, required this.item, required this.onTap});
  final Item item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = context.fmt;
    return ShelfCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: onTap,
      child: Row(
        children: [
          MediaTile(
            kind: item.kind,
            host: item.host,
            coverId: item.id,
            size: 44,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyLarge,
                ),
                Text(f.bytes(item.totalBytes), style: context.text.bodySmall),
              ],
            ),
          ),
          Icon(
            item.kind == MediaKind.audio
                ? Icons.play_arrow_rounded
                : Icons.open_in_new_rounded,
            color: context.colors.primaryStrong,
          ),
        ],
      ),
    );
  }
}

// Expose Tok for files that import only this one.
const rowGap = Tok.s8;

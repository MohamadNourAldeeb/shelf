import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../engine/playlist.dart';
import '../../l10n/app_localizations.dart';
import '../add/playlist_view.dart' show CoverCollage;
import '../widgets/common.dart';
import 'download_row.dart';

/// A playlist or channel on Home (design PlaylistProgress): overall
/// percent, «x من n · size», speed and time left, the active rows, and
/// «عرض كل الفيديوهات». A list with nothing running yet is a compact row.
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.group});
  final DownloadGroup group;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final engine = s.engine;
    final items = engine.groupQueue(group.id!);
    final st = engine.groupStats(group.id!);
    final running = items.where((i) => i.state == DownloadState.running);
    final paused =
        items.isNotEmpty && items.every((i) => i.state == DownloadState.paused);
    final kind = group.isChannel ? l.listChannel : l.listPlaylist;
    final quality = group.audioOnly
        ? l.tabAudio
        : (group.height == null ? l.qualityBest : '${group.height}p');
    if (running.isEmpty && st.done == 0) {
      return _compact(context, items.length, kind, quality);
    }
    final fraction = st.totalBytes == 0 ? 0.0 : st.bytes / st.totalBytes;
    final rows = <Item>{
      ...running,
      ...items.where(
        (i) => fallbackNote(i.note) != null && i.state != DownloadState.running,
      ),
      ...items.where((i) => i.state != DownloadState.running),
    }.take(4).toList();
    return ShelfCard(
      radius: Tok.rCard,
      border: Border.all(color: c.divider),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          group.isChannel
                              ? Icons.person_outline_rounded
                              : Icons.playlist_play_rounded,
                          size: 18,
                          color: c.primaryStrong,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$kind · ${f.digits(quality)}',
                          style: context.text.labelLarge!.copyWith(
                            color: c.primaryStrong,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      group.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      l.groupProgress(
                        f.integer(st.done),
                        f.integer(st.total),
                        l.progressOf(f.bytes(st.bytes), f.bytes(st.totalBytes)),
                      ),
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CoverCollage(urls: group.thumbs, size: 64),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton.filledTonal(
                tooltip: paused ? l.resumeAll : l.pauseAll,
                onPressed: () => paused
                    ? engine.resumeGroup(group.id!)
                    : engine.pauseGroup(group.id!),
                icon: Icon(
                  paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  st.speed > 0
                      ? l.groupSpeedEta(
                          f.speed(st.speed),
                          st.eta == null ? '…' : f.eta(st.eta!),
                        )
                      : '',
                  style: context.text.bodyMedium!.copyWith(color: c.info),
                ),
              ),
              Text(
                f.percent(fraction),
                style: context.text.displaySmall!.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ShelfProgressBar(value: fraction, running: running.isNotEmpty),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.divider),
          for (final i in rows) _GroupRow(item: i),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _showAll(context),
            child: Text(l.groupSeeAll(f.integer(items.length))),
          ),
        ],
      ),
    );
  }

  Widget _compact(BuildContext context, int left, String kind, String quality) {
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final s = context.services;
    final first = s.engine.groupQueue(group.id!).firstOrNull;
    final scheduled = first?.schedule != null;
    final line = [
      group.isChannel
          ? l.latestVideos(f.integer(group.total))
          : l.videosCount(f.integer(group.total)),
      f.digits(quality),
      scheduled ? l.sectionScheduled : l.waitingShort,
    ].join(' · ');
    return ShelfCard(
      radius: Tok.rCard,
      border: Border.all(color: c.divider),
      onTap: () => _showAll(context),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: c.info.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              group.isChannel
                  ? Icons.person_outline_rounded
                  : Icons.playlist_play_rounded,
              color: c.info,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$kind · ${group.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall,
                ),
                Text(line, style: context.text.bodySmall, maxLines: 1),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            l.listPicked(f.integer(group.total - left), f.integer(group.total)),
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }

  void _showAll(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => ListenableBuilder(
        listenable: s.engine,
        builder: (context, _) {
          final items = s.engine.groupQueue(group.id!);
          return SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Text(group.title, style: context.text.titleMedium),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [for (final i in items) DownloadRow(item: i)],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextButton(
                    onPressed: items.isEmpty
                        ? null
                        : () {
                            s.engine.cancelGroup(group.id!);
                            Navigator.of(context).pop();
                          },
                    child: Text(l.groupCancelAll),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final running = item.state == DownloadState.running;
    final fb = fallbackNote(item.note);
    final String trailing;
    Color color = c.textMuted;
    if (running) {
      trailing = item.fraction == null ? '' : f.percent(item.fraction!);
      color = c.primaryStrong;
    } else if (fb != null) {
      trailing = l.fallbackNote(f.digits('${fb.$1}p'), f.digits('${fb.$2}p'));
      color = c.warning;
    } else {
      trailing = l.waitingShort;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          ItemPicture(
            item: item,
            width: 64,
            height: 40,
            radius: 10,
            fallback: Container(
              width: 64,
              height: 40,
              decoration: BoxDecoration(
                color: c.raised,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      trailing,
                      style: context.text.bodySmall!.copyWith(color: color),
                    ),
                  ],
                ),
                if (running) ...[
                  const SizedBox(height: 6),
                  ShelfProgressBar(
                    value: item.fraction,
                    running: true,
                    height: 4,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/text.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../engine/download_engine.dart';
import '../../engine/errors.dart';
import '../../engine/playlist.dart';
import '../../l10n/app_localizations.dart';
import '../schedule/choice_widgets.dart';
import '../schedule/when_picker.dart';

/// A playlist or channel link (design Playlist): pick the videos, one
/// quality for all of them, a folder named after the list and numbered
/// files, then download now or schedule.
class PlaylistView extends StatefulWidget {
  const PlaylistView({super.key, required this.list, required this.onDone});
  final AddList list;

  /// Called after the videos were added (with how many), to close the sheet.
  final void Function(int added, String? scheduleLabel) onDone;

  @override
  State<PlaylistView> createState() => _PlaylistViewState();
}

/// The quality chips: null = best.
const _heights = <int?>[null, 1080, 720, 480, 360];

class _PlaylistViewState extends State<PlaylistView> {
  late PlaylistInfo info = widget.list.info;
  late Set<String> picked = {for (final e in info.entries) e.id};
  bool audio = false;
  int? quality = 720;
  bool folder = true;
  bool numbered = true;
  ChannelScope scope = ChannelScope.latest50;
  bool loading = false;
  bool scheduling = false;
  bool adding = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final saver = context.services.saver;
    // Data saver on: start from its highest quality (design DataSaver).
    if (saver.active) quality = saver.cap(quality);
  }

  List<PlaylistEntry> get _picked => [
    for (final e in info.entries)
      if (picked.contains(e.id)) e,
  ];

  int get _size => _picked.fold(
    0,
    (s, e) => s + estimateBytes(e.durationMs, quality, audioOnly: audio),
  );

  Future<void> _setScope(ChannelScope v) async {
    if (v == scope) return;
    setState(() {
      scope = v;
      loading = true;
      error = null;
    });
    try {
      final next = await context.services.adder.readList(
        widget.list.url,
        scope: v,
      );
      if (!mounted) return;
      setState(() {
        info = next;
        picked = {for (final e in next.entries) e.id};
        loading = false;
      });
    } on DownloadException catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.detail;
      });
    }
  }

  Future<void> _add(String? schedule, String? label) async {
    final list = _picked;
    if (list.isEmpty || adding) return;
    setState(() => adding = true);
    final s = context.services;
    final group = DownloadGroup(
      url: widget.list.url,
      title: info.title,
      channel: info.channel,
      isChannel: info.isChannel,
      audioOnly: audio,
      height: audio ? null : quality,
      folder: folder,
      numbered: numbered,
      total: list.length,
      thumbUrl: info.thumbUrl,
      thumbs: [
        for (final e in list.take(3))
          if (e.thumbUrl != null) e.thumbUrl!,
      ],
      createdAt: DateTime.now(),
    );
    await s.adder.addGroup(group, list, schedule: schedule);
    // What the data saver's lower quality saves against 720p.
    if (!audio && s.saver.active && quality != null && quality! < 720) {
      s.saver.recordSaved(
        list.fold(
          0,
          (t, e) =>
              t +
              estimateBytes(e.durationMs, 720) -
              estimateBytes(e.durationMs, quality),
        ),
      );
    }
    unawaited(s.bridge.requestNotificationPermission());
    if (mounted) widget.onDone(list.length, label);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).height * 0.9;
    // The Windows dialog is at most 760 high.
    final height = context.services.bridge.isDesktop && screen > 700
        ? 700.0
        : screen;
    return SizedBox(
      height: height,
      child: AnimatedSwitcher(
        duration: context.motion(Tok.short),
        child: scheduling
            ? SingleChildScrollView(
                child: WhenPicker(
                  header: _header(context, compact: true),
                  initial: WhenChoice.tonight,
                  onDone: (schedule, label) =>
                      _add(schedule, schedule == null ? null : label),
                ),
              )
            : _listBody(context),
      ),
    );
  }

  Widget _header(BuildContext context, {bool compact = false}) {
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final count = info.count ?? info.entries.length;
    final meta = [
      if (info.channel != null && info.channel != info.title)
        isolate(info.channel!),
      l.videosCount(f.integer(count)),
      if (info.totalMs > 0) f.eta(Duration(milliseconds: info.totalMs)),
    ].join(' · ');
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    info.isChannel
                        ? Icons.person_outline_rounded
                        : Icons.playlist_play_rounded,
                    size: 18,
                    color: c.primaryStrong,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    info.isChannel ? l.listChannel : l.listPlaylist,
                    style: context.text.labelLarge!.copyWith(
                      color: c.primaryStrong,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                info.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(meta, style: context.text.bodySmall, maxLines: 1),
            ],
          ),
        ),
        const SizedBox(width: 12),
        CoverCollage(
          urls: [
            for (final e in info.entries.take(3))
              if (e.thumbUrl != null) e.thumbUrl!,
          ],
          size: compact ? 72 : 96,
        ),
      ],
    );
  }

  Widget _listBody(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final list = info.entries;
    final n = picked.length;
    final all = n == list.length;
    final first = _picked.firstOrNull;
    return Column(
      key: const ValueKey('list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context),
        const SizedBox(height: 16),
        PillRow<bool>(
          height: 52,
          options: [(false, l.tabVideo), (true, l.tabAudio)],
          value: audio,
          onChanged: (v) => setState(() => audio = v),
        ),
        if (info.isChannel) ...[
          const SizedBox(height: 10),
          PillRow<ChannelScope>(
            options: [
              (ChannelScope.latest50, l.scopeLatest(f.integer(50))),
              (ChannelScope.lastMonth, l.scopeMonth),
              (ChannelScope.all, l.scopeAll),
            ],
            value: scope,
            onChanged: _setScope,
          ),
        ],
        if (!audio) ...[
          const SizedBox(height: 14),
          Text(l.qualityForAll, style: context.text.bodyMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, h) in _heights.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _QualityChip(
                    label: h == null ? l.qualityBest : '${h}p',
                    selected: h == quality,
                    onTap: () => setState(() => quality = h),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(l.qualityNote, style: context.text.bodySmall),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Text(l.listVideos, style: context.text.titleSmall),
            const SizedBox(width: 8),
            Text(
              l.listPicked(f.integer(n), f.integer(list.length)),
              style: context.text.titleSmall!.copyWith(color: c.primaryStrong),
            ),
            const Spacer(),
            OutlinedButton(
              onPressed: () => setState(
                () => picked = all ? {} : {for (final e in list) e.id},
              ),
              child: Text(all ? l.selectNone : l.selectAll),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : error != null
              ? Center(
                  child: Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall!.copyWith(color: c.error),
                  ),
                )
              : ListView.builder(
                  itemCount: list.length,
                  itemExtent: 64,
                  itemBuilder: (context, i) => _EntryRow(
                    entry: list[i],
                    index: i,
                    on: picked.contains(list[i].id),
                    onTap: () => setState(() {
                      final id = list[i].id;
                      if (!picked.remove(id)) picked.add(id);
                    }),
                  ),
                ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Tok.rRow),
            border: Border.all(color: c.divider),
          ),
          child: Column(
            children: [
              SwitchRow(
                icon: Icons.folder_outlined,
                title: l.folderByList,
                subtitle: l.folderPath(info.title),
                value: folder,
                onChanged: (v) => setState(() => folder = v),
              ),
              Divider(height: 1, color: c.divider),
              SwitchRow(
                icon: Icons.tag_rounded,
                title: l.numberFiles,
                subtitle:
                    numberedTitle(
                      first?.title ?? info.title,
                      0,
                      n,
                      numbered: numbered,
                    ) +
                    (audio ? '.m4a' : '.mp4'),
                value: numbered,
                onChanged: (v) => setState(() => numbered = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            SizedBox(
              height: 56,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Tok.rRow + 8),
                  ),
                ),
                onPressed: n == 0 || adding
                    ? null
                    : () => setState(() => scheduling = true),
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(l.scheduleButton),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 56,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Tok.rRow + 8),
                    ),
                  ),
                  onPressed: n == 0 || adding ? null : () => _add(null, null),
                  icon: adding
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_rounded),
                  label: Text(
                    n == 0
                        ? l.listNothing
                        : (audio ? l.listDownloadAudio : l.listDownload)(
                            f.integer(n),
                            f.bytes(_size),
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QualityChip extends StatelessWidget {
  const _QualityChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Tok.rField),
        onTap: onTap,
        child: AnimatedContainer(
          duration: context.motion(Tok.short),
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(Tok.rField),
            border: Border.all(color: selected ? c.primary : c.divider),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: context.text.labelLarge!.copyWith(
                fontWeight: FontWeight.w700,
                color: selected ? c.onPrimary : c.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.index,
    required this.on,
    required this.onTap,
  });
  final PlaylistEntry entry;
  final int index;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = context.fmt;
    final saver = context.services.saver;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Tok.rTile),
      child: AnimatedOpacity(
        duration: context.motion(Tok.short),
        opacity: on ? 1 : 0.5,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              RoundCheck(on: on, square: true),
              SizedBox(
                width: 34,
                child: Text(
                  f.integer(index + 1),
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall,
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 84,
                  height: 48,
                  child: entry.thumbUrl == null
                      ? ColoredBox(color: c.raised)
                      : Image.network(
                          saver.thumb(entry.thumbUrl!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              ColoredBox(color: c.raised),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium,
                ),
              ),
              if (entry.durationMs != null) ...[
                const SizedBox(width: 8),
                Text(
                  ltrIsolate(
                    f.clock(Duration(milliseconds: entry.durationMs!)),
                  ),
                  style: context.text.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Up to three thumbnails fanned out like cards (design Playlist header).
class CoverCollage extends StatelessWidget {
  const CoverCollage({super.key, required this.urls, this.size = 96});
  final List<String> urls;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final saver = context.services.saver;
    final w = size * 0.95;
    final h = size * 0.58;
    Widget card(String? url, double angle, Offset at) => Positioned(
      left: at.dx,
      top: at.dy,
      child: Transform.rotate(
        angle: angle,
        child: Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: c.raised,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.bg, width: 2),
            boxShadow: const [
              BoxShadow(blurRadius: 8, color: Color(0x55000000)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: url == null
              ? Icon(Icons.video_library_outlined, color: c.textMuted)
              : Image.network(
                  saver.thumb(url),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(),
                ),
        ),
      ),
    );
    final u = [...urls, null, null, null];
    return SizedBox(
      width: size * 1.45,
      height: size * 0.95,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          card(u[2], -0.10, Offset(0, size * 0.28)),
          card(u[1], 0.06, Offset(size * 0.42, 0)),
          card(u[0], 0.14, Offset(size * 0.5, size * 0.3)),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/item_repository.dart';
import '../../data/models.dart';
import '../../data/playlists.dart';
import '../../l10n/app_localizations.dart';
import '../player/player_screen.dart';
import '../../core/text.dart';
import '../widgets/fx.dart';
import '../widgets/common.dart';
import '../widgets/tour.dart';
import 'item_actions.dart';
import 'library_parts.dart';
import 'library_screen.dart';
import 'playlist_sheets.dart';

// Library v2 (0.5.8): the home and its section pages. Design and copy:
// brand/screens/library-v2/SPEC.md, approved by George on 2026-12-16.

/// Plays an audio item from the Library, picking up where it stopped.
Future<void> playAudio(BuildContext context, Item item, List<Item> list) async {
  final s = context.services;
  final queue = list
      .where(
        (i) => i.kind == MediaKind.audio && !s.library.missing.contains(i.id),
      )
      .toList();
  await s.player.play(item, queue, resume: inProgress(item));
  if (context.mounted && context.isCompact) openPlayer(context);
}

/// Opens a video or plays a song, the way a tap in the Library does.
Future<void> openFromLibrary(BuildContext context, Item item, List<Item> list) {
  if (item.kind == MediaKind.audio &&
      !context.services.library.missing.contains(item.id)) {
    return playAudio(context, item, list);
  }
  return playOrOpen(context, item, list);
}

String _itemLine(BuildContext context, Item item) {
  final s = context.services;
  final l = S.of(context);
  final f = context.fmt;
  if (s.library.missing.contains(item.id)) return l.fileMissing;
  final date = item.completedAt == null
      ? ''
      : s.library.relativeDate(
          item.completedAt!,
          today: l.today,
          yesterday: l.yesterday,
          daysAgo: (n) => l.daysAgo(f.integer(n)),
        );
  return [
    if (item.durationMs != null) clockOf(context, item.durationMs),
    f.bytes(item.totalBytes),
    if (date.isNotEmpty) date,
  ].join(' · ');
}

// ---------------------------------------------------------------- home ----

class LibraryHub extends StatefulWidget {
  const LibraryHub({
    super.key,
    required this.onOpen,
    required this.onSearch,
    required this.onSort,
    required this.onGoHome,
  });
  final void Function(LibPage page, {int? playlist, LibraryFilter? filter})
  onOpen;
  final VoidCallback onSearch;
  final VoidCallback onSort;
  final VoidCallback onGoHome;

  @override
  State<LibraryHub> createState() => _LibraryHubState();
}

class _LibraryHubState extends State<LibraryHub> {
  int? free;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final s = context.services;
      unawaited(s.device.load());
      final b = await s.bridge.freeBytes();
      if (mounted) setState(() => free = b);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final f = context.fmt;
    return ListenableBuilder(
      listenable: Listenable.merge([s.library, s.playlists, s.device]),
      builder: (context, _) {
        final lib = s.library;
        final all = lib.all;
        final audio = all.where((i) => i.kind == MediaKind.audio).toList();
        final video = all.where((i) => i.kind == MediaKind.video).toList();
        final files = all.where((i) => !i.kind.isMedia).toList();
        int ms(List<Item> l) => l.fold(0, (a, i) => a + (i.durationMs ?? 0));
        int bytes(List<Item> l) => l.fold(0, (a, i) => a + (i.totalBytes ?? 0));
        final going = all.where(inProgress).take(8).toList();
        final dev = s.device;
        final devLine = dev.allowed == true && dev.songs.isNotEmpty
            ? '${l.libSongs(dev.songs.length)} · ${s.bridge.isDesktop ? l.libFromPc : l.libFromPhone}'
            : (s.bridge.isDesktop ? l.libFromPc : l.libFromPhone);

        final header = LibHeader(
          title: l.navLibrary,
          subtitle: l.libraryTotals(
            lib.totals.count,
            f.bytes(lib.totals.bytes),
          ),
          actions: [
            TourAnchor(
              id: 'library.search',
              child: RoundButton(
                icon: Icons.search_rounded,
                tooltip: l.search,
                onPressed: widget.onSearch,
              ),
            ),
            TourAnchor(
              id: 'library.sort',
              child: RoundButton(
                icon: Icons.sort_rounded,
                tooltip: l.sort,
                onPressed: widget.onSort,
              ),
            ),
          ],
        );

        Widget row(Widget a, Widget b) => Row(
          children: [
            Expanded(child: a),
            const SizedBox(width: 10),
            Expanded(child: b),
          ],
        );

        final tiles = TourAnchor(
          id: 'library.filters',
          child: Column(
            children: [
              row(
                KindTile(
                  title: l.libAudio,
                  subtitle: countAndTime(
                    context,
                    l.libClips(audio.length),
                    ms(audio),
                  ),
                  icon: Icons.music_note_rounded,
                  tint: LibTint.amber,
                  onTap: () => widget.onOpen(LibPage.audio),
                ),
                KindTile(
                  title: l.libDevice,
                  subtitle: devLine,
                  icon: Icons.phone_android_rounded,
                  tint: LibTint.teal,
                  onTap: () => widget.onOpen(LibPage.device),
                ),
              ),
              const SizedBox(height: 10),
              row(
                KindTile(
                  title: l.libVideos,
                  subtitle: countAndTime(
                    context,
                    l.libVideoCount(video.length),
                    ms(video),
                  ),
                  icon: Icons.smart_display_rounded,
                  tint: LibTint.green,
                  onTap: () => widget.onOpen(LibPage.video),
                ),
                KindTile(
                  title: l.libFiles,
                  subtitle:
                      '${l.libFileCount(files.length)} · ${f.bytes(bytes(files))}',
                  icon: Icons.insert_drive_file_rounded,
                  tint: LibTint.blue,
                  onTap: () =>
                      widget.onOpen(LibPage.all, filter: LibraryFilter.files),
                ),
              ),
            ],
          ),
        );

        final playlists = [
          LibSection(
            title: l.libMyPlaylists,
            icon: Icons.queue_music_rounded,
            tint: LibTint.violet,
            count: s.playlists.lists.isEmpty
                ? null
                : f.integer(s.playlists.lists.length),
          ),
          SizedBox(
            height: 168,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              children: [
                NewPlaylistCard(
                  label: l.libNewPlaylist,
                  onTap: () async {
                    final id = await createPlaylistDialog(context);
                    if (id != null) {
                      widget.onOpen(LibPage.playlist, playlist: id);
                    }
                  },
                ),
                for (final p in s.playlists.lists) ...[
                  const SizedBox(width: 12),
                  PlaylistCard(
                    playlist: p,
                    subtitle: countAndTime(
                      context,
                      l.libSongs(p.count),
                      p.durationMs,
                    ),
                    onTap: () =>
                        widget.onOpen(LibPage.playlist, playlist: p.id),
                  ),
                ],
              ],
            ),
          ),
        ];

        final cont = going.isEmpty
            ? const <Widget>[]
            : [
                LibSection(title: l.libContinue),
                SizedBox(
                  height: 117 + 28,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: going.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final it = going[i];
                      final left = it.durationMs == null
                          ? null
                          : l.libLeft(
                              f.eta(
                                Duration(
                                  milliseconds: it.durationMs! - it.positionMs,
                                ),
                              ),
                            );
                      return Pressable(
                        onTap: () => openFromLibrary(context, it, all),
                        semanticLabel: it.title,
                        child: SizedBox(
                          width: 208,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              VideoArt(
                                item: it,
                                width: 208,
                                badge: left,
                                bigPlay: true,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                it.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodyMedium!.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ];

        final recent = all.take(6).toList();
        final List<Widget> recentList = all.isEmpty
            ? [
                const SizedBox(height: 12),
                EmptyState(
                  icon: Icons.video_library_rounded,
                  title: l.libraryEmptyTitle,
                  body: l.libraryEmptyBody,
                  action: FilledButton(
                    onPressed: widget.onGoHome,
                    child: Text(l.libraryEmptyAction),
                  ),
                ),
              ]
            : [
                LibSection(
                  title: l.libRecent,
                  action: l.libSeeAll,
                  onAction: () => widget.onOpen(LibPage.all),
                ),
                for (final it in recent)
                  TrackRow(
                    item: it,
                    subtitle: _itemLine(context, it),
                    missing: lib.missing.contains(it.id),
                    moreLabel: l.moreFor(it.title),
                    onTap: () => openFromLibrary(context, it, all),
                    onMore: () => showItemSheet(context, it, all),
                  ),
              ];

        return Column(
          children: [
            SafeArea(bottom: false, child: header),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: libListPadding(context, top: 2),
                children: [
                  if (lib.totals.count > 0) ...[
                    _StorageCard(
                      audio: bytes(audio),
                      video: bytes(video),
                      files: bytes(files),
                      free: free,
                    ),
                    const SizedBox(height: 12),
                  ],
                  tiles,
                  ...playlists,
                  ...cont,
                  ...recentList,
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StorageCard extends StatelessWidget {
  const _StorageCard({
    required this.audio,
    required this.video,
    required this.files,
    required this.free,
  });
  final int audio, video, files;
  final int? free;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    final f = context.fmt;
    final total = audio + video + files;
    final parts = [
      (video, context.tint(LibTint.green), l.libVideos),
      (audio, context.tint(LibTint.amber), l.libAudio),
      (files, context.tint(LibTint.blue), l.libFiles),
    ];
    return ShelfCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sd_storage_rounded, size: 16, color: c.textMuted),
              const SizedBox(width: 8),
              Text(l.libOnDevice, style: context.text.bodySmall),
              const SizedBox(width: 6),
              Text(
                f.bytes(total),
                style: context.text.labelLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              if (free != null)
                Text(l.libFree(f.bytes(free)), style: context.text.bodySmall),
            ],
          ),
          const SizedBox(height: 9),
          Semantics(
            label: [for (final p in parts) '${p.$3} ${f.bytes(p.$1)}']
                .join('، '),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: [
                    for (final p in parts)
                      if (p.$1 > 0)
                        Expanded(
                          flex: (p.$1 * 1000 ~/ (total == 0 ? 1 : total)).clamp(
                            1,
                            1000,
                          ),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(end: 3),
                            child: ColoredBox(
                              color: p.$2,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final p in parts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: p.$2,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${p.$3} ${f.bytes(p.$1)}',
                      style: context.text.labelSmall!.copyWith(
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------- my audio ----

enum _AudioFilter { all, unfinished }

class AudioPage extends StatefulWidget {
  const AudioPage({super.key, required this.onBack, required this.onSearch});
  final VoidCallback onBack;
  final VoidCallback onSearch;

  @override
  State<AudioPage> createState() => _AudioPageState();
}

class _AudioPageState extends State<AudioPage> {
  _AudioFilter filter = _AudioFilter.all;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final f = context.fmt;
    return ListenableBuilder(
      listenable: s.library,
      builder: (context, _) {
        final lib = s.library;
        final audio = lib.all.where((i) => i.kind == MediaKind.audio).toList();
        final unfinished = audio.where(inProgress).toList();
        final shown = filter == _AudioFilter.all ? audio : unfinished;
        final ms = audio.fold(0, (a, i) => a + (i.durationMs ?? 0));
        final bytes = audio.fold(0, (a, i) => a + (i.totalBytes ?? 0));
        final playable = audio
            .where((i) => !lib.missing.contains(i.id))
            .toList();
        final covers = audio.take(4).toList();
        return Column(
          children: [
            SafeArea(
              bottom: false,
              child: LibHeader(
                title: l.libAudio,
                subtitle:
                    '${countAndTime(context, l.libClips(audio.length), ms)} · ${f.bytes(bytes)}',
                onBack: widget.onBack,
                backLabel: l.cancel,
                actions: [
                  RoundButton(
                    icon: Icons.search_rounded,
                    tooltip: l.search,
                    onPressed: widget.onSearch,
                  ),
                  RoundButton(
                    icon: Icons.sort_rounded,
                    tooltip: l.sort,
                    onPressed: () => chooseLibrarySort(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: libListPadding(context, top: 2),
                children: [
                  LibHero(
                    tint: LibTint.amber,
                    leading: SizedBox(
                      width: 84,
                      height: 84,
                      child: GridView.count(
                        crossAxisCount: 2,
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          for (var i = 0; i < 4; i++)
                            i < covers.length
                                ? ItemArt(
                                    item: covers[i],
                                    width: 40,
                                    height: 40,
                                    radius: 10,
                                  )
                                : DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: context
                                          .tint(LibTint.amber)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                        ],
                      ),
                    ),
                    title: l.libAudioHeroTitle,
                    subtitle: l.libAudioHeroSub,
                    buttons: [
                      playAllButton(
                        l.libPlayAll,
                        playable.isEmpty
                            ? null
                            : () =>
                                  playAudio(context, playable.first, playable),
                      ),
                      shuffleButton(
                        l.shuffle,
                        playable.isEmpty
                            ? null
                            : () {
                                final sh = shuffled(playable);
                                playAudio(context, sh.first, sh);
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  LibChips<_AudioFilter>(
                    options: [
                      (
                        _AudioFilter.all,
                        '${l.filterAll} · ${f.integer(audio.length)}',
                      ),
                      (
                        _AudioFilter.unfinished,
                        '${l.libUnfinished} · ${f.integer(unfinished.length)}',
                      ),
                    ],
                    selected: filter,
                    onSelect: (v) => setState(() => filter = v),
                  ),
                  LibSection(title: l.libAllClips),
                  if (shown.isEmpty)
                    EmptyState(
                      icon: Icons.music_note_rounded,
                      title: filter == _AudioFilter.all
                          ? l.noAudio
                          : l.libNoContinue,
                    ),
                  for (final it in shown)
                    TrackRow(
                      item: it,
                      subtitle: _itemLine(context, it),
                      missing: lib.missing.contains(it.id),
                      moreLabel: l.moreFor(it.title),
                      onTap: () => openFromLibrary(context, it, shown),
                      onMore: () => showItemSheet(context, it, shown),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ----------------------------------------------------------- videos ----

enum _VideoFilter { all, watching, unwatched }

class VideoPage extends StatefulWidget {
  const VideoPage({super.key, required this.onBack, required this.onSearch});
  final VoidCallback onBack;
  final VoidCallback onSearch;

  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  _VideoFilter filter = _VideoFilter.all;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final f = context.fmt;
    final c = context.colors;
    return ListenableBuilder(
      listenable: s.library,
      builder: (context, _) {
        final lib = s.library;
        final video = lib.all.where((i) => i.kind == MediaKind.video).toList();
        final watching = video.where(inProgress).toList();
        final unwatched = video.where((i) => i.positionMs <= 5000).toList();
        final shown = switch (filter) {
          _VideoFilter.all => video,
          _VideoFilter.watching => watching,
          _VideoFilter.unwatched => unwatched,
        };
        final ms = video.fold(0, (a, i) => a + (i.durationMs ?? 0));
        final bytes = video.fold(0, (a, i) => a + (i.totalBytes ?? 0));
        final feat = watching.isEmpty ? null : watching.first;
        return Column(
          children: [
            SafeArea(
              bottom: false,
              child: LibHeader(
                title: l.libVideos,
                subtitle:
                    '${countAndTime(context, l.libVideoCount(video.length), ms)} · ${f.bytes(bytes)}',
                onBack: widget.onBack,
                backLabel: l.cancel,
                actions: [
                  RoundButton(
                    icon: Icons.search_rounded,
                    tooltip: l.search,
                    onPressed: widget.onSearch,
                  ),
                  RoundButton(
                    icon: Icons.sort_rounded,
                    tooltip: l.sort,
                    onPressed: () => chooseLibrarySort(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final inner = box.maxWidth - 32;
                  final cols = inner >= 900
                      ? 4
                      : inner >= 600
                      ? 3
                      : 2;
                  final cellW = (inner - 12 * (cols - 1)) / cols;
                  return ListView(
                    padding: libListPadding(context, top: 2),
                    children: [
                      LibChips<_VideoFilter>(
                        options: [
                          (
                            _VideoFilter.all,
                            '${l.filterAll} · ${f.integer(video.length)}',
                          ),
                          (
                            _VideoFilter.watching,
                            '${l.libWatching} · ${f.integer(watching.length)}',
                          ),
                          (_VideoFilter.unwatched, l.libUnwatched),
                        ],
                        selected: filter,
                        onSelect: (v) => setState(() => filter = v),
                      ),
                      if (feat != null && filter == _VideoFilter.all) ...[
                        const SizedBox(height: 14),
                        Pressable(
                          onTap: () => openFromLibrary(context, feat, video),
                          semanticLabel:
                              '${l.libContinueWatching}: ${feat.title}',
                          scale: 0.98,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: SizedBox(
                              height: inner * 9 / 16 > 240
                                  ? 240
                                  : inner * 9 / 16,
                              width: inner,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ItemArt(
                                    item: feat,
                                    width: inner,
                                    height: 240,
                                    radius: 0,
                                  ),
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.center,
                                        colors: [
                                          Color(0xC0000000),
                                          Color(0x00000000),
                                        ],
                                      ),
                                    ),
                                  ),
                                  PositionedDirectional(
                                    start: 14,
                                    end: 74,
                                    bottom: 14,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          [
                                            l.libContinueWatching,
                                            if (feat.durationMs != null)
                                              l.libLeft(
                                                f.eta(
                                                  Duration(
                                                    milliseconds:
                                                        feat.durationMs! -
                                                        feat.positionMs,
                                                  ),
                                                ),
                                              ),
                                          ].join(' · '),
                                          style: context.text.labelSmall!
                                              .copyWith(color: Colors.white70),
                                        ),
                                        Text(
                                          feat.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: context.text.titleMedium!
                                              .copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PositionedDirectional(
                                    end: 14,
                                    bottom: 14,
                                    child: Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: c.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.play_arrow_rounded,
                                        color: c.onPrimary,
                                        size: 28,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: ResumeLine(
                                      progressOf(feat),
                                      height: 4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                      LibSection(title: l.libAllVideos),
                      if (shown.isEmpty)
                        EmptyState(
                          icon: Icons.movie_rounded,
                          title: l.noVideos,
                        ),
                      Wrap(
                        spacing: 12,
                        runSpacing: 16,
                        children: [
                          for (final it in shown)
                            SizedBox(
                              width: cellW,
                              child: _VideoCell(
                                item: it,
                                width: cellW,
                                line: _itemLine(context, it),
                                missing: lib.missing.contains(it.id),
                                onTap: () =>
                                    openFromLibrary(context, it, shown),
                                onMore: () => showItemSheet(context, it, shown),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _VideoCell extends StatelessWidget {
  const _VideoCell({
    required this.item,
    required this.width,
    required this.line,
    required this.missing,
    required this.onTap,
    required this.onMore,
  });
  final Item item;
  final double width;
  final String line;
  final bool missing;
  final VoidCallback onTap, onMore;

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    return Opacity(
      opacity: missing ? 0.6 : 1,
      child: InkWell(
        onTap: onTap,
        onLongPress: onMore,
        onSecondaryTap: onMore,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VideoArt(
              item: item,
              width: width,
              radius: 16,
              badge: item.durationMs == null
                  ? null
                  : clockOf(context, item.durationMs),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 32,
                  height: 36,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: l.moreFor(item.title),
                    icon: const Icon(Icons.more_vert_rounded, size: 18),
                    onPressed: onMore,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------ device songs ----

enum _DevTab { songs, artists, albums, folders }

class DevicePage extends StatefulWidget {
  const DevicePage({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage> {
  _DevTab tab = _DevTab.songs;

  /// A picked artist, album or folder narrows the songs.
  ({_DevTab by, String name})? only;
  String query = '';
  bool searching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.services.device.load(ask: true);
    });
  }

  List<DeviceSong> _songs(List<DeviceSong> all) {
    var l = all;
    final o = only;
    if (o != null) {
      l = l
          .where(
            (s) => switch (o.by) {
              _DevTab.artists => s.artist == o.name,
              _DevTab.albums => s.album == o.name,
              _DevTab.folders => s.folder == o.name,
              _DevTab.songs => true,
            },
          )
          .toList();
    }
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      l = l
          .where(
            (s) =>
                s.title.toLowerCase().contains(q) ||
                (s.artist ?? '').toLowerCase().contains(q),
          )
          .toList();
    }
    return l;
  }

  Future<void> _play(List<DeviceSong> list, DeviceSong start) async {
    final items = [for (final s in list) s.toItem()];
    final first = items[list.indexOf(start)];
    await context.services.player.play(first, items);
    if (mounted && context.isCompact) openPlayer(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final f = context.fmt;
    final c = context.colors;
    return ListenableBuilder(
      listenable: s.device,
      builder: (context, _) {
        final dev = s.device;
        final songs = _songs(dev.songs);
        final header = SafeArea(
          bottom: false,
          child: searching
              ? SizedBox(
                  height: 76,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: l.cancel,
                          icon: const BackButtonIcon(),
                          onPressed: () => setState(() {
                            searching = false;
                            query = '';
                          }),
                        ),
                        Expanded(
                          child: TextField(
                            autofocus: true,
                            onChanged: (v) => setState(() => query = v),
                            decoration: InputDecoration(
                              hintText: l.searchHint,
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : LibHeader(
                  title: l.libDevice,
                  subtitle: dev.songs.isEmpty
                      ? (s.bridge.isDesktop ? l.libFromPc : l.libFromPhone)
                      : '${countAndTime(context, l.libSongs(dev.songs.length), dev.totalMs)} · ${s.bridge.isDesktop ? l.libFromPc : l.libFromPhone}',
                  onBack: widget.onBack,
                  backLabel: l.cancel,
                  actions: [
                    RoundButton(
                      icon: Icons.search_rounded,
                      tooltip: l.search,
                      onPressed: () => setState(() => searching = true),
                    ),
                    RoundButton(
                      icon: Icons.refresh_rounded,
                      tooltip: l.retry,
                      onPressed: () => dev.load(force: true),
                    ),
                  ],
                ),
        );

        Widget body;
        if (dev.allowed == false) {
          body = ListView(
            padding: libListPadding(context, top: 24),
            children: [
              EmptyState(
                icon: Icons.library_music_rounded,
                title: l.libDevicePermTitle,
                body: l.libDevicePermBody,
                action: FilledButton(
                  onPressed: () async {
                    await dev.load(ask: true, force: true);
                    if (!context.mounted || dev.allowed != false) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(l.libDeviceDenied)));
                  },
                  child: Text(l.libDeviceAllow),
                ),
              ),
            ],
          );
        } else if (dev.allowed == null || (dev.loading && dev.songs.isEmpty)) {
          body = const Center(child: CircularProgressIndicator());
        } else if (dev.songs.isEmpty) {
          body = ListView(
            padding: libListPadding(context, top: 24),
            children: [
              EmptyState(icon: Icons.music_off_rounded, title: l.libDeviceNone),
            ],
          );
        } else {
          final groups = switch (tab) {
            _DevTab.artists => dev.artists,
            _DevTab.albums => dev.albums,
            _DevTab.folders => dev.folders,
            _DevTab.songs => const <({String name, int count})>[],
          };
          final showGroups = tab != _DevTab.songs && only == null;
          final top = <Widget>[
            if (!searching) ...[
              LibHero(
                tint: LibTint.teal,
                leading: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: context.tint(LibTint.teal).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.phone_android_rounded,
                    color: context.tint(LibTint.teal),
                  ),
                ),
                title: l.libDeviceHeroTitle,
                subtitle: l.libDeviceHeroSub,
                buttons: [
                  playAllButton(
                    l.libPlayAll,
                    songs.isEmpty ? null : () => _play(songs, songs.first),
                  ),
                  shuffleButton(
                    l.shuffle,
                    songs.isEmpty
                        ? null
                        : () {
                            final sh = [...songs]..shuffle();
                            _play(sh, sh.first);
                          },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              LibChips<_DevTab>(
                options: [
                  (
                    _DevTab.songs,
                    '${l.libSongsTab} · ${f.integer(dev.songs.length)}',
                  ),
                  (_DevTab.artists, l.libArtistsTab),
                  (_DevTab.albums, l.libAlbums),
                  (_DevTab.folders, l.libFolders),
                ],
                selected: tab,
                onSelect: (v) => setState(() {
                  tab = v;
                  only = null;
                }),
              ),
            ],
            if (tab == _DevTab.songs &&
                !searching &&
                dev.folders.length > 1) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final fo in dev.folders.take(8))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: OutlinedButton.icon(
                          onPressed: () => setState(() {
                            only = only?.name == fo.name
                                ? null
                                : (by: _DevTab.folders, name: fo.name);
                          }),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: only?.name == fo.name
                                ? c.primaryTint
                                : null,
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.folder_rounded, size: 16),
                          label: Text(
                            '${isolate(fo.name)}  ${f.integer(fo.count)}',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (only != null && tab != _DevTab.songs)
              LibSection(
                title: only!.name,
                count: f.integer(songs.length),
                action: l.cancel,
                onAction: () => setState(() => only = null),
              ),
            const SizedBox(height: 8),
          ];
          body = CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                sliver: SliverList.list(children: top),
              ),
              SliverPadding(
                padding: libListPadding(context),
                sliver: showGroups
                    ? SliverList.builder(
                        itemCount: groups.length,
                        itemBuilder: (context, i) {
                          final g = groups[i];
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: c
                                  .avatarFor(g.name)
                                  .withValues(alpha: 0.18),
                              foregroundColor: c.avatarFor(g.name),
                              child: Icon(switch (tab) {
                                _DevTab.artists => Icons.person_rounded,
                                _DevTab.albums => Icons.album_rounded,
                                _ => Icons.folder_rounded,
                              }),
                            ),
                            title: Text(
                              isolate(g.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(l.libSongs(g.count)),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () =>
                                setState(() => only = (by: tab, name: g.name)),
                          );
                        },
                      )
                    : SliverList.builder(
                        itemCount: songs.length,
                        itemBuilder: (context, i) {
                          final sg = songs[i];
                          final it = sg.toItem();
                          return TrackRow(
                            item: it,
                            subtitle: [
                              ?sg.artist,
                              if (sg.durationMs != null)
                                clockOf(context, sg.durationMs),
                            ].join(' · '),
                            query: query,
                            moreLabel: l.libAddToPlaylist,
                            onTap: () => _play(songs, sg),
                            onMore: () => showAddToPlaylist(context, [it]),
                          );
                        },
                      ),
              ),
            ],
          );
        }
        return Column(
          children: [
            header,
            Expanded(child: body),
          ],
        );
      },
    );
  }
}

// ----------------------------------------------------------- playlist ----

class PlaylistPage extends StatefulWidget {
  const PlaylistPage({super.key, required this.id, required this.onBack});
  final int id;
  final VoidCallback onBack;

  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  List<PlaylistEntry>? entries;
  late final _pl = context.services.playlists;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _pl.addListener(_load);
      _load();
    });
  }

  @override
  void dispose() {
    _pl.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final e = await _pl.entries(widget.id);
    if (mounted) setState(() => entries = e);
  }

  Future<void> _play(List<Item> list, Item start) async {
    await context.services.player.play(start, list, resume: inProgress(start));
    if (mounted && context.isCompact) openPlayer(context);
  }

  Future<void> _menu(Playlist p) async {
    final l = S.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: Text(l.libRenamePlaylist),
              onTap: () => Navigator.pop(ctx, 'rename'),
            ),
            ListTile(
              leading: Icon(Icons.delete_rounded, color: context.colors.error),
              title: Text(l.libDeletePlaylist),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'rename') {
      final name = await askPlaylistName(
        context,
        title: l.libRenamePlaylist,
        action: l.save,
        initial: p.name,
      );
      if (name != null) await _pl.rename(p.id, name);
    } else if (choice == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.libDeletePlaylist),
          content: Text(l.libDeletePlaylistQ(p.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.delete),
            ),
          ],
        ),
      );
      if (ok == true) {
        widget.onBack();
        await _pl.delete(p.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final f = context.fmt;
    final c = context.colors;
    return ListenableBuilder(
      listenable: s.playlists,
      builder: (context, _) {
        final p = s.playlists.byId(widget.id);
        if (p == null) {
          return Column(
            children: [
              SafeArea(
                bottom: false,
                child: LibHeader(
                  title: l.libMyPlaylists,
                  onBack: widget.onBack,
                  backLabel: l.cancel,
                ),
              ),
              const Expanded(child: Center(child: CircularProgressIndicator())),
            ],
          );
        }
        final list = entries ?? const <PlaylistEntry>[];
        final items = [for (final e in list) e.item];
        Widget tag(String text, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            text,
            style: context.text.labelSmall!.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
        final hero = LibHero(
          tint: LibTint.violet,
          leading: PlaylistArt(covers: p.covers, size: 92),
          title: p.name,
          subtitle: l.libMine,
          extra: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (p.fromShelf > 0)
                  tag(l.libFromShelfN(f.integer(p.fromShelf)), c.primaryStrong),
                if (p.fromDevice > 0)
                  tag(
                    l.libFromDeviceN(f.integer(p.fromDevice)),
                    context.tint(LibTint.teal),
                  ),
              ],
            ),
          ),
          buttons: [
            playAllButton(
              l.play,
              items.isEmpty ? null : () => _play(items, items.first),
            ),
            shuffleButton(
              l.shuffle,
              items.isEmpty
                  ? null
                  : () {
                      final sh = shuffled(items);
                      _play(sh, sh.first);
                    },
            ),
            TintIconButton(
              icon: Icons.add_rounded,
              tooltip: l.libAddSongs,
              onPressed: () => showPickSongs(context, p.id),
            ),
          ],
        );
        return Column(
          children: [
            SafeArea(
              bottom: false,
              child: LibHeader(
                title: p.name,
                subtitle: countAndTime(
                  context,
                  l.libSongs(p.count),
                  p.durationMs,
                ),
                onBack: widget.onBack,
                backLabel: l.cancel,
                actions: [
                  RoundButton(
                    icon: Icons.more_vert_rounded,
                    tooltip: l.moreFor(p.name),
                    onPressed: () => _menu(p),
                  ),
                ],
              ),
            ),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                    sliver: SliverList.list(
                      children: [
                        hero,
                        LibSection(
                          title: l.libSongsTab,
                          count: list.length > 1
                              ? '· ${l.libDragToReorder}'
                              : null,
                        ),
                        if (entries != null && list.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              l.libPlaylistEmpty,
                              textAlign: TextAlign.center,
                              style: context.text.bodyMedium!.copyWith(
                                color: c.textMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverReorderableList(
                      itemCount: list.length,
                      onReorderItem: (from, to) {
                        final next = [...list];
                        next.insert(to, next.removeAt(from));
                        setState(() => entries = next);
                        _pl.reorder(p.id, [for (final e in next) e.id]);
                      },
                      itemBuilder: (context, i) {
                        final e = list[i];
                        return Material(
                          key: ValueKey(e.id),
                          type: MaterialType.transparency,
                          child: TrackRow(
                            item: e.item,
                            subtitle: [
                              ?e.item.artist,
                              if (e.item.durationMs != null)
                                clockOf(context, e.item.durationMs),
                              e.fromDevice
                                  ? l.libFromDeviceTag
                                  : l.libFromShelfTag,
                            ].join(' · '),
                            handle: ReorderableDragStartListener(
                              index: i,
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  color: c.textMuted,
                                ),
                              ),
                            ),
                            moreLabel: l.libRemoveFromPlaylist,
                            onTap: () => _play(items, e.item),
                            onMore: () => _pl.remove(p.id, e.item),
                          ),
                        );
                      },
                    ),
                  ),
                  SliverPadding(
                    padding: libListPadding(context, top: 10),
                    sliver: SliverToBoxAdapter(
                      child: DashedAction(
                        icon: Icons.add_rounded,
                        label: l.libAddSongs,
                        onTap: () => showPickSongs(context, p.id),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The shell asks this before leaving the Library on back.
bool get libraryHasPage => libraryPageOpen.value;

/// Pads the bottom of [Tok]-sized lists (kept for the analyzer).
const double libGap = Tok.s12;

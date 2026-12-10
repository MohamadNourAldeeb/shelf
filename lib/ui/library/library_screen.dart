import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/text.dart';
import '../../core/theme/tokens.dart';
import '../../data/item_repository.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import 'item_actions.dart';
import '../widgets/tours.dart';
import '../widgets/tour.dart';

/// S2 Library: search, filter, sort, selection; list + detail pane on
/// expanded width (§10.2).
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.onGoHome,
    required this.onOpenSettings,
  });
  final VoidCallback onGoHome;
  final VoidCallback onOpenSettings;

  @override
  State<LibraryScreen> createState() => LibraryScreenState();
}

class LibraryScreenState extends State<LibraryScreen> {
  bool searching = false;
  final searchField = TextEditingController();
  final searchFocus = FocusNode();
  final Set<int> selected = {};
  int? paneItemId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Tour.showOnce(context, 'library', libraryTour),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.services.library.checkMissing(),
    );
  }

  @override
  void dispose() {
    searchField.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  void startSearch() {
    setState(() => searching = true);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => searchFocus.requestFocus(),
    );
  }

  void _endSearch() {
    searchField.clear();
    context.services.library.search('');
    setState(() => searching = false);
  }

  Future<void> _chooseSort() async {
    final s = context.services;
    final l = S.of(context);
    final choice = await showModalBottomSheet<LibrarySort>(
      context: context,
      builder: (ctx) => SafeArea(
        child: RadioGroup<LibrarySort>(
          groupValue: s.library.sort,
          onChanged: (v) => Navigator.pop(ctx, v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (v, label) in [
                (LibrarySort.dateAdded, l.sortDate),
                (LibrarySort.name, l.sortName),
                (LibrarySort.size, l.sortSize),
                (LibrarySort.duration, l.sortDuration),
              ])
                RadioListTile<LibrarySort>(value: v, title: Text(label)),
            ],
          ),
        ),
      ),
    );
    if (choice != null) s.library.setSort(choice);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    return ListenableBuilder(
      listenable: s.library,
      builder: (context, _) {
        final expanded = context.isExpanded;
        final list = _list(context);
        if (!expanded) return list;
        final paneItem = s.library.items
            .where((i) => i.id == paneItemId)
            .firstOrNull;
        return Row(
          children: [
            Expanded(child: list),
            Container(
              width: 380,
              margin: const EdgeInsetsDirectional.fromSTEB(0, 16, 16, 16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(Tok.rCard),
              ),
              child: paneItem == null
                  ? Center(
                      child: Text(
                        S.of(context).selectToSee,
                        style: context.text.bodyMedium!.copyWith(
                          color: context.colors.textMuted,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      child: ItemDetails(
                        key: ValueKey(paneItem.id),
                        item: paneItem,
                        visible: s.library.items,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _list(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final lib = s.library;
    final items = lib.items;
    final selecting = selected.isNotEmpty;

    Widget header;
    if (selecting) {
      header = _bar(
        context,
        color: c.raised,
        leading: IconButton(
          tooltip: l.cancel,
          icon: const Icon(Icons.close_rounded),
          onPressed: () => setState(selected.clear),
        ),
        title: Text(
          l.selectedCount(context.fmt.integer(selected.length)),
          style: context.text.titleMedium,
        ),
        actions: [
          if (!s.bridge.isDesktop)
            IconButton(
              tooltip: l.share,
              icon: const Icon(Icons.share_rounded),
              onPressed: () => s.bridge.share([
                for (final i in items.where((i) => selected.contains(i.id)))
                  (ref: i.mediaRef!, mime: i.mime ?? ''),
              ]),
            ),
          IconButton(
            tooltip: l.delete,
            icon: Icon(Icons.delete_rounded, color: c.error),
            onPressed: () async {
              await showDeleteDialog(
                context,
                items.where((i) => selected.contains(i.id)).toList(),
              );
              setState(selected.clear);
            },
          ),
        ],
      );
    } else if (searching) {
      header = _bar(
        context,
        leading: IconButton(
          tooltip: l.cancel,
          icon: const BackButtonIcon(),
          onPressed: _endSearch,
        ),
        title: TextField(
          controller: searchField,
          focusNode: searchFocus,
          onChanged: lib.search,
          decoration: InputDecoration(
            hintText: l.searchHint,
            isDense: true,
            suffixIcon: searchField.text.isEmpty
                ? null
                : IconButton(
                    tooltip: l.clearSearch,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      searchField.clear();
                      lib.search('');
                    },
                  ),
          ),
        ),
      );
    } else {
      header = _bar(
        context,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l.navLibrary,
              style: context.text.headlineSmall!.copyWith(
                fontWeight: FontWeight.w600,
                height: 28 / 22,
              ),
            ),
            Text(
              l.libraryTotals(
                lib.totals.count,
                context.fmt.bytes(lib.totals.bytes),
              ),
              style: context.text.bodySmall,
            ),
          ],
        ),
        actions: [
          TourAnchor(
            id: 'library.search',
            child: RoundButton(
              icon: Icons.search_rounded,
              tooltip: l.search,
              onPressed: startSearch,
            ),
          ),
          TourAnchor(
            id: 'library.sort',
            child: RoundButton(
              icon: Icons.sort_rounded,
              tooltip: l.sort,
              onPressed: _chooseSort,
            ),
          ),
        ],
      );
    }

    final chips = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: TourAnchor(
        id: 'library.filters',
        child: Wrap(
          spacing: 8,
          children: [
            for (final (f, label) in [
              (LibraryFilter.all, l.filterAll),
              (LibraryFilter.video, l.filterVideo),
              (LibraryFilter.audio, l.filterAudio),
              (LibraryFilter.files, l.filterFiles),
            ])
              Pressable(
                onTap: () => lib.setFilter(f),
                semanticLabel: label,
                child: AnimatedContainer(
                  duration: context.motion(Tok.short),
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: lib.filter == f ? c.primaryTint : c.raised,
                    borderRadius: BorderRadius.circular(999),
                    border: c.isDark ? null : Border.all(color: c.divider),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSize(
                        duration: context.motion(Tok.short),
                        child: lib.filter == f
                            ? Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: 6,
                                ),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: c.primaryStrong,
                                ),
                              )
                            : const SizedBox(height: 16),
                      ),
                      Text(
                        f == LibraryFilter.all && lib.totals.count > 0
                            ? '$label · ${context.fmt.integer(lib.totals.count)}'
                            : label,
                        style: context.text.labelMedium!.copyWith(
                          color: lib.filter == f ? c.primaryStrong : c.textSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    Widget body;
    if (lib.loadError != null) {
      body = EmptyState(
        icon: Icons.error_rounded,
        title: l.err_unknown,
        action: FilledButton(onPressed: lib.refresh, child: Text(l.retry)),
      );
    } else if (!lib.loaded) {
      body = const SizedBox.shrink();
    } else if (items.isEmpty) {
      if (lib.query.isNotEmpty) {
        body = EmptyState(
          icon: Icons.search_off_rounded,
          title: l.noResults(isolate(lib.query)),
          action: Wrap(
            spacing: 8,
            children: [
              OutlinedButton(onPressed: _endSearch, child: Text(l.clearSearch)),
              if (lib.filter != LibraryFilter.all)
                TextButton(
                  onPressed: () => lib.setFilter(LibraryFilter.all),
                  child: Text(l.searchAll),
                ),
            ],
          ),
        );
      } else if (lib.filter != LibraryFilter.all && lib.totals.count > 0) {
        body = EmptyState(
          icon: switch (lib.filter) {
            LibraryFilter.video => Icons.movie_rounded,
            LibraryFilter.files => Icons.folder_rounded,
            _ => Icons.music_note_rounded,
          },
          title: switch (lib.filter) {
            LibraryFilter.video => l.noVideos,
            LibraryFilter.files => l.noFiles,
            _ => l.noAudio,
          },
        );
      } else {
        body = EmptyState(
          icon: Icons.video_library_rounded,
          title: l.libraryEmptyTitle,
          body: l.libraryEmptyBody,
          action: FilledButton(
            onPressed: widget.onGoHome,
            child: Text(l.libraryEmptyAction),
          ),
        );
      }
      body = SingleChildScrollView(child: body);
    } else {
      body = ListView.builder(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: items.length,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: StaggerIn(
            key: ValueKey('lib${items[i].id}'),
            group: 'library',
            index: i,
            child: _LibraryRow(
              item: items[i],
              query: lib.query,
              missing: lib.missing.contains(items[i].id),
              selected: selected.contains(items[i].id),
              highlighted: paneItemId == items[i].id,
              onTap: () {
                final item = items[i];
                if (selecting) {
                  setState(
                    () => selected.contains(item.id)
                        ? selected.remove(item.id)
                        : selected.add(item.id!),
                  );
                } else if (context.isExpanded) {
                  setState(() => paneItemId = item.id);
                } else {
                  playOrOpen(context, item, items);
                }
              },
              onDoubleTap: context.isExpanded
                  ? () => playOrOpen(context, items[i], items)
                  : null,
              onLongPress: () => setState(() => selected.add(items[i].id!)),
              onMore: () => showItemSheet(context, items[i], items),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        SafeArea(bottom: false, child: header),
        chips,
        Expanded(child: body),
      ],
    );
  }

  Widget _bar(
    BuildContext context, {
    Widget? leading,
    required Widget title,
    List<Widget> actions = const [],
    Color? color,
  }) {
    return AnimatedContainer(
      duration: context.motion(Tok.short),
      height: 76,
      color: color ?? Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          ?leading,
          const SizedBox(width: 4),
          Expanded(child: title),
          ...actions,
        ],
      ),
    );
  }
}

class _LibraryRow extends StatelessWidget {
  const _LibraryRow({
    required this.item,
    required this.query,
    required this.missing,
    required this.selected,
    required this.highlighted,
    required this.onTap,
    required this.onLongPress,
    required this.onMore,
    this.onDoubleTap,
  });

  final Item item;
  final String query;
  final bool missing, selected, highlighted;
  final VoidCallback onTap, onLongPress, onMore;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final date = item.completedAt == null
        ? ''
        : s.library.relativeDate(
            item.completedAt!,
            today: l.today,
            yesterday: l.yesterday,
            daysAgo: (n) => l.daysAgo(f.integer(n)),
          );
    final duration = item.durationMs == null
        ? null
        : ltrIsolate(f.clock(Duration(milliseconds: item.durationMs!)));
    final match = findNormalizedMatch(item.title, query);
    final titleStyle = context.text.bodyLarge!;
    final title = match == null
        ? Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          )
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(text: item.title.substring(0, match.$1)),
                TextSpan(
                  text: item.title.substring(match.$1, match.$2),
                  style: TextStyle(
                    color: c.primaryStrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(text: item.title.substring(match.$2)),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          );

    Widget row = Opacity(
      opacity: missing ? 0.6 : 1,
      child: ShelfCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        color: highlighted ? c.primaryTint : null,
        border: selected ? Border.all(color: c.primaryStrong, width: 2) : null,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Row(
          children: [
            Stack(
              children: [
                MediaTile(
                  kind: item.kind,
                  host: item.host,
                  coverId: item.id,
                  size: 54,
                  wide: item.kind == MediaKind.video,
                  missing: missing,
                  badge: item.kind == MediaKind.video ? duration : null,
                ),
                if (selected)
                  PositionedDirectional(
                    top: 4,
                    end: 4,
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: c.primaryStrong,
                      size: 20,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  Text(
                    missing
                        ? l.fileMissing
                        : [
                            f.bytes(item.totalBytes),
                            if (item.kind == MediaKind.audio &&
                                duration != null)
                              duration,
                            date,
                          ].join(' · '),
                    style: context.text.bodySmall!.copyWith(
                      color: missing ? c.error : null,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l.moreFor(item.title),
              icon: const Icon(Icons.more_vert_rounded),
              onPressed: onMore,
            ),
          ],
        ),
      ),
    );
    if (onDoubleTap != null || s.bridge.isDesktop) {
      row = GestureDetector(
        onDoubleTap: onDoubleTap,
        onSecondaryTap: onMore,
        child: row,
      );
    }
    return row;
  }
}

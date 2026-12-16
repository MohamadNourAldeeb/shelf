import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../engine/download_engine.dart';
import '../../l10n/app_localizations.dart';
import '../../listen/categories.dart';
import '../../listen/listen.dart';
import '../../platform/platform_bridge.dart';

import 'package:just_audio/just_audio.dart' show ProcessingState;

import '../add/add_sheet.dart' show askDuplicate, DuplicateChoice;
import '../home/home_screen.dart' show showSnack;
import '../library/item_actions.dart' show openExternally;
import '../../player/player_controller.dart';
import '../player/player_screen.dart';
import '../player/video_screen.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/tour.dart';

part 'listen_categories.dart';

/// «استمع» (George, 0.4.1; design "Listen tab · استمع"): YouTube without
/// downloading. Search or paste a link, and the sound plays in Shelf's own
/// player, on with the screen off; one tap saves it to the library.
class ListenScreen extends StatefulWidget {
  const ListenScreen({super.key, required this.onOpenLibrary});
  final VoidCallback onOpenLibrary;

  @override
  State<ListenScreen> createState() => _ListenScreenState();
}

enum _Filter { songs, podcasts, long }

/// A category is open in «استمع»: its own back closes it (the shell's back
/// leaves it alone then).
final listenCategoryOpen = ValueNotifier<bool>(false);

class _ListenScreenState extends State<ListenScreen> {
  final field = TextEditingController();
  final focus = FocusNode();
  List<ListenResult>? results;
  bool searching = false;
  bool offline = false;
  String? problem;
  final filters = <_Filter>{};
  int _ticket = 0;

  // The endless list (0.4.5): what to ask for the next 20.
  String _query = '';
  String? _next;
  bool _more = false;
  bool _loadingMore = false;

  /// A category opened from «استكشف» (in place, so the mini player and the
  /// tabs stay).
  ListenCategory? _category;

  void _setCategory(ListenCategory? c) {
    setState(() => _category = c);
    listenCategoryOpen.value = c != null;
  }

  @override
  void initState() {
    super.initState();
    focus.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Tour.showOnce(context, 'listen', _listenTour),
    );
  }

  @override
  void dispose() {
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> _submit([String? text]) async {
    final q = (text ?? field.text).trim();
    if (q.isEmpty) return;
    focus.unfocus();
    final s = context.services;
    // A YouTube link plays straight away.
    final id = videoIdOf(q);
    if (id != null) {
      _play(
        ListenResult(
          id: id,
          title: '',
          channel: '',
          url: 'https://www.youtube.com/watch?v=$id',
        ),
      );
      return;
    }
    final ticket = ++_ticket;
    setState(() {
      searching = true;
      problem = null;
      offline = false;
    });
    try {
      final net = await s.bridge.currentNetwork();
      if (!net.online) {
        if (mounted && ticket == _ticket) {
          setState(() {
            searching = false;
            offline = true;
          });
        }
        return;
      }
      final page = await s.listen.searchPage(q);
      if (!mounted || ticket != _ticket) return;
      setState(() {
        results = page.results;
        searching = false;
        _query = q;
        _next = page.next;
        _more = page.more;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || ticket != _ticket) return;
      setState(() {
        searching = false;
        problem = e is SiteEngineException
            ? e.message.trim().split('\n').last
            : '$e';
      });
    }
  }

  /// Called as the list nears its end: 20 more, never the same id twice.
  Future<void> _loadMore() async {
    final have = results;
    if (_loadingMore || !_more || have == null || searching) return;
    final ticket = _ticket;
    setState(() => _loadingMore = true);
    try {
      final page = await context.services.listen.searchMore(
        _query,
        have,
        next: _next,
      );
      if (!mounted || ticket != _ticket) return;
      setState(() {
        results = [...have, ...page.results];
        _next = page.next;
        _more = page.more;
        _loadingMore = false;
      });
    } catch (_) {
      // Quietly stop; the first page is still there.
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _more = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = data?.text?.trim();
    if (t == null || t.isEmpty) return;
    field.text = t;
    await _submit(t);
  }

  void _clear() {
    field.clear();
    _ticket++;
    setState(() {
      results = null;
      searching = false;
      problem = null;
      offline = false;
      _more = false;
      _loadingMore = false;
    });
  }

  void _play(ListenResult r) {
    final pc = context.services.player;
    // The song alone: «التالي» then follows the up-next list shown under
    // the player (YouTube's suggestions), not the rest of the search.
    final item = r.toItem();
    unawaited(pc.play(item, [item]));
    // Phones: the full player, like the library does for a song.
    if (context.isCompact) openPlayer(context);
  }

  List<ListenResult> _visible(List<ListenResult> all) {
    if (filters.isEmpty) return all;
    final podcast = RegExp(
      r'podcast|بودكاست|حلقة|episode',
      caseSensitive: false,
    );
    return [
      for (final r in all)
        if ((filters.contains(_Filter.songs) &&
                r.seconds != null &&
                r.seconds! <= 600) ||
            (filters.contains(_Filter.podcasts) &&
                podcast.hasMatch('${r.title} ${r.channel}')) ||
            (filters.contains(_Filter.long) &&
                r.seconds != null &&
                r.seconds! >= 1200))
          r,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final expanded = context.isExpanded;
    final search = TourAnchor(id: 'listen.search', child: _searchPill(context));

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.navListen,
          style: context.text.headlineSmall!.copyWith(
            fontSize: expanded ? 22 : 24,
            fontWeight: FontWeight.w700,
            height: 32 / 24,
          ),
        ),
        Text(
          expanded ? l.listenSubShort : l.listenSub,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.text.bodySmall!.copyWith(color: c.textSoft),
        ),
      ],
    );
    final header = Padding(
      padding: EdgeInsets.fromLTRB(20, expanded ? 20 : 14, 20, 12),
      child: Row(
        children: [
          if (expanded) ...[
            title,
            const SizedBox(width: 16),
            Expanded(child: search),
          ] else
            Expanded(child: title),
        ],
      ),
    );

    final body = ListenableBuilder(
      listenable: Listenable.merge([
        s.player,
        s.listen,
        s.player.streamError,
        s.settings,
      ]),
      builder: (context, _) {
        final err = s.player.streamError.value;
        final chips = _chips(context);
        // Title, search and the chips under it stay put; only what is under
        // them scrolls, like the library (George, 0.5.7).
        return Column(
          children: [
            // Clear of the status bar on phones (George: the title sat in it).
            SafeArea(bottom: false, child: header),
            if (!expanded)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: search,
              ),
            if (err != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: _Notice(
                  icon: Icons.error_outline_rounded,
                  tint: c.error,
                  text: l.listenStreamFailed,
                  onClose: () => s.player.streamError.value = null,
                ),
              ),
            ?chips,
            Expanded(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  ..._content(context),
                  // Clear of the bottom bar the page runs behind.
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 24 + MediaQuery.paddingOf(context).bottom,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );

    final cat = _category;
    final main = cat == null
        ? body
        : PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _setCategory(null);
            },
            child: _CategoryView(
              key: ValueKey(cat.id),
              category: cat,
              onBack: () => _setCategory(null),
            ),
          );
    if (!expanded) return main;
    // Windows / wide: results, and what is playing on the end side.
    return Row(
      children: [
        Expanded(child: main),
        SizedBox(
          width: 340,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: _NowPlayingPane(onOpenLibrary: widget.onOpenLibrary),
          ),
        ),
      ],
    );
  }

  /// The chips under the search box, part of the fixed top (0.5.7): the
  /// result filters over results, the quick searches before any search.
  Widget? _chips(BuildContext context) {
    final l = S.of(context);
    if (offline || searching || problem != null) return null;
    if (results != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (f, label) in [
                (_Filter.songs, l.listenSongs),
                (_Filter.podcasts, l.listenPodcasts),
                (_Filter.long, l.listenLong),
              ])
                _FilterChip(
                  label: label,
                  on: filters.contains(f),
                  onTap: () => setState(
                    () => filters.contains(f)
                        ? filters.remove(f)
                        : filters.add(f),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (!CategoryPrefs(context.services.settings).enabled) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 2),
      child: _PopularChips(
        onTap: (t) {
          field.text = t;
          _submit(t);
        },
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    if (offline) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Offline(
            onLibrary: widget.onOpenLibrary,
            onRetry: () => _submit(),
          ),
        ),
      ];
    }
    if (searching) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          sliver: SliverList.separated(
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, _) => const _RowSkeleton(),
          ),
        ),
      ];
    }
    if (problem != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Empty(
            icon: Icons.wifi_tethering_error_rounded,
            title: l.listenSearchFailed,
            body: problem!,
            action: OutlinedButton.icon(
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l.siteRetry),
              onPressed: () => _submit(),
            ),
          ),
        ),
      ];
    }
    final all = results;
    if (all != null) {
      final list = _visible(all);
      return [
        if (list.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _Empty(
              icon: Icons.search_off_rounded,
              title: l.listenNoResults,
              body: l.listenNoResultsBody,
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                if (i >= list.length - 4 && _more && !_loadingMore) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _loadMore(),
                  );
                }
                return StaggerIn(
                  key: ValueKey(list[i].id),
                  group: 'listen',
                  index: i,
                  child: _ResultRow(
                    result: list[i],
                    big: context.isExpanded,
                    onPlay: () => _play(list[i]),
                  ),
                );
              },
            ),
          ),
        if (list.isNotEmpty && (_loadingMore || _more))
          SliverToBoxAdapter(
            key: const ValueKey('listen-more'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: _loadingMore
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : const SizedBox(height: 22),
              ),
            ),
          ),
      ];
    }
    // Nothing searched yet: quick searches and categories (unless turned
    // off), what was played lately, and two short notes.
    final recent = s.listen.recent;
    final prefs = CategoryPrefs(s.settings);
    final cats = prefs.enabled ? prefs.shown : const <ListenCategory>[];
    return [
      if (prefs.enabled) ...[
        if (cats.isNotEmpty) ...[
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 14, 8, 6),
            sliver: SliverToBoxAdapter(child: _ExploreHeader()),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: _ExploreGrid(categories: cats, onOpen: _setCategory),
            ),
          ),
        ],
      ],
      if (recent.isNotEmpty) ...[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Icon(Icons.history_rounded, size: 18, color: c.textSoft),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.listenRecent,
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: s.listen.clearRecent,
                  style: TextButton.styleFrom(
                    textStyle: context.text.labelMedium,
                  ),
                  child: Text(l.listenClearRecent),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 170,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: recent.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) =>
                  _RecentCard(result: recent[i], onTap: () => _play(recent[i])),
            ),
          ),
        ),
      ],
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        sliver: SliverList.list(
          children: [
            _InfoCard(
              icon: Icons.headphones_rounded,
              tint: c.primary,
              title: l.listenBgTitle,
              body: l.listenBgBody,
            ),
            const SizedBox(height: 10),
            _InfoCard(
              icon: Icons.download_rounded,
              tint: c.info,
              title: l.listenSaveTitle,
              body: l.listenSaveBody,
              dashed: true,
            ),
          ],
        ),
      ),
    ];
  }

  Widget _searchPill(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    final hasText = field.text.isNotEmpty;
    return AnimatedContainer(
      duration: context.motion(Tok.short),
      height: 52,
      padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: focus.hasFocus || hasText ? c.primaryStrong : c.fieldBorder,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 20, color: c.textSoft),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: field,
              focusNode: focus,
              textInputAction: TextInputAction.search,
              onSubmitted: _submit,
              onChanged: (_) => setState(() {}),
              style: context.text.bodyLarge!.copyWith(fontSize: 15),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: l.listenHint,
                hintStyle: context.text.bodyMedium!.copyWith(
                  color: c.textMuted,
                ),
              ),
            ),
          ),
          if (hasText)
            Tooltip(
              message: l.listenClear,
              child: Pressable(
                onTap: _clear,
                semanticLabel: l.listenClear,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: c.raised,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close_rounded, size: 16, color: c.textSoft),
                ),
              ),
            )
          else
            Pressable(
              onTap: _paste,
              semanticLabel: l.paste,
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.content_paste_rounded,
                      size: 16,
                      color: c.primaryStrong,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l.paste,
                      style: context.text.labelMedium!.copyWith(
                        color: c.primaryStrong,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

List<TourStep> _listenTour(S l) => [
  TourStep(
    anchor: 'listen.search',
    icon: Icons.search_rounded,
    title: l.tourListenSearchTitle,
    body: l.tourListenSearchBody,
  ),
  TourStep(
    icon: Icons.headphones_rounded,
    title: l.tourListenBgTitle,
    body: l.tourListenBgBody,
  ),
  TourStep(
    icon: Icons.download_rounded,
    title: l.tourListenSaveTitle,
    body: l.tourListenSaveBody,
  ),
];

/// "Save it to the library": the sound only, through the usual downloads.
/// Songs being saved now, as "id|audio" or "id|video": a second tap waits
/// instead of adding another copy (George, 0.4.1: five copies), and the
/// save buttons show a spinner meanwhile.
final listenSaving = ValueNotifier<Set<String>>(const {});

/// Saved in this run, so the button can say so.
final listenSavedNow = ValueNotifier<Set<String>>(const {});

/// The download behind each save, so the button follows it to the end
/// (George: "saved" showed while it was still downloading).
final listenSavedIds = ValueNotifier<Map<String, int>>(const {});

String _saveKey(ListenResult r, bool video) =>
    '${r.id}|${video ? 'video' : 'audio'}';

Future<void> saveListened(
  BuildContext context,
  ListenResult r, {
  bool video = false,
}) async {
  final s = context.services;
  final l = S.of(context);
  final key = _saveKey(r, video);
  if (listenSaving.value.contains(key)) return;
  if (listenSavedNow.value.contains(key)) {
    // A download that stopped: let the tap try again.
    final id = listenSavedIds.value[key];
    final failed = s.engine.queue.any(
      (i) =>
          i.id == id &&
          (i.state == DownloadState.failed ||
              i.state == DownloadState.cancelled),
    );
    if (!failed) {
      showSnack(context, l.listenSaved);
      return;
    }
    listenSavedNow.value = {...listenSavedNow.value}..remove(key);
  }
  listenSaving.value = {...listenSaving.value, key};
  showSnack(context, l.listenSaving);
  final wanted = video ? MediaKind.video : MediaKind.audio;
  String? done;
  try {
    final check = await s.adder.check(r.url);
    switch (check) {
      case AddAlreadyQueued(:final item) when item.kind == wanted:
        done = l.alreadyDownloading;
        if (item.id != null) {
          listenSavedIds.value = {...listenSavedIds.value, key: item.id!};
        }
      case final AddSite site:
        // Already saved: ask, like the add sheet (George).
        final dup = site.duplicateInLibrary;
        Item? replacing;
        if (dup != null && dup.kind == wanted && context.mounted) {
          final answer = await askDuplicate(context, dup);
          if (!context.mounted) return;
          switch (answer) {
            case DuplicateChoice.open:
              unawaited(openExternally(context, dup));
              return;
            case DuplicateChoice.replace:
              replacing = dup;
            case DuplicateChoice.again:
              break;
            case null:
              return;
          }
        }
        final formats = site.extraction.formats;
        // Formats come best first: sound for «صوت», MP4 picture for «فيديو».
        var pick = video
            ? formats.indexWhere(
                (f) =>
                    f.kind == MediaKind.video &&
                    f.extension.toLowerCase() == 'mp4' &&
                    (f.height ?? 0) <= 1080,
              )
            : -1;
        if (pick < 0) pick = formats.indexWhere((f) => f.kind == wanted);
        if (pick < 0) throw StateError('no format');
        final added = await s.adder.addSite(
          site,
          formats[pick],
          title: r.title.isEmpty ? null : r.title,
        );
        if (replacing?.id != null && added.id != null) {
          replaceWhenDone(s.settings, added.id!, replacing!.id!);
        }
        if (added.id != null) {
          listenSavedIds.value = {...listenSavedIds.value, key: added.id!};
        }
        done = l.listenSaved;
      default:
        throw StateError('not a site: $check');
    }
    listenSavedNow.value = {...listenSavedNow.value, key};
    if (context.mounted) showSnack(context, done);
  } catch (_) {
    if (context.mounted) showSnack(context, l.listenSaveFailed);
  } finally {
    listenSaving.value = {...listenSaving.value}..remove(key);
  }
}

/// «احفظها بالمكتبة · MP3» with its states: a spinner while it is being
/// added, a tick once it is in the downloads.
class ListenSaveButton extends StatelessWidget {
  const ListenSaveButton({
    super.key,
    required this.item,
    this.height = 52,
    this.video = false,
  });
  final Item item;
  final double height;
  final bool video;

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    final r = ListenResult.fromItem(item);
    final key = _saveKey(r, video);
    return ListenableBuilder(
      listenable: Listenable.merge([
        listenSaving,
        listenSavedNow,
        listenSavedIds,
        context.services.engine,
      ]),
      builder: (context, _) {
        final busy = listenSaving.value.contains(key);
        final saved = listenSavedNow.value.contains(key);
        // Follow the download: percent while it runs, "in your library"
        // only once it has finished.
        final id = listenSavedIds.value[key];
        final job = id == null
            ? null
            : context.services.engine.queue
                  .where((i) => i.id == id)
                  .firstOrNull;
        final failed =
            job != null &&
            (job.state == DownloadState.failed ||
                job.state == DownloadState.cancelled);
        final running = job != null && job.state.inQueue && !failed;
        final done = saved && !running && !failed;
        return OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: Size(0, height),
            backgroundColor: c.primary.withValues(alpha: 0.10),
            foregroundColor: c.primaryStrong,
            side: BorderSide(color: c.primary.withValues(alpha: 0.25)),
            shape: const StadiumBorder(),
            textStyle: context.text.titleSmall!.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: busy
                ? SizedBox.square(
                    key: const ValueKey('busy'),
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: c.primaryStrong,
                    ),
                  )
                : running
                ? SizedBox.square(
                    key: const ValueKey('running'),
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      value: job.fraction,
                      color: c.primaryStrong,
                      backgroundColor: c.primary.withValues(alpha: 0.2),
                    ),
                  )
                : Icon(
                    done
                        ? Icons.check_circle_rounded
                        : failed
                        ? Icons.refresh_rounded
                        : Icons.download_rounded,
                    key: ValueKey((done, failed)),
                  ),
          ),
          label: Text(
            busy
                ? l.listenSavingShort
                : running
                ? (job.fraction == null
                      ? l.listenSavedShort
                      : l.listenDownloadingShort(
                          context.fmt.percent(job.fraction!),
                        ))
                : failed
                ? l.listenSaveFailedShort
                : done
                ? l.listenInLibraryShort
                : (video ? l.listenSaveVideo : l.listenSaveAudio),
          ),
          onPressed: busy ? null : () => saveListened(context, r, video: video),
        );
      },
    );
  }
}

/// A YouTube picture, cropped to a square (or any box) without the black
/// bars YouTube puts on its 4:3 pictures.
class StreamCover extends StatelessWidget {
  const StreamCover({
    super.key,
    required this.url,
    required this.size,
    this.radius,
    this.glow,
  });
  final String? url;
  final double size;
  final double? radius;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = radius ?? size * 0.125;
    final fallback = GlowTile(
      color: c.warning,
      icon: Icons.headphones_rounded,
      width: size,
      height: size,
      radius: r,
      iconSize: size * 0.3,
      strong: true,
    );
    final picture = url == null
        ? fallback
        : ClipRRect(
            borderRadius: BorderRadius.circular(r),
            child: SizedBox.square(
              dimension: size,
              child: Transform.scale(
                // hqdefault is 4:3 with the 16:9 picture in the middle.
                scale: 4 / 3,
                child: Image.network(
                  url!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => fallback,
                ),
              ),
            ),
          );
    if (glow == null) return picture;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -size * 0.1,
          right: -size * 0.1,
          top: -size * 0.1,
          bottom: -size * 0.1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  glow!.withValues(alpha: 0.22),
                  glow!.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(r),
            boxShadow: const [
              BoxShadow(
                color: Color(0x80000000),
                blurRadius: 60,
                offset: Offset(0, 30),
              ),
            ],
          ),
          child: picture,
        ),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.result, required this.width});
  final ListenResult result;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = context.fmt;
    final h = width * 9 / 16;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: c.raised),
            Image.network(
              'https://i.ytimg.com/vi/${result.id}/mqdefault.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Icon(Icons.music_note_rounded, color: c.textMuted),
            ),
            if (result.seconds != null)
              PositionedDirectional(
                bottom: 3,
                end: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xD1080908),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    f.clock(Duration(seconds: result.seconds!)),
                    style: const TextStyle(
                      color: Color(0xFFF2F5F3),
                      fontSize: 10,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.result,
    required this.onPlay,
    this.big = false,
  });
  final ListenResult result;
  final VoidCallback onPlay;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final pc = s.player;
    final cur = pc.current;
    final mine = cur != null && cur.stream && cur.url == result.url;
    final loading =
        pc.preparing != null && pc.preparing!.url == result.url ||
        (mine &&
            (pc.player.processingState == ProcessingState.loading ||
                pc.player.processingState == ProcessingState.buffering));
    final playing = mine && pc.player.playing && !loading;
    final lit = mine || loading;

    final Widget status;
    if (loading) {
      status = Text(
        l.listenPreparing,
        style: context.text.bodySmall!.copyWith(color: c.primaryStrong),
      );
    } else if (mine) {
      status = Row(
        children: [
          EqBars(playing: playing, color: c.primaryStrong, height: 12),
          const SizedBox(width: 6),
          Text(
            playing ? l.listenPlaying : l.listenPaused,
            style: context.text.bodySmall!.copyWith(color: c.primaryStrong),
          ),
        ],
      );
    } else {
      status = Text(
        result.channel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.text.bodySmall!.copyWith(color: c.textSoft),
      );
    }

    return Pressable(
      scale: 0.98,
      onTap: mine ? pc.toggle : onPlay,
      semanticLabel: l.listenTo(result.title),
      child: AnimatedContainer(
        duration: context.motion(Tok.short),
        padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 10, 8),
        decoration: BoxDecoration(
          color: lit ? c.primary.withValues(alpha: 0.05) : c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: lit ? c.primary.withValues(alpha: 0.30) : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            _Thumb(result: result, width: big ? 120 : 96),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 20 / 14,
                    ),
                  ),
                  status,
                ],
              ),
            ),
            IconButton(
              tooltip: l.listenSave,
              onPressed: () => saveListened(context, result),
              icon: Icon(Icons.download_rounded, size: 20, color: c.textSoft),
            ),
            const SizedBox(width: 2),
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: loading
                    ? c.primary.withValues(alpha: 0.10)
                    : mine
                    ? c.primary
                    : Colors.transparent,
                border: lit ? null : Border.all(color: c.fieldBorder),
              ),
              child: loading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: c.primaryStrong,
                        backgroundColor: c.primary.withValues(alpha: 0.25),
                      ),
                    )
                  : Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 22,
                      color: mine ? c.onPrimary : c.textPrimary,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 96,
            height: 54,
            decoration: BoxDecoration(
              color: c.raised,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bar(180, 12), const SizedBox(height: 8), bar(90, 10)],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.result, required this.onTap});
  final ListenResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      semanticLabel: S.of(context).listenTo(result.title),
      child: SizedBox(
        width: 120,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StreamCover(url: result.thumb, size: 120, radius: 18),
            const SizedBox(height: 6),
            Text(
              result.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium!.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              result.channel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall!.copyWith(color: c.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.tint,
    required this.title,
    required this.body,
    this.dashed = false,
  });
  final IconData icon;
  final Color tint;
  final String title, body;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: dashed ? null : c.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(22),
        border: dashed
            ? null
            : Border.all(color: c.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: tint, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.titleSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  body,
                  style: context.text.bodySmall!.copyWith(
                    color: c.textSoft,
                    height: 20 / 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return dashed
        ? DashedBorder(color: c.fieldBorder, radius: 22, child: content)
        : content;
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.on,
    required this.onTap,
  });
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: context.motion(Tok.short),
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? c.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: on ? null : Border.all(color: c.divider),
        ),
        child: Text(
          label,
          style: context.text.labelMedium!.copyWith(
            color: on ? c.onPrimary : c.textSoft,
            fontWeight: on ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.tint,
    required this.text,
    required this.onClose,
  });
  final IconData icon;
  final Color tint;
  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: tint, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: context.text.bodySmall!.copyWith(color: c.textPrimary),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });
  final IconData icon;
  final String title, body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 40, color: c.textMuted),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.titleMedium!.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall!.copyWith(color: c.textSoft),
          ),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

class _Offline extends StatelessWidget {
  const _Offline({required this.onLibrary, required this.onRetry});
  final VoidCallback onLibrary;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: c.warning.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Icon(Icons.wifi_off_rounded, size: 40, color: c.warning),
          ),
          const SizedBox(height: 12),
          Text(
            l.listenOffline,
            style: context.text.titleMedium!.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(
              l.listenOfflineBody,
              textAlign: TextAlign.center,
              style: context.text.bodySmall!.copyWith(
                color: c.textSoft,
                fontSize: 13,
                height: 22 / 13,
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.video_library_rounded),
            label: Text(l.openLibrary),
            onPressed: onLibrary,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l.siteRetry),
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

/// Windows: the now-playing pane beside the results.
class _NowPlayingPane extends StatelessWidget {
  const _NowPlayingPane({required this.onOpenLibrary});
  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    return ListenableBuilder(
      listenable: s.player,
      builder: (context, _) {
        final pc = s.player;
        final item = pc.current;
        final on = item != null && item.stream;
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(28),
          ),
          child: !on
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.headphones_rounded,
                      size: 44,
                      color: c.textMuted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l.listenPaneEmpty,
                      textAlign: TextAlign.center,
                      style: context.text.bodyMedium!.copyWith(
                        color: c.textSoft,
                      ),
                    ),
                  ],
                )
              : LayoutBuilder(
                  builder: (context, box) {
                    final p = pc.player;
                    final dur = p.duration ?? Duration.zero;
                    final pos = p.position;
                    final frac = dur.inMilliseconds == 0
                        ? 0.0
                        : (pos.inMilliseconds / dur.inMilliseconds).clamp(
                            0.0,
                            1.0,
                          );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.podcasts_rounded,
                              size: 14,
                              color: c.warning,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l.streamFromYoutube,
                              style: context.text.labelSmall!.copyWith(
                                color: c.textSoft,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ListenModeSwitch(item: item),
                        const SizedBox(height: 12),
                        Center(
                          child: StreamCover(
                            url: item.thumbUrl,
                            // Room for «التالي» under the controls.
                            size: box.maxHeight < 900
                                ? box.maxWidth * 0.6
                                : box.maxWidth,
                            radius: 24,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleMedium!.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          item.artist ?? '',
                          style: context.text.labelSmall!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Column(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: frac,
                                  minHeight: 6,
                                  color: c.primary,
                                  backgroundColor: c.divider,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    f.clock(pos),
                                    style: context.text.labelSmall,
                                  ),
                                  Text(
                                    f.clock(dur),
                                    style: context.text.labelSmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton.outlined(
                              tooltip: l.previous,
                              onPressed: pc.hasPrevious ? pc.previous : null,
                              icon: const Icon(Icons.skip_previous_rounded),
                            ),
                            const SizedBox(width: 14),
                            IconButton.filled(
                              tooltip: l.playPause,
                              iconSize: 30,
                              style: IconButton.styleFrom(
                                minimumSize: const Size(60, 60),
                              ),
                              onPressed: pc.toggle,
                              icon: pc.loading
                                  ? const SizedBox.square(
                                      dimension: 26,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.6,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      p.playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                            ),
                            const SizedBox(width: 14),
                            IconButton.outlined(
                              tooltip: l.next,
                              onPressed: pc.hasNext ? pc.next : null,
                              icon: const Icon(Icons.skip_next_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Expanded(child: ListenSuggestions(compact: true)),
                        const SizedBox(height: 10),
                        ListenSaveButton(item: item, height: 46),
                      ],
                    );
                  },
                ),
        );
      },
    );
  }
}

/// Opens a streamed song as a video, from where the sound is. Closing the
/// video carries on as sound from where the picture got to.
Future<void> watchStream(BuildContext context, Item item) async {
  final s = context.services;
  final l = S.of(context);
  final nav = Navigator.of(context);
  final pc = s.player;
  final wasPlaying = pc.player.playing;
  try {
    final v = await s.listen.resolveVideo(item);
    if (!context.mounted) return;
    final same = PlayerController.sameItem(pc.current, item);
    if (same) item.positionMs = pc.player.position.inMilliseconds;
    // The sound keeps playing while the picture loads; it stops the moment
    // the picture starts, from the same spot (George: switch was slow).
    final asAudio = await nav.push<bool>(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 150),
        pageBuilder: (_, _, _) => VideoScreen(
          item: item,
          streamUrl: v.url,
          headers: v.headers,
          startAt: same ? () => pc.player.position : null,
          onStarted: same ? () => unawaited(pc.pause()) : null,
        ),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
    // Closed before the picture started: the sound may still be playing.
    if (same && pc.player.playing) return;
    if (same && PlayerController.sameItem(pc.current, item)) {
      await pc.seek(Duration(milliseconds: item.positionMs));
      if (wasPlaying || asAudio == true) unawaited(pc.player.play());
    }
  } catch (_) {
    if (context.mounted) showSnack(context, l.listenVideoFailed);
  }
}

/// «صوت | فيديو» under the header of a streamed player. Sound is the
/// default; the video side opens the video player.
class ListenModeSwitch extends StatefulWidget {
  const ListenModeSwitch({super.key, required this.item});
  final Item item;

  @override
  State<ListenModeSwitch> createState() => _ListenModeSwitchState();
}

class _ListenModeSwitchState extends State<ListenModeSwitch> {
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(ListenModeSwitch old) {
    super.didUpdateWidget(old);
    if (old.item.url != widget.item.url) _prepare();
  }

  Timer? _prep;

  // Ready the video while the person looks at the player.
  void _prepare() {
    _prep?.cancel();
    _prep = Timer(const Duration(seconds: 2), () {
      if (mounted) unawaited(context.services.listen.prepareVideo(widget.item));
    });
  }

  @override
  void dispose() {
    _prep?.cancel();
    super.dispose();
  }

  Future<void> _video() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await watchStream(context, widget.item);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    Widget pill({
      required bool on,
      required IconData icon,
      required String label,
      required VoidCallback? onTap,
      bool loading = false,
    }) => Semantics(
      inMutuallyExclusiveGroup: true,
      checked: on,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: on ? c.primary : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 34,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (loading)
                    SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.textSoft,
                      ),
                    )
                  else
                    Icon(icon, size: 16, color: on ? c.onPrimary : c.textSoft),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: context.text.labelLarge!.copyWith(
                      fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                      color: on ? c.onPrimary : c.textSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      label: l.listenModeLabel,
      container: true,
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: c.raised,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: c.divider),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              pill(
                on: !busy,
                icon: Icons.headphones_rounded,
                label: l.listenModeAudio,
                onTap: null,
              ),
              const SizedBox(width: 2),
              pill(
                on: false,
                icon: Icons.smart_display_rounded,
                label: l.listenModeVideo,
                loading: busy,
                onTap: _video,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Phones: the suggestions in a sheet from the player.
Future<void> showListenSuggestions(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.7,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ListenSuggestions(),
        ),
      ),
    );

/// «التالي»: YouTube's suggestions for the song playing now, with the
/// autoplay switch. Tapping one plays it, and the rest follow it.
class ListenSuggestions extends StatelessWidget {
  const ListenSuggestions({
    super.key,
    this.compact = false,
    this.inline = false,
    this.revealed,
  });

  /// Inline only: rows rise in one after another when this turns true
  /// (George: as the list is scrolled into view).
  final ValueListenable<bool>? revealed;

  /// Under the phone player: a plain column inside the page's own scroll.
  final bool inline;

  /// The desktop pane: small rows.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    return ListenableBuilder(
      listenable: Listenable.merge([s.player, s.listen, s.listen.related]),
      builder: (context, _) {
        final list = s.listen.related.value;
        final empty = Text(
          l.listenUpNextEmpty,
          textAlign: TextAlign.center,
          style: context.text.bodySmall!.copyWith(color: c.textMuted),
        );
        Widget row(int i) {
          void play() {
            // Alone, so «التالي» keeps following this list as it refreshes
            // with the new song's suggestions.
            final item = list[i].toItem();
            unawaited(s.player.play(item, [item]));
          }

          if (!compact) return _ResultRow(result: list[i], onPlay: play);
          final r = list[i];
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: play,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  StreamCover(url: r.thumb, size: 44, radius: 10),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyMedium,
                        ),
                        Text(
                          r.channel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelSmall!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.listenUpNext,
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  l.listenAutoplay,
                  style: context.text.labelMedium!.copyWith(color: c.textSoft),
                ),
                const SizedBox(width: 6),
                Switch(
                  value: s.listen.autoplay,
                  onChanged: (v) => s.listen.autoplay = v,
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (inline)
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: empty,
                )
              else
                for (var i = 0; i < list.length; i++)
                  revealed == null
                      ? row(i)
                      : _RevealRow(
                          key: ValueKey('reveal-${list[i].id}'),
                          shown: revealed!,
                          index: i,
                          child: row(i),
                        )
            else
              Expanded(
                child: list.isEmpty
                    ? Center(child: empty)
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (context, i) => row(i),
                      ),
              ),
          ],
        );
      },
    );
  }
}

/// One up-next row that rises and fades in, a beat after the one above,
/// each time [shown] turns true.
class _RevealRow extends StatefulWidget {
  const _RevealRow({
    super.key,
    required this.shown,
    required this.index,
    required this.child,
  });
  final ValueListenable<bool> shown;
  final int index;
  final Widget child;

  @override
  State<_RevealRow> createState() => _RevealRowState();
}

class _RevealRowState extends State<_RevealRow> {
  bool on = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    on = widget.shown.value;
    widget.shown.addListener(_changed);
  }

  void _changed() {
    _t?.cancel();
    if (!widget.shown.value) {
      if (on) setState(() => on = false);
      return;
    }
    // A short beat per row, capped so a long list doesn't drag.
    _t = Timer(Duration(milliseconds: 60 * widget.index.clamp(0, 10)), () {
      if (mounted) setState(() => on = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    widget.shown.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    const d = Duration(milliseconds: 420);
    return AnimatedSlide(
      offset: on ? Offset.zero : const Offset(0, 0.35),
      duration: d,
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: on ? 1 : 0,
        duration: d,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

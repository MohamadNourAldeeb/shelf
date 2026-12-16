part of 'listen_screen.dart';

// «استمع» quick-search categories (George, 2026-12-15; boards
// ListenCategories, ListenCategory, ListenCategorySettings). The searches
// themselves are in lib/listen/categories.dart.

IconData categoryIcon(String key) => switch (key) {
  'quran' => Icons.menu_book_rounded,
  'story' => Icons.history_edu_rounded,
  'moon' => Icons.nightlight_round,
  'mic' => Icons.mic_none_rounded,
  'music' => Icons.music_note_rounded,
  'podcast' => Icons.podcasts_rounded,
  'child' => Icons.child_care_rounded,
  'fire' => Icons.local_fire_department_rounded,
  _ => Icons.manage_search_rounded,
};

bool _arabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

/// Popular searches under the search box: one tap searches.
class _PopularChips extends StatelessWidget {
  const _PopularChips({required this.onTap});
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: popularSearches.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final t = popularSearches[i];
          return Pressable(
            onTap: () => onTap(t),
            semanticLabel: t,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: c.divider),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 16,
                    color: c.primaryStrong,
                  ),
                  const SizedBox(width: 6),
                  Text(t, style: context.text.labelLarge),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// «استكشف»: the shown categories as coloured tiles, two to a row.
class _ExploreGrid extends StatelessWidget {
  const _ExploreGrid({required this.categories, required this.onOpen});
  final List<ListenCategory> categories;
  final ValueChanged<ListenCategory> onOpen;

  @override
  Widget build(BuildContext context) {
    final columns = context.isExpanded ? 3 : 2;
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 10.0;
        final w = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final cat in categories)
              SizedBox(
                width: w,
                child: _CategoryTile(category: cat, onTap: () => onOpen(cat)),
              ),
          ],
        );
      },
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});
  final ListenCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = _arabic(context);
    final tint = Color(category.tint);
    final icon = categoryIcon(category.icon);
    return Pressable(
      onTap: onTap,
      semanticLabel: category.title(ar),
      child: Container(
        height: 104,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: tint.withValues(alpha: 0.28)),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topEnd,
            end: AlignmentDirectional.bottomStart,
            colors: [
              tint.withValues(alpha: c.isDark ? 0.22 : 0.20),
              tint.withValues(alpha: c.isDark ? 0.06 : 0.07),
            ],
          ),
        ),
        child: Stack(
          children: [
            // The same icon, big and faint, in the far corner.
            PositionedDirectional(
              end: -14,
              bottom: -18,
              child: Icon(icon, size: 84, color: tint.withValues(alpha: 0.13)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 19, color: tint),
                  ),
                  const Spacer(),
                  Text(
                    category.title(ar),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    category.sub(ar),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelSmall!.copyWith(color: c.textSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Header of the «استكشف» section with its «تخصيص» link.
class _ExploreHeader extends StatelessWidget {
  const _ExploreHeader();

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            l.listenExplore,
            style: context.text.titleSmall!.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => openCategorySettings(context),
          icon: Icon(Icons.tune_rounded, size: 18, color: c.primaryStrong),
          label: Text(
            l.listenCustomize,
            style: context.text.labelLarge!.copyWith(color: c.primaryStrong),
          ),
        ),
      ],
    );
  }
}

/// One category's results: its chips, «تشغيل الكل», and the endless list.
class _CategoryView extends StatefulWidget {
  const _CategoryView({
    super.key,
    required this.category,
    required this.onBack,
  });
  final ListenCategory category;
  final VoidCallback onBack;

  @override
  State<_CategoryView> createState() => _CategoryViewState();
}

class _CategoryViewState extends State<_CategoryView> {
  CategoryFilter? filter;
  CategoryFilter? kind;
  String? within;
  bool searchOpen = false;
  final field = TextEditingController();

  List<ListenResult>? results;
  bool loading = true;
  String? problem;
  String _query = '';
  String? _next;
  bool _more = false;
  bool _loadingMore = false;
  int _ticket = 0;

  @override
  void initState() {
    super.initState();
    // Services are read from the tree: after the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  String get _search {
    final base = widget.category.searchFor(filter: filter, kind: kind);
    final w = within?.trim() ?? '';
    return w.isEmpty ? base : '$base $w';
  }

  Future<void> _load() async {
    final q = _search;
    final ticket = ++_ticket;
    setState(() {
      loading = true;
      problem = null;
    });
    try {
      final page = await context.services.listen.searchPage(q);
      if (!mounted || ticket != _ticket) return;
      setState(() {
        results = page.results;
        loading = false;
        _query = q;
        _next = page.next;
        _more = page.more;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || ticket != _ticket) return;
      setState(() {
        loading = false;
        problem = e is SiteEngineException
            ? e.message.trim().split('\n').last
            : '$e';
      });
    }
  }

  Future<void> _loadMore() async {
    final have = results;
    if (_loadingMore || !_more || have == null || loading) return;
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
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _more = false;
        _loadingMore = false;
      });
    }
  }

  void _play(ListenResult r) {
    final pc = context.services.player;
    final item = r.toItem();
    unawaited(pc.play(item, [item]));
    if (context.isCompact) openPlayer(context);
  }

  /// «تشغيل الكل»: the list in order, then YouTube's suggestions.
  void _playAll() {
    final list = results;
    if (list == null || list.isEmpty) return;
    final queue = [for (final r in list) r.toItem()];
    unawaited(context.services.player.play(queue.first, queue));
    if (context.isCompact) openPlayer(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final ar = _arabic(context);
    final cat = widget.category;
    final tint = Color(cat.tint);

    Widget chip(String label, bool on, VoidCallback onTap) =>
        _FilterChip(label: label, on: on, onTap: onTap);

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          RoundButton(
            icon: Icons.arrow_back_rounded,
            tooltip: l.browserBack,
            onPressed: widget.onBack,
          ),
          const SizedBox(width: 10),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(categoryIcon(cat.icon), color: tint, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cat.title(ar),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleLarge!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  l.listenFromYoutube(cat.sub(ar)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall!.copyWith(color: c.textSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          RoundButton(
            icon: searchOpen ? Icons.close_rounded : Icons.search_rounded,
            tooltip: l.listenSearchIn(cat.title(ar)),
            onPressed: () {
              setState(() => searchOpen = !searchOpen);
              if (!searchOpen && (within ?? '').isNotEmpty) {
                within = null;
                field.clear();
                _load();
              }
            },
          ),
        ],
      ),
    );

    final searchBox = !searchOpen
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Container(
              height: 46,
              padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: c.primaryStrong),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 18, color: c.textSoft),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: field,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (t) {
                        within = t;
                        _load();
                      },
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        hintText: l.listenSearchIn(cat.title(ar)),
                        hintStyle: context.text.bodyMedium!.copyWith(
                          color: c.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

    final filters = cat.filters.isEmpty
        ? null
        : SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: [
                chip(l.listenAll, filter == null, () {
                  setState(() => filter = null);
                  _load();
                }),
                for (final f in cat.filters) ...[
                  const SizedBox(width: 8),
                  chip(f.label(ar), filter == f, () {
                    setState(() => filter = filter == f ? null : f);
                    _load();
                  }),
                ],
              ],
            ),
          );

    final hasResults = (results ?? const []).isNotEmpty;
    final kinds = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: cat.kinds.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final k = cat.kinds[i];
                  return Center(
                    child: chip(k.label(ar), kind == k, () {
                      setState(() => kind = kind == k ? null : k);
                      _load();
                    }),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          Pressable(
            onTap: hasResults && !loading ? _playAll : null,
            semanticLabel: l.listenPlayAll,
            // The size of the chips beside it (George).
            child: Opacity(
              opacity: hasResults && !loading ? 1 : 0.5,
              child: Container(
                height: 30,
                padding: const EdgeInsetsDirectional.only(start: 8, end: 12),
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.play_arrow_rounded,
                      size: 18,
                      color: c.primaryStrong,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l.listenPlayAll,
                      style: context.text.labelMedium!.copyWith(
                        color: c.primaryStrong,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final list = results ?? const <ListenResult>[];
    final body = ListenableBuilder(
      listenable: s.player,
      builder: (context, _) => CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          if (loading)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              sliver: SliverList.separated(
                itemCount: 6,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, _) => const _RowSkeleton(),
              ),
            )
          else if (problem != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _Empty(
                icon: Icons.wifi_tethering_error_rounded,
                title: l.listenSearchFailed,
                body: problem!,
                action: OutlinedButton.icon(
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l.siteRetry),
                  onPressed: _load,
                ),
              ),
            )
          else if (list.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _Empty(
                icon: Icons.search_off_rounded,
                title: l.listenNoResults,
                body: l.listenNoResultsBody,
              ),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  if (i >= list.length - 4 && _more && !_loadingMore) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _loadMore(),
                    );
                  }
                  return _ResultRow(
                    result: list[i],
                    big: context.isExpanded,
                    onPlay: () => _play(list[i]),
                  );
                },
              ),
            ),
            if (_loadingMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  ),
                ),
              ),
          ],
          // Clear of the bottom bar the page runs behind.
          SliverToBoxAdapter(
            child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
    // The category's header, search and chips stay put; only the results
    // scroll, like the library (George, 0.5.7).
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          header,
          ?searchBox,
          ?filters,
          kinds,
          Expanded(
            child: RefreshIndicator(onRefresh: _load, child: body),
          ),
        ],
      ),
    );
  }
}

/// Settings › استمع › التصنيفات السريعة.
Future<void> openCategorySettings(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const CategorySettingsScreen()));

class CategorySettingsScreen extends StatelessWidget {
  const CategorySettingsScreen({super.key});

  Future<void> _addCustom(BuildContext context, CategoryPrefs prefs) async {
    final l = S.of(context);
    final name = TextEditingController();
    final query = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.catAddCustom),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l.catName,
                hintText: l.catNameHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: query,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => Navigator.pop(context, true),
              decoration: InputDecoration(
                labelText: l.catQuery,
                hintText: l.catQueryHint,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.catAdd),
          ),
        ],
      ),
    );
    final n = name.text.trim();
    final q = query.text.trim();
    if (ok == true && (n.isNotEmpty || q.isNotEmpty)) {
      final id = prefs.addCustom(n.isEmpty ? q : n, q.isEmpty ? n : q);
      // Straight on to its tags, like the reciters in «القرآن الكريم».
      if (context.mounted) await openCategoryTags(context, id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final ar = _arabic(context);
    final prefs = CategoryPrefs(s.settings);
    return Scaffold(
      backgroundColor: c.bg,
      // The status bar keeps its own strip; the page scrolls under it, not
      // into it (George).
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: s.settings,
          builder: (context, _) {
            final all = prefs.all;
            final hidden = prefs.hidden;
            final on = prefs.enabled;
            final shownCount = all.where((x) => !hidden.contains(x.id)).length;

            Widget row(ListenCategory cat, int i) {
              final visible = !hidden.contains(cat.id);
              final tint = Color(cat.tint);
              return Material(
                key: ValueKey(cat.id),
                color: Colors.transparent,
                child: Opacity(
                  opacity: visible ? 1 : 0.45,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Checkbox(
                          value: visible,
                          onChanged: on
                              ? (v) => prefs.setShown(cat.id, v ?? false)
                              : null,
                        ),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            categoryIcon(cat.icon),
                            size: 20,
                            color: tint,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cat.title(ar),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodyLarge,
                              ),
                              Text(
                                cat.sub(ar),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall!.copyWith(
                                  color: c.textSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: l.catEditTags,
                          icon: Icon(Icons.sell_outlined, color: c.textSoft),
                          onPressed: () => openCategoryTags(context, cat.id),
                        ),
                        IconButton(
                          tooltip: l.delete,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: c.textSoft,
                          ),
                          onPressed: () => prefs.remove(cat.id),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          enabled: on,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              Icons.drag_indicator_rounded,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverSafeArea(
                  bottom: false,
                  sliver: SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          RoundButton(
                            icon: Icons.arrow_back_rounded,
                            tooltip: l.browserBack,
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.catSettingsTitle,
                                  style: context.text.headlineSmall!.copyWith(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  l.catSettingsCrumb,
                                  style: context.text.bodySmall!.copyWith(
                                    color: c.textSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: c.primary.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.catShowTitle,
                                  style: context.text.titleSmall!.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l.catShowBody,
                                  style: context.text.bodySmall!.copyWith(
                                    color: c.textSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Switch(
                            value: on,
                            onChanged: (v) => prefs.enabled = v,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l.catPickTitle,
                            style: context.text.titleSmall!.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          l.catCount(
                            f.integer(shownCount),
                            f.integer(all.length),
                          ),
                          style: context.text.labelMedium!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: Opacity(
                      opacity: on ? 1 : 0.5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: c.divider),
                        ),
                        child: ReorderableListView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          buildDefaultDragHandles: false,
                          onReorderItem: (from, to) {
                            final ids = [for (final x in all) x.id];
                            ids.insert(to, ids.removeAt(from));
                            prefs.setOrder(ids);
                          },
                          children: [
                            for (final (i, cat) in all.indexed) row(cat, i),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: DashedBorder(
                      color: c.primary.withValues(alpha: 0.45),
                      radius: 999,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _addCustom(context, prefs),
                        child: SizedBox(
                          height: 52,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_rounded, color: c.primaryStrong),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  l.catAddCustom,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.labelLarge!.copyWith(
                                    color: c.primaryStrong,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: TextButton(
                        onPressed: prefs.resetOrder,
                        child: Text(
                          l.catReset,
                          style: TextStyle(color: c.textSoft),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The tag chips inside one category: add, delete, drag to reorder.
Future<void> openCategoryTags(BuildContext context, String id) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => _CategoryTagsScreen(id: id)));

class _CategoryTagsScreen extends StatelessWidget {
  const _CategoryTagsScreen({required this.id});
  final String id;

  Future<void> _add(
    BuildContext context,
    CategoryPrefs prefs,
    ListenCategory cat,
  ) async {
    final l = S.of(context);
    final label = TextEditingController();
    final words = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.catAddTag),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: label,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l.catTagLabel,
                hintText: l.catTagLabelHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => Navigator.pop(context, true),
              decoration: InputDecoration(
                labelText: l.catTagWords,
                helperText: l.catTagWordsHelp,
                helperMaxLines: 2,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.catAdd),
          ),
        ],
      ),
    );
    if (ok != true || label.text.trim().isEmpty) return;
    prefs.setTags(id, [
      ...cat.filters,
      CategoryFilter.own(label.text, words.text),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final ar = _arabic(context);
    final prefs = CategoryPrefs(s.settings);
    return Scaffold(
      backgroundColor: c.bg,
      // The status bar keeps its own strip; the page scrolls under it, not
      // into it (George).
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: s.settings,
          builder: (context, _) {
            final cat = prefs.byId(id);
            if (cat == null) return const SizedBox.shrink();
            final tags = cat.filters;
            final tint = Color(cat.tint);
            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverSafeArea(
                  bottom: false,
                  sliver: SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          RoundButton(
                            icon: Icons.arrow_back_rounded,
                            tooltip: l.browserBack,
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: tint.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              categoryIcon(cat.icon),
                              color: tint,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cat.title(ar),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleLarge!.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  l.catEditTags,
                                  style: context.text.bodySmall!.copyWith(
                                    color: c.textSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 4, 22, 12),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      l.catTagsBody,
                      style: context.text.bodySmall!.copyWith(
                        color: c.textSoft,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: c.divider),
                      ),
                      child: tags.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(18),
                              child: Text(
                                l.catTagsEmpty,
                                textAlign: TextAlign.center,
                                style: context.text.bodyMedium!.copyWith(
                                  color: c.textSoft,
                                ),
                              ),
                            )
                          : ReorderableListView(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              buildDefaultDragHandles: false,
                              onReorderItem: (from, to) {
                                final list = [...tags];
                                list.insert(to, list.removeAt(from));
                                prefs.setTags(id, list);
                              },
                              children: [
                                for (final (i, t) in tags.indexed)
                                  Material(
                                    key: ValueKey('$i|${t.words}'),
                                    color: Colors.transparent,
                                    child: Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        start: 12,
                                        top: 4,
                                        bottom: 4,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  t.label(ar),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: context.text.bodyLarge,
                                                ),
                                                if (t.words != t.label(ar))
                                                  Text(
                                                    t.words,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: context
                                                        .text
                                                        .bodySmall!
                                                        .copyWith(
                                                          color: c.textSoft,
                                                        ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: l.delete,
                                            icon: Icon(
                                              Icons.delete_outline_rounded,
                                              color: c.textSoft,
                                            ),
                                            onPressed: () => prefs.setTags(id, [
                                              for (final x in tags)
                                                if (!identical(x, t)) x,
                                            ]),
                                          ),
                                          ReorderableDragStartListener(
                                            index: i,
                                            child: Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Icon(
                                                Icons.drag_indicator_rounded,
                                                color: c.textMuted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: DashedBorder(
                      color: c.primary.withValues(alpha: 0.45),
                      radius: 999,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _add(context, prefs, cat),
                        child: SizedBox(
                          height: 52,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_rounded, color: c.primaryStrong),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  l.catAddTag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.labelLarge!.copyWith(
                                    color: c.primaryStrong,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!cat.custom && prefs.tagsEdited(id))
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: TextButton(
                          onPressed: () => prefs.resetTags(id),
                          child: Text(
                            l.catTagsReset,
                            style: TextStyle(color: c.textSoft),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            );
          },
        ),
      ),
    );
  }
}

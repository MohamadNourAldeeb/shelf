import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import 'library_parts.dart';

/// Asks for a name and makes a new playlist. Returns its id.
Future<int?> createPlaylistDialog(
  BuildContext context, {
  String? initial,
}) async {
  final l = S.of(context);
  final name = await askPlaylistName(
    context,
    title: l.libNewPlaylist,
    action: l.libCreate,
  );
  if (name == null || !context.mounted) return null;
  return context.services.playlists.create(name);
}

/// A name field in a dialog; null when cancelled.
Future<String?> askPlaylistName(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
}) {
  final l = S.of(context);
  final field = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      void done() {
        final v = field.text.trim();
        if (v.isNotEmpty) Navigator.pop(ctx, v);
      }

      return AlertDialog(
        title: Text(title),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 60,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => done(),
          decoration: InputDecoration(hintText: l.libPlaylistName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.cancel),
          ),
          FilledButton(onPressed: done, child: Text(action)),
        ],
      );
    },
  );
}

/// «إضافة إلى قائمة»: a new list by name, or a tick for each list.
Future<void> showAddToPlaylist(BuildContext context, List<Item> items) async {
  if (items.isEmpty) return;
  final s = context.services;
  final had = items.length == 1
      ? await s.playlists.listsWith(items.first)
      : <int>{};
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddSheet(items: items, had: had),
  );
}

class _AddSheet extends StatefulWidget {
  const _AddSheet({required this.items, required this.had});
  final List<Item> items;
  final Set<int> had;

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  late final Set<int> picked = {...widget.had};
  final field = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = field.text.trim();
    if (name.isEmpty) return;
    final id = await context.services.playlists.create(name);
    if (!mounted) return;
    field.clear();
    setState(() => picked.add(id));
  }

  Future<void> _done() async {
    setState(() => busy = true);
    final want = <int, bool>{};
    for (final p in context.services.playlists.lists) {
      final on = picked.contains(p.id);
      if (on != widget.had.contains(p.id)) want[p.id] = on;
    }
    await context.services.playlists.setMembership(widget.items, want);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final first = widget.items.first;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListenableBuilder(
        listenable: s.playlists,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ItemArt(item: first, width: 44, height: 44, radius: 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.libAddToPlaylist,
                          style: context.text.titleMedium!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          widget.items.length == 1
                              ? first.title
                              : l.selectedCount(
                                  context.fmt.integer(widget.items.length),
                                ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: field,
                maxLength: 60,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _create(),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: l.libNewPlaylist,
                  prefixIcon: Icon(Icons.add_rounded, color: c.primaryStrong),
                  suffixIcon: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ListenableBuilder(
                      listenable: field,
                      builder: (context, _) => FilledButton(
                        onPressed: field.text.trim().isEmpty ? null : _create,
                        child: Text(l.libCreate),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.4,
                ),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final p in s.playlists.lists)
                      CheckboxListTile(
                        value: picked.contains(p.id),
                        onChanged: (v) => setState(
                          () => v == true
                              ? picked.add(p.id)
                              : picked.remove(p.id),
                        ),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.trailing,
                        secondary: PlaylistArt(
                          covers: p.covers,
                          size: 48,
                          radius: 12,
                        ),
                        title: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(l.libSongs(p.count)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy ? null : _done,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: Text(l.libDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// From a playlist's +: tick songs from the library or the device.
Future<void> showPickSongs(BuildContext context, int playlistId) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PickSheet(playlistId: playlistId),
  );
}

class _PickSheet extends StatefulWidget {
  const _PickSheet({required this.playlistId});
  final int playlistId;

  @override
  State<_PickSheet> createState() => _PickSheetState();
}

class _PickSheetState extends State<_PickSheet> {
  bool device = false;
  final picked = <String, Item>{};
  String query = '';

  String _key(Item i) => i.id != null ? 'i${i.id}' : 'u${i.mediaRef}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.services.device.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final f = context.fmt;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListenableBuilder(
        listenable: Listenable.merge([s.library, s.device]),
        builder: (context, _) {
          final q = query.trim().toLowerCase();
          final List<Item> list = device
              ? [for (final d in s.device.songs) d.toItem()]
              : s.library.all.where((i) => i.kind == MediaKind.audio).toList();
          final shown = q.isEmpty
              ? list
              : list.where((i) => i.title.toLowerCase().contains(q)).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.libPickSongs,
                        style: context.text.titleMedium!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    FilledButton(
                      onPressed: picked.isEmpty
                          ? null
                          : () async {
                              await s.playlists.setMembership(
                                picked.values.toList(),
                                {widget.playlistId: true},
                              );
                              if (context.mounted) Navigator.pop(context);
                            },
                      child: Text(l.libAddN(f.integer(picked.length))),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: LibChips<bool>(
                  options: [(false, l.libAudio), (true, l.libDevice)],
                  selected: device,
                  onSelect: (v) => setState(() => device = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                child: TextField(
                  onChanged: (v) => setState(() => query = v),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l.searchHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
              ),
              if (device && s.device.allowed == false)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: FilledButton(
                    onPressed: () => s.device.load(ask: true, force: true),
                    child: Text(l.libDeviceAllow),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final it = shown[i];
                    final k = _key(it);
                    return CheckboxListTile(
                      value: picked.containsKey(k),
                      onChanged: (v) => setState(
                        () => v == true ? picked[k] = it : picked.remove(k),
                      ),
                      controlAffinity: ListTileControlAffinity.trailing,
                      secondary: ItemArt(
                        item: it,
                        width: 44,
                        height: 44,
                        radius: 12,
                      ),
                      title: Text(
                        it.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          ?it.artist,
                          if (it.durationMs != null)
                            clockOf(context, it.durationMs),
                        ].join(' · '),
                        maxLines: 1,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Tok.rTile),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

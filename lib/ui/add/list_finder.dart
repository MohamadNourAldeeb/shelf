import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/urls.dart';
import '../../engine/list_search.dart';
import '../../engine/playlist.dart';
import '../schedule/choice_widgets.dart';
import 'add_sheet.dart' show showAddSheet;

String _t(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

/// Opens «تنزيل قائمة أو قناة» (George, 0.5.7: the whole-list download
/// wasn't visible inside the app, only by pasting a link). [query] starts
/// a search, as from «شاهد من يوتيوب».
Future<void> openListFinder(
  BuildContext context, {
  String? query,
  bool channels = false,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ListFinderScreen(query: query, channels: channels),
  ),
);

/// Opens the add sheet for a list link: a playlist or channel link as it
/// is, a video opened from a playlist as its playlist.
Future<void> downloadWholeList(BuildContext context, String url) =>
    showAddSheet(context, playlistOfVideo(url) ?? url);

/// Find a playlist or a channel by name, or paste its link, then the
/// usual list screen (pick the videos, one quality for all).
class ListFinderScreen extends StatefulWidget {
  const ListFinderScreen({super.key, this.query, this.channels = false});
  final String? query;
  final bool channels;

  @override
  State<ListFinderScreen> createState() => _ListFinderScreenState();
}

class _ListFinderScreenState extends State<ListFinderScreen> {
  final field = TextEditingController();
  final focus = FocusNode();
  late bool channels = widget.channels;
  String _query = '';
  bool loading = false;
  bool failed = false;

  /// A video link that isn't a list: offer it alone.
  String? single;
  final _hits = <bool, List<ListHit>>{};
  int _ask = 0;

  @override
  void initState() {
    super.initState();
    final q = widget.query?.trim() ?? '';
    if (q.isNotEmpty) {
      field.text = q;
      WidgetsBinding.instance.addPostFrameCallback((_) => _submit(q));
    }
  }

  @override
  void dispose() {
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty || !mounted) return;
    field.text = extractFirstUrl(text) ?? text;
    await _submit(field.text);
  }

  Future<void> _submit(String text) async {
    final q = text.trim();
    focus.unfocus();
    if (q.isEmpty) return;
    final url = extractFirstUrl(q);
    if (url != null) {
      setState(() => single = null);
      if (isListUrl(url) || playlistOfVideo(url) != null) {
        await downloadWholeList(context, url);
      } else {
        setState(() => single = url);
      }
      return;
    }
    setState(() {
      single = null;
      _query = q;
      _hits.clear();
    });
    await _search();
  }

  Future<void> _search() async {
    if (_query.isEmpty || _hits[channels] != null) return;
    final ask = ++_ask;
    final kind = channels;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final json = await context.services.bridge.siteListSearch(
        _query,
        channels: kind,
      );
      if (!mounted || ask != _ask) return;
      setState(() {
        _hits[kind] = parseListSearch(json, channels: kind);
        loading = false;
      });
    } catch (_) {
      if (!mounted || ask != _ask) return;
      setState(() {
        loading = false;
        failed = true;
      });
    }
  }

  void _setKind(bool v) {
    if (v == channels) return;
    setState(() {
      channels = v;
      failed = false;
    });
    unawaited(_search());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hits = _hits[channels];
    final searchBox = Container(
      height: 54,
      padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.fieldBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: c.textSoft, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const ValueKey('listFinderField'),
              controller: field,
              focusNode: focus,
              textInputAction: TextInputAction.search,
              onSubmitted: _submit,
              decoration: InputDecoration(
                hintText: _t(
                  context,
                  'اسم قائمة أو قناة، أو رابطها…',
                  'A playlist or channel name, or its link…',
                ),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          IconButton(
            tooltip: _t(context, 'لصق', 'Paste'),
            icon: const Icon(Icons.content_paste_rounded),
            onPressed: _paste,
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageHeader(
                  title: _t(context, 'تنزيل قائمة أو قناة', 'Download a list'),
                  subtitle: _t(
                    context,
                    'كل فيديوهات قائمة تشغيل أو قناة دفعة واحدة، بجودة واحدة.',
                    'Every video of a playlist or channel at once, in one quality.',
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: searchBox,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: PillRow<bool>(
                    options: [
                      (false, _t(context, 'قوائم التشغيل', 'Playlists')),
                      (true, _t(context, 'القنوات', 'Channels')),
                    ],
                    value: channels,
                    onChanged: _setKind,
                  ),
                ),
                Expanded(child: _body(context, hits)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, List<ListHit>? hits) {
    final c = context.colors;
    if (single != null) {
      return _Note(
        icon: Icons.link_rounded,
        text: _t(
          context,
          'هذا رابط فيديو واحد، وليس قائمة تشغيل أو قناة.',
          'This is one video, not a playlist or a channel.',
        ),
        action: _t(context, 'تنزيله وحده', 'Download it alone'),
        onAction: () => showAddSheet(context, single),
      );
    }
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (failed) {
      return _Note(
        icon: Icons.wifi_off_rounded,
        text: _t(
          context,
          'تعذّر البحث الآن. تحقّق من الاتصال وحاول مجددًا.',
          "Couldn't search right now. Check the connection and try again.",
        ),
        action: _t(context, 'إعادة المحاولة', 'Try again'),
        onAction: _search,
      );
    }
    if (hits == null) return const _HowItWorks();
    if (hits.isEmpty) {
      return _Note(
        icon: Icons.search_off_rounded,
        text: _t(context, 'لا نتائج.', 'No results.'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: hits.length,
      separatorBuilder: (_, _) => Divider(height: 1, color: c.divider),
      itemBuilder: (context, i) => ListHitRow(hit: hits[i]),
    );
  }
}

/// One playlist or channel with its «تنزيل» button (also in «شاهد»'s
/// playlists and channels tabs).
class ListHitRow extends StatelessWidget {
  const ListHitRow({super.key, required this.hit});
  final ListHit hit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = context.fmt;
    final meta = [
      if (!hit.channel && hit.owner.isNotEmpty) hit.owner,
      if (hit.videos != null)
        _t(context, '${f.integer(hit.videos!)} فيديو', '${hit.videos} videos'),
      if (hit.subscribers != null)
        _t(
          context,
          '${f.integer(hit.subscribers!)} مشترك',
          '${hit.subscribers} subscribers',
        ),
    ].join(' · ');
    final radius = BorderRadius.circular(hit.channel ? 999 : 10);
    final thumb = ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: hit.channel ? 56 : 96,
        height: 56,
        child: ColoredBox(
          color: c.raised,
          child: hit.thumb == null
              ? Icon(
                  hit.channel
                      ? Icons.account_circle_rounded
                      : Icons.playlist_play_rounded,
                  color: c.textMuted,
                )
              : Image.network(
                  context.services.saver.thumb(hit.thumb!),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.playlist_play_rounded, color: c.textMuted),
                ),
        ),
      ),
    );
    void go() => downloadWholeList(context, hit.url);
    return InkWell(
      onTap: go,
      borderRadius: BorderRadius.circular(Tok.rRow),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            thumb,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hit.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall,
                  ),
                  if (meta.isNotEmpty)
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall!.copyWith(
                        color: c.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: go,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(_t(context, 'تنزيل', 'Download')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Before a search: what this screen does, in three steps.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final steps = [
      (
        Icons.search_rounded,
        _t(
          context,
          'ابحث عن قائمة أو قناة، أو الصق رابطها',
          'Search for a playlist or channel, or paste its link',
        ),
      ),
      (
        Icons.checklist_rounded,
        _t(
          context,
          'اختر الفيديوهات وجودة واحدة لها كلها',
          'Pick the videos and one quality for all',
        ),
      ),
      (
        Icons.folder_rounded,
        _t(
          context,
          'تنزل في مجلد باسم القائمة، مرقّمة بالترتيب',
          'They save into a folder named after the list, numbered',
        ),
      ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        for (final (i, (icon, text)) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: c.primaryTint,
                  child: Icon(icon, color: c.primaryStrong, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${context.fmt.integer(i + 1)}. $text',
                    style: context.text.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          _t(
            context,
            'تجدها أيضًا في «شاهد من يوتيوب»، وعند فتح فيديو من قائمة تشغيل.',
            'Also in «Watch from YouTube», and on a video opened from a playlist.',
          ),
          style: context.text.bodySmall!.copyWith(color: c.textMuted),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: context.colors.textMuted),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

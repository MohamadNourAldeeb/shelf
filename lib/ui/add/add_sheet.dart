import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/strings.dart';
import '../../core/text.dart';
import '../../core/theme/tokens.dart';
import '../../core/urls.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../engine/list_search.dart';
import '../../engine/download_engine.dart';
import '../../engine/errors.dart';
import '../../extractor/extractor.dart';
import '../../browser/browser_session.dart';
import '../../platform/android_bridge.dart';
import '../../platform/platform_bridge.dart';
import '../../l10n/app_localizations.dart';
import 'checking_view.dart';
import 'list_finder.dart' show openListFinder;
import 'playlist_view.dart';
import '../schedule/when_picker.dart';
import '../library/item_actions.dart' show openExternally;
import '../../listen/listen.dart' show ListenResult, videoIdOf;
import '../player/player_screen.dart' show openPlayer;
import '../widgets/common.dart' show kindIcon;

/// O1 / D1: probe → choose → added, or error (design §3.2). Opens as a
/// bottom sheet on phones and a dialog-sized sheet on desktop.
/// [choose]: always show the format and quality choice, even when a
/// default format is set in Settings (the Watch player's «تنزيل», George
/// 0.5.7: it should ask which quality).
Future<void> showAddSheet(
  BuildContext context,
  String? url, {
  bool choose = false,
}) {
  // Windows: a centred dialog, not a phone sheet stuck to the bottom
  // (George). Phones keep the bottom sheet exactly as it was.
  if (context.services.bridge.isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(32),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tok.rHero),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
          child: SingleChildScrollView(
            child: AddSheet(url: url, choose: choose),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(Tok.rHero)),
    ),
    builder: (_) => AddSheet(url: url, choose: choose),
  );
}

enum _Step { enter, probing, choose, when, list, added, error }

class AddSheet extends StatefulWidget {
  const AddSheet({super.key, required this.url, this.choose = false});

  /// Never skip the choice because of a default format.
  final bool choose;

  /// Null: start with a link field (the Quick Settings tile and the bubble
  /// open the sheet without a link).
  final String? url;

  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> {
  _Step step = _Step.probing;
  AddReady? ready;
  AddSite? site;
  AddList? list;
  int choice = 0;

  /// Scheduled from «جدولة» (0.5): the schedule and how it reads.
  String? _schedule;
  String? _scheduleLabel;

  /// Videos added from a playlist (0.5).
  int _listAdded = 0;

  /// The quality the sheet would pick without the data saver (0.5), to
  /// count what the lower one saves.
  int? _unsavedChoice;
  ErrorCode? error;
  String? errorDetail;
  bool slow = false;

  /// The duplicate prompt was answered ("replace" keeps the old item here
  /// until the new one completes).
  bool _dupAnswered = false;
  bool _vpnTip = false;
  Item? _replacing;
  bool offline = false;
  late int parts;
  bool partsOpen = false;
  final title = TextEditingController();
  bool editingTitle = false;
  Timer? _slowTimer;
  late String url;
  final linkField = TextEditingController();
  String? linkError;

  @override
  void initState() {
    super.initState();
    if (widget.url == null) {
      step = _Step.enter;
      url = '';
    } else {
      url = widget.url!;
      _probe();
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    title.dispose();
    linkField.dispose();
    super.dispose();
  }

  Future<void> _probe() async {
    final s = context.services;
    parts = s.settings.defaultParts;
    _slowTimer = Timer(
      const Duration(seconds: 5),
      () => mounted ? setState(() => slow = true) : null,
    );
    // Never spin forever (George, Windows: a youtu.be link sat on "almost
    // there"). A site that takes this long is treated as a timeout.
    // Windows only for now; phones stay as they were (George).
    final check = s.adder.check(url);
    final result = s.bridge.isDesktop
        ? await check.timeout(
            const Duration(seconds: 75),
            onTimeout: () => AddFailed(
              DownloadException(
                ErrorCode.timeout,
                'reading the link timed out',
              ),
            ),
          )
        : await check;
    _slowTimer?.cancel();
    if (!mounted) return;
    // Already in the library: ask first (George: no silent duplicates).
    final dup = switch (result) {
      AddReady(:final duplicateInLibrary) => duplicateInLibrary,
      AddSite(:final duplicateInLibrary) => duplicateInLibrary,
      AddOffline(:final duplicateInLibrary) => duplicateInLibrary,
      _ => null,
    };
    if (dup != null) {
      final answer = await askDuplicate(context, dup);
      if (!mounted) return;
      switch (answer) {
        case DuplicateChoice.open:
          _openSaved(dup);
          return;
        case DuplicateChoice.replace:
          _replacing = dup;
        case DuplicateChoice.again:
          break;
        case null:
          Navigator.of(context).pop();
          return;
      }
      _dupAnswered = true;
    }
    switch (result) {
      case AddReady():
        ready = result;
        title.text = result.probe.title;
        setState(() => step = _Step.choose);
        // A default format with no duplicate and no metered prompt skips
        // the choice (FR-3).
        if (!widget.choose &&
            s.settings.defaultFormat != DefaultFormat.ask &&
            (result.duplicateInLibrary == null || _dupAnswered) &&
            !_needsMeteredConfirm) {
          await _confirm();
        }
      case AddSite():
        site = result;
        if (s.bridge.isDesktop &&
            youtubeId(url) != null &&
            s.settings.raw('tip.vpn') == null) {
          _vpnTip = true;
          s.settings.setRaw('tip.vpn', '1');
        }
        title.text = result.extraction.title;
        final formats = result.extraction.formats;
        final wantsAudio = s.settings.defaultFormat == DefaultFormat.audioOnly;
        final audioIndex = formats.indexWhere((f) => f.kind == MediaKind.audio);
        // Default: the best quality up to 1080p, or audio if that's the setting.
        final hd = formats.indexWhere(
          (f) => f.kind == MediaKind.video && (f.height ?? 0) <= 1080,
        );
        choice = wantsAudio && audioIndex >= 0
            ? audioIndex
            : (hd >= 0 ? hd : 0);
        // Data saver on (0.5): its highest quality instead.
        final saver = s.saver;
        if (saver.active && formats[choice].kind == MediaKind.video) {
          final low = formats.indexWhere(
            (f) =>
                f.kind == MediaKind.video &&
                (f.height ?? 0) <= saver.maxHeight &&
                f.height != null,
          );
          if (low >= 0 && low != choice) {
            _unsavedChoice = choice;
            choice = low;
          }
        }
        setState(() => step = _Step.choose);
        // A video opened from a playlist waits, so «تنزيل القائمة كلها»
        // can be seen (0.5.7).
        if (!widget.choose &&
            s.settings.defaultFormat != DefaultFormat.ask &&
            (result.duplicateInLibrary == null || _dupAnswered) &&
            !_needsMeteredConfirm &&
            playlistOfVideo(url) == null) {
          await _confirm();
        }
      case AddList():
        list = result;
        setState(() => step = _Step.list);
      case AddAlreadyQueued():
        setState(() {
          step = _Step.error;
          error = null;
          errorDetail = S.of(context).alreadyDownloading;
        });
      case AddFailed(:final error):
        setState(() {
          step = _Step.error;
          this.error = error.code;
          errorDetail = error.detail;
        });
      case AddOffline():
        await s.adder.addOffline(url);
        setState(() {
          offline = true;
          step = _Step.added;
        });
        _closeSoon();
    }
  }

  /// «Open» on a link that is already downloaded: a YouTube one plays in
  /// Shelf's own player from the phone, with «التالي» (George); other
  /// files open as before.
  void _openSaved(Item dup) {
    final s = context.services;
    final nav = Navigator.of(context);
    final id = videoIdOf(dup.url) ?? videoIdOf(url);
    final overlay =
        s.bridge is AndroidBridge && (s.bridge as AndroidBridge).overlay;
    if (id == null || overlay) {
      nav.pop();
      unawaited(openExternally(context, dup));
      return;
    }
    final song = ListenResult(
      id: id,
      title: dup.title,
      channel: dup.artist ?? '',
      url: 'https://www.youtube.com/watch?v=$id',
      seconds: dup.durationMs == null ? null : dup.durationMs! ~/ 1000,
    ).toItem();
    nav.pop();
    unawaited(s.player.play(song, [song]));
    openPlayer(nav.context);
  }

  bool updating = false;

  /// "Update the site engine and try again" on a site failure.
  Future<void> _updateAndRetry() async {
    final s = context.services;
    final l = S.of(context);
    setState(() => updating = true);
    String? problem;
    try {
      await s.bridge.siteEngineUpdate();
    } on SiteEngineException catch (e) {
      problem = e.message;
    }
    if (!mounted) return;
    setState(() => updating = false);
    if (problem != null) {
      setState(() => errorDetail = '${l.siteEngineFailed}\n$problem');
      return;
    }
    setState(() {
      step = _Step.probing;
      error = null;
      slow = false;
    });
    await _probe();
  }

  bool get _needsMeteredConfirm {
    final s = context.services;
    final total = site != null
        ? site!.extraction.formats[choice].totalBytes
        : ready?.probe.totalBytes;
    return s.adder.network.metered &&
        s.settings.askLargeOnMetered &&
        total != null &&
        total > 200 * 1000 * 1000;
  }

  Future<void> _confirm() async {
    final s = context.services;
    final Item added;
    if (site != null) {
      added = await s.adder.addSite(
        site!,
        site!.extraction.formats[choice],
        title: title.text,
        schedule: _schedule,
      );
      // What the data saver's lower quality saved (0.5).
      final from = _unsavedChoice;
      if (from != null && from != choice) {
        final f = site!.extraction.formats;
        final big = f[from].totalBytes;
        final small = f[choice].totalBytes;
        if (big != null && small != null) s.saver.recordSaved(big - small);
      }
    } else {
      added = await s.adder.add(
        ready!,
        parts: parts,
        title: title.text,
        schedule: _schedule,
      );
    }
    final old = _replacing;
    if (old?.id != null && added.id != null) {
      replaceWhenDone(s.settings, added.id!, old!.id!);
    }
    if (!mounted) return;
    setState(() => step = _Step.added);
    unawaited(s.bridge.requestNotificationPermission());
    _closeSoon();
  }

  void _closeSoon() {
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: AnimatedSize(
        duration: context.motion(Tok.medium),
        curve: Tok.standard,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: AnimatedSwitcher(
            duration: context.motion(Tok.short),
            child: switch (step) {
              _Step.enter => _enterView(l),
              _Step.probing => _probingView(l),
              _Step.choose => site != null ? _siteView(l) : _chooseView(l),
              _Step.when => _whenView(l),
              _Step.list => PlaylistView(
                list: list!,
                onDone: (n, label) {
                  setState(() {
                    _listAdded = n;
                    _scheduleLabel = label;
                    step = _Step.added;
                  });
                  _closeSoon();
                },
              ),
              _Step.added => _addedView(l),
              _Step.error => _errorView(l),
            },
          ),
        ),
      ),
    );
  }

  Widget _hostChip() {
    final c = context.colors;
    final host = Uri.tryParse(url)?.host ?? url;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: c.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link_rounded, size: 16, color: c.textMuted),
            const SizedBox(width: 6),
            Text(
              host,
              textDirection: TextDirection.ltr,
              style: context.text.labelMedium!.copyWith(color: c.textSoft),
            ),
          ],
        ),
      ),
    );
  }

  void _submitLink() {
    final error = validateLink(context, linkField.text);
    if (error != null) {
      setState(() => linkError = error);
      return;
    }
    setState(() {
      url = extractFirstUrl(linkField.text.trim())!;
      linkError = null;
      step = _Step.probing;
    });
    _probe();
  }

  Future<void> _pasteLink() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    linkField.text = extractFirstUrl(text) ?? text.trim();
    _submitLink();
  }

  Widget _enterView(S l) {
    return Column(
      key: const ValueKey('enter'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.download, style: context.text.titleLarge),
        const SizedBox(height: 12),
        TextField(
          controller: linkField,
          autofocus: true,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => _submitLink(),
          decoration: InputDecoration(
            hintText: l.linkHint,
            errorText: linkError,
            suffixIcon: IconButton(
              tooltip: l.paste,
              icon: const Icon(Icons.content_paste_rounded),
              onPressed: _pasteLink,
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _submitLink, child: Text(l.download)),
        const SizedBox(height: 4),
        // Playlists and channels can be found by name too (0.5.7).
        TextButton.icon(
          key: const ValueKey('add.findList'),
          onPressed: () {
            final nav = Navigator.of(context);
            nav.pop();
            openListFinder(nav.context);
          },
          icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
          label: Text(
            Localizations.localeOf(context).languageCode == 'ar'
                ? 'تنزيل قائمة أو قناة كاملة'
                : 'Download a whole playlist or channel',
          ),
        ),
      ],
    );
  }

  /// This video came from a playlist: download all of it instead (0.5.7).
  Widget _wholeListBanner(String listUrl) {
    final c = context.colors;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return Container(
      key: const ValueKey('add.wholeList'),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: c.primaryTint,
        borderRadius: BorderRadius.circular(Tok.rRow),
        border: Border.all(color: c.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.playlist_play_rounded, color: c.primaryStrong),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ar
                  ? 'هذا الفيديو من قائمة تشغيل.'
                  : 'This video is part of a playlist.',
              style: context.text.bodyMedium,
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                url = listUrl;
                site = null;
                step = _Step.probing;
                slow = false;
              });
              _probe();
            },
            child: Text(ar ? 'تنزيل القائمة كلها' : 'Download the whole list'),
          ),
        ],
      ),
    );
  }

  Widget _probingView(S l) =>
      CheckingView(key: const ValueKey('probing'), header: _hostChip());

  Widget _chooseView(S l) {
    final c = context.colors;
    final f = context.fmt;
    final probe = ready!.probe;
    final dup = _dupAnswered ? null : ready!.duplicateInLibrary;
    final kindLabel = switch (probe.kind) {
      MediaKind.video => l.formatVideo,
      MediaKind.audio => l.formatAudio,
      MediaKind.image => l.formatImage,
      MediaKind.file => l.formatFile,
    };
    final size = probe.totalBytes == null
        ? l.sizeUnknown
        : f.bytes(probe.totalBytes);
    final metered = _needsMeteredConfirm;
    return Column(
      key: const ValueKey('choose'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hostChip(),
        const SizedBox(height: 12),
        if (editingTitle)
          TextField(
            controller: title,
            autofocus: true,
            style: context.text.titleMedium,
            onSubmitted: (_) => setState(() => editingTitle = false),
          )
        else
          Row(
            children: [
              Expanded(
                child: Text(
                  '${title.text}.${probe.extension}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium,
                ),
              ),
              IconButton(
                tooltip: l.editName,
                icon: const Icon(Icons.edit_rounded, size: 20),
                onPressed: () => setState(() => editingTitle = true),
              ),
            ],
          ),
        Text('$kindLabel · $size', style: context.text.bodySmall),
        const SizedBox(height: 16),
        // Phase 1 has one format per direct link. Phase 2 lists qualities here.
        Container(
          height: 72,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: c.primaryTint,
            borderRadius: BorderRadius.circular(Tok.rRow),
            border: Border.all(color: c.primaryStrong, width: 2),
          ),
          child: Row(
            children: [
              Icon(kindIcon(probe.kind), color: c.primaryStrong),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kindLabel, style: context.text.titleSmall),
                    Text(
                      '${probe.extension.toUpperCase()} · $size',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.check_circle_rounded, color: c.primaryStrong),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _partsRow(l, probe.canSegment, probe.acceptRanges),
        if (dup != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Tok.rField),
            ),
            child: Row(
              children: [
                Icon(Icons.info_rounded, color: c.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.alreadyHave,
                    style: context.text.bodyMedium!.copyWith(color: c.warning),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 40),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.services.bridge.openExternally(
                      dup.mediaRef!,
                      dup.mime ?? '',
                    );
                  },
                  child: Text(l.open),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        _actions(
          l,
          FilledButton(
            onPressed: _confirm,
            child: Text(
              metered
                  ? l.meteredConfirm(f.bytes(probe.totalBytes))
                  : (dup != null ? l.downloadAgain : l.download),
            ),
          ),
        ),
        if (metered)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
      ],
    );
  }

  /// Site link: qualities, then "audio only" (US-21, US-22).
  Widget _siteView(S l) {
    final c = context.colors;
    final f = context.fmt;
    final x = site!.extraction;
    final dup = _dupAnswered ? null : site!.duplicateInLibrary;
    final metered = _needsMeteredConfirm;
    final chosen = x.formats[choice];
    final meta = [
      ?x.sourceSite,
      if (x.durationMs != null)
        ltrIsolate(f.clock(Duration(milliseconds: x.durationMs!))),
    ].join(' · ');
    String optionTitle(MediaFormat m) => m.kind == MediaKind.audio
        ? l.siteAudioOnly
        : (m.height == null ? l.siteBestVideo : f.digits('${m.height}p'));
    String optionMeta(MediaFormat m) => [
      m.extension.toUpperCase(),
      if (m.bitrateKbps != null) l.siteKbps(f.integer(m.bitrateKbps!)),
      m.totalBytes == null ? l.sizeUnknown : '≈ ${f.bytes(m.totalBytes)}',
    ].join(' · ');
    return Column(
      key: const ValueKey('site'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hostChip(),
        const SizedBox(height: 12),
        if (editingTitle)
          TextField(
            controller: title,
            autofocus: true,
            style: context.text.titleMedium,
            onSubmitted: (_) => setState(() => editingTitle = false),
          )
        else
          Row(
            children: [
              Expanded(
                child: Text(
                  title.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium,
                ),
              ),
              IconButton(
                tooltip: l.editName,
                icon: const Icon(Icons.edit_rounded, size: 20),
                onPressed: () => setState(() => editingTitle = true),
              ),
            ],
          ),
        if (meta.isNotEmpty) Text(meta, style: context.text.bodySmall),
        if (playlistOfVideo(url) case final listUrl?) ...[
          const SizedBox(height: 12),
          _wholeListBanner(listUrl),
        ],
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.42,
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                for (final (i, m) in x.formats.indexed) ...[
                  Semantics(
                    selected: i == choice,
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Tok.rRow),
                      onTap: () => setState(() => choice = i),
                      child: AnimatedContainer(
                        duration: context.motion(Tok.short),
                        height: 60,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: i == choice ? c.primaryTint : c.surface,
                          borderRadius: BorderRadius.circular(Tok.rRow),
                          border: Border.all(
                            color: i == choice ? c.primaryStrong : c.divider,
                            width: i == choice ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              m.kind == MediaKind.video
                                  ? Icons.movie_rounded
                                  : Icons.headphones_rounded,
                              color: i == choice
                                  ? c.primaryStrong
                                  : c.textMuted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    optionTitle(m),
                                    style: context.text.titleSmall,
                                  ),
                                  Text(
                                    optionMeta(m),
                                    style: context.text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            if (i == choice)
                              Icon(
                                Icons.check_circle_rounded,
                                color: c.primaryStrong,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
        // Windows, first YouTube link: the VPN tip, once (George).
        if (_vpnTip) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.warning.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(Tok.rField),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.vpn_lock_rounded, size: 18, color: c.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.vpnTip,
                    style: context.text.bodySmall!.copyWith(color: c.warning),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (dup != null) ...[
          const SizedBox(height: 4),
          Text(
            l.alreadyHave,
            style: context.text.bodyMedium!.copyWith(color: c.warning),
          ),
        ],
        if (_unsavedChoice != null && chosen.height != null) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.eco_outlined, size: 16, color: c.primaryStrong),
              const SizedBox(width: 6),
              Text(
                l.saverPicked(f.digits('${chosen.height}p')),
                style: context.text.bodySmall!.copyWith(color: c.primaryStrong),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        _actions(
          l,
          FilledButton(
            onPressed: _confirm,
            child: Text(
              metered
                  ? l.meteredConfirm(f.bytes(chosen.totalBytes))
                  : (dup != null ? l.downloadAgain : l.download),
            ),
          ),
        ),
        if (metered)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
      ],
    );
  }

  Widget _partsRow(S l, bool canSegment, bool ranges) {
    final c = context.colors;
    final f = context.fmt;
    if (!canSegment) {
      return Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: c.info),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              ranges
                  ? l.singlePartSmall
                  : '${l.singlePart} · ${l.singlePartNoRanges}',
              style: context.text.bodySmall,
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ActionChip(
          avatar: Icon(
            partsOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            size: 18,
          ),
          label: Text(l.parts(f.integer(parts))),
          onPressed: () => setState(() => partsOpen = !partsOpen),
        ),
        AnimatedSize(
          duration: context.motion(Tok.medium),
          child: partsOpen
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PartsSelector(
                        value: parts,
                        onChanged: (v) => setState(() {
                          parts = v;
                          partsOpen = false;
                        }),
                      ),
                      const SizedBox(height: 6),
                      Text(l.partsHelper, style: context.text.bodySmall),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _addedView(S l) {
    final c = context.colors;
    return Column(
      key: const ValueKey('added'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: context.motion(const Duration(milliseconds: 350)),
          curve: Curves.elasticOut,
          builder: (context, v, child) =>
              Transform.scale(scale: v, child: child),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
            child: Icon(Icons.check_rounded, color: c.onPrimary, size: 30),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            offline
                ? l.addedOffline
                : _scheduleLabel != null
                ? l.scheduledDone(_scheduleLabel!)
                : _listAdded > 0
                ? l.listAdded(context.fmt.integer(_listAdded))
                : l.added,
            style: context.text.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
        if (!offline && list == null && (ready != null || site != null))
          Text(
            isolate(
              '${title.text}.${site != null ? site!.extraction.formats[choice].extension : ready!.probe.extension}',
            ),
            style: context.text.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// The download button with «جدولة» beside it (0.5).
  Widget _actions(S l, Widget download) => Row(
    children: [
      OutlinedButton.icon(
        onPressed: () => setState(() => step = _Step.when),
        icon: const Icon(Icons.calendar_today_outlined, size: 18),
        label: Text(l.scheduleButton),
      ),
      const SizedBox(width: 10),
      Expanded(child: download),
    ],
  );

  /// «متى تريد تنزيله؟» for one link (design ScheduleWhen).
  Widget _whenView(S l) {
    final f = context.fmt;
    final String meta;
    final Widget picture;
    final c = context.colors;
    if (site != null) {
      final x = site!.extraction;
      final m = x.formats[choice];
      meta = [
        m.extension.toUpperCase(),
        if (m.height != null) f.digits('${m.height}p'),
        if (m.totalBytes != null) f.bytes(m.totalBytes),
      ].join(' · ');
      picture = x.thumbnailUrl == null
          ? Icon(kindIcon(m.kind), color: c.textMuted)
          : Image.network(
              context.services.saver.thumb(x.thumbnailUrl!),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox(),
            );
    } else {
      final p = ready!.probe;
      meta = [
        p.extension.toUpperCase(),
        if (p.totalBytes != null) f.bytes(p.totalBytes),
      ].join(' · ');
      picture = Icon(kindIcon(p.kind), color: c.textMuted);
    }
    return WhenPicker(
      header: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium,
                ),
                Text(meta, style: context.text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 72,
            height: 46,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.raised,
              borderRadius: BorderRadius.circular(12),
            ),
            child: picture,
          ),
        ],
      ),
      onDone: (schedule, label) {
        _schedule = schedule;
        _scheduleLabel = schedule == null ? null : label;
        _confirm();
      },
    );
  }

  Widget _errorView(S l) {
    final c = context.colors;
    final code = error;
    return Column(
      key: const ValueKey('error'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: code == null ? c.primaryTint : c.errorTint,
              shape: BoxShape.circle,
            ),
            child: Icon(
              code == null ? Icons.download_rounded : Icons.error_rounded,
              color: code == null ? c.primaryStrong : c.error,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          code == null ? errorDetail! : l.errorMessage(code),
          style: context.text.titleMedium,
          textAlign: TextAlign.center,
        ),
        if (code != null) ...[
          const SizedBox(height: 4),
          Text(
            l.errorAction(code),
            style: context.text.bodyMedium!.copyWith(color: c.textMuted),
            textAlign: TextAlign.center,
          ),
          if ((errorDetail ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            // The raw reason (FR-29), so a failing site can be reported.
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(Tok.rField),
                border: Border.all(color: c.divider),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 96),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          errorDetail!.trim(),
                          textDirection: TextDirection.ltr,
                          style: context.text.bodySmall!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l.copy,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () => Clipboard.setData(
                      ClipboardData(text: '${errorDetail!.trim()}\n$url'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
        const SizedBox(height: 20),
        if (code == ErrorCode.siteFailed ||
            code == ErrorCode.notMedia && site == null && url.isNotEmpty) ...[
          OutlinedButton.icon(
            icon: updating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            label: Text(l.siteRetry),
            onPressed: updating ? null : _updateAndRetry,
          ),
          const SizedBox(height: 8),
        ],
        // Not a file and not a site we know: maybe the video plays on the
        // page itself, so open it in the in-app browser to catch it there.
        if (Platform.isAndroid &&
            url.startsWith('http') &&
            (code == ErrorCode.notMedia || code == ErrorCode.siteFailed)) ...[
          OutlinedButton.icon(
            icon: const Icon(Icons.public_rounded),
            label: Text(l.browserOpenInShelf),
            onPressed: _openInBrowser,
          ),
          const SizedBox(height: 8),
        ],
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.ok),
        ),
      ],
    );
  }

  Future<void> _openInBrowser() async {
    final bridge = context.services.bridge;
    final nav = Navigator.of(context);
    if (bridge is AndroidBridge && bridge.overlay) {
      // Shared from another app: hand the page to the main app's browser.
      await bridge.openInShelfBrowser(url);
    } else {
      BrowserSession.instance.openRequest.value = url;
    }
    nav.pop();
  }
}

/// 1 / 2 / 4 / 8 segmented pill (FR-46, §3.5).
class PartsSelector extends StatelessWidget {
  const PartsSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final int value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final f = context.fmt;
    return SegmentedButton<int>(
      showSelectedIcon: false,
      segments: [
        for (final n in const [1, 2, 4, 8])
          ButtonSegment(value: n, label: Text(f.integer(n))),
      ],
      selected: {value},
      onSelectionChanged: onChanged == null ? null : (s) => onChanged!(s.first),
    );
  }
}

/// Validates the field value and opens the sheet (FR-1).
String? validateLink(BuildContext context, String value) {
  final url = extractFirstUrl(value.trim()) ?? '';
  if (url.isEmpty || !isHttpUrl(url)) return S.of(context).notALink;
  return null;
}

enum DuplicateChoice { open, replace, again }

/// "You already have this": open it, replace it, or keep both.
Future<DuplicateChoice?> askDuplicate(BuildContext context, Item dup) {
  final l = S.of(context);
  final c = context.colors;
  return showDialog<DuplicateChoice>(
    context: context,
    builder: (context) => AlertDialog(
      icon: Icon(Icons.library_add_check_rounded, color: c.warning),
      title: Text(l.dupTitle),
      content: Text(l.dupBody(dup.title)),
      actionsAlignment: MainAxisAlignment.center,
      actionsOverflowDirection: VerticalDirection.down,
      actionsOverflowButtonSpacing: 6,
      actions: [
        FilledButton.icon(
          icon: const Icon(Icons.play_arrow_rounded),
          onPressed: () => Navigator.of(context).pop(DuplicateChoice.open),
          label: Text(l.open),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.swap_horiz_rounded),
          onPressed: () => Navigator.of(context).pop(DuplicateChoice.replace),
          label: Text(l.dupReplace),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.copy_all_rounded),
          onPressed: () => Navigator.of(context).pop(DuplicateChoice.again),
          label: Text(l.dupKeepBoth),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
      ],
    ),
  );
}

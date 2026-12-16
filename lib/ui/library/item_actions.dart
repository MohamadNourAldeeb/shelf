import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../convert/convert_strings.dart';
import '../../core/text.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../platform/platform_bridge.dart';
import '../convert/convert_screen.dart';
import '../player/player_screen.dart';
import '../player/video_screen.dart';
import '../widgets/common.dart';
import 'playlist_sheets.dart';

/// Tap on a finished item: audio plays in the in-app player (background
/// playback), video opens in the device's default player (FR-40).
Future<void> playOrOpen(
  BuildContext context,
  Item item,
  List<Item> visible,
) async {
  final s = context.services;
  if (s.library.missing.contains(item.id)) {
    await showItemSheet(context, item, visible);
    return;
  }
  if (!item.kind.isMedia) {
    // Pictures and regular files open in whatever app the device has.
    await openExternally(context, item);
    return;
  }
  if (item.kind == MediaKind.audio) {
    await s.player.play(
      item,
      visible
          .where(
            (i) =>
                i.kind == MediaKind.audio && !s.library.missing.contains(i.id),
          )
          .toList(),
    );
    if (context.mounted && context.isCompact) openPlayer(context);
  } else {
    await openVideo(context, item);
  }
}

Future<void> openExternally(BuildContext context, Item item) async {
  final s = context.services;
  final ok = await s.bridge.openExternally(item.mediaRef!, item.mime ?? '');
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(S.of(context).noPlayer),
        action: s.bridge.isDesktop
            ? SnackBarAction(
                label: S.of(context).showInFolder,
                onPressed: () => s.bridge.showInFolder(item.mediaRef!),
              )
            : SnackBarAction(
                label: S.of(context).share,
                onPressed: () => s.bridge.share([
                  (ref: item.mediaRef!, mime: item.mime ?? ''),
                ]),
              ),
      ),
    );
  }
}

/// S5 item sheet (compact) — actions for a finished file.
Future<void> showItemSheet(
  BuildContext context,
  Item item,
  List<Item> visible,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: SingleChildScrollView(
        child: ItemDetails(item: item, visible: visible, inSheet: true),
      ),
    ),
  );
}

/// Shared by the sheet (compact) and the detail pane (expanded).
class ItemDetails extends StatelessWidget {
  const ItemDetails({
    super.key,
    required this.item,
    required this.visible,
    this.inSheet = false,
  });
  final Item item;
  final List<Item> visible;
  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final missing = s.library.missing.contains(item.id);
    void close() {
      if (inSheet) Navigator.of(context).pop();
    }

    Widget action(
      IconData icon,
      String label,
      VoidCallback onTap, {
      Color? color,
    }) => Expanded(
      child: Column(
        children: [
          Material(
            color: c.surface,
            shape: CircleBorder(side: BorderSide(color: c.divider)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox.square(
                dimension: 56,
                child: Icon(icon, color: color ?? c.textSoft),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: context.text.labelMedium!.copyWith(color: color),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );

    final duration = item.durationMs == null
        ? null
        : f.clock(Duration(milliseconds: item.durationMs!));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            MediaTile(
              kind: item.kind,
              host: item.host,
              coverId: item.id,
              size: 72,
              wide: item.kind == MediaKind.video,
              missing: missing,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: context.text.titleMedium,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      f.bytes(item.totalBytes),
                      ?(duration == null ? null : ltrIsolate(duration)),
                    ].join(' · '),
                    style: context.text.bodySmall!.copyWith(
                      color: missing ? c.error : null,
                    ),
                  ),
                  if (missing)
                    Text(
                      l.fileMissing,
                      style: context.text.bodySmall!.copyWith(color: c.error),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (!missing) ...[
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(l.play),
            onPressed: () {
              close();
              playOrOpen(context, item, visible);
            },
          ),
          if (item.kind == MediaKind.video) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.headphones_rounded),
              label: Text(l.playAsAudio),
              onPressed: () {
                close();
                s.player.play(item, [item]);
              },
            ),
          ],
          // «إضافة إلى قائمة» (0.5.8): the audio goes into one of «قوائمي».
          if (item.kind == MediaKind.audio) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.playlist_add_rounded),
              label: Text(l.libAddToPlaylist),
              onPressed: () {
                final host = Navigator.of(context).overlay!.context;
                close();
                showAddToPlaylist(host, [item]);
              },
            ),
          ],
          // «تحويل وقص» (0.4.6): MP3/M4A, or a part as video, MP3 or GIF.
          if (item.kind.isMedia) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.content_cut_rounded),
              label: Text(ConvertStrings.of(context).openAction),
              onPressed: () {
                close();
                openConvert(context, item);
              },
            ),
          ],
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.bridge.isDesktop)
                action(
                  Icons.folder_open_rounded,
                  l.showInFolder,
                  () => s.bridge.showInFolder(item.mediaRef!),
                )
              else
                action(
                  Icons.share_rounded,
                  l.share,
                  () => s.bridge.share([
                    (ref: item.mediaRef!, mime: item.mime ?? ''),
                  ]),
                ),
              action(
                Icons.open_in_new_rounded,
                l.openWith,
                () => openExternally(context, item),
              ),
              action(Icons.edit_rounded, l.rename, () async {
                close();
                await showRenameDialog(context, item);
              }),
              action(Icons.delete_rounded, l.delete, () async {
                close();
                await showDeleteDialog(context, [item]);
              }, color: c.error),
            ],
          ),
        ] else
          OutlinedButton.icon(
            icon: const Icon(Icons.delete_rounded),
            label: Text(l.remove),
            onPressed: () async {
              close();
              await s.library.delete([item], alsoFile: false);
              s.player.onItemRemoved(item.id!);
            },
          ),
        const SizedBox(height: 16),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: !inSheet,
            tilePadding: EdgeInsets.zero,
            title: Text(l.technicalDetails, style: context.text.titleSmall),
            children: [
              _kv(context, l.detailFormat, item.extension.toUpperCase()),
              _kv(context, l.detailSize, f.bytes(item.totalBytes)),
              _kv(
                context,
                l.detailDate,
                item.completedAt == null
                    ? ''
                    : '${item.completedAt!.toLocal()}'.split('.').first,
                ltr: true,
              ),
              _kv(context, l.detailLink, item.url, ltr: true, copy: true),
              if (item.isInsecure) _kv(context, 'HTTP', l.insecure),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kv(
    BuildContext context,
    String k,
    String v, {
    bool ltr = false,
    bool copy = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 110, child: Text(k, style: context.text.bodySmall)),
        Expanded(
          child: SelectableText(
            v,
            textDirection: ltr ? TextDirection.ltr : null,
            style: context.text.bodyMedium,
          ),
        ),
        if (copy)
          IconButton(
            tooltip: S.of(context).copy,
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: () => Clipboard.setData(ClipboardData(text: v)),
          ),
      ],
    ),
  );
}

/// S6 rename (FR-36): title field with a fixed extension suffix.
Future<void> showRenameDialog(BuildContext context, Item item) async {
  final s = context.services;
  final controller = TextEditingController(text: item.title);
  String? error;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final l = S.of(ctx);
        Future<void> save() async {
          final name = controller.text.trim();
          if (name.isEmpty) {
            setState(() => error = l.nameEmpty);
            return;
          }
          try {
            await s.library.rename(item, name);
            if (ctx.mounted) Navigator.of(ctx).pop();
          } on NameTakenException catch (_) {
            setState(() => error = l.nameExists);
          } catch (_) {
            setState(() => error = l.renameFailed);
          }
        }

        return AlertDialog(
          title: Text(l.renameTitle),
          content: TextField(
            controller: controller,
            autofocus: true,
            onSubmitted: (_) => save(),
            decoration: InputDecoration(
              errorText: error,
              suffixText: '.${item.extension}',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l.cancel),
            ),
            FilledButton(onPressed: save, child: Text(l.save)),
          ],
        );
      },
    ),
  );
}

/// S7 delete (FR-37) with "Also delete the file", checked by default.
Future<void> showDeleteDialog(BuildContext context, List<Item> items) async {
  final s = context.services;
  var alsoFile = true;
  final name = items.length == 1
      ? isolate(items.single.title)
      : context.fmt.integer(items.length);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final l = S.of(ctx);
        return AlertDialog(
          title: Text(l.deleteTitle(name)),
          content: CheckboxListTile(
            value: alsoFile,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l.deleteAlsoFile),
            onChanged: (v) => setState(() => alsoFile = v ?? true),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ctx.colors.error,
                foregroundColor: ctx.colors.isDark
                    ? Colors.black
                    : Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.delete),
            ),
          ],
        );
      },
    ),
  );
  if (confirmed != true) return;
  try {
    await s.library.delete(items, alsoFile: alsoFile);
    for (final i in items) {
      s.player.onItemRemoved(i.id!);
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(S.of(context).deleteFailed)));
    }
  }
}

const sheetGap = Tok.s16;

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/text.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/playlists.dart';
import '../../player/player_controller.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';

/// Pieces shared by the Library v2 pages (0.5.8, design: brand/screens/
/// library-v2). Colours come from the theme's avatar tints so dark and
/// light both work: 0 green, 1 blue, 2 amber, 3 violet, 4 teal, 5 coral.
enum LibTint { green, blue, amber, violet, teal, coral }

extension LibTintColor on BuildContext {
  Color tint(LibTint t) => colors.avatars[t.index % colors.avatars.length];
}

/// Whether [item] is what the player has now.
bool isCurrent(BuildContext context, Item item) =>
    PlayerController.sameItem(context.services.player.current, item);

/// A finished item that was started and not finished: «تابع».
bool inProgress(Item i) =>
    i.positionMs > 5000 &&
    (i.durationMs == null || i.positionMs < i.durationMs! - 5000);

double progressOf(Item i) => i.durationMs == null || i.durationMs == 0
    ? 0
    : (i.positionMs / i.durationMs!).clamp(0.0, 1.0);

/// Title row of a section: optional tinted icon, title, count, link.
class LibSection extends StatelessWidget {
  const LibSection({
    super.key,
    required this.title,
    this.icon,
    this.tint = LibTint.green,
    this.count,
    this.action,
    this.onAction,
  });
  final String title;
  final IconData? icon;
  final LibTint tint;
  final String? count;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.tint(tint);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: t.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 16, color: t),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleSmall!.copyWith(
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 8),
            Text(count!, style: context.text.bodySmall),
          ],
          const Spacer(),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: c.primaryStrong,
                minimumSize: const Size(44, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(action!),
                  const Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A section tile on the Library home: tinted gradient, icon, two lines,
/// and a faint big icon in the corner.
class KindTile extends StatelessWidget {
  const KindTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tint,
    required this.onTap,
  });
  final String title, subtitle;
  final IconData icon;
  final LibTint tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.tint(tint);
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      semanticLabel: title,
      child: Container(
        constraints: const BoxConstraints(minHeight: 100),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: t.withValues(alpha: 0.22)),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              Color.alphaBlend(
                t.withValues(alpha: c.isDark ? 0.20 : 0.16),
                c.surface,
              ),
              Color.alphaBlend(
                t.withValues(alpha: c.isDark ? 0.04 : 0.05),
                c.surface,
              ),
            ],
          ),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -14,
              bottom: -18,
              child: Icon(icon, size: 80, color: t.withValues(alpha: 0.10)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: t.withValues(alpha: c.isDark ? 0.16 : 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 19, color: t),
                  ),
                  const SizedBox(height: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall!.copyWith(
                          color: c.textMuted,
                        ),
                      ),
                    ],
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

/// A big tinted card at the top of a page, with its main buttons.
class LibHero extends StatelessWidget {
  const LibHero({
    super.key,
    required this.tint,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.extra,
    required this.buttons,
  });
  final LibTint tint;
  final Widget leading;
  final String title, subtitle;
  final Widget? extra;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.tint(tint);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Tok.rCard),
        border: Border.all(color: t.withValues(alpha: 0.22)),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            Color.alphaBlend(
              t.withValues(alpha: c.isDark ? 0.16 : 0.14),
              c.surface,
            ),
            c.surface,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: context.text.bodySmall!.copyWith(
                        color: c.textMuted,
                      ),
                    ),
                    ?extra,
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                buttons[i],
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// «تشغيل الكل» and «عشوائي», the app's filled and outlined pills.
Widget playAllButton(String label, VoidCallback? onTap) => Expanded(
  child: FilledButton.icon(
    onPressed: onTap,
    icon: const Icon(Icons.play_arrow_rounded),
    label: Text(label),
    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
  ),
);

Widget shuffleButton(String label, VoidCallback? onTap) => Expanded(
  child: OutlinedButton.icon(
    onPressed: onTap,
    icon: const Icon(Icons.shuffle_rounded),
    label: Text(label),
    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
  ),
);

/// Round tinted icon button (the + on a playlist).
class TintIconButton extends StatelessWidget {
  const TintIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: c.primaryTint,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 48,
            child: Icon(icon, color: c.primaryStrong),
          ),
        ),
      ),
    );
  }
}

/// Filter chips, the Library's style (check when picked).
class LibChips<T> extends StatelessWidget {
  const LibChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
  });
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (v, label) in options)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Pressable(
                onTap: () => onSelect(v),
                semanticLabel: label,
                child: AnimatedContainer(
                  duration: context.motion(Tok.short),
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: v == selected ? c.primaryTint : c.raised,
                    borderRadius: BorderRadius.circular(999),
                    border: c.isDark ? null : Border.all(color: c.divider),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (v == selected)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: c.primaryStrong,
                          ),
                        ),
                      Text(
                        label,
                        style: context.text.labelMedium!.copyWith(
                          color: v == selected ? c.primaryStrong : c.textSoft,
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
  }
}

/// A square or wide picture of an item: its cover, else a tinted tile.
class ItemArt extends StatelessWidget {
  const ItemArt({
    super.key,
    required this.item,
    required this.width,
    required this.height,
    this.radius = 14,
    this.iconSize,
  });
  final Item item;
  final double width, height, radius;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = c.avatarFor(item.artist ?? item.host + item.title);
    final fallback = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: t.withValues(alpha: 0.22)),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            t.withValues(alpha: c.isDark ? 0.30 : 0.26),
            t.withValues(alpha: c.isDark ? 0.07 : 0.08),
          ],
        ),
      ),
      child: Icon(
        kindIcon(item.kind),
        size: iconSize ?? height * 0.42,
        color: t,
      ),
    );
    return SizedBox(
      width: width,
      height: height,
      child: ItemPicture(
        item: item,
        width: width,
        height: height,
        radius: radius,
        fallback: fallback,
      ),
    );
  }
}

/// The small dark badge on a picture (duration, «متبقٍ ٨ د»).
class PicBadge extends StatelessWidget {
  const PicBadge(this.text, {super.key, this.ltr = false});
  final String text;
  final bool ltr;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: const Color(0xFF080908).withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Text(
      text,
      textDirection: ltr ? TextDirection.ltr : null,
      style: context.text.labelSmall!.copyWith(color: Colors.white),
    ),
  );
}

/// The thin green resume line along a picture's bottom edge.
class ResumeLine extends StatelessWidget {
  const ResumeLine(this.value, {super.key, this.height = 3});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(color: Colors.white.withValues(alpha: 0.22)),
        ),
        FractionallySizedBox(
          widthFactor: value,
          alignment: AlignmentDirectional.centerStart,
          child: ColoredBox(color: context.colors.progress),
        ),
      ],
    ),
  );
}

/// A 16:9 video picture with duration, play button and resume line.
class VideoArt extends StatelessWidget {
  const VideoArt({
    super.key,
    required this.item,
    required this.width,
    this.radius = 18,
    this.badge,
    this.bigPlay = false,
  });
  final Item item;
  final double width, radius;
  final String? badge;
  final bool bigPlay;

  @override
  Widget build(BuildContext context) {
    final h = width * 9 / 16;
    final p = progressOf(item);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: h,
        child: Stack(
          children: [
            ItemArt(item: item, width: width, height: h, radius: 0),
            if (bigPlay)
              Center(
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF080908).withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white38),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                  ),
                ),
              ),
            if (badge != null)
              PositionedDirectional(end: 8, bottom: 9, child: PicBadge(badge!)),
            if (p > 0)
              Positioned(left: 0, right: 0, bottom: 0, child: ResumeLine(p)),
          ],
        ),
      ),
    );
  }
}

/// One song or clip row: picture, two lines, resume line, eq or ⋮.
class TrackRow extends StatelessWidget {
  const TrackRow({
    super.key,
    required this.item,
    required this.subtitle,
    required this.onTap,
    this.onMore,
    this.onLongPress,
    this.selected = false,
    this.missing = false,
    this.handle,
    this.query = '',
    this.moreLabel,
  });
  final Item item;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final VoidCallback? onLongPress;
  final bool selected, missing;
  final Widget? handle;
  final String query;
  final String? moreLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.services;
    return ListenableBuilder(
      listenable: s.player,
      builder: (context, _) {
        final playing = isCurrent(context, item);
        final p = item.id != null && inProgress(item) ? progressOf(item) : 0.0;
        final titleStyle = context.text.bodyLarge!.copyWith(
          fontWeight: FontWeight.w600,
          color: playing ? c.primaryStrong : c.textPrimary,
        );
        final match = query.isEmpty
            ? null
            : findNormalizedMatch(item.title, query);
        final title = match == null
            ? Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: titleStyle,
              )
            : Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: item.title.substring(0, match.$1)),
                    TextSpan(
                      text: item.title.substring(match.$1, match.$2),
                      style: TextStyle(color: c.primaryStrong),
                    ),
                    TextSpan(text: item.title.substring(match.$2)),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: titleStyle,
              );
        return Opacity(
          opacity: missing ? 0.6 : 1,
          child: Material(
            color: playing || selected ? c.primaryTint : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: selected
                  ? BorderSide(color: c.primaryStrong, width: 2)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              onSecondaryTap: onMore,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(8, 7, 0, 7),
                child: Row(
                  children: [
                    if (handle != null) ...[handle!, const SizedBox(width: 4)],
                    Stack(
                      children: [
                        ItemArt(
                          item: item,
                          width: item.kind == MediaKind.video ? 86 : 50,
                          height: 50,
                          radius: 13,
                        ),
                        if (selected)
                          PositionedDirectional(
                            top: 3,
                            end: 3,
                            child: Icon(
                              Icons.check_circle_rounded,
                              color: c.primaryStrong,
                              size: 18,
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
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall!.copyWith(
                              color: missing ? c.error : c.textMuted,
                            ),
                          ),
                          if (p > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: SizedBox(
                                width: 120,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: p,
                                    minHeight: 3,
                                    color: c.progress,
                                    backgroundColor: c.progressTrack,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (playing)
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: EqBars(
                            playing: s.player.player.playing,
                            color: c.primaryStrong,
                            height: 16,
                          ),
                        ),
                      )
                    else if (onMore != null)
                      IconButton(
                        tooltip: moreLabel,
                        icon: Icon(Icons.more_vert_rounded, color: c.textMuted),
                        onPressed: onMore,
                      )
                    else
                      const SizedBox(width: 12),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 2×2 mosaic of a playlist's first covers.
class PlaylistArt extends StatelessWidget {
  const PlaylistArt({
    super.key,
    required this.covers,
    required this.size,
    this.radius = 20,
  });
  final List<({int? itemId, String title})> covers;
  final double size, radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget cell(int i) {
      if (i >= covers.length) {
        return ColoredBox(color: c.raised);
      }
      final cv = covers[i];
      final t = c.avatarFor(cv.title);
      final tile = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              t.withValues(alpha: c.isDark ? 0.40 : 0.30),
              t.withValues(alpha: c.isDark ? 0.10 : 0.10),
            ],
          ),
        ),
        child: Center(
          child: Icon(Icons.music_note_rounded, size: size * 0.18, color: t),
        ),
      );
      if (cv.itemId == null) return tile;
      return CoverImage(id: cv.itemId!, radius: 0, fallback: tile);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: c.divider,
        child: covers.isEmpty
            ? Center(
                child: Icon(
                  Icons.queue_music_rounded,
                  size: size * 0.36,
                  color: c.textMuted,
                ),
              )
            : GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                children: [for (var i = 0; i < 4; i++) cell(i)],
              ),
      ),
    );
  }
}

/// The playlist card on the Library home.
class PlaylistCard extends StatelessWidget {
  const PlaylistCard({
    super.key,
    required this.playlist,
    required this.subtitle,
    required this.onTap,
  });
  final Playlist playlist;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: playlist.name,
    child: SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlaylistArt(covers: playlist.covers, size: 120),
          const SizedBox(height: 6),
          Text(
            playlist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodyMedium!.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall,
          ),
        ],
      ),
    ),
  );
}

/// «+ قائمة جديدة», dashed.
class NewPlaylistCard extends StatelessWidget {
  const NewPlaylistCard({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: DashedBorder(
        color: c.isDark ? const Color(0xFF3A403D) : c.fieldBorder,
        radius: 20,
        child: SizedBox(
          width: 120,
          height: 164,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.primaryTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.add_rounded, color: c.primaryStrong),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: context.text.labelLarge!.copyWith(
                  color: c.primaryStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dashed full-width button («إضافة أغانٍ…»).
class DashedAction extends StatelessWidget {
  const DashedAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      semanticLabel: label,
      child: DashedBorder(
        color: c.isDark ? const Color(0xFF3A403D) : c.fieldBorder,
        radius: 18,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: c.primaryStrong),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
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
    );
  }
}

/// Shuffled copy, the first one played first.
List<Item> shuffled(List<Item> list) => [...list]..shuffle();

/// Plays [list] from [start] in the audio player.
Future<void> playList(
  BuildContext context,
  List<Item> list, {
  Item? start,
}) async {
  if (list.isEmpty) return;
  final s = context.services;
  await s.player.play(start ?? list.first, list);
}

/// A short isolate for a duration or time.
String clockOf(BuildContext context, int? ms) =>
    ms == null ? '' : ltrIsolate(context.fmt.clock(Duration(milliseconds: ms)));

/// The Library's fixed header (kept from 0.5.7): optional back, title and
/// a line under it, round buttons at the end.
class LibHeader extends StatelessWidget {
  const LibHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.backLabel,
    this.actions = const [],
  });
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String? backLabel;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 76,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(
              tooltip: backLabel,
              icon: const BackButtonIcon(),
              onPressed: onBack,
            ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.headlineSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 28 / 22,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall,
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    ),
  );
}

/// Bottom space so the end of a list clears the bottom bar.
EdgeInsets libListPadding(BuildContext context, {double top = 0}) =>
    EdgeInsets.fromLTRB(16, top, 16, 24 + MediaQuery.paddingOf(context).bottom);

/// «٢٤ مقطعًا · ٣ س ١٢ د» style line.
String countAndTime(BuildContext context, String count, int ms) =>
    ms <= 0 ? count : '$count · ${context.fmt.eta(Duration(milliseconds: ms))}';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../engine/schedule.dart';
import '../../l10n/app_localizations.dart';
import '../schedule/schedule_text.dart';
import '../settings/schedule_settings.dart';
import '../widgets/common.dart';

/// Home «مجدولة (n)» (design ScheduleHome): a summary card, one row per
/// waiting item with «ابدأ الآن», and the amber banner when the daily data
/// cap stopped downloads.
class ScheduledSection extends StatelessWidget {
  const ScheduledSection({super.key, required this.title});

  /// Builds the section title row (Home's own style).
  final Widget Function(String title, int count, Widget action) title;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final engine = s.engine;
    final items = engine.scheduled;
    final cap = engine.capReached && engine.queue.isNotEmpty;
    if (items.isEmpty && !cap) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (items.isNotEmpty) ...[
          title(
            l.sectionScheduled,
            items.length,
            TextButton(
              style: TextButton.styleFrom(textStyle: context.text.labelMedium),
              onPressed: () => openScheduleSettings(context),
              child: Text(l.scheduleSettings),
            ),
          ),
          _Summary(items: items),
          for (final i in items) ...[
            const SizedBox(height: 10),
            _ScheduledRow(key: ValueKey('sch${i.id}'), item: i),
          ],
        ],
        if (cap) ...[const SizedBox(height: 12), const CapBanner()],
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.items});
  final List<Item> items;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final night = items
        .where((i) => scheduleOrigin(i.schedule) == scheduleNight)
        .toList();
    final charger = items
        .where((i) => scheduleOrigin(i.schedule) == scheduleCharge)
        .toList();
    final timed =
        [
          for (final i in items)
            if (scheduledTime(i.schedule) != null) i,
        ]..sort(
          (a, b) =>
              scheduledTime(a.schedule)!.compareTo(scheduledTime(b.schedule)!),
        );
    final String head;
    final IconData icon;
    final List<Item> group;
    if (night.isNotEmpty) {
      head = l.schedStartsTonight(tonightClock(context));
      icon = Icons.bedtime_outlined;
      group = night;
    } else if (timed.isNotEmpty) {
      head = l.schedStartsAt(scheduleText(context, timed.first.schedule!));
      icon = Icons.calendar_today_outlined;
      group = items;
    } else {
      head = l.schedStartsCharger;
      icon = Icons.power_outlined;
      group = charger;
    }
    final known = group.where((i) => i.totalBytes != null);
    final size = known.fold(0, (t, i) => t + i.totalBytes!);
    final line = [
      l.filesCount(group.length, f.integer(group.length)),
      if (size > 0) f.bytes(size),
      if (night.isNotEmpty && s.settings.schedCharging) l.onlyWhileCharging,
      if (s.settings.schedWifi) l.onlyWifi,
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [c.primaryTint, c.surface],
          begin: AlignmentDirectional.centerEnd,
          end: AlignmentDirectional.centerStart,
        ),
        borderRadius: BorderRadius.circular(Tok.rCard),
        border: Border.all(color: c.primaryStrong.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: c.primaryStrong),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  head,
                  style: context.text.titleMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(line, style: context.text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduledRow extends StatelessWidget {
  const _ScheduledRow({super.key, required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final hold = s.engine.holdOf(item);
    final origin = scheduleOrigin(item.schedule);
    final (IconData icon, Color color, String text) = switch (hold) {
      HoldReason.charger => (Icons.power_outlined, c.warning, l.holdCharger),
      HoldReason.wifi => (Icons.wifi_rounded, c.warning, l.holdWifi),
      HoldReason.night => (
        Icons.bedtime_outlined,
        c.primaryStrong,
        tonightText(context),
      ),
      _ when origin == scheduleCharge => (
        Icons.power_outlined,
        c.warning,
        l.holdCharger,
      ),
      _ => (
        Icons.calendar_today_outlined,
        c.info,
        scheduleText(context, item.schedule!),
      ),
    };
    final meta = [
      if (item.formatId != null &&
          RegExp(r'height<=(\d+)').hasMatch(item.formatId!))
        '${RegExp(r'height<=(\d+)').firstMatch(item.formatId!)!.group(1)}p'
      else
        item.extension.toUpperCase(),
      if (item.totalBytes != null) f.bytes(item.totalBytes),
    ].join(' · ');
    return ShelfCard(
      radius: Tok.rCard,
      border: Border.all(color: c.divider),
      child: Row(
        children: [
          ItemPicture(
            item: item,
            width: 96,
            height: 60,
            radius: 14,
            fallback: Container(
              width: 96,
              height: 60,
              decoration: BoxDecoration(
                color: c.raised,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(kindIcon(item.kind), color: c.textMuted),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodyMedium!.copyWith(color: color),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(f.digits(meta), style: context.text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () => s.engine.startNow(item.id!),
            child: Text(l.startNow),
          ),
        ],
      ),
    );
  }
}

/// «بلغت حد اليوم» (design ScheduleHome): downloads stopped for today.
class CapBanner extends StatelessWidget {
  const CapBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(Tok.rCard),
        border: Border.all(color: c.warning.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Icon(Icons.bar_chart_rounded, color: c.warning, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.capBannerTitle(f.bytes(s.settings.capBytes)),
                  style: context.text.titleSmall!.copyWith(
                    color: c.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l.capBannerBody(clockText(context, 0)),
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: s.engine.overrideCap,
            child: Text(l.capOverride),
          ),
        ],
      ),
    );
  }
}

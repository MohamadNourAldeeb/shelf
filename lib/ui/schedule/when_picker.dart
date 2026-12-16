import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/settings.dart';
import '../../engine/schedule.dart';
import '../../l10n/app_localizations.dart';
import 'choice_widgets.dart';
import 'schedule_text.dart';

enum WhenChoice { now, tonight, charger, at }

/// «متى تريد تنزيله؟» (design ScheduleWhen): now, tonight, when the
/// charger is connected, or a day and time. [onDone] gets the schedule
/// (null = now) and its label for the confirmation.
class WhenPicker extends StatefulWidget {
  const WhenPicker({
    super.key,
    required this.header,
    required this.onDone,
    this.initial = WhenChoice.tonight,
  });

  /// The item (or list) being scheduled, shown above the question.
  final Widget header;
  final void Function(String? schedule, String label) onDone;
  final WhenChoice initial;

  @override
  State<WhenPicker> createState() => _WhenPickerState();
}

class _WhenPickerState extends State<WhenPicker> {
  late WhenChoice choice = widget.initial;
  int day = 1; // 0 today, 1 tomorrow, 2 the day after
  int minute = 3 * 60 + 30;
  String? error;

  DateTime get _at {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + day, minute ~/ 60, minute % 60);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (t != null) setState(() => minute = t.hour * 60 + t.minute);
  }

  void _confirm() {
    final l = S.of(context);
    final st = context.services.settings;
    switch (choice) {
      case WhenChoice.now:
        widget.onDone(null, l.whenNow);
      case WhenChoice.tonight:
        widget.onDone(
          tonightSchedule(st, DateTime.now()),
          tonightText(context),
        );
      case WhenChoice.charger:
        widget.onDone(scheduleCharge, l.whenCharger);
      case WhenChoice.at:
        if (!_at.isAfter(DateTime.now())) {
          setState(() => error = l.timePassed);
          return;
        }
        // An exact start needs Android's "alarms" permission: asked once;
        // without it the start may be a few minutes late (spec).
        if (!st.exactAlarmAsked) {
          st.exactAlarmAsked = true;
          final bridge = context.services.bridge;
          unawaited(() async {
            if (!await bridge.canScheduleExact()) {
              await bridge.requestExactAlarm();
            }
          }());
        }
        widget.onDone(scheduleAt(_at), dayTimeText(context, _at));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    final st = context.services.settings;
    final tonightBody = [
      l.whenStarts(
        clockText(
          context,
          st.deferMode == DeferMode.night ? st.nightFrom : st.deferAt,
        ),
      ),
      if (st.schedCharging) l.whileCharging,
    ].join(' · ');
    final pm = minute >= 12 * 60;
    final label = switch (choice) {
      WhenChoice.now => l.downloadNow,
      WhenChoice.tonight => l.scheduleConfirm(tonightText(context)),
      WhenChoice.charger => l.scheduleConfirm(l.whenCharger),
      WhenChoice.at => l.scheduleConfirm(dayTimeText(context, _at)),
    };
    return Column(
      key: const ValueKey('when'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.header,
        const SizedBox(height: 16),
        Text(
          l.whenTitle,
          style: context.text.titleLarge!.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChoiceCard(
              icon: Icons.bolt_rounded,
              title: l.whenNow,
              subtitle: l.whenNowBody,
              selected: choice == WhenChoice.now,
              onTap: () => setState(() => choice = WhenChoice.now),
            ),
            const SizedBox(height: 10),
            ChoiceCard(
              icon: Icons.bedtime_outlined,
              title: l.whenTonight,
              subtitle: tonightBody,
              selected: choice == WhenChoice.tonight,
              onTap: () => setState(() => choice = WhenChoice.tonight),
            ),
            const SizedBox(height: 10),
            ChoiceCard(
              icon: Icons.power_outlined,
              title: l.whenCharger,
              subtitle: l.whenChargerBody,
              selected: choice == WhenChoice.charger,
              onTap: () => setState(() => choice = WhenChoice.charger),
            ),
            const SizedBox(height: 10),
            ChoiceCard(
              icon: Icons.calendar_today_outlined,
              title: l.whenAt,
              subtitle: l.whenAtBody,
              selected: choice == WhenChoice.at,
              onTap: () => setState(() {
                choice = WhenChoice.at;
                error = null;
              }),
              expanded: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PillRow<int>(
                    options: [
                      (0, l.dayToday),
                      (1, l.dayTomorrow),
                      (2, l.dayAfter),
                    ],
                    value: day,
                    onChanged: (v) => setState(() {
                      day = v;
                      error = null;
                    }),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ValueBox(
                          label: l.timeLabel,
                          value: clockText(
                            context,
                            minute,
                          ).replaceAll(RegExp(r' \S+$'), ''),
                          onTap: _pickTime,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ValueBox(
                          label: l.periodLabel,
                          value: pm ? l.periodPm : l.periodAm,
                          onTap: () => setState(() {
                            minute = (minute + 12 * 60) % (24 * 60);
                            error = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      style: context.text.bodySmall!.copyWith(color: c.error),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 56,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Tok.rRow + 8),
              ),
            ),
            onPressed: _confirm,
            icon: Icon(
              choice == WhenChoice.now
                  ? Icons.download_rounded
                  : Icons.calendar_today_outlined,
            ),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/text.dart';
import '../../data/settings.dart';
import '../../engine/schedule.dart';
import '../../l10n/app_localizations.dart';

/// "1:00 AM" / «١:٠٠ ص» for a minute of the day.
String clockText(BuildContext context, int minuteOfDay) {
  final l = S.of(context);
  final h24 = (minuteOfDay ~/ 60) % 24;
  final m = minuteOfDay % 60;
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  final text = context.fmt.digits('$h12:${m.toString().padLeft(2, '0')}');
  return '${ltrIsolate(text)} ${h24 < 12 ? l.amShort : l.pmShort}';
}

String timeText(BuildContext context, DateTime t) =>
    clockText(context, t.hour * 60 + t.minute);

/// «اليوم ٣:٣٠ م», «غدًا ٣:٣٠ ص», «بعد غد …», else the date.
String dayTimeText(BuildContext context, DateTime t) {
  final l = S.of(context);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = day.difference(today).inDays;
  final time = timeText(context, t);
  return switch (diff) {
    0 => l.todayAt(time),
    1 => l.tomorrowAt(time),
    2 => l.dayAfterAt(time),
    _ => '${context.fmt.digits('${t.day}/${t.month}')} · $time',
  };
}

/// The time "tonight" starts, by the settings: «١:٠٠ ص».
String tonightClock(BuildContext context) {
  final st = context.services.settings;
  return clockText(
    context,
    st.deferMode == DeferMode.night ? st.nightFrom : st.deferAt,
  );
}

/// «الليلة ١:٠٠ ص».
String tonightText(BuildContext context) =>
    S.of(context).tonightAt(tonightClock(context));

/// A schedule as the person reads it: «الليلة ١:٠٠ ص», «عند وصل الشاحن»,
/// «غدًا ٣:٣٠ ص».
String scheduleText(BuildContext context, String schedule) {
  final l = S.of(context);
  final origin = scheduleOrigin(schedule);
  if (origin == scheduleNight) return tonightText(context);
  if (origin == scheduleCharge) return l.whenCharger;
  final at = scheduledTime(schedule);
  return at == null ? l.whenTonight : dayTimeText(context, at);
}

/// Scheduled downloads (0.5, design "Schedule"): when a deferred download
/// may start, and what keeps it waiting. Pure functions, so they are easy to
/// test; the engine calls them on every check.
///
/// An item's `schedule` is one of:
/// - `night`: start inside the night window (Settings › Download schedule);
/// - `charge`: start when the charger is connected;
/// - `at:<epoch ms>`: start at that time;
/// - `go:<night|charge|at>`: its time came; only the conditions apply now.
///
/// Conditions: night downloads wait for the charger when "while charging
/// only" is on; charger downloads always need it; "Wi-Fi only" applies to
/// every scheduled download. When a condition stops holding, a running
/// scheduled download goes back to waiting (it resumes from where it was).
library;

import '../data/models.dart';
import '../data/settings.dart';

const scheduleNight = 'night';
const scheduleCharge = 'charge';

String scheduleAt(DateTime t) => 'at:${t.millisecondsSinceEpoch}';

/// The start time of an `at:` schedule.
DateTime? scheduledTime(String? schedule) {
  if (schedule == null || !schedule.startsWith('at:')) return null;
  final ms = int.tryParse(schedule.substring(3));
  return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
}

/// `night`, `charge` or `at`, fired or not.
String? scheduleOrigin(String? schedule) {
  if (schedule == null) return null;
  final s = schedule.startsWith('go:') ? schedule.substring(3) : schedule;
  return s.startsWith('at') ? 'at' : s;
}

bool scheduleFired(String? schedule) =>
    schedule != null && schedule.startsWith('go:');

/// What the scheduling rules need from settings, the clock and the device.
class ScheduleContext {
  const ScheduleContext({
    required this.now,
    required this.charging,
    required this.metered,
    required this.nightFrom,
    required this.nightTo,
    required this.chargingOnly,
    required this.wifiOnly,
  });

  factory ScheduleContext.of(
    Settings s, {
    required DateTime now,
    required bool charging,
    required bool metered,
  }) => ScheduleContext(
    now: now,
    charging: charging,
    metered: metered,
    nightFrom: s.nightFrom,
    nightTo: s.nightTo,
    chargingOnly: s.schedCharging,
    wifiOnly: s.schedWifi,
  );

  final DateTime now;
  final bool charging;
  final bool metered;
  final int nightFrom;
  final int nightTo;
  final bool chargingOnly;
  final bool wifiOnly;

  bool get inNight => inWindow(now.hour * 60 + now.minute, nightFrom, nightTo);
}

/// [from] ≤ minute < [to], across midnight when from > to.
bool inWindow(int minute, int from, int to) {
  if (from == to) return true;
  return from < to
      ? minute >= from && minute < to
      : minute >= from || minute < to;
}

/// The next time of day [minuteOfDay] after [now] (today or tomorrow).
DateTime nextTimeOfDay(DateTime now, int minuteOfDay) {
  var t = DateTime(
    now.year,
    now.month,
    now.day,
    minuteOfDay ~/ 60,
    minuteOfDay % 60,
  );
  if (!t.isAfter(now)) {
    t = DateTime(t.year, t.month, t.day + 1, t.hour, t.minute);
  }
  return t;
}

/// "Tonight" in the add sheet: inside the night window, or at the set time
/// when Settings says "at a set time".
String tonightSchedule(Settings s, DateTime now) =>
    s.deferMode == DeferMode.night
    ? scheduleNight
    : scheduleAt(nextTimeOfDay(now, s.deferAt));

/// When a `night` schedule starts: now if inside the window, else the next
/// window start.
DateTime nightStart(ScheduleContext c) =>
    c.inNight ? c.now : nextTimeOfDay(c.now, c.nightFrom);

/// Has the schedule's time come?
bool triggerReached(String schedule, ScheduleContext c) {
  if (scheduleFired(schedule)) return true;
  if (schedule == scheduleNight) return c.inNight;
  if (schedule == scheduleCharge) return c.charging;
  final at = scheduledTime(schedule);
  return at == null || !c.now.isBefore(at);
}

/// May a fired scheduled download run now?
bool conditionsHold(String schedule, ScheduleContext c) {
  final origin = scheduleOrigin(schedule);
  if (c.wifiOnly && c.metered) return false;
  if (origin == scheduleCharge && !c.charging) return false;
  if (origin == scheduleNight && c.chargingOnly && !c.charging) return false;
  return true;
}

/// Why a scheduled item is not running yet, for its row on Home.
enum HoldReason { time, night, charger, wifi }

HoldReason? holdReason(Item item, ScheduleContext c) {
  final s = item.schedule;
  if (s == null) return null;
  if (!triggerReached(s, c)) {
    return switch (scheduleOrigin(s)) {
      scheduleNight => HoldReason.night,
      scheduleCharge => HoldReason.charger,
      _ => HoldReason.time,
    };
  }
  if (c.wifiOnly && c.metered) return HoldReason.wifi;
  if (!conditionsHold(s, c)) return HoldReason.charger;
  return null;
}

/// What the device must do to wake Shelf for the scheduled items: the
/// earliest time to look again, and whether one waits for the charger or
/// for Wi-Fi.
({DateTime? at, bool charging, bool unmetered}) nextWake(
  Iterable<Item> items,
  ScheduleContext c, {
  DateTime? capResetAt,
}) {
  DateTime? at = capResetAt;
  var charging = false;
  var unmetered = false;
  void earliest(DateTime t) {
    if (at == null || t.isBefore(at!)) at = t;
  }

  for (final i in items) {
    final s = i.schedule;
    if (s == null) continue;
    if (!triggerReached(s, c)) {
      final origin = scheduleOrigin(s);
      if (origin == scheduleNight) earliest(nightStart(c));
      if (origin == scheduleCharge) charging = true;
      final t = scheduledTime(s);
      if (t != null) earliest(t);
      continue;
    }
    if (c.wifiOnly && c.metered) unmetered = true;
    if (!conditionsHold(s, c)) charging = true;
  }
  return (at: at, charging: charging, unmetered: unmetered);
}

/// yyyy-mm-dd of [t], for the daily data cap.
String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// yyyy-mm of [t], for "saved this month".
String monthKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}';

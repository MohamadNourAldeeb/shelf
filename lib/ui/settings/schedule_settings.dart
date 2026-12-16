import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/settings.dart';
import '../../l10n/app_localizations.dart';
import '../schedule/choice_widgets.dart';
import '../schedule/schedule_text.dart';

Future<void> openScheduleSettings(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const ScheduleSettingsPage()));

/// Settings › جدولة التنزيل (design Schedule): when deferred downloads
/// start, the conditions, and the daily data cap.
class ScheduleSettingsPage extends StatefulWidget {
  const ScheduleSettingsPage({super.key});

  @override
  State<ScheduleSettingsPage> createState() => _ScheduleSettingsPageState();
}

class _ScheduleSettingsPageState extends State<ScheduleSettingsPage> {
  bool? _exact;

  @override
  void initState() {
    super.initState();
    _checkExact();
  }

  Future<void> _checkExact() async {
    final ok = await context.services.bridge.canScheduleExact();
    if (mounted) setState(() => _exact = ok);
  }

  Future<void> _pick(int minute, ValueChanged<int> save) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (t != null) save(t.hour * 60 + t.minute);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([s.settings, s.engine]),
          builder: (context, _) {
            final st = s.settings;
            final used = s.engine.usageToday;
            final cap = st.capBytes;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    PageHeader(title: l.schedTitle, subtitle: l.schedSubtitle),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PanelCard(
                            title: l.schedWhenTitle,
                            children: [
                              ChoiceCard(
                                icon: Icons.bedtime_outlined,
                                title: l.schedNight,
                                subtitle: l.schedNightBody,
                                selected: st.deferMode == DeferMode.night,
                                onTap: () => st.deferMode = DeferMode.night,
                                expanded: Row(
                                  children: [
                                    Expanded(
                                      child: ValueBox(
                                        label: l.fromLabel,
                                        value: clockText(context, st.nightFrom),
                                        onTap: () => _pick(
                                          st.nightFrom,
                                          (v) => st.nightFrom = v,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ValueBox(
                                        label: l.toLabel,
                                        value: clockText(context, st.nightTo),
                                        onTap: () => _pick(
                                          st.nightTo,
                                          (v) => st.nightTo = v,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              ChoiceCard(
                                icon: Icons.calendar_today_outlined,
                                title: l.whenAt,
                                subtitle: l.schedAtBody,
                                selected: st.deferMode == DeferMode.time,
                                onTap: () => st.deferMode = DeferMode.time,
                                expanded: ValueBox(
                                  label: l.timeLabel,
                                  value: clockText(context, st.deferAt),
                                  onTap: () =>
                                      _pick(st.deferAt, (v) => st.deferAt = v),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          PanelCard(
                            title: l.schedConditions,
                            children: [
                              SwitchRow(
                                icon: Icons.power_outlined,
                                title: l.schedChargingTitle,
                                subtitle: l.schedChargingBody,
                                value: st.schedCharging,
                                onChanged: (v) => st.schedCharging = v,
                              ),
                              Divider(height: 1, color: c.divider),
                              SwitchRow(
                                icon: Icons.wifi_rounded,
                                tint: c.textSoft,
                                title: l.schedWifiTitle,
                                subtitle: l.schedWifiBody,
                                value: st.schedWifi,
                                onChanged: (v) => st.schedWifi = v,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          PanelCard(
                            children: [
                              SwitchRow(
                                icon: Icons.bar_chart_rounded,
                                title: l.capTitle,
                                subtitle: l.capBody,
                                value: st.capOn,
                                onChanged: (v) => st.capOn = v,
                              ),
                              const SizedBox(height: 8),
                              PillRow<int>(
                                options: [
                                  (500, f.bytes(500 * 1000 * 1000)),
                                  (1000, f.bytes(1000 * 1000 * 1000)),
                                  (2000, f.bytes(2000 * 1000 * 1000)),
                                  (5000, f.bytes(5000 * 1000 * 1000)),
                                  (0, l.capNone),
                                ],
                                value: st.capOn ? st.capMb : 0,
                                onChanged: (v) {
                                  if (v == 0) {
                                    st.capOn = false;
                                  } else {
                                    st.capMb = v;
                                    st.capOn = true;
                                  }
                                },
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Text(
                                    l.usedToday,
                                    style: context.text.bodyMedium,
                                  ),
                                  const Spacer(),
                                  Text(
                                    cap == null
                                        ? f.bytes(used)
                                        : l.usedOf(f.bytes(used), f.bytes(cap)),
                                    style: context.text.titleSmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  minHeight: 10,
                                  value: cap == null
                                      ? 0
                                      : (used / cap).clamp(0, 1).toDouble(),
                                  backgroundColor: c.progressTrack,
                                  color: used >= (cap ?? 1 << 62)
                                      ? c.warning
                                      : c.progress,
                                ),
                              ),
                            ],
                          ),
                          if (_exact == false) ...[
                            const SizedBox(height: 16),
                            PanelCard(
                              children: [
                                Row(
                                  children: [
                                    IconSquare(
                                      Icons.alarm_rounded,
                                      color: c.info,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l.exactTitle,
                                            style: context.text.bodyLarge,
                                          ),
                                          Text(
                                            l.exactBody,
                                            style: context.text.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.tonal(
                                      onPressed: () async {
                                        await s.bridge.requestExactAlarm();
                                        await Future<void>.delayed(
                                          const Duration(seconds: 1),
                                        );
                                        if (mounted) _checkExact();
                                      },
                                      child: Text(l.exactAllow),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: Tok.s16),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

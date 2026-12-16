import 'package:material_ui/material_ui.dart';

import '../../app/data_saver.dart';
import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../data/settings.dart';
import '../../engine/playlist.dart' show bytesPerHour;
import '../../l10n/app_localizations.dart';
import '../schedule/choice_widgets.dart';

Future<void> openDataSaverSettings(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const DataSaverPage()));

/// «وفّرت هذا الشهر»/«مفعّل الآن · بيانات الهاتف» line for a [DataSaver].
String saverStateText(S l, DataSaver saver) {
  if (!saver.settings.saverOn) return l.saverOffState;
  return switch (saver.why) {
    SaverWhy.weak => l.saverActiveNow(l.whyWeak),
    SaverWhy.cellular => l.saverActiveNow(l.whyCellular),
    SaverWhy.always => l.saverActiveNow(l.whyAlways),
    null => l.saverIdle,
  };
}

/// Settings › توفير البيانات (design DataSaver).
class DataSaverPage extends StatelessWidget {
  const DataSaverPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final saver = s.saver..ensureStarted();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: saver,
          builder: (context, _) {
            final st = s.settings;
            final n = saver.network;
            final strength = !n.online
                ? l.connOffline
                : n.downKbps == null
                ? null
                : n.weak
                ? l.connWeak
                : n.downKbps! < 5000
                ? l.connMid
                : l.connGood;
            final transport = n.cellular ? l.connCellular : l.connWifi;
            final conn = [?strength, if (n.online) transport].join(' · ');
            final connColor = n.weak || !n.online ? c.warning : c.primaryStrong;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    PageHeader(title: l.saverTitle, subtitle: l.saverSubtitle),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [c.primaryTint, c.surface],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              borderRadius: BorderRadius.circular(Tok.rCard),
                              border: Border.all(
                                color: c.primaryStrong.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    IconSquare(
                                      Icons.eco_outlined,
                                      color: c.primaryStrong,
                                      size: 52,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l.saverSwitch,
                                            style: context.text.titleMedium!
                                                .copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          Text(
                                            saverStateText(l, saver),
                                            style: context.text.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: st.saverOn,
                                      onChanged: (v) => st.saverOn = v,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ValueBox(
                                        label: l.connNow,
                                        value: conn.isEmpty ? '—' : conn,
                                        valueColor: connColor,
                                        leading: Icon(
                                          n.cellular
                                              ? Icons
                                                    .signal_cellular_alt_rounded
                                              : Icons.wifi_rounded,
                                          size: 18,
                                          color: connColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ValueBox(
                                        label: l.savedMonth,
                                        value: f.bytes(saver.savedThisMonth),
                                        valueColor: c.primaryStrong,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          PanelCard(
                            title: l.saverWhen,
                            children: [
                              ChoiceCard(
                                icon: Icons.eco_outlined,
                                title: l.saverAuto,
                                subtitle: l.saverAutoBody,
                                selected: st.saverMode == SaverMode.auto,
                                onTap: () => st.saverMode = SaverMode.auto,
                              ),
                              const SizedBox(height: 10),
                              ChoiceCard(
                                icon: Icons.signal_cellular_alt_rounded,
                                title: l.saverMobile,
                                subtitle: l.saverMobileBody,
                                selected: st.saverMode == SaverMode.mobileOnly,
                                onTap: () =>
                                    st.saverMode = SaverMode.mobileOnly,
                              ),
                              const SizedBox(height: 10),
                              ChoiceCard(
                                icon: Icons.bar_chart_rounded,
                                title: l.saverAlways,
                                subtitle: l.saverAlwaysBody,
                                selected: st.saverMode == SaverMode.always,
                                onTap: () => st.saverMode = SaverMode.always,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          PanelCard(
                            title: l.saverMax,
                            children: [
                              Row(
                                children: [
                                  for (final (i, h) in const [
                                    360,
                                    480,
                                    720,
                                  ].indexed) ...[
                                    if (i > 0) const SizedBox(width: 8),
                                    Expanded(
                                      child: _HeightChoice(
                                        height: h,
                                        perHour: l.perHour(
                                          f.bytes(bytesPerHour(h)),
                                        ),
                                        selected: st.saverHeight == h,
                                        onTap: () => st.saverHeight = h,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                l.saverMaxNote,
                                style: context.text.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              Divider(height: 1, color: c.divider),
                              SwitchRow(
                                icon: Icons.image_outlined,
                                tint: c.textSoft,
                                title: l.saverThumbs,
                                subtitle: l.saverThumbsBody,
                                value: st.saverThumbs,
                                onChanged: (v) => st.saverThumbs = v,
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
          },
        ),
      ),
    );
  }
}

class _HeightChoice extends StatelessWidget {
  const _HeightChoice({
    required this.height,
    required this.perHour,
    required this.selected,
    required this.onTap,
  });
  final int height;
  final String perHour;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Tok.rRow),
        onTap: onTap,
        child: AnimatedContainer(
          duration: context.motion(Tok.short),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(Tok.rRow),
            border: Border.all(color: selected ? c.primary : c.divider),
          ),
          child: Column(
            children: [
              Text(
                '${height}p',
                style: context.text.titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: selected ? c.onPrimary : c.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                child: Text(
                  perHour,
                  style: context.text.bodySmall!.copyWith(
                    color: selected
                        ? c.onPrimary.withValues(alpha: 0.8)
                        : c.textMuted,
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

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/theme/background.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/common.dart';

/// S8: three skippable steps on first launch. Step 3 offers the quick-add
/// tools: the bubble and the tile on Android, keep-in-tray on Windows.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.child});
  final Widget child;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final pages = PageController();
  int page = 0;
  late bool done = context.services.settings.onboarded;

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void _finish() {
    context.services.settings.onboarded = true;
    setState(() => done = true);
  }

  void _next() {
    if (page == 2) return _finish();
    pages.nextPage(duration: context.motion(Tok.medium), curve: Tok.standard);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: context.motion(Tok.medium),
      child: done ? widget.child : _steps(context),
    );
  }

  Widget _steps(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    final s = context.services;
    final desktop = s.bridge.isDesktop;
    final steps = [
      (icon: null, title: l.onb1Title, body: l.onb1Body),
      (
        icon: desktop ? Icons.keyboard_rounded : Icons.share_rounded,
        title: desktop ? l.onb2TitleDesktop : l.onb2Title,
        body: desktop ? l.onb2BodyDesktop : l.onb2Body,
      ),
      (
        icon: desktop ? Icons.minimize_rounded : Icons.bubble_chart_rounded,
        title: l.onb3Title,
        body: desktop ? l.onb3BodyDesktop : l.onb3Body,
      ),
    ];
    return Scaffold(
      key: const ValueKey('onboarding'),
      body: ShelfBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(onPressed: _finish, child: Text(l.skip)),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: pages,
                      itemCount: steps.length,
                      onPageChanged: (i) => setState(() => page = i),
                      itemBuilder: (context, i) {
                        final st = steps[i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (st.icon == null)
                                const _DropInLogo()
                              else
                                Container(
                                  width: 112,
                                  height: 112,
                                  decoration: BoxDecoration(
                                    color: c.primaryTint,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    st.icon,
                                    size: 52,
                                    color: c.primaryStrong,
                                  ),
                                ),
                              const SizedBox(height: 32),
                              Text(
                                st.title,
                                style: context.text.headlineSmall,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                st.body,
                                style: context.text.bodyLarge!.copyWith(
                                  color: c.textSoft,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              if (i == 2) ...[
                                const SizedBox(height: 24),
                                if (desktop)
                                  ListenableBuilder(
                                    listenable: s.settings,
                                    builder: (context, _) => Material(
                                      type: MaterialType.transparency,
                                      child: SwitchListTile(
                                        title: Text(l.onb3KeepTray),
                                        value:
                                            s.settings.minimizeOnClose ?? true,
                                        onChanged: (v) =>
                                            s.settings.minimizeOnClose = v,
                                      ),
                                    ),
                                  )
                                else ...[
                                  OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.bubble_chart_rounded,
                                    ),
                                    label: Text(l.settingsBubble),
                                    onPressed: () async {
                                      if (!await s.bridge.canDrawOverlays()) {
                                        await s.bridge
                                            .requestOverlayPermission();
                                        return;
                                      }
                                      s.settings.bubble = true;
                                      await s.bridge.setBubble(true);
                                    },
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.dashboard_customize_rounded,
                                    ),
                                    label: Text(l.settingsTile),
                                    onPressed: s.bridge.requestAddTile,
                                  ),
                                ],
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
                    child: Row(
                      children: [
                        for (var i = 0; i < 3; i++)
                          AnimatedContainer(
                            duration: context.motion(Tok.short),
                            margin: const EdgeInsetsDirectional.only(end: 6),
                            width: i == page ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == page ? c.primary : c.divider,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        const Spacer(),
                        FilledButton(
                          onPressed: _next,
                          child: Text(page == 2 ? l.onbStart : l.next),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// §6.4.3: the logo drops onto its shelf (overshoot), first launch only.
class _DropInLogo extends StatelessWidget {
  const _DropInLogo();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motion(const Duration(milliseconds: 700)),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, (1 - v) * -40),
          child: child,
        ),
      ),
      child: const ShelfMark(size: 112),
    );
  }
}

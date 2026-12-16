import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';

/// Small building blocks shared by the schedule, playlist and data saver
/// screens (design "new features"): tinted icon squares, choice cards with
/// a round check, segmented pills, cards and switch rows.

class IconSquare extends StatelessWidget {
  const IconSquare(this.icon, {super.key, this.color, this.size = 44});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = color ?? c.textSoft;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color == null ? c.raised : tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.5, color: tint),
    );
  }
}

/// A selectable card: icon, title, line under it and a round check at the
/// end. [expanded] shows under it while selected.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.expanded,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? expanded;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Tok.rRow),
          onTap: onTap,
          child: AnimatedContainer(
            duration: context.motion(Tok.short),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected ? c.primaryTint : c.surface,
              borderRadius: BorderRadius.circular(Tok.rRow),
              border: Border.all(
                color: selected ? c.primaryStrong : c.divider,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconSquare(icon, color: selected ? c.primaryStrong : null),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: context.text.titleSmall),
                          const SizedBox(height: 2),
                          Text(subtitle, style: context.text.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    RoundCheck(on: selected),
                  ],
                ),
                if (selected && expanded != null) ...[
                  const SizedBox(height: 12),
                  expanded!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RoundCheck extends StatelessWidget {
  const RoundCheck({super.key, required this.on, this.square = false});
  final bool on;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: context.motion(Tok.short),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: on ? c.primary : Colors.transparent,
        shape: square ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: square ? BorderRadius.circular(8) : null,
        border: on ? null : Border.all(color: c.textMuted, width: 1.5),
      ),
      child: on
          ? Icon(Icons.check_rounded, size: 18, color: c.onPrimary)
          : null,
    );
  }
}

/// Segmented pills that fill the width; the chosen one is green.
class PillRow<T> extends StatelessWidget {
  const PillRow({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.height = 44,
  });
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.fieldBorder),
      ),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Semantics(
                selected: v == value,
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: context.motion(Tok.short),
                    height: height - 8,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: v == value ? c.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelLarge!.copyWith(
                        color: v == value ? c.onPrimary : c.textSoft,
                        fontWeight: v == value
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A rounded card with an optional title at its top.
class PanelCard extends StatelessWidget {
  const PanelCard({super.key, this.title, required this.children});
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Tok.rCard),
        border: Border.all(color: c.divider.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(title!, style: context.text.titleSmall),
            const SizedBox(height: 12),
          ],
          ...children,
        ],
      ),
    );
  }
}

/// Icon, title and line, with a switch at the end.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.tint,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          IconSquare(icon, color: tint ?? context.colors.primaryStrong),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.bodyLarge),
                Text(
                  subtitle,
                  style: context.text.bodySmall,
                  textDirection: subtitle.startsWith(RegExp(r'[0-9A-Za-z]'))
                      ? TextDirection.ltr
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// A small box with a label over a big value (time fields, stats).
class ValueBox extends StatelessWidget {
  const ValueBox({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.valueColor,
    this.leading,
  });
  final String label;
  final String value;
  final VoidCallback? onTap;
  final Color? valueColor;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Tok.rField),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: c.field,
            borderRadius: BorderRadius.circular(Tok.rField),
            border: Border.all(color: c.fieldBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: context.text.bodySmall),
              const SizedBox(height: 4),
              Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 6)],
                  Flexible(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleLarge!.copyWith(
                        fontWeight: FontWeight.w700,
                        color: valueColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Header of a full settings page: back button, title, line under it.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.headlineSmall!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: context.text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: c.raised,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              // Mirrored in Arabic: it points right, toward where we came from.
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}

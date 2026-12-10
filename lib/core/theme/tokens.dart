import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Colour roles from design.md §5.1 (dark) and §5.1b (light).
/// Components use these, never raw hex.
@immutable
class ShelfColors extends ThemeExtension<ShelfColors> {
  const ShelfColors({
    required this.bg,
    required this.surface,
    required this.raised,
    required this.hero,
    required this.field,
    required this.fieldBorder,
    required this.divider,
    required this.textPrimary,
    required this.textSoft,
    required this.textMuted,
    required this.primary,
    required this.primaryStrong,
    required this.progress,
    required this.progressTrack,
    required this.secondary,
    required this.primaryDisabled,
    required this.primaryTint,
    required this.onPrimary,
    required this.warning,
    required this.error,
    required this.errorDot,
    required this.errorTint,
    required this.info,
    required this.violet,
    required this.avatars,
    required this.glowPrimary,
    required this.glowSecondary,
    required this.dotGrid,
    required this.isDark,
  });

  final Color bg, surface, raised, hero, field, fieldBorder, divider;
  final Color textPrimary, textSoft, textMuted;

  /// Fill for the main pill (same green in both themes).
  final Color primary;

  /// Text, icons, outlines and focus rings in the brand colour.
  final Color primaryStrong;
  final Color progress,
      progressTrack,
      secondary,
      primaryDisabled,
      primaryTint,
      onPrimary;
  final Color warning, error, errorDot, errorTint, info, violet;
  final List<Color> avatars;
  final double glowPrimary, glowSecondary, dotGrid;
  final bool isDark;

  static const dark = ShelfColors(
    bg: Color(0xFF080908),
    surface: Color(0xFF111312),
    raised: Color(0xFF181B19),
    hero: Color(0xFF0E110F),
    field: Color(0xFF141615),
    fieldBorder: Color(0xFF2A2E2C),
    divider: Color(0xFF232826),
    textPrimary: Color(0xFFF2F5F3),
    textSoft: Color(0xFFD5DBD8),
    textMuted: Color(0xFFA3ADA7),
    primary: Color(0xFF7CF599),
    primaryStrong: Color(0xFF7CF599),
    progress: Color(0xFF7CF599),
    progressTrack: Color(0xFF181B19),
    secondary: Color(0xFF5AE0C8),
    primaryDisabled: Color(0xFF2E7A47),
    primaryTint: Color(0x1A7CF599),
    onPrimary: Color(0xFF0A0A0A),
    warning: Color(0xFFFBBF24),
    error: Color(0xFFFF8A7A),
    errorDot: Color(0xFFFF6B5A),
    errorTint: Color(0x1FFF8A7A),
    info: Color(0xFF9DB8FF),
    violet: Color(0xFFD3B4FF),
    avatars: [
      Color(0xFF7CF599),
      Color(0xFF9DB8FF),
      Color(0xFFFFC98A),
      Color(0xFFD3B4FF),
      Color(0xFF7FE3E0),
      Color(0xFFFF9F8F),
    ],
    glowPrimary: 0.14,
    glowSecondary: 0.08,
    dotGrid: 0.05,
    isDark: true,
  );

  static const light = ShelfColors(
    bg: Color(0xFFF3F6F4),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFFFFFFF),
    hero: Color(0xFFE9F0EB),
    field: Color(0xFFF7F9F8),
    fieldBorder: Color(0xFF879390),
    divider: Color(0xFFDFE6E1),
    textPrimary: Color(0xFF0E1411),
    textSoft: Color(0xFF2C3631),
    textMuted: Color(0xFF5B6660),
    primary: Color(0xFF7CF599),
    primaryStrong: Color(0xFF0E7438),
    progress: Color(0xFF11823F),
    progressTrack: Color(0xFFE3EAE6),
    secondary: Color(0xFF0B7A69),
    primaryDisabled: Color(0xFFB9E8C6),
    primaryTint: Color(0xFFE4F1E8),
    onPrimary: Color(0xFF0A0A0A),
    warning: Color(0xFF9A5B00),
    error: Color(0xFFC0342A),
    errorDot: Color(0xFFD93B2E),
    errorTint: Color(0x1FC0342A),
    info: Color(0xFF2F55C4),
    violet: Color(0xFF7444C9),
    avatars: [
      Color(0xFF11823F),
      Color(0xFF2F55C4),
      Color(0xFFA35E00),
      Color(0xFF7444C9),
      Color(0xFF0B7A75),
      Color(0xFFC0453A),
    ],
    glowPrimary: 0.30,
    glowSecondary: 0.16,
    dotGrid: 0.06,
    isDark: false,
  );

  /// Type-tile colour chosen by hash of the host, so files from the same
  /// site share a colour (§5.1).
  Color avatarFor(String host) => avatars[host.hashCode.abs() % avatars.length];

  @override
  ShelfColors copyWith() => this;

  @override
  ShelfColors lerp(ShelfColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return ShelfColors(
      bg: c(bg, other.bg),
      surface: c(surface, other.surface),
      raised: c(raised, other.raised),
      hero: c(hero, other.hero),
      field: c(field, other.field),
      fieldBorder: c(fieldBorder, other.fieldBorder),
      divider: c(divider, other.divider),
      textPrimary: c(textPrimary, other.textPrimary),
      textSoft: c(textSoft, other.textSoft),
      textMuted: c(textMuted, other.textMuted),
      primary: c(primary, other.primary),
      primaryStrong: c(primaryStrong, other.primaryStrong),
      progress: c(progress, other.progress),
      progressTrack: c(progressTrack, other.progressTrack),
      secondary: c(secondary, other.secondary),
      primaryDisabled: c(primaryDisabled, other.primaryDisabled),
      primaryTint: c(primaryTint, other.primaryTint),
      onPrimary: c(onPrimary, other.onPrimary),
      warning: c(warning, other.warning),
      error: c(error, other.error),
      errorDot: c(errorDot, other.errorDot),
      errorTint: c(errorTint, other.errorTint),
      info: c(info, other.info),
      violet: c(violet, other.violet),
      avatars: [
        for (var i = 0; i < avatars.length; i++)
          c(avatars[i], other.avatars[i]),
      ],
      glowPrimary: lerpDouble(glowPrimary, other.glowPrimary, t)!,
      glowSecondary: lerpDouble(glowSecondary, other.glowSecondary, t)!,
      dotGrid: lerpDouble(dotGrid, other.dotGrid, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

/// Spacing (§5.4), radii (§5.3) and motion (§6.2) tokens.
abstract final class Tok {
  static const s4 = 4.0,
      s8 = 8.0,
      s12 = 12.0,
      s16 = 16.0,
      s20 = 20.0,
      s24 = 24.0,
      s32 = 32.0,
      s48 = 48.0;

  static const rHero = 32.0,
      rCard = 28.0,
      rRow = 20.0,
      rField = 16.0,
      rTile = 14.0;

  static const micro = Duration(milliseconds: 100);
  static const short = Duration(milliseconds: 200);
  static const medium = Duration(milliseconds: 300);
  static const long = Duration(milliseconds: 450);

  static const enter = Cubic(0.05, 0.7, 0.1, 1.0);
  static const exit = Cubic(0.3, 0.0, 0.8, 0.15);
  static const standard = Cubic(0.2, 0.0, 0.0, 1.0);

  static const compactMax = 600.0;
  static const expandedMin = 1040.0;
}

extension ShelfThemeX on BuildContext {
  ShelfColors get colors => Theme.of(this).extension<ShelfColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
  bool get reduceMotion => MediaQuery.of(this).disableAnimations;
  double get width => MediaQuery.sizeOf(this).width;
  bool get isCompact => width < Tok.compactMax;
  bool get isExpanded => width >= Tok.expandedMin;

  /// Duration that collapses to a short fade under reduced motion (§6.1).
  Duration motion(Duration d) =>
      reduceMotion ? const Duration(milliseconds: 150) : d;
}

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Builds the Material theme from the Shelf tokens (§5).
ThemeData buildTheme(ShelfColors c) {
  final desktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  final scheme =
      (c.isDark ? const ColorScheme.dark() : const ColorScheme.light())
          .copyWith(
            primary: c.primary,
            onPrimary: c.onPrimary,
            secondary: c.secondary,
            surface: c.bg,
            onSurface: c.textPrimary,
            onSurfaceVariant: c.textMuted,
            surfaceContainerLowest: c.bg,
            surfaceContainerLow: c.hero,
            surfaceContainer: c.surface,
            surfaceContainerHigh: c.raised,
            surfaceContainerHighest: c.raised,
            outline: c.fieldBorder,
            outlineVariant: c.divider,
            error: c.error,
            surfaceTint: Colors.transparent,
          );

  // §5.2 type scale. Declared 600 renders one step lighter (500).
  TextStyle t(double size, FontWeight w, double height, [Color? color]) =>
      TextStyle(
        fontFamily: 'Cairo',
        fontSize: size,
        fontWeight: w,
        height: height / size,
        color: color ?? c.textPrimary,
      );
  final text = TextTheme(
    headlineSmall: t(22, FontWeight.w500, 34),
    titleLarge: t(19, FontWeight.w500, 30),
    titleMedium: t(16, FontWeight.w500, 26),
    titleSmall: t(14, FontWeight.w500, 22),
    bodyLarge: t(15, FontWeight.w400, 24),
    bodyMedium: t(14, FontWeight.w400, 22),
    bodySmall: t(12, FontWeight.w400, 19, c.textMuted),
    labelLarge: t(15, FontWeight.w500, 20),
    labelMedium: t(12, FontWeight.w500, 16),
    labelSmall: t(11, FontWeight.w500, 14),
  );

  const pill = StadiumBorder();
  final pillHeight = desktop ? 44.0 : 52.0;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: c.isDark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: c.bg,
    fontFamily: 'Cairo',
    textTheme: text,
    extensions: [c],
    visualDensity: desktop ? VisualDensity.compact : VisualDensity.standard,
    splashFactory: InkSparkle.splashFactory,
    // Pages slide and fade in from the side (smoother than the default zoom).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    dividerTheme: DividerThemeData(color: c.divider, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.textSoft, size: 24),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: text.titleLarge,
      foregroundColor: c.textPrimary,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        disabledBackgroundColor: c.primaryDisabled,
        disabledForegroundColor: c.onPrimary.withValues(alpha: 0.7),
        minimumSize: Size(64, pillHeight),
        shape: pill,
        textStyle: text.labelLarge!.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.textPrimary,
        side: BorderSide(color: c.fieldBorder),
        minimumSize: const Size(64, 44),
        shape: pill,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.primaryStrong,
        minimumSize: const Size(48, 44),
        shape: pill,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: c.textSoft,
        minimumSize: Size.square(desktop ? 40 : 48),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.field,
      hintStyle: text.bodyLarge!.copyWith(color: c.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Tok.rField),
        borderSide: BorderSide(color: c.fieldBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Tok.rField),
        borderSide: BorderSide(color: c.primaryStrong, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Tok.rField),
        borderSide: BorderSide(color: c.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Tok.rField),
        borderSide: BorderSide(color: c.error, width: 2),
      ),
      errorStyle: text.bodySmall!.copyWith(color: c.error),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.raised,
      selectedColor: c.primaryTint,
      checkmarkColor: c.primaryStrong,
      labelStyle: text.labelMedium!.copyWith(color: c.textSoft),
      secondaryLabelStyle: text.labelMedium!.copyWith(color: c.primaryStrong),
      shape: const StadiumBorder(),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        side: WidgetStatePropertyAll(BorderSide(color: c.divider)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.primaryTint : c.raised,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? c.primaryStrong : c.textSoft,
        ),
        textStyle: WidgetStatePropertyAll(text.labelLarge),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.onPrimary : c.textMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.raised,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.fieldBorder,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? c.primary : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(c.onPrimary),
      side: BorderSide(color: c.fieldBorder, width: 2),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primaryStrong : c.textMuted,
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.progress,
      inactiveTrackColor: c.progressTrack,
      thumbColor: c.primaryStrong,
      overlayColor: c.primaryTint,
      trackHeight: 4,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.raised,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: c.raised,
      showDragHandle: true,
      dragHandleColor: c.fieldBorder,
      dragHandleSize: const Size(32, 4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Tok.rCard)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.raised,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tok.rCard),
        side: c.isDark ? BorderSide.none : BorderSide(color: c.divider),
      ),
      titleTextStyle: text.titleMedium,
      contentTextStyle: text.bodyMedium,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.raised,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.divider),
      ),
      textStyle: text.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.isDark ? c.raised : c.textPrimary,
      contentTextStyle: text.bodyMedium!.copyWith(
        color: c.isDark ? c.textPrimary : c.bg,
      ),
      actionTextColor: c.isDark ? c.primaryStrong : c.primary,
      behavior: SnackBarBehavior.floating,
      shape: const StadiumBorder(),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.divider),
      ),
      textStyle: text.labelMedium!.copyWith(color: c.textPrimary),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.progress,
      linearTrackColor: c.progressTrack,
      circularTrackColor: c.progressTrack,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.textSoft,
      textColor: c.textPrimary,
    ),
    focusColor: c.primaryTint,
    hoverColor: c.primaryTint,
    highlightColor: Colors.transparent,
    splashColor: c.primary.withValues(alpha: 0.12),
  );
}

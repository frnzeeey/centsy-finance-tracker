import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'tokens.dart';

/// Bundled brand typeface (pubspec `fonts:`).
const centsyFontFamily = 'Manrope';

/// Builds the Centsy theme for [brightness] from [CentsyColors].
///
/// The Material [ColorScheme] is set explicitly from brand tokens (not
/// generated from a seed) so every colour is a reviewed, contrast-tested
/// value (test/design_system/contrast_test.dart).
ThemeData buildCentsyTheme(Brightness brightness) {
  final c = brightness == Brightness.light
      ? CentsyColors.light
      : CentsyColors.dark;
  final scheme = _scheme(c);
  final text = _textTheme(c);

  final roundedMd = RoundedRectangleBorder(borderRadius: Radii.mdAll);
  final buttonText = text.labelLarge;
  const buttonSize = Size(64, TouchTarget.min);

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: centsyFontFamily,
    textTheme: text,
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    dividerColor: c.border,
    extensions: [c, _moneyText(c)],
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    // Material Symbols Rounded defaults: outline (fill 0), weight 400,
    // optical size matched to the 24 px default; selected states set fill 1.
    iconTheme: IconThemeData(
      size: IconSizes.lg,
      color: c.textPrimary,
      fill: 0,
      weight: 400,
      grade: 0,
      opticalSize: 24,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.mdAll,
        side: BorderSide(color: c.border),
      ),
    ),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: roundedMd,
        minimumSize: buttonSize,
        textStyle: buttonText,
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: roundedMd,
        minimumSize: buttonSize,
        textStyle: buttonText,
        foregroundColor: c.primary,
        side: BorderSide(color: c.borderStrong),
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: roundedMd,
        minimumSize: buttonSize,
        textStyle: buttonText,
        foregroundColor: c.primary,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.primary,
      foregroundColor: c.onPrimary,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 1,
      highlightElevation: 1,
      shape: RoundedRectangleBorder(borderRadius: Radii.mdAll),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Space.lg,
        vertical: Space.md,
      ),
      border: OutlineInputBorder(
        borderRadius: Radii.smAll,
        borderSide: BorderSide(color: c.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: Radii.smAll,
        borderSide: BorderSide(color: c.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: Radii.smAll,
        borderSide: BorderSide(color: c.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: Radii.smAll,
        borderSide: BorderSide(color: c.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: Radii.smAll,
        borderSide: BorderSide(color: c.error, width: 2),
      ),
      labelStyle: text.bodyMedium?.copyWith(color: c.textSecondary),
      hintStyle: text.bodyMedium?.copyWith(color: c.textSecondary),
      helperStyle: text.bodySmall?.copyWith(color: c.textSecondary),
      errorStyle: text.bodySmall?.copyWith(color: c.error),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: c.primaryContainer,
      height: Heights.navBar,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text.labelMedium?.copyWith(
          color: s.contains(WidgetState.selected)
              ? c.textPrimary
              : c.textSecondary,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? c.onPrimaryContainer
              : c.textSecondary,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.background,
      indicatorColor: c.primaryContainer,
      selectedIconTheme: IconThemeData(color: c.onPrimaryContainer),
      unselectedIconTheme: IconThemeData(color: c.textSecondary),
      selectedLabelTextStyle: text.labelLarge?.copyWith(
        color: c.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: text.labelLarge?.copyWith(
        color: c.textSecondary,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.borderStrong,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.lg)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: Radii.lgAll),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surfaceMuted,
      selectedColor: c.primaryContainer,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: Radii.smAll),
      labelStyle: text.labelMedium?.copyWith(color: c.textPrimary),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.textSecondary,
      textColor: c.textPrimary,
      selectedColor: c.primary,
      selectedTileColor: c.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: Radii.smAll),
      titleTextStyle: text.bodyLarge,
      subtitleTextStyle: text.bodySmall?.copyWith(color: c.textSecondary),
    ),
    // 260 ms fade-and-rise everywhere (Material's default is 450 ms).
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final p in TargetPlatform.values)
          p: const CentsyPageTransitionsBuilder(),
      },
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.textPrimary,
      contentTextStyle: text.bodyMedium?.copyWith(color: c.background),
      actionTextColor: c.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: Radii.smAll),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.primary,
      linearTrackColor: c.surfaceMuted,
      circularTrackColor: c.surfaceMuted,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: c.textPrimary,
        borderRadius: Radii.smAll,
      ),
      textStyle: text.bodySmall?.copyWith(color: c.background),
    ),
  );
}

ColorScheme _scheme(CentsyColors c) => ColorScheme(
  brightness: c.brightness,
  primary: c.primary,
  onPrimary: c.onPrimary,
  primaryContainer: c.primaryContainer,
  onPrimaryContainer: c.onPrimaryContainer,
  secondary: c.accent,
  onSecondary: c.onAccent,
  secondaryContainer: c.surfaceMuted,
  onSecondaryContainer: c.textPrimary,
  tertiary: c.success,
  onTertiary: c.onPrimary,
  error: c.error,
  onError: c.onError,
  surface: c.background,
  onSurface: c.textPrimary,
  onSurfaceVariant: c.textSecondary,
  surfaceContainerLowest: c.surface,
  surfaceContainerLow: c.surface,
  surfaceContainer: c.surface,
  surfaceContainerHigh: c.surfaceMuted,
  surfaceContainerHighest: c.surfaceMuted,
  outline: c.borderStrong,
  outlineVariant: c.border,
  inverseSurface: c.textPrimary,
  onInverseSurface: c.background,
  inversePrimary: c.primaryContainer,
  shadow: const Color(0xFF000000),
  scrim: const Color(0xFF000000),
  surfaceTint: Colors.transparent,
);

/// Type scale (docs/BRAND_IDENTITY.md §5): sizes/line heights in logical
/// pixels; weights 400/500/600, 700 for headings (Manrope, redesign v2).
TextTheme _textTheme(CentsyColors c) {
  TextStyle s(
    double size,
    double height,
    FontWeight w, {
    Color? color,
    double tracking = 0,
  }) => TextStyle(
    fontFamily: centsyFontFamily,
    fontSize: size,
    height: height / size,
    fontWeight: w,
    letterSpacing: tracking,
    color: color ?? c.textPrimary,
  );
  const regular = FontWeight.w400;
  const medium = FontWeight.w500;
  const semi = FontWeight.w600;
  const bold = FontWeight.w700;
  return TextTheme(
    displayLarge: s(40, 48, bold, tracking: -1),
    displayMedium: s(36, 44, bold, tracking: -0.8),
    displaySmall: s(32, 40, bold, tracking: -0.6),
    headlineLarge: s(28, 36, bold, tracking: -0.5),
    headlineMedium: s(26, 34, bold, tracking: -0.4),
    headlineSmall: s(24, 32, bold, tracking: -0.3),
    titleLarge: s(18, 26, bold, tracking: -0.1),
    titleMedium: s(16, 24, semi),
    titleSmall: s(14, 20, medium),
    bodyLarge: s(16, 24, regular),
    bodyMedium: s(15, 22, regular),
    bodySmall: s(13, 18, regular, color: c.textSecondary),
    labelLarge: s(14, 20, medium),
    labelMedium: s(13, 18, medium),
    labelSmall: s(12, 16, medium),
  );
}

/// Money styles: tabular figures so amounts align in lists and tables.
CentsyText _moneyText(CentsyColors c) {
  const tabular = [FontFeature.tabularFigures()];
  TextStyle s(
    double size,
    double height,
    FontWeight w, {
    double tracking = 0,
  }) => TextStyle(
    fontFamily: centsyFontFamily,
    fontSize: size,
    height: height / size,
    fontWeight: w,
    letterSpacing: tracking,
    color: c.textPrimary,
    fontFeatures: tabular,
  );
  return CentsyText(
    moneyHero: s(44, 52, FontWeight.w700, tracking: -1.2),
    moneyDisplay: s(32, 40, FontWeight.w700, tracking: -0.6),
    moneyTitle: s(18, 26, FontWeight.w700),
    moneyBody: s(15, 22, FontWeight.w600),
    moneySmall: s(13, 18, FontWeight.w500),
  );
}

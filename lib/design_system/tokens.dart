import 'package:material_ui/material_ui.dart';

/// Brand colour tokens (docs/BRAND_IDENTITY.md §4).
///
/// Components never use hex literals; they read [CentsyColors] from the
/// theme (`context.centsy`) or the Material [ColorScheme] built from it.
@immutable
class CentsyColors extends ThemeExtension<CentsyColors> {
  const CentsyColors({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.error,
    required this.onError,
    required this.chart,
  });

  final Brightness brightness;

  /// Page background (warm ivory / warm near-black).
  final Color background;

  /// Cards, sheets, bars.
  final Color surface;

  /// Subtle fills: tracks, selected rows, chips.
  final Color surfaceMuted;

  /// Hairline borders and dividers (decorative, not text).
  final Color border;

  /// Input outlines and other borders that must be seen (≥ 3:1).
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;

  /// Sand accent (highlights, secondary emphasis).
  final Color accent;
  final Color onAccent;

  /// Income and "on track".
  final Color success;

  /// Approaching a limit.
  final Color warning;

  /// Problems only (overspent, overdue, failures). Expenses are not red.
  final Color error;
  final Color onError;

  /// Categorical chart series, in order.
  final List<Color> chart;

  static const light = CentsyColors(
    brightness: Brightness.light,
    background: Color(0xFFF5F4F0),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFE6E8E1),
    border: Color(0xFFD9DBD3),
    borderStrong: Color(0xFF858C83),
    textPrimary: Color(0xFF343A35),
    textSecondary: Color(0xFF5E655F),
    primary: Color(0xFF4F6352),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDCE5D7),
    onPrimaryContainer: Color(0xFF1F2A21),
    accent: Color(0xFFC9BBA7),
    onAccent: Color(0xFF343A35),
    success: Color(0xFF376F46),
    warning: Color(0xFF8A5F17),
    error: Color(0xFFA4483B),
    onError: Color(0xFFFFFFFF),
    chart: [
      Color(0xFF657A68), // sage
      Color(0xFF9A8566), // sand (deepened for 3:1 on ivory)
      Color(0xFFB8786B), // dusty rose (deepened)
      Color(0xFF5F7591), // slate blue
      Color(0xFF8C7E73), // taupe (deepened)
      Color(0xFF6E8A5C), // leaf
      Color(0xFFB0784A), // clay
      Color(0xFF7D6B93), // muted violet
    ],
  );

  static const dark = CentsyColors(
    brightness: Brightness.dark,
    background: Color(0xFF1B1F1C),
    surface: Color(0xFF232824),
    surfaceMuted: Color(0xFF2C322D),
    border: Color(0xFF3A413B),
    borderStrong: Color(0xFF7D857C),
    textPrimary: Color(0xFFECEBE6),
    textSecondary: Color(0xFFB4B8B1),
    primary: Color(0xFFA8B5A1),
    onPrimary: Color(0xFF1B1F1C),
    primaryContainer: Color(0xFF3A4A3D),
    onPrimaryContainer: Color(0xFFDCE5D7),
    accent: Color(0xFFC9BBA7),
    onAccent: Color(0xFF1B1F1C),
    success: Color(0xFF8DBF98),
    warning: Color(0xFFE0B867),
    error: Color(0xFFE8998C),
    onError: Color(0xFF1B1F1C),
    chart: [
      Color(0xFF9DB19F), // sage
      Color(0xFFC9BBA7), // sand
      Color(0xFFD7A59A), // dusty rose
      Color(0xFF9AAEC6), // slate blue
      Color(0xFFB7AAA0), // taupe
      Color(0xFFA9C496), // leaf
      Color(0xFFD9A27A), // clay
      Color(0xFFB3A3C9), // muted violet
    ],
  );

  @override
  CentsyColors copyWith() => this;

  @override
  CentsyColors lerp(CentsyColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return CentsyColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceMuted: c(surfaceMuted, other.surfaceMuted),
      border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      primary: c(primary, other.primary),
      onPrimary: c(onPrimary, other.onPrimary),
      primaryContainer: c(primaryContainer, other.primaryContainer),
      onPrimaryContainer: c(onPrimaryContainer, other.onPrimaryContainer),
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      success: c(success, other.success),
      warning: c(warning, other.warning),
      error: c(error, other.error),
      onError: c(onError, other.onError),
      chart: [
        for (var i = 0; i < chart.length; i++) c(chart[i], other.chart[i]),
      ],
    );
  }
}

/// 4-pt spacing scale (docs/DESIGN_SYSTEM.md §1).
abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 48.0;
}

/// Corner radii.
abstract final class Radii {
  /// Chips, inputs.
  static const sm = 8.0;

  /// Cards, buttons.
  static const md = 12.0;

  /// Sheets, dialogs.
  static const lg = 20.0;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
}

/// Motion. Components should also honour `MediaQuery.disableAnimations`.
abstract final class Motion {
  static const state = Duration(milliseconds: 150);
  static const enter = Duration(milliseconds: 220);
  static const curve = Curves.easeOutCubic;
}

/// Minimum interactive sizes.
abstract final class TouchTarget {
  static const min = 48.0;
  static const desktopRowMin = 36.0;
}

extension CentsyThemeContext on BuildContext {
  /// Brand colour tokens of the current theme.
  CentsyColors get centsy => Theme.of(this).extension<CentsyColors>()!;

  /// Brand text styles of the current theme.
  CentsyText get centsyText => Theme.of(this).extension<CentsyText>()!;
}

/// Money text styles (tabular figures) alongside the Material text theme.
@immutable
class CentsyText extends ThemeExtension<CentsyText> {
  const CentsyText({
    required this.moneyDisplay,
    required this.moneyTitle,
    required this.moneyBody,
    required this.moneySmall,
  });

  /// Hero amounts (e.g. available to spend).
  final TextStyle moneyDisplay;

  /// Card totals.
  final TextStyle moneyTitle;

  /// List rows.
  final TextStyle moneyBody;

  /// Captions, secondary amounts.
  final TextStyle moneySmall;

  @override
  CentsyText copyWith() => this;

  @override
  CentsyText lerp(CentsyText? other, double t) {
    if (other == null) return this;
    TextStyle s(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return CentsyText(
      moneyDisplay: s(moneyDisplay, other.moneyDisplay),
      moneyTitle: s(moneyTitle, other.moneyTitle),
      moneyBody: s(moneyBody, other.moneyBody),
      moneySmall: s(moneySmall, other.moneySmall),
    );
  }
}

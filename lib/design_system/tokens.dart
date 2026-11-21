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
    required this.savings,
    required this.glassFill,
    required this.glassBorder,
    required this.glassShadow,
    required this.onGlass,
    required this.onGlassSecondary,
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

  /// Savings goals and money set aside (muted teal).
  final Color savings;

  /// Liquid Glass surface tint (semi-transparent; drawn over a blur).
  /// Strongly opaque on purpose: text on it is tested against a solid
  /// black *and* a solid white pixel behind it (contrast_test.dart), so it
  /// stays readable whatever scrolls underneath.
  final Color glassFill;

  /// Hairline edge highlight of glass surfaces.
  final Color glassBorder;

  /// Soft shadow under floating glass.
  final Color glassShadow;

  /// Text and icons on glass.
  final Color onGlass;

  /// Secondary text/icons on glass (darker/lighter than [textSecondary] to
  /// keep ≥ 4.5:1 over the worst case behind the glass).
  final Color onGlassSecondary;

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
    savings: Color(0xFF2F6A66),
    glassFill: Color(0xDBF7F6F2), // ivory, 86 %
    glassBorder: Color(0x99FFFFFF),
    glassShadow: Color(0x1A343A35),
    onGlass: Color(0xFF343A35),
    onGlassSecondary: Color(0xFF4A514B),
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
    savings: Color(0xFF7FC4BC),
    glassFill: Color(0xDB232824), // surface, 86 %
    glassBorder: Color(0x14FFFFFF),
    glassShadow: Color(0x66000000),
    onGlass: Color(0xFFECEBE6),
    onGlassSecondary: Color(0xFFC4C8C1),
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
      savings: c(savings, other.savings),
      glassFill: c(glassFill, other.glassFill),
      glassBorder: c(glassBorder, other.glassBorder),
      glassShadow: c(glassShadow, other.glassShadow),
      onGlass: c(onGlass, other.onGlass),
      onGlassSecondary: c(onGlassSecondary, other.onGlassSecondary),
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

  /// Floating glass bars and toolbars.
  static const xl = 28.0;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
  static BorderRadius get xlAll => BorderRadius.circular(xl);
}

/// Liquid Glass parameters (docs/REDESIGN_AUDIT.md §7). Glass is for
/// floating navigation, sheets, dialogs and toolbars only, never behind
/// balances or lists.
abstract final class Glass {
  /// Gaussian blur radius behind glass surfaces.
  static const blurSigma = 18.0;

  /// Width of the edge highlight.
  static const borderWidth = 1.0;
}

/// Motion. Nothing exceeds 300 ms; components honour
/// `MediaQuery.disableAnimations` (reduced motion).
abstract final class Motion {
  /// Small state changes (press, toggle, selection).
  static const state = Duration(milliseconds: 150);

  /// Elements appearing.
  static const enter = Duration(milliseconds: 220);

  /// Elements leaving (faster than entering).
  static const exit = Duration(milliseconds: 160);

  /// Page and sheet transitions.
  static const page = Duration(milliseconds: 260);

  /// Ambient loading pulse (skeletons). A slow loop, not a transition, so
  /// the 300 ms limit does not apply; stopped under reduced motion.
  static const pulse = Duration(milliseconds: 1200);

  static const curve = Curves.easeOutCubic;
  static const exitCurve = Curves.easeInCubic;

  /// [d], or zero when the platform asks for reduced motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

/// Minimum interactive sizes.
abstract final class TouchTarget {
  static const min = 48.0;
  static const desktopRowMin = 36.0;
}

/// Icon sizes (Material Symbols Rounded, weight 400; filled = selected).
abstract final class IconSizes {
  static const sm = 18.0;
  static const md = 20.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

/// Standard component heights.
abstract final class Heights {
  static const button = 48.0;
  static const input = 56.0;
  static const listRow = 56.0;

  /// Phone navigation bar (floating glass pill).
  static const navBar = 64.0;
}

/// Shadows: flat by default; floating elements get one soft shadow.
abstract final class Shadows {
  static List<BoxShadow> floating(CentsyColors c) => [
    BoxShadow(color: c.glassShadow, blurRadius: 24, offset: const Offset(0, 8)),
  ];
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
    required this.moneyHero,
    required this.moneyDisplay,
    required this.moneyTitle,
    required this.moneyBody,
    required this.moneySmall,
  });

  /// The one dominant figure of a screen (dashboard balance).
  final TextStyle moneyHero;

  /// Large amounts (account balance, amount input).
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
      moneyHero: s(moneyHero, other.moneyHero),
      moneyDisplay: s(moneyDisplay, other.moneyDisplay),
      moneyTitle: s(moneyTitle, other.moneyTitle),
      moneyBody: s(moneyBody, other.moneyBody),
      moneySmall: s(moneySmall, other.moneySmall),
    );
  }
}

/// How much body text is enlarged by the user's text-size setting (1 = off,
/// about 2 at 200 %). Use it to widen layout thresholds that must hold the
/// enlarged text. Measured at body size because platform scaling can be
/// non-linear (Android 14+ enlarges large sizes less), so `scale(170)`
/// of a layout width would understate the growth.
double textGrowth(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(15) / 15;

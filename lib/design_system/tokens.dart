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

  // Direction A "Petrol & Brass" (redesign v2, REDESIGN_V2_AUDIT.md §7).
  static const light = CentsyColors(
    brightness: Brightness.light,
    background: Color(0xFFF2F4F3), // porcelain canvas
    surface: Color(0xFFFFFFFF), // objects
    surfaceMuted: Color(0xFFE4EAE9),
    border: Color(0xFFDAE1E0),
    borderStrong: Color(0xFF7A898B),
    textPrimary: Color(0xFF0E1E22), // ink
    textSecondary: Color(0xFF4A5C60),
    primary: Color(0xFF0F4C5C), // petrol
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD3E6E8),
    onPrimaryContainer: Color(0xFF06303A),
    accent: Color(0xFFB8862B), // brass: the cent, never text on its own
    onAccent: Color(0xFF0E1E22),
    success: Color(0xFF256C43),
    warning: Color(0xFF94500F), // burnt amber, apart from brass
    error: Color(0xFFA63D32),
    onError: Color(0xFFFFFFFF),
    savings: Color(0xFF1C6A60), // sea glass, deepened for text
    glassFill: Color(0xDBF6F8F7), // porcelain, 86 %
    glassBorder: Color(0x99FFFFFF),
    glassShadow: Color(0x1F0E1E22),
    onGlass: Color(0xFF0E1E22),
    onGlassSecondary: Color(0xFF3C4E52),
    chart: [
      Color(0xFF2F7C87), // teal
      Color(0xFFA2742A), // brass
      Color(0xFFB0625A), // clay rose
      Color(0xFF55709F), // slate blue
      Color(0xFF768486), // steel
      Color(0xFF5A8749), // leaf
      Color(0xFFAC6738), // copper
      Color(0xFF7B67A0), // violet
    ],
  );

  static const dark = CentsyColors(
    brightness: Brightness.dark,
    background: Color(0xFF0A1517), // deep sea
    surface: Color(0xFF122023),
    surfaceMuted: Color(0xFF1B2D30),
    border: Color(0xFF23373A),
    borderStrong: Color(0xFF6F8588),
    textPrimary: Color(0xFFE8EFEE),
    textSecondary: Color(0xFFA3B4B6),
    primary: Color(0xFF6CC3C8),
    onPrimary: Color(0xFF06292E),
    primaryContainer: Color(0xFF17464D),
    onPrimaryContainer: Color(0xFFCDEFF0),
    accent: Color(0xFFE3B65A), // brass
    onAccent: Color(0xFF0A1517),
    success: Color(0xFF7FD3A0),
    warning: Color(0xFFF5A04A),
    error: Color(0xFFF2968C),
    onError: Color(0xFF0A1517),
    savings: Color(0xFF74D3B6),
    glassFill: Color(0xDB122023), // surface, 86 %
    glassBorder: Color(0x14FFFFFF),
    glassShadow: Color(0x66000000),
    onGlass: Color(0xFFE8EFEE),
    onGlassSecondary: Color(0xFFB9C7C9),
    chart: [
      Color(0xFF6CC3C8), // teal
      Color(0xFFE3B65A), // brass
      Color(0xFFE39A8E), // clay rose
      Color(0xFF93A9DB), // slate blue
      Color(0xFFA4B2B4), // steel
      Color(0xFF9CCB86), // leaf
      Color(0xFFE0A275), // copper
      Color(0xFFB9A6DA), // violet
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

  /// The top-edge sheen on floating bars (white, fading out by mid-height):
  /// a reflection, kept faint in dark so the glass does not glow. Painted
  /// under the content; the contrast tests include it.
  static const sheenLight = 0.45;
  static const sheenDark = 0.06;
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

  /// Objects resting on the canvas (redesign v2): a hairline contact
  /// shadow and a soft lift in light; none in dark, where the edge is a
  /// faint highlight instead ([objectDecoration]).
  static List<BoxShadow> object(CentsyColors c) =>
      c.brightness == Brightness.dark
      ? const []
      : [
          BoxShadow(
            color: c.textPrimary.withValues(alpha: 0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
          BoxShadow(
            color: c.textPrimary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];
}

/// The surface of an object on the canvas (redesign v2: wallets, goals,
/// list groups, the hero): no border in light, one soft shadow; a faint
/// light edge in dark. [color] tints it (wallet cards).
BoxDecoration objectDecoration(
  CentsyColors c, {
  Color? color,
  BorderRadius? radius,
}) => BoxDecoration(
  color: color ?? c.surface,
  borderRadius: radius ?? Radii.lgAll,
  boxShadow: Shadows.object(c),
  border: c.brightness == Brightness.dark
      ? Border.all(color: c.glassBorder)
      : null,
);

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

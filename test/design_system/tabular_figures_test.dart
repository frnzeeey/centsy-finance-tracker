import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Gate for the typeface (Montserrat in R1, Manrope in redesign v2): money styles must render
/// with equal-width (tabular) digits so amounts align in lists.
void main() {
  double width(String text, TextStyle style) {
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = p.width;
    p.dispose();
    return w;
  }

  final money = buildCentsyTheme(Brightness.light).extension<CentsyText>()!;

  test('money styles: "111.11" and "888.88" are equally wide', () {
    for (final s in [
      money.moneyHero,
      money.moneyDisplay,
      money.moneyTitle,
      money.moneyBody,
      money.moneySmall,
    ]) {
      expect(s.fontFamily, centsyFontFamily);
      expect(width('111,111.11', s), closeTo(width('888,888.88', s), 0.01));
    }
  });

  test('without tabular figures the widths differ (the feature is active)', () {
    final proportional = money.moneyTitle.copyWith(fontFeatures: const []);
    expect(
      (width('111,111.11', proportional) - width('888,888.88', proportional))
          .abs(),
      greaterThan(1),
    );
  });
}

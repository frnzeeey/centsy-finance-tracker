import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Regression (M1.4 review): three amounts side by side were cut off at
/// 390 px. StatGroup stacks them when each would be narrower than 170 px.
void main() {
  final items = [
    StatItem(
      'Money in',
      Money(3650000, Currencies.php),
      role: MoneyRole.income,
    ),
    StatItem('Spent', Money(1877600, Currencies.php), role: MoneyRole.expense),
    StatItem('Cash flow', Money(1772400, Currencies.php)),
  ];

  Future<void> pumpWidth(WidgetTester tester, double width) =>
      tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: StatGroup(items: items),
              ),
            ),
          ),
        ),
      );

  testWidgets('narrow: stacked rows, amounts fully visible', (tester) async {
    await pumpWidth(tester, 326);
    expect(find.byType(StatTile), findsNothing);
    expect(find.text('+₱36,500.00'), findsOneWidget);
    // Each amount fits: its rendered width is within the group.
    for (final t in ['+₱36,500.00', '−₱18,776.00', '₱17,724.00']) {
      expect(tester.getRect(find.text(t)).right, lessThanOrEqualTo(326));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide: side by side tiles', (tester) async {
    await pumpWidth(tester, 600);
    expect(find.byType(StatTile), findsNWidgets(3));
  });

  // M7.5, phone at 200 % text and the largest display size: in a label /
  // amount row the label got so little width that "Net worth" broke as
  // "Net / wor / th". Too narrow for a row, the label goes above its
  // amount, and no word is split.
  testWidgets('200 % text, narrow: labels above amounts, no word split', (
    tester,
  ) async {
    const width = 222.0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCentsyTheme(Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: StatGroup(
                  items: [
                    StatItem('Owed on cards & loans', Money(0, Currencies.php)),
                    StatItem('Net worth', Money(1062500, Currencies.php)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    for (final label in ['Owed on cards & loans', 'Net worth']) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
      for (final m in RegExp(r'\S+').allMatches(label)) {
        final tops = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: m.start, extentOffset: m.end),
            )
            .map((b) => b.top)
            .toSet();
        expect(tops, hasLength(1), reason: '"${m[0]}" in "$label" is split');
      }
      final amount = find.text(label == 'Net worth' ? '₱10,625.00' : '₱0.00');
      expect(tester.getRect(amount).right, lessThanOrEqualTo(width));
      // "Net worth" has no room beside its wide amount: it goes above.
      // ("Owed on cards & loans" fits beside "₱0.00", word by word.)
      if (label == 'Net worth') {
        expect(
          tester.getRect(amount).top,
          greaterThanOrEqualTo(tester.getRect(find.text(label)).bottom),
        );
      }
    }
  });
}

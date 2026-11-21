import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Regression (M1.4 review): three amounts side by side were cut off at
/// 390 px. StatGroup stacks them when each would be narrower than 156 px.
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
}

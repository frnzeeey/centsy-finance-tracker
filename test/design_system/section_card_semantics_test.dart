import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Regression (M1.4): Card merges descendants into one screen-reader node
/// by default, so a whole budget/history section was read as one label.
void main() {
  testWidgets('SectionCard keeps rows as separate accessible nodes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCentsyTheme(Brightness.light),
        home: const Scaffold(
          body: SectionCard(
            title: 'History',
            child: Column(children: [Text('Jollibee'), Text('Grab')]),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Jollibee'), findsOneWidget);
    expect(find.bySemanticsLabel('Grab'), findsOneWidget);
    expect(find.bySemanticsLabel('History'), findsOneWidget);
  });
}

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The amount field is one stop for screen readers, named with its label
/// and the currency (M7.5: TalkBack stopped on the "₱ " prefix alone, then
/// on the field, which said "Amount" without the currency).
void main() {
  for (final plain in [false, true]) {
    for (final empty in [true, false]) {
      testWidgets('plain: $plain, empty: $empty: one node, label and '
          'currency', (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCentsyTheme(Brightness.light),
            home: Scaffold(
              body: AmountInput(
                currency: Currencies.php,
                label: 'Amount',
                plain: plain,
                initialValue: empty ? null : Money(1250, Currencies.php),
                onChanged: (_) {},
              ),
            ),
          ),
        );
        final field = tester.getSemantics(find.byType(EditableText));
        // The label first, then the currency.
        expect(field.label, matches(RegExp(r'^Amount\W+Philippine Peso$')));
        expect(find.bySemanticsLabel(RegExp(r'^\s*₱\s*$')), findsNothing);
        // The symbol is still drawn.
        expect(find.textContaining('₱'), findsWidgets);
        semantics.dispose();
      });
    }
  }

  testWidgets('without a label: the currency alone', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCentsyTheme(Brightness.light),
        home: Scaffold(
          body: AmountInput(
            currency: Currencies.jpy,
            compact: true,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    final field = tester.getSemantics(find.byType(EditableText));
    // The currency, then the placeholder Flutter adds without a label.
    expect(field.label, 'Japanese Yen\n0');
    semantics.dispose();
  });
}

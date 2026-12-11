import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A list group's rows are each one node for screen readers, apart from
/// the header, however many there are (M7.5: a day in Activity with one
/// transaction was read as "Thu, Nov 19, spent that day …, Meralco …",
/// all one button).
void main() {
  for (final count in [1, 2]) {
    testWidgets('$count row(s): each row is its own node, without the '
        'header', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: Scaffold(
            // A list item, as each day in Activity is: a container.
            body: ListView(
              children: [
                ListGroup(
                  title: 'Thu, Nov 19',
                  trailing: const Text('₱2,410.00'),
                  children: [
                    for (var i = 0; i < count; i++)
                      // Like a transaction row: an InkWell, no container.
                      InkWell(
                        onTap: () {},
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Row $i'),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      for (var i = 0; i < count; i++) {
        final row = tester.getSemantics(find.bySemanticsLabel('Row $i'));
        expect(row.label, 'Row $i');
        expect(row.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      }
      expect(find.bySemanticsLabel(RegExp('Nov 19.*Row')), findsNothing);
      semantics.dispose();
    });
  }
}

import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The dimmed area around a sheet is "Close" to screen readers, not
/// Flutter's "Scrim" (found with TalkBack, M7.5).
void main() {
  for (final glass in [false, true]) {
    testWidgets('${glass ? 'glass' : 'plain'} sheet: the backdrop is "Close"'
        ' and closes it', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCentsySheet<void>(
                context: context,
                glass: glass,
                builder: (_) => const SizedBox(height: 200, child: Text('Hi')),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Scrim'), findsNothing);
      final close = tester.getSemantics(find.bySemanticsLabel('Close'));
      close.owner!.performAction(close.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(find.text('Hi'), findsNothing);
      semantics.dispose();
    });
  }
}

import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The floating save bar on form pages (account, debt, recurring, Add).
void main() {
  /// A tall form on the phone it was found on (393 × 886 dp), with the
  /// keyboard up ([keyboard] dp) or not.
  Future<void> pump(WidgetTester tester, {double keyboard = 0}) async {
    tester.view
      ..physicalSize = const Size(393, 886)
      ..devicePixelRatio = 1
      ..viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCentsyTheme(Brightness.dark),
        home: SaveBarScaffold(
          appBar: AppBar(title: const Text('New account')),
          actions: [
            Expanded(
              child: FilledButton(
                onPressed: () {},
                child: const Text('Add account'),
              ),
            ),
          ],
          body: Column(
            children: [
              for (var i = 0; i < 16; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.md),
                  child: TextField(
                    decoration: InputDecoration(labelText: 'Field $i'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(int i) => find.widgetWithText(TextField, 'Field $i');
  Rect bar(WidgetTester tester) => tester.getRect(find.byType(GlassToolbar));

  testWidgets('keyboard up: the field being typed in is above the bar, not '
      'under it (M7.5, a phone)', (tester) async {
    await pump(tester, keyboard: 330);
    for (final i in [5, 7, 11, 15]) {
      await tester.showKeyboard(field(i));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(field(i)).bottom,
        lessThanOrEqualTo(bar(tester).top),
        reason: 'Field $i under the bar',
      );
    }
    // The bar sits on the keyboard.
    expect(bar(tester).bottom, 886 - 330 - Space.lg);
  });

  testWidgets('keyboard down: the form scrolls under the glass bar, and its '
      'end clears it', (tester) async {
    await pump(tester);
    expect(
      tester.getRect(find.byType(Scrollable).first).bottom,
      greaterThan(bar(tester).bottom),
      reason: 'content passes under the glass',
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.getRect(field(15)).bottom, lessThan(bar(tester).top));
  });
}

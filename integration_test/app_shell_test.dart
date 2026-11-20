// Smoke test of the real app shell on a device: the layout must match the
// actual window size (phone → bottom bar; 1280×800 desktop window →
// sidebar), and navigation must work with real input.
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/layout/window_size.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shell layout matches the real window and navigates', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: CentsyApp()));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold).first);
    final size = MediaQuery.sizeOf(context);
    final cls = WindowSizeClass.of(context);
    debugPrint(
      'SHELL window=${size.width.round()}x${size.height.round()} class=${cls.name}',
    );

    switch (cls) {
      case WindowSizeClass.compact:
        expect(find.byType(NavigationBar), findsOneWidget);
        await tester.tap(find.text('Transactions'));
      case WindowSizeClass.medium:
        expect(find.byType(NavigationRail), findsOneWidget);
        await tester.tap(find.text('Transactions'));
      case WindowSizeClass.expanded || WindowSizeClass.large:
        final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
        expect(rail.extended, isTrue);
        await tester.tap(find.text('Transactions').first);
    }
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Transactions'), findsOneWidget);
  });
}

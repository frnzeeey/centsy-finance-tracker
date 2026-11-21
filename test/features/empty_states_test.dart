import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/onboarding/application/onboarding_service.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// What a brand-new user sees: honest empty states, never sample figures.
void main() {
  Future<ProviderContainer> pumpNewUser(
    WidgetTester tester, {
    String? location,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = emptyDatabase();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: appOverrides(db, location: location),
    );
    addTearDown(container.dispose);
    await container.read(databaseProvider.future);
    await container
        .read(onboardingServiceProvider)
        .complete(const OnboardingChoices(), today: sampleToday);
    container.invalidate(sessionProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('dashboard: zero figures, no recent, hidden plans', (
    tester,
  ) async {
    await pumpNewUser(tester);
    expect(find.text('₱0.00'), findsWidgets);
    expect(find.text('No transactions yet'), findsOneWidget);
    expect(find.text('Nothing spent yet this month.'), findsOneWidget);
    expect(find.text('Coming up'), findsNothing);
    expect(find.text('Sample data'), findsNothing);
  });

  testWidgets('transactions: an empty state that leads to Add', (tester) async {
    await pumpNewUser(tester, location: '/transactions');
    expect(find.text('No transactions yet'), findsOneWidget);
    await tester.tap(find.text('Add a transaction'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'New transaction'), findsOneWidget);
  });

  testWidgets('add without any account asks for one first', (tester) async {
    final container = await pumpNewUser(tester, location: '/accounts');
    // Onboarding was skipped: the only account is the unused Cash wallet.
    final cash = (await container.read(accountStatesProvider.future)).single;
    await container
        .read(accountRepositoryProvider)
        .delete(container.read(profileIdProvider), cash.id);
    await tester.pumpAndSettle();
    expect(find.text('No accounts yet'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add an account first'), findsOneWidget);
  });
}

// M3.1 acceptance (MASTER_ROADMAP): a first transaction can be recorded
// within 60 s of first launch, with no account creation and no network.
//
//   flutter test integration_test/first_transaction_test.dart -d <device>
//
// Uses its own database file and key name, so the app's real data on the
// device is untouched.
import 'dart:io';

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/startup_screens.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/onboarding/presentation/onboarding_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('fresh install to first recorded expense in under 60 s', (
    tester,
  ) async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'integration_test'),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'first_run.db'));
    for (final f in [
      file,
      File('${file.path}-wal'),
      File('${file.path}-shm'),
    ]) {
      if (f.existsSync()) await f.delete();
    }
    final keyStore = SecureStorageDatabaseKeyStore(
      keyName: 'centsy.integration_test.first_run.key',
    );

    final clock = Stopwatch()..start();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async {
            final db = await CentsyDatabase.open(file, keyStore);
            ref.onDispose(db.close);
            return db;
          }),
        ],
        child: const CentsyApp(),
      ),
    );
    // The database opens and writes on a background isolate (real I/O),
    // which pumpAndSettle does not wait for: wait for each state.
    // Per-step timings, printed to diagnose a slow run.
    void step(String name) =>
        debugPrint('STEP $name at ${clock.elapsedMilliseconds} ms');

    Future<void> waitFor(Finder f) async {
      for (var i = 0; i < 200 && f.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.byType(StartupErrorScreen),
        findsNothing,
        reason: 'the database failed to open',
      );
      expect(f, findsWidgets);
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await waitFor(find.byType(OnboardingScreen));
    step('onboarding shown');

    // The quickest path a new user can take: skip setup, record a lunch.
    await tap(find.text('Skip setup'));
    await waitFor(find.text('Available to spend'));
    step('dashboard shown');
    // The dashboard's Expense quick action exists on every layout.
    await tap(find.text('Expense'));
    await waitFor(find.widgetWithText(CategoryTile, 'Food'));
    step('add screen shown');
    await tester.enterText(find.byType(TextField).first, '250');
    await tester.pumpAndSettle();
    // On a short phone with the keyboard up (Android 7, 411 × 683), the
    // grid sits under the floating Save bar: scroll it up, as a person
    // would, before tapping.
    final food = find.widgetWithText(CategoryTile, 'Food');
    await tester.ensureVisible(food);
    await tester.pumpAndSettle();
    await tap(food);
    step('form filled');
    await tap(find.widgetWithText(FilledButton, 'Save'));
    await waitFor(find.text('Expense saved'));
    clock.stop();

    await waitFor(find.text('−₱250.00'));
    // Recorded in the encrypted database and shown at once.
    expect(find.text('−₱250.00'), findsWidgets);
    expect(find.text('No transactions yet'), findsNothing);
    debugPrint('FIRST_TRANSACTION_MS=${clock.elapsedMilliseconds}');
    expect(clock.elapsed, lessThan(const Duration(seconds: 60)));
  });
}

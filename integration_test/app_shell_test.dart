// Smoke test of the real app shell on a device: the layout must match the
// actual window size (phone → bottom bar; 1280×800 desktop window →
// sidebar), and navigation must work with real input. Uses its own
// database file and key name (a profile, 50 seeded transactions, onboarding done), so the
// app's real data on the device is untouched and its state does not
// matter.
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/layout/window_size.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../test/support/large_ledger.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shell layout matches the real window and navigates', (
    tester,
  ) async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'integration_test'),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'app_shell.db'));
    for (final f in [
      file,
      File('${file.path}-wal'),
      File('${file.path}-shm'),
    ]) {
      if (f.existsSync()) await f.delete();
    }
    final db = await CentsyDatabase.open(
      file,
      SecureStorageDatabaseKeyStore(
        keyName: 'centsy.integration_test.app_shell.key',
      ),
    );
    await seedLargeLedger(db, transactions: 50);
    await SettingsRepository(
      db,
      clock: const SystemClock(),
    ).write(SettingKeys.onboardingComplete, 'true');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWith((ref) async => db)],
        child: const CentsyApp(),
      ),
    );
    // Real I/O on a background isolate: wait for the shell, not settle.
    final shell = find.byWidgetPredicate(
      (w) => w is NavigationBar || w is NavigationRail,
    );
    for (var i = 0; i < 200 && shell.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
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
        await tester.tap(find.text('Activity'));
      case WindowSizeClass.medium:
        expect(find.byType(NavigationRail), findsOneWidget);
        await tester.tap(find.text('Activity'));
      case WindowSizeClass.expanded || WindowSizeClass.large:
        final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
        expect(rail.extended, isTrue);
        await tester.tap(find.text('Activity').first);
    }
    await tester.pumpAndSettle();
    expect(find.byType(GlassHeader), findsOneWidget);
    // The database stays open: live queries still use it until teardown.
  });
}

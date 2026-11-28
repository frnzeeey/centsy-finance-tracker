import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/account_screen.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:centsy_finance_tracker/features/sync/presentation/sync_review_screen.dart';
import 'package:drift/drift.dart' show Value, Variable, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_sync_server.dart';

const phone = Size(390, 2400);
const user = 'user-1'; // FakeAuthService's account
const ana = SignedInAccount(userId: user, email: 'ana@mail.ph');

/// Sync review on screen (M5.4b): held items reached from the Sync card,
/// both versions shown, each choice applied and uploaded, and the log of
/// what settled by itself. This device is the running app; another
/// device on the same account edits the same records through
/// FakeSyncServer.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late SeededApp app;
  late FakeSyncServer server;
  late FakeAuthService auth;
  late CentsyDatabase other;
  late SyncService otherSync;
  late String tx;

  Future<void> pump(WidgetTester tester, {Size size = phone}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    server = FakeSyncServer();
    auth = FakeAuthService(account: ana);
    await SyncStore(
      app.db,
      clock: sampleClock,
      ids: ids(),
    ).enable(app.profileId, user);
    tx = app.transactionIds.values.first;
    final container = ProviderContainer(
      overrides: appOverrides(
        app.db,
        location: accountPath,
        auth: auth,
        syncApi: server.api(user),
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      auth.dispose();
      await app.db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle(); // syncs on start: everything uploaded

    // The other device joins and gets a copy.
    other = emptyDatabase();
    addTearDown(other.close);
    final otherClock = FixedClock(sampleClock.millis + 5000);
    final otherStore = SyncStore(
      other,
      clock: otherClock,
      ids: UuidV7Generator(clock: otherClock),
    );
    await tester.runAsync(() async {
      await otherStore.link(user);
      otherSync = SyncService(
        otherStore,
        server.api(user),
        currentUserId: () => user,
      );
      await otherSync.syncNow();
    });
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder button(String label) => find.widgetWithText(FilledButton, label);
  Finder outlined(String label) => find.widgetWithText(OutlinedButton, label);
  Finder inDialog(String label) =>
      find.descendant(of: find.byType(GlassDialog), matching: button(label));

  /// An edit made [at] ms after the sample clock, captured for sync.
  Future<void> edit(
    WidgetTester tester,
    CentsyDatabase db,
    String table,
    String id,
    String set, {
    required int at,
  }) => tester.runAsync(
    () => db.customStatement(
      'UPDATE $table SET $set, updated_at = ? WHERE id = ?',
      [sampleClock.millis + 1000000 + at, id],
    ),
  );

  Future<Object?> cell(String table, String column, String id) async =>
      (await app.db
              .customSelect(
                'SELECT $column AS v FROM $table WHERE id = ?',
                variables: [Variable(id)],
              )
              .getSingle())
          .data['v'];

  /// Both devices change the transaction's memo; the other syncs first,
  /// so this device holds a conflict. Opens the review from the card.
  Future<void> transactionConflict(WidgetTester tester) async {
    await edit(tester, other, 'transactions', tx, "memo = 'from B'", at: 2);
    await tester.runAsync(otherSync.syncNow);
    await edit(tester, app.db, 'transactions', tx, "memo = 'from A'", at: 1);
    await tap(tester, button('Sync now'));
    expect(find.textContaining('1 item needs your review'), findsOneWidget);
    await tap(tester, button('Review'));
    expect(find.text('Sync review'), findsOneWidget);
  }

  Map<String, Object?> onServer(String entity, String id) =>
      (server.record(user, entity, id)!['payload']! as Map)
          .cast<String, Object?>();

  testWidgets('a conflict shows both versions; keep both keeps theirs and '
      'adds mine as a new uncleared transaction', (tester) async {
    await pump(tester);
    await transactionConflict(tester);

    expect(find.textContaining('Transaction · '), findsOneWidget);
    expect(
      find.textContaining('Changed on this device and on another'),
      findsOneWidget,
    );
    expect(find.text('This device'), findsOneWidget);
    expect(find.text('Other device'), findsOneWidget);
    expect(find.text('from A'), findsOneWidget);
    expect(find.text('from B'), findsOneWidget);
    expect(find.bySemanticsLabel('Memo: from A, different'), findsOneWidget);
    expect(find.bySemanticsLabel('Memo: from B, different'), findsOneWidget);
    expect(button('Keep both'), findsOneWidget);
    expect(outlined("Keep this device's"), findsOneWidget);
    expect(outlined("Keep the other device's"), findsOneWidget);

    final before = await app.db.select(app.db.transactionTable).get();
    await tap(tester, button('Keep both'));
    expect(
      find.text('Kept both. The copy is a new transaction, not yet cleared.'),
      findsOneWidget,
    );
    expect(find.textContaining('Nothing is waiting for you'), findsOneWidget);
    expect(await cell('transactions', 'memo', tx), 'from B');
    final after = await app.db.select(app.db.transactionTable).get();
    expect(after, hasLength(before.length + 1));
    final copy = after.singleWhere((t) => before.every((b) => b.id != t.id));
    expect(copy.memo, 'from A');
    // Uploaded in the background.
    await tester.pumpAndSettle();
    expect(onServer('transaction', copy.id)['memo'], 'from A');
    expect(onServer('transaction', tx)['memo'], 'from B');
  });

  testWidgets("keep this device's asks first, then replaces theirs "
      'everywhere', (tester) async {
    await pump(tester);
    await transactionConflict(tester);

    await tap(tester, outlined("Keep this device's"));
    expect(find.text("Keep this device's version?"), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Cancel'));
    expect(find.text('from B'), findsOneWidget, reason: 'nothing changed');

    await tap(tester, outlined("Keep this device's"));
    await tap(tester, inDialog("Keep this device's"));
    expect(find.text('Done. Your choice is being uploaded.'), findsOneWidget);
    expect(find.textContaining('Nothing is waiting for you'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(await cell('transactions', 'memo', tx), 'from A');
    expect(onServer('transaction', tx)['memo'], 'from A');
  });

  testWidgets("keep the other device's drops the change made here", (
    tester,
  ) async {
    await pump(tester);
    await transactionConflict(tester);

    await tap(tester, outlined("Keep the other device's"));
    expect(find.textContaining('The change made here is lost'), findsOneWidget);
    await tap(tester, inDialog("Keep the other device's"));
    expect(find.textContaining('Nothing is waiting for you'), findsOneWidget);
    expect(await cell('transactions', 'memo', tx), 'from B');
    expect(
      await app.db.select(app.db.syncOutboxTable).get(),
      isEmpty,
      reason: 'nothing left to upload',
    );
  });

  testWidgets('deleted on the other device and changed here: said so, the '
      'other side shown as deleted', (tester) async {
    await pump(tester);
    await edit(
      tester,
      other,
      'transactions',
      tx,
      'deleted_at = ${sampleClock.millis + 1000002}',
      at: 2,
    );
    await tester.runAsync(otherSync.syncNow);
    await edit(tester, app.db, 'transactions', tx, "memo = 'from A'", at: 1);
    await tap(tester, button('Sync now'));
    await tap(tester, button('Review'));
    expect(
      find.textContaining('Deleted on another device and changed on this one'),
      findsOneWidget,
    );
    expect(find.text('Deleted.'), findsOneWidget);
    expect(button('Keep both'), findsOneWidget);
  });

  testWidgets('what settled by itself is in the log, reached from the card', (
    tester,
  ) async {
    await pump(tester);
    // A category renamed on both: the other device's later name wins.
    final category = (await app.db.select(app.db.categoryTable).get()).first.id;
    await edit(tester, app.db, 'categories', category, "name = 'Mine'", at: 1);
    await edit(tester, other, 'categories', category, "name = 'Theirs'", at: 2);
    await tester.runAsync(otherSync.syncNow);
    await tap(tester, button('Sync now'));
    expect(find.textContaining('needs your review'), findsNothing);

    await tap(tester, find.widgetWithText(TextButton, 'Sync log'));
    expect(find.textContaining('Nothing is waiting for you'), findsOneWidget);
    expect(find.text('Category · Theirs'), findsOneWidget);
    expect(
      find.textContaining("Kept the other device's later edit, just now"),
      findsOneWidget,
    );
    expect(await cell('categories', 'name', category), 'Theirs');
  });

  testWidgets('different fields changed on both devices are combined and '
      'logged as such (M5.4c)', (tester) async {
    await pump(tester);
    final category = (await app.db.select(app.db.categoryTable).get()).first.id;
    await edit(tester, app.db, 'categories', category, 'color = 255', at: 1);
    await edit(tester, other, 'categories', category, "name = 'Theirs'", at: 2);
    await tester.runAsync(otherSync.syncNow);
    await tap(tester, button('Sync now'));
    expect(find.textContaining('needs your review'), findsNothing);

    await tap(tester, find.widgetWithText(TextButton, 'Sync log'));
    expect(find.text('Category · Theirs'), findsOneWidget);
    expect(
      find.textContaining('Combined the changes from both devices, just now'),
      findsOneWidget,
    );
    expect(await cell('categories', 'name', category), 'Theirs');
    expect(await cell('categories', 'color', category), 255);
  });

  testWidgets('a refused change can be dismissed', (tester) async {
    await pump(tester);
    final account = app.accountIds.values.first;
    await tester.runAsync(
      () => app.db
          .into(app.db.syncConflictTable)
          .insert(
            SyncConflictTableCompanion.insert(
              id: ids().newId(),
              entity: 'account',
              entityId: account,
              kind: 'rejected',
              reason: const Value('payload_too_large'),
              detectedAt: sampleClock.millis,
            ),
          ),
    );
    await tester.pumpAndSettle();
    await tap(tester, button('Review'));
    expect(
      find.textContaining("The server didn't accept the change"),
      findsOneWidget,
    );
    expect(find.textContaining("It's too large to upload."), findsOneWidget);
    expect(find.text('Other device'), findsNothing);
    expect(button('Send again'), findsOneWidget);

    await tap(tester, outlined('Dismiss'));
    expect(find.text('Dismiss this change?'), findsOneWidget);
    await tap(tester, inDialog('Dismiss'));
    expect(find.text('Dismissed'), findsOneWidget);
    expect(find.textContaining('Nothing is waiting for you'), findsOneWidget);
  });

  testWidgets('on a wide window the versions sit side by side', (tester) async {
    await pump(tester, size: const Size(1280, 2400));
    await transactionConflict(tester);
    final mine = tester.getTopLeft(find.text('This device'));
    final theirs = tester.getTopLeft(find.text('Other device'));
    expect(theirs.dy, mine.dy);
    expect(theirs.dx, greaterThan(mine.dx));
  });

  testWidgets('the page reads out cleanly', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await transactionConflict(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    // Text contrast is enforced on exact token pairs (contrast_test.dart):
    // Flutter's pixel-sampling textContrastGuideline reads anti-aliased
    // Manrope edges as 1.4:1 (see test/app/accessibility_test.dart).
    handle.dispose();
  });

  test('the review lives below Settings → Account', () {
    expect(syncReviewPath, startsWith(accountPath));
  });
}

IdGenerator ids() => UuidV7Generator(clock: sampleClock);

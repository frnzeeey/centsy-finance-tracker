import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/live_view_models.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/sample_data.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

Money php(int minor) => Money(minor, Currencies.php);

void main() {
  group('nextDueDate', () {
    test('this month when still ahead (or today), else next month', () {
      final today = CalendarDate(2026, 11, 21);
      expect(nextDueDate(25, today), CalendarDate(2026, 11, 25));
      expect(nextDueDate(21, today), today);
      expect(nextDueDate(5, today), CalendarDate(2026, 12, 5));
      expect(
        nextDueDate(5, CalendarDate(2026, 12, 20)),
        CalendarDate(2027, 1, 5),
        reason: 'across the year end',
      );
    });

    test('days past a month end fall on its last day', () {
      expect(
        nextDueDate(31, CalendarDate(2026, 11, 2)),
        CalendarDate(2026, 11, 30),
      );
      expect(
        nextDueDate(31, CalendarDate(2027, 2, 1)),
        CalendarDate(2027, 2, 28),
      );
    });
  });

  group('the sample dataset written through the real services', () {
    late SeededApp app;
    late ActivityQueryRepository q;
    setUp(() async {
      app = await SeededApp.create();
      q = ActivityQueryRepository(app.db);
    });
    tearDown(() => app.db.close());

    test('every account ends at its sample balance', () async {
      final states = await q.watchAccounts(app.profileId).first;
      for (final sample in SampleData.accounts) {
        final live = states.singleWhere(
          (s) => s.id == app.accountIds[sample.id],
        );
        final summary = accountSummaryOf(live, sampleToday);
        expect(summary.balance, sample.balance, reason: sample.name);
        expect(summary.name, sample.name);
        expect(summary.creditLimit, sample.creditLimit);
        expect(summary.dueOn, sample.dueOn, reason: '${sample.name} due');
      }
    });

    test('list rows read like the sample rows', () async {
      final activity = await q.watchActivity(app.profileId).first;
      final byId = {for (final a in activity) a.id: listItemOf(a)};
      for (final sample in SampleData.transactions) {
        final live = byId[app.transactionIds[sample.id]]!;
        expect(live.title, sample.title);
        expect(live.amount, sample.amount, reason: sample.title);
        expect(live.kind, sample.kind, reason: sample.title);
        expect(live.date, sample.date);
        expect(live.account, sample.account, reason: sample.title);
        if (sample.kind != TxKind.transfer) {
          expect(live.category, sample.category, reason: sample.title);
          expect(live.categoryIcon, isNotEmpty);
        }
        expect(live.note, sample.note);
      }
      // Opening balances are listed too, and never as income or spending.
      final openings = byId.values.where((t) => t.kind == TxKind.balance);
      expect(openings, hasLength(SampleData.accounts.length));
      expect(openings.map((t) => t.category).toSet(), {'Opening balance'});
    });

    test('card register: running balance after each row', () async {
      final card = app.accountIds['bdo-card']!;
      final state = (await q.watchAccounts(app.profileId).first).singleWhere(
        (s) => s.id == card,
      );
      final activity = await q
          .watchActivity(app.profileId, accountId: card)
          .first;
      final vm = accountDetailOf(state, activity, sampleToday);
      expect(
        [for (final r in vm.register) (r.transaction.title, r.balanceAfter)],
        [
          ('SM Supermarket', php(874000)),
          ('Lazada refund', php(639325)),
          ('Shopee', php(689225)),
          ('BDO card payment', php(499325)),
          ('Opening balance', php(999325)),
        ],
      );
    });
  });
}

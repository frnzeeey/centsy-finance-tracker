import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/recurring/application/recurring_service.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import '../../support/ledger_harness.dart';

CalendarDate d(String iso) => CalendarDate.parse(iso);

void main() {
  late LedgerHarness h;
  setUp(() async => h = await LedgerHarness.create());
  tearDown(() => h.db.close());

  final today = day; // 2026-11-21

  Matcher violation(RecurringViolation v) => throwsA(
    isA<RecurringValidationException>().having(
      (e) => e.violation,
      'violation',
      v,
    ),
  );

  RecurringInput rent({
    String name = 'Rent',
    TransactionType type = TransactionType.expense,
    String account = 'bpi',
    String? to,
    String? category = 'household',
    Money? amount,
    RecurrenceRule? rule,
    CalendarDate? startsOn,
    CalendarDate? endsOn,
    bool autoPost = true,
    int? remind,
  }) => RecurringInput(
    name: name,
    type: type,
    accountId: h.acct[account]!,
    toAccountId: to == null ? null : h.acct[to],
    categoryId: category == null ? null : h.cat[category],
    amount: amount ?? php(1500000),
    rule: rule ?? RecurrenceRule.monthly(day: 1),
    startsOn: startsOn ?? d('2026-01-01'),
    endsOn: endsOn,
    autoPost: autoPost,
    remindDaysBefore: remind,
    payee: '  Landlord  ',
  );

  Future<String> create(RecurringInput input, {RecurringRepository? repo}) {
    h.clock.advance(const Duration(seconds: 1));
    return (repo ?? h.recurring).create(h.profile, input, today: today);
  }

  Future<RecurringTemplate> template(String id) async =>
      (await h.recurring.find(h.profile, id))!;
  Future<int> occurrences(String id) => h.count(
    'transactions',
    "recurring_template_id = '$id' AND deleted_at IS NULL",
  );
  Future<GenerationReport> generate(CalendarDate on) =>
      h.recurringService.generateDue(h.profile, today: on);

  group('templates', () {
    test('created from today: earlier occurrences are not filled in', () async {
      final id = await create(rent(remind: 3));
      final t = await template(id);
      expect(t.name, 'Rent');
      expect(t.input.payee, 'Landlord');
      expect(t.amount, php(1500000));
      expect(t.nextDueOn, d('2026-12-01'));
      expect(t.accountName, 'bpi');
      expect(t.categoryName, 'household');
      expect(t.input.remindDaysBefore, 3);
      expect(t.active, isTrue);
      expect(t.missingReference, isFalse);
      expect(await occurrences(id), 0);
      // A future start is the first occurrence.
      final later = await create(
        rent(
          name: 'Gym',
          startsOn: d('2027-02-15'),
          rule: RecurrenceRule.monthly(),
        ),
      );
      expect((await template(later)).nextDueOn, d('2027-02-15'));
      // Next due first.
      expect((await h.recurring.watch(h.profile).first).map((t) => t.name), [
        'Rent',
        'Gym',
      ]);
    });

    test('refused with a reason', () async {
      final cases = <(RecurringInput, RecurringViolation)>[
        (rent(name: '  '), RecurringViolation.invalidName),
        (rent(name: 'x' * 101), RecurringViolation.invalidName),
        (rent(amount: php(0)), RecurringViolation.invalidAmount),
        (rent(account: 'usd'), RecurringViolation.invalidAmount),
        (rent(category: 'salary'), RecurringViolation.invalidDetails),
        (rent(category: null), RecurringViolation.invalidDetails),
        (
          rent(type: TransactionType.transfer, to: 'bpi', category: null),
          RecurringViolation.invalidDetails,
        ),
        (rent(type: TransactionType.refund), RecurringViolation.invalidDetails),
        (
          rent(startsOn: d('2026-06-01'), endsOn: d('2026-05-01')),
          RecurringViolation.invalidSchedule,
        ),
        // Ended before today: it would never occur.
        (
          rent(startsOn: d('2026-01-01'), endsOn: d('2026-06-30')),
          RecurringViolation.invalidSchedule,
        ),
        (rent(remind: 31), RecurringViolation.invalidSchedule),
      ];
      for (final (input, v) in cases) {
        await expectLater(create(input), violation(v), reason: '$v');
      }
      expect(await h.count('recurring_templates'), 0);
    });

    test('the database refuses mismatched references too', () async {
      await expectLater(
        h.db.customStatement(
          'INSERT INTO recurring_templates (id, profile_id, name, type, '
          'account_id, category_id, amount_minor, currency_code, rule, '
          "starts_on, created_at, updated_at) VALUES (?, ?, 'X', 'expense', "
          "?, ?, 100, 'PHP', 'FREQ=MONTHLY;INTERVAL=1', '2026-11-01', 1, 1)",
          [h.ids.newId(), h.profile, h.acct['usd'], h.cat['food']],
        ),
        throwsA(isA<SqliteException>()),
        reason: 'USD account, PHP template',
      );
      await expectLater(
        h.db.customStatement(
          'INSERT INTO recurring_templates (id, profile_id, name, type, '
          'account_id, category_id, amount_minor, currency_code, rule, '
          "starts_on, created_at, updated_at) VALUES (?, ?, 'X', 'expense', "
          "?, ?, 100, 'PHP', 'FREQ=MONTHLY;INTERVAL=1', '2026-11-01', 1, 1)",
          [h.ids.newId(), h.profile, h.acct['cash'], h.cat['salary']],
        ),
        throwsA(isA<SqliteException>()),
        reason: 'income category on an expense',
      );
    });
  });

  group('automatic generation', () {
    test('records due occurrences once; running again adds nothing', () async {
      final id = await create(rent());
      final bpi = await h.ledger('bpi');
      expect((await generate(today)).recorded, isEmpty, reason: 'not due');

      final report = await generate(d('2027-02-10'));
      expect(report.failed, isEmpty);
      expect(report.recorded, [
        for (final date in ['2026-12-01', '2027-01-01', '2027-02-01'])
          RecurringCalculator.occurrenceId(id, d(date)),
      ]);
      expect(await occurrences(id), 3);
      expect(await h.ledger('bpi'), bpi - 3 * 1500000);
      expect(await h.categoryTotal('household'), 3 * 1500000);
      expect((await template(id)).nextDueOn, d('2027-03-01'));
      final row = await h.repo.findTransaction(
        h.profile,
        report.recorded.first,
      );
      expect(row!.occurredOn, '2026-12-01');
      expect(row.payee, 'Landlord');
      expect(row.recurringOccurrenceKey, '$id:2026-12-01');

      expect((await generate(d('2027-02-10'))).recorded, isEmpty);
      expect(await occurrences(id), 3);
      expect(await h.integrityProblems(), isEmpty);
    });

    test('no duplicates after a restart with a stale cursor, or when two '
        'runs overlap', () async {
      final id = await create(rent());
      await generate(d('2027-01-15'));
      // As if the app died before saving the cursor: it is back at the
      // first occurrence, and a fresh service runs.
      await h.recurring.setNextDue(id, d('2026-12-01'));
      final restarted = RecurringService(h.recurring, h.service, h.repo);
      final report = await restarted.generateDue(
        h.profile,
        today: d('2027-01-15'),
      );
      expect(report.recorded, isEmpty);
      expect(await occurrences(id), 2);
      expect((await template(id)).nextDueOn, d('2027-02-01'));

      // Two runs at once (start and resume racing).
      await Future.wait([
        generate(d('2027-04-15')),
        restarted.generateDue(h.profile, today: d('2027-04-15')),
      ]);
      expect(await occurrences(id), 5);
      expect(await h.count('transactions', "recurring_template_id = '$id'"), 5);
    });

    test('a deleted occurrence stays deleted (it was skipped)', () async {
      final id = await create(rent());
      final first = (await generate(d('2026-12-05'))).recorded.single;
      await h.service.delete(h.profile, first);
      await h.recurring.setNextDue(id, d('2026-12-01'));
      expect((await generate(d('2026-12-05'))).recorded, isEmpty);
      expect(await occurrences(id), 0);
    });

    test('transfers and income; manual templates wait', () async {
      final save = await create(
        rent(
          name: 'Savings',
          type: TransactionType.transfer,
          account: 'bpi',
          to: 'gcash',
          category: null,
          amount: php(200000),
          rule: RecurrenceRule.weekly(weekdays: {5}),
        ),
      );
      final pay = await create(
        rent(
          name: 'Salary',
          type: TransactionType.income,
          category: 'salary',
          amount: php(3000000),
          rule: RecurrenceRule.monthly(day: 15),
        ),
      );
      final manual = await create(rent(name: 'Water', autoPost: false));
      final gcash = await h.ledger('gcash');
      final report = await generate(d('2026-12-15'));
      expect(report.failed, isEmpty);
      // Fridays Nov 27 – Dec 11, and Dec 15.
      expect(await occurrences(save), 3);
      expect(await occurrences(pay), 1);
      expect(await occurrences(manual), 0);
      expect(await h.ledger('gcash'), gcash + 3 * 200000);
      expect(await h.categoryTotal('salary'), -3000000);
      expect((await template(manual)).nextDueOn, d('2026-12-01'));
    });

    test(
      'a deleted category: reported, nothing lost, recorded once fixed',
      () async {
        final id = await create(rent());
        await h.db.customStatement(
          'UPDATE categories SET deleted_at = 1, updated_at = updated_at '
          'WHERE id = ?',
          [h.cat['household']],
        );
        final other = await create(rent(name: 'Phone', category: 'food'));
        final report = await generate(d('2027-01-02'));
        expect(report.failed.keys, [id]);
        expect(report.failed[id], LedgerViolation.missingReference);
        expect(
          report.recorded,
          hasLength(2),
          reason: 'other template recorded',
        );
        expect(await occurrences(other), 2);
        final t = await template(id);
        expect(t.missingReference, isTrue);
        expect(t.nextDueOn, d('2026-12-01'));
        // Still pausable with the category gone.
        await h.recurring.setPaused(h.profile, id, paused: true, today: today);

        // Fixed: a live category again, resumed from the day of the fix.
        await h.recurring.setPaused(h.profile, id, paused: false, today: today);
        await h.recurring.update(
          h.profile,
          id,
          rent(category: 'groceries'),
          today: today,
        );
        expect((await generate(d('2027-01-02'))).failed, isEmpty);
        expect(await occurrences(id), 2);
      },
    );
  });

  group('record and skip', () {
    test('record the next one with a different amount; undo; record '
        'again', () async {
      final id = await create(rent(name: 'Electricity', autoPost: false));
      final rec = await h.recurringService.recordNext(
        h.profile,
        id,
        dueOn: d('2026-12-01'),
        today: today,
        amount: php(234567),
      );
      expect(
        rec.transactionId,
        RecurringCalculator.occurrenceId(id, d('2026-12-01')),
      );
      // Early: dated today, not in the future.
      final row = await h.repo.findTransaction(h.profile, rec.transactionId);
      expect(row!.occurredOn, today.toIso());
      expect(await h.categoryTotal('household'), 234567);
      expect((await template(id)).nextDueOn, d('2027-01-01'));

      // A stale second tap is refused, not recorded twice.
      await expectLater(
        h.recurringService.recordNext(
          h.profile,
          id,
          dueOn: d('2026-12-01'),
          today: today,
        ),
        violation(RecurringViolation.notDue),
      );

      await h.recurringService.undoRecord(h.profile, rec);
      expect(await occurrences(id), 0);
      expect((await template(id)).nextDueOn, d('2026-12-01'));

      // Recorded again: the same row comes back with the new amount.
      final again = await h.recurringService.recordNext(
        h.profile,
        id,
        dueOn: d('2026-12-01'),
        today: d('2026-12-03'),
        occurredOn: d('2026-12-02'),
      );
      expect(again.transactionId, rec.transactionId);
      expect(await occurrences(id), 1);
      expect(await h.count('transactions', "recurring_template_id = '$id'"), 1);
      expect(await h.categoryTotal('household'), 1500000);
      expect(
        (await h.repo.findTransaction(
          h.profile,
          again.transactionId,
        ))!.occurredOn,
        '2026-12-02',
      );
      expect(await h.integrityProblems(), isEmpty);
    });

    test('skip moves on without recording; restore undoes', () async {
      final id = await create(rent(autoPost: false));
      final before = await h.recurringService.skipNext(
        h.profile,
        id,
        dueOn: d('2026-12-01'),
      );
      expect((await template(id)).nextDueOn, d('2027-01-01'));
      expect(await occurrences(id), 0);
      await h.recurring.restore(h.profile, before);
      expect((await template(id)).nextDueOn, d('2026-12-01'));
      await expectLater(
        h.recurringService.skipNext(h.profile, id, dueOn: d('2027-01-01')),
        violation(RecurringViolation.notDue),
      );
      await expectLater(
        h.recurringService.recordNext(
          h.profile,
          id,
          dueOn: d('2026-12-01'),
          today: today,
          amount: usd(100),
        ),
        violation(RecurringViolation.invalidAmount),
      );
    });

    test('the last occurrence ends the template', () async {
      final id = await create(rent(autoPost: false, endsOn: d('2026-12-31')));
      await h.recurringService.recordNext(
        h.profile,
        id,
        dueOn: d('2026-12-01'),
        today: d('2026-12-01'),
      );
      final t = await template(id);
      expect(t.ended, isTrue);
      expect(t.active, isFalse);
      expect(await h.recurring.activeCount(h.profile), 0);
    });
  });

  group('edit, pause, delete', () {
    test('editing keeps the next date unless the schedule changes; no '
        'duplicate of a recorded day', () async {
      final id = await create(rent());
      final old = await h.recurring.update(
        h.profile,
        id,
        rent(amount: php(1600000)),
        today: today,
      );
      expect(old.amount, php(1500000));
      var t = await template(id);
      expect(t.amount, php(1600000));
      expect(t.nextDueOn, d('2026-12-01'));

      await generate(d('2026-12-01'));
      // Weekly from Dec 1: a new schedule restarts from today (Dec 1),
      // whose occurrence is already recorded, so it is not written again.
      await h.recurring.update(
        h.profile,
        id,
        rent(rule: RecurrenceRule.weekly(), startsOn: d('2026-12-01')),
        today: d('2026-12-01'),
      );
      t = await template(id);
      expect(t.nextDueOn, d('2026-12-01'));
      expect((await generate(d('2026-12-08'))).recorded, hasLength(1));
      expect(await occurrences(id), 2, reason: 'Dec 1 once, Dec 8');

      await h.recurring.restore(h.profile, old);
      t = await template(id);
      expect(t.amount, php(1500000));
      expect(t.input.rule, RecurrenceRule.monthly(day: 1));
    });

    test('paused templates are not recorded; resuming skips the gap', () async {
      final id = await create(rent());
      await h.recurring.setPaused(h.profile, id, paused: true, today: today);
      expect(await h.recurring.activeCount(h.profile), 0);
      expect((await generate(d('2027-03-15'))).recorded, isEmpty);
      await h.recurring.setPaused(
        h.profile,
        id,
        paused: false,
        today: d('2027-03-15'),
      );
      expect((await template(id)).nextDueOn, d('2027-04-01'));
      expect(await h.recurring.activeCount(h.profile), 1);
    });

    test(
      'deleting keeps recorded transactions; restore brings it back',
      () async {
        final id = await create(rent());
        await generate(d('2026-12-02'));
        final before = await h.recurring.delete(h.profile, id);
        expect(await h.recurring.find(h.profile, id), isNull);
        expect(await occurrences(id), 1);
        expect((await generate(d('2027-01-02'))).recorded, isEmpty);
        await h.recurring.restore(h.profile, before);
        expect((await template(id)).nextDueOn, d('2027-01-01'));
        await expectLater(
          h.recurring.delete(h.profile, h.ids.newId()),
          violation(RecurringViolation.notFound),
        );
      },
    );

    test('free limit: reported, enforced only when switched on', () async {
      for (final n in ['A', 'B', 'C', 'D']) {
        await create(rent(name: n));
      }
      expect(await h.recurring.activeCount(h.profile), 4, reason: 'stub');

      final strict = RecurringRepository(
        h.db,
        h.repo,
        clock: h.clock,
        ids: h.ids,
        entitlements: const EntitlementService(enforcesLimits: true),
      );
      await expectLater(
        create(rent(name: 'E'), repo: strict),
        violation(RecurringViolation.limitReached),
      );
      final ids = (await strict.watch(h.profile).first).map((t) => t.id);
      await strict.setPaused(h.profile, ids.first, paused: true, today: today);
      await strict.setPaused(h.profile, ids.last, paused: true, today: today);
      await create(rent(name: 'E'), repo: strict);
      await expectLater(
        strict.setPaused(h.profile, ids.first, paused: false, today: today),
        violation(RecurringViolation.limitReached),
      );
    });
  });

  test('occurrence key check: a template id of another profile', () async {
    final id = await create(rent());
    final other = await h.profiles.createProfile();
    await expectLater(
      h.db.customStatement(
        'INSERT INTO transactions (id, profile_id, type, occurred_on, '
        'recurring_template_id, recurring_occurrence_key, created_at, '
        "updated_at) VALUES (?, ?, 'expense', '2026-12-01', ?, ?, 1, 1)",
        [h.ids.newId(), other, id, '$id:2026-12-01'],
      ),
      throwsA(isA<SqliteException>()),
    );
    final rows = await h.db
        .customSelect(
          'SELECT count(*) AS c FROM transactions WHERE profile_id = ?',
          variables: [Variable.withString(other)],
        )
        .getSingle();
    expect(rows.read<int>('c'), 0);
  });
}

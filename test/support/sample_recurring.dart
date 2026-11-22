import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';

import 'app_harness.dart';

Money _php(int minor) => Money(minor, Currencies.php);

/// Sample recurring transactions on a [SeededApp] (today: Nov 21, 2026):
/// - Rent: ₱8,000 from BPI Savings on the 20th, confirmed by hand; due
///   since Nov 20 (created as of Nov 1); reminds on the due date.
/// - PLDT Fibr: ₱1,699 from BPI Savings on the 25th, automatic; reminds
///   a day before.
/// - Salary: ₱36,500 into BPI Savings on the 30th, automatic.
/// - Gym: ₱1,500 cash every Monday, paused.
/// - With [autoDue], also Netflix: ₱549 on the BDO card on the 21st,
///   automatic and due today (created as of Nov 1), so the app records it
///   when it starts.
/// Returns template ids by name.
Future<Map<String, String>> seedSampleRecurring(
  SeededApp app, {
  bool autoDue = false,
}) async {
  final clock = FixedClock(1763900000000);
  final ids = UuidV7Generator(clock: clock);
  final repo = RecurringRepository(
    app.db,
    LedgerRepository(app.db, clock: clock, ids: ids),
    clock: clock,
    ids: ids,
  );
  final categories = {
    for (final c in await app.db.select(app.db.categoryTable).get())
      c.name: c.id,
  };
  final p = app.profileId;
  final out = <String, String>{};
  Future<void> add(
    String name, {
    required String account,
    required String category,
    required int amount,
    required RecurrenceRule rule,
    TransactionType type = TransactionType.expense,
    bool autoPost = false,
    int? remind,
    CalendarDate? asOf,
  }) async {
    clock.advance(const Duration(seconds: 1));
    out[name] = await repo.create(
      p,
      RecurringInput(
        name: name,
        type: type,
        accountId: app.accountIds[account]!,
        categoryId: categories[category],
        amount: _php(amount),
        rule: rule,
        startsOn: CalendarDate(2026, 1, 1),
        autoPost: autoPost,
        remindDaysBefore: remind,
      ),
      today: asOf ?? sampleToday,
    );
  }

  await add(
    'Rent',
    account: 'bpi',
    category: 'Rent & Housing',
    amount: 800000,
    rule: RecurrenceRule.monthly(day: 20),
    remind: 0,
    asOf: CalendarDate(2026, 11, 1),
  );
  await add(
    'PLDT Fibr',
    account: 'bpi',
    category: 'Internet & Mobile Load',
    amount: 169900,
    rule: RecurrenceRule.monthly(day: 25),
    autoPost: true,
    remind: 1,
  );
  await add(
    'Salary',
    type: TransactionType.income,
    account: 'bpi',
    category: 'Salary',
    amount: 3650000,
    rule: RecurrenceRule.monthly(day: 30),
    autoPost: true,
  );
  await add(
    'Gym',
    account: 'cash',
    category: 'Personal Care',
    amount: 150000,
    rule: RecurrenceRule.weekly(weekdays: {1}),
  );
  clock.advance(const Duration(seconds: 1));
  await repo.setPaused(p, out['Gym']!, paused: true, today: sampleToday);
  if (autoDue) {
    await add(
      'Netflix',
      account: 'bdo-card',
      category: 'Entertainment',
      amount: 54900,
      rule: RecurrenceRule.monthly(day: 21),
      autoPost: true,
      asOf: CalendarDate(2026, 11, 1),
    );
  }
  return out;
}

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';

import 'app_harness.dart';

Money _php(int pesos) => Money(pesos * 100, Currencies.php);

/// Months before the sample month on a [SeededApp], for reports:
/// June–October 2026, each with salary into BPI Savings and spending on
/// rent, food, transport, bills and (some months) shopping. October also
/// has a groceries refund. Account balances change accordingly.
///
/// Totals per month (₱, income / expenses):
/// Jun 36,500 / 17,200 · Jul 36,500 / 19,850 · Aug 38,500 / 16,400 ·
/// Sep 36,500 / 21,300 · Oct 36,500 / 18,240.
Future<void> seedSampleHistory(SeededApp app) async {
  final clock = FixedClock(1763800000000);
  final ids = UuidV7Generator(clock: clock);
  final ledger = LedgerService(
    LedgerRepository(app.db, clock: clock, ids: ids),
  );
  final categories = {
    for (final c in await app.db.select(app.db.categoryTable).get())
      c.name: c.id,
  };
  final bpi = app.accountIds['bpi']!;
  final cash = app.accountIds['cash']!;
  final card = app.accountIds['bdo-card']!;

  Future<void> expense(int m, int d, String cat, int pesos, String acct) =>
      ledger.record(
        app.profileId,
        ExpenseDraft(
          accountId: acct,
          lines: [CategoryLine(categories[cat]!, _php(pesos))],
          occurredOn: CalendarDate(2026, m, d),
          payee: cat,
        ),
      );
  Future<void> income(int m, int d, String cat, int pesos) => ledger.record(
    app.profileId,
    IncomeDraft(
      accountId: bpi,
      lines: [CategoryLine(categories[cat]!, _php(pesos))],
      occurredOn: CalendarDate(2026, m, d),
      payee: cat,
    ),
  );

  // (month, food, transport, bills, shopping)
  const months = [
    (6, 4200, 1800, 3200, 0),
    (7, 4850, 2000, 3500, 1500),
    (8, 3900, 1700, 2800, 0),
    (9, 5100, 2200, 3600, 2400),
    (10, 4640, 1900, 3300, 650),
  ];
  for (final (m, food, transport, bills, shopping) in months) {
    await income(m, 15, 'Salary', 36500);
    await expense(m, 1, 'Rent & Housing', 8000, bpi);
    await expense(m, 6, 'Food', food, cash);
    await expense(m, 9, 'Transportation', transport, cash);
    await expense(m, 20, 'Bills & Utilities', bills, bpi);
    if (shopping > 0) await expense(m, 24, 'Shopping', shopping, card);
  }
  await income(8, 28, 'Freelance', 2000);
  // A refund in October: groceries (a child of Food) net of it.
  await expense(10, 12, 'Groceries', 300, cash);
  await ledger.record(
    app.profileId,
    RefundDraft(
      accountId: cash,
      lines: [CategoryLine(categories['Groceries']!, _php(550))],
      occurredOn: CalendarDate(2026, 10, 13),
      payee: 'Groceries',
    ),
  );
}

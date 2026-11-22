import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/debts/application/debt_service.dart';
import 'package:centsy_finance_tracker/features/debts/data/debt_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';

import 'app_harness.dart';

Money _php(int minor) => Money(minor, Currencies.php);

/// The debt service on [app]'s database, writing a second apart from
/// [startMillis] (the screens list debts by creation).
DebtService sampleDebtService(
  SeededApp app, {
  int startMillis = 1763900000000,
}) {
  final clock = _TickingClock(startMillis);
  final ids = UuidV7Generator(clock: clock);
  final ledgerRepo = LedgerRepository(app.db, clock: clock, ids: ids);
  return DebtService(
    DebtRepository(app.db, clock: clock, ids: ids),
    AccountRepository(app.db, clock: clock, ids: ids),
    LedgerService(ledgerRepo),
    ledgerRepo,
  );
}

/// Sample debts on a [SeededApp] (today: Nov 21, 2026):
/// - Juan, owed to you: lent ₱5,000 from BPI Savings on Nov 1; ₱2,000 received
///   into GCash on Nov 15 with ₱100 interest → ₱3,000 owed, 40 % paid,
///   due Dec 31, 2026.
/// - Home Credit, you owe: ₱12,000 owed from before (Oct 1), 3.5 % a
///   year; ₱1,500 paid from BPI Savings on Nov 10 with ₱300 interest →
///   ₱10,500 owed, due Nov 15, 2026 → overdue.
/// - Ana, owed to you: lent ₱1,000 from Maya, all received → paid back.
/// Returns debt ids by name.
Future<Map<String, String>> seedSampleDebts(SeededApp app) async {
  final service = sampleDebtService(app);
  final db = app.db;
  final p = app.profileId;
  final categories = {
    for (final c in await db.select(db.categoryTable).get()) c.name: c.id,
  };
  final ids = <String, String>{};
  ids['Juan'] = await service.create(
    profileId: p,
    direction: DebtDirection.owedToMe,
    counterparty: 'Juan',
    amount: _php(500000),
    occurredOn: CalendarDate(2026, 11, 1),
    viaAccountId: app.accountIds['bpi'],
    dueOn: CalendarDate(2026, 12, 31),
  );
  await service.recordPayment(
    profileId: p,
    debtId: ids['Juan']!,
    principal: _php(200000),
    accountId: app.accountIds['gcash']!,
    occurredOn: CalendarDate(2026, 11, 15),
    interest: _php(10000),
    interestCategoryId: categories['Interest & Rewards'],
    memo: 'First half',
  );
  ids['Home Credit'] = await service.create(
    profileId: p,
    direction: DebtDirection.iOwe,
    counterparty: 'Home Credit',
    amount: _php(1200000),
    occurredOn: CalendarDate(2026, 10, 1),
    interestRateBps: 350,
    dueOn: CalendarDate(2026, 11, 15),
    notes: 'Phone, 12 months',
  );
  await service.recordPayment(
    profileId: p,
    debtId: ids['Home Credit']!,
    principal: _php(150000),
    accountId: app.accountIds['bpi']!,
    occurredOn: CalendarDate(2026, 11, 10),
    interest: _php(30000),
    interestCategoryId: categories['Interest & Finance Charges'],
  );
  ids['Ana'] = await service.create(
    profileId: p,
    direction: DebtDirection.owedToMe,
    counterparty: 'Ana',
    amount: _php(100000),
    occurredOn: CalendarDate(2026, 11, 2),
    viaAccountId: app.accountIds['maya'],
  );
  await service.recordPayment(
    profileId: p,
    debtId: ids['Ana']!,
    principal: _php(100000),
    accountId: app.accountIds['maya']!,
    occurredOn: CalendarDate(2026, 11, 20),
  );
  return ids;
}

/// The account holding debt [debtId].
Future<String> debtAccountId(CentsyDatabase db, String debtId) async =>
    (await (db.select(
      db.debtTable,
    )..where((d) => d.id.equals(debtId))).getSingle()).accountId;

final class _TickingClock implements Clock {
  _TickingClock(this._millis);
  int _millis;

  @override
  int nowMillis() => _millis += 1000;
}

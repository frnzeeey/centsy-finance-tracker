import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/accounts/application/account_service.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';

import 'app_harness.dart';

Money _php(int minor) => Money(minor, Currencies.php);

/// A credit card with a statement on a [SeededApp] (today: Nov 21, 2026):
/// "Metrobank Visa", ₱30,000 limit, statements on the 5th, due on the
/// 25th, reminded 3 days before.
/// - ₱6,000 owed from Oct 20 (opening balance), ₱2,800 at Jollibee on
///   Nov 3 → statement of Nov 5: ₱8,800;
/// - ₱3,000 paid from BPI Savings on Nov 10 → ₱5,800 left to pay, due
///   Nov 25 (in 4 days);
/// - ₱1,200 more on Nov 12 (next statement) → ₱7,000 owed, ₱23,000
///   available.
/// Returns the card's account id.
Future<String> seedSampleCard(SeededApp app) async {
  final clock = FixedClock(1763900000000);
  final ids = UuidV7Generator(clock: clock);
  final ledgerRepo = LedgerRepository(app.db, clock: clock, ids: ids);
  final ledger = LedgerService(ledgerRepo);
  final accounts = AccountService(
    AccountRepository(app.db, clock: clock, ids: ids),
    ledger,
    ledgerRepo,
  );
  final p = app.profileId;
  final food = (await (app.db.select(
    app.db.categoryTable,
  )..where((c) => c.name.equals('Food'))).getSingle()).id;
  final card = await accounts.create(
    profileId: p,
    name: 'Metrobank Visa',
    kind: AccountKind.creditCard,
    currency: Currencies.php,
    openedOn: CalendarDate(2026, 10, 20),
    openingBalance: _php(600000),
    institution: 'Metrobank',
    creditLimit: _php(3000000),
    statementDay: 5,
    dueDay: 25,
    dueReminderDays: 3,
  );
  Future<void> buy(int minor, int month, int day, String payee) =>
      ledger.record(
        p,
        ExpenseDraft(
          accountId: card,
          lines: [CategoryLine(food, _php(minor))],
          occurredOn: CalendarDate(2026, month, day),
          payee: payee,
        ),
      );
  await buy(280000, 11, 3, 'Jollibee');
  await ledger.record(
    p,
    TransferDraft(
      fromAccountId: app.accountIds['bpi']!,
      toAccountId: card,
      amount: _php(300000),
      occurredOn: CalendarDate(2026, 11, 10),
    ),
  );
  await buy(120000, 11, 12, 'Mang Inasal');
  return card;
}

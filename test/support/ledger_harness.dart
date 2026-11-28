import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/accounts/application/account_service.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/attachments/data/attachment_repository.dart';
import 'package:centsy_finance_tracker/features/budgets/application/budget_progress_service.dart';
import 'package:centsy_finance_tracker/features/budgets/data/budget_repository.dart';
import 'package:centsy_finance_tracker/features/debts/application/debt_service.dart';
import 'package:centsy_finance_tracker/features/debts/data/debt_repository.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/application/currency_exchange_service.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/data/exchange_rate_repository.dart';
import 'package:centsy_finance_tracker/features/goals/data/goal_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/application/financial_summary_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_query_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:centsy_finance_tracker/features/profile/data/profile_repository.dart';
import 'package:centsy_finance_tracker/features/reconciliation/application/reconciliation_service.dart';
import 'package:centsy_finance_tracker/features/reconciliation/data/reconciliation_repository.dart';
import 'package:centsy_finance_tracker/features/recurring/application/recurring_service.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

Money php(int minor) => Money(minor, Currencies.php);
Money usd(int minor) => Money(minor, Currencies.usd);
final day = CalendarDate(2026, 11, 21);

/// In-memory database with one profile, a set of accounts and categories,
/// and the ledger service wired with a controllable clock.
class LedgerHarness {
  LedgerHarness._(this.db, this.clock, this.ids);

  /// Seeded on [into] when given (e.g. an encrypted file), else in memory,
  /// with its clock at [millis].
  static Future<LedgerHarness> create({
    CentsyDatabase? into,
    int millis = 1763700000000,
  }) async {
    final db =
        into ??
        CentsyDatabase(NativeDatabase.memory(setup: configureConnection));
    final clock = FixedClock(millis);
    final h = LedgerHarness._(db, clock, UuidV7Generator(clock: clock));
    await h._seed();
    return h;
  }

  /// On [db] as it is (another device's copy, pulled by sync, or a file
  /// opened again): its profile, and its accounts and categories by name.
  static Future<LedgerHarness> attach(
    CentsyDatabase db,
    FixedClock clock,
  ) async {
    final h = unseeded(db, clock);
    await h.reload();
    return h;
  }

  /// On [db] without reading anything yet (it is still being filled);
  /// [reload] once it holds a profile.
  static LedgerHarness unseeded(CentsyDatabase db, FixedClock clock) =>
      LedgerHarness._(db, clock, UuidV7Generator(clock: clock));

  /// Reads the profile, and the accounts and categories by name, again.
  Future<void> reload() async {
    profile = (await (db.select(
      db.profileTable,
    )..where((p) => p.deletedAt.isNull())).getSingle()).id;
    acct.clear();
    kinds.clear();
    cat.clear();
    for (final a in await db.select(db.accountTable).get()) {
      acct[a.name] = a.id;
      kinds[a.id] = a.kind;
    }
    for (final c in await db.select(db.categoryTable).get()) {
      cat[c.name] = c.id;
    }
  }

  final CentsyDatabase db;
  final FixedClock clock;
  final UuidV7Generator ids;

  late final repo = LedgerRepository(db, clock: clock, ids: ids);
  late final service = LedgerService(repo);
  late final profiles = ProfileRepository(db, clock: clock, ids: ids);
  late final accountsRepo = AccountRepository(db, clock: clock, ids: ids);
  late final queries = LedgerQueryRepository(db);
  late final summary = FinancialSummaryService(queries);
  late final accountService = AccountService(accountsRepo, service, repo);
  late final activity = ActivityQueryRepository(db);
  late final settings = SettingsRepository(db, clock: clock);
  late final budgets = BudgetRepository(db, clock: clock, ids: ids);
  late final budgetProgress = BudgetProgressService(queries, budgets);
  late final goals = GoalRepository(db, clock: clock, ids: ids);
  late final recurring = RecurringRepository(db, repo, clock: clock, ids: ids);
  late final recurringService = RecurringService(recurring, service, repo);
  late final debts = DebtRepository(db, clock: clock, ids: ids);
  late final debtService = DebtService(debts, accountsRepo, service, repo);
  late final reconciliations = ReconciliationRepository(
    db,
    clock: clock,
    ids: ids,
  );
  late final reconciliationService = ReconciliationService(
    reconciliations,
    repo,
    service,
  );
  late final rates = ExchangeRateRepository(db, clock: clock, ids: ids);
  late final exchanges = CurrencyExchangeService(service, rates);
  late final attachments = AttachmentRepository(db, clock: clock, ids: ids);

  late String profile;
  final acct = <String, String>{};
  final cat = <String, String>{};
  final kinds = <String, AccountKind>{};

  Future<void> _seed() async {
    profile = await profiles.createProfile();
    Future<void> a(
      String name,
      AccountKind kind, [
      Currency c = Currencies.php,
    ]) async {
      final id = await accountsRepo.create(
        profileId: profile,
        name: name,
        kind: kind,
        currency: c,
      );
      acct[name] = id;
      kinds[id] = kind;
    }

    await a('cash', AccountKind.cash);
    await a('gcash', AccountKind.ewallet);
    await a('bpi', AccountKind.bank);
    await a('card', AccountKind.creditCard);
    await a('loan', AccountKind.loan);
    await a('juan', AccountKind.receivable);
    await a('usd', AccountKind.bank, Currencies.usd);

    for (final (name, kind) in [
      ('food', CategoryKind.expense),
      ('shopping', CategoryKind.expense),
      ('groceries', CategoryKind.expense),
      ('household', CategoryKind.expense),
      ('interest', CategoryKind.expense),
      ('salary', CategoryKind.income),
      ('rewards', CategoryKind.income),
    ]) {
      cat[name] = await addCategory(profile, name, kind);
    }
  }

  Future<String> addCategory(
    String profileId,
    String name,
    CategoryKind kind, {
    String? parentId,
  }) async {
    final id = ids.newId();
    final now = clock.nowMillis();
    await db
        .into(db.categoryTable)
        .insert(
          CategoryTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            name: name,
            kind: kind,
            parentId: Value(parentId),
          ),
        );
    return id;
  }

  bool isLiability(String accountId) =>
      kinds[accountId]!.accountClass == AccountClass.liability;

  /// Ledger balance (signed minor units) of a named account.
  Future<int> ledger(String name, {CalendarDate? asOf}) async {
    final id = acct[name]!;
    final c = name == 'usd' ? Currencies.usd : Currencies.php;
    return (await repo.ledgerBalance(id, c, asOf: asOf)).minorUnits;
  }

  /// Net spending (+) / earning (−) posted to a named category, live txns.
  Future<int> categoryTotal(String name) async {
    final row = await db
        .customSelect(
          'SELECT COALESCE(SUM(e.amount_minor),0) AS s FROM ledger_entries e '
          'JOIN transactions t ON t.id = e.transaction_id '
          'WHERE e.category_id = ? AND t.deleted_at IS NULL',
          variables: [Variable.withString(cat[name]!)],
        )
        .getSingle();
    return row.read<int>('s');
  }

  Future<int> count(String table, [String where = '1=1']) async =>
      (await db
              .customSelect('SELECT count(*) AS c FROM $table WHERE $where')
              .getSingle())
          .read<int>('c');

  /// Every live transaction balances per currency and has ≥ 2 postings,
  /// and every account posting matches its account's currency.
  Future<List<String>> integrityProblems() async {
    final unbalanced = await db
        .customSelect(
          'SELECT e.transaction_id AS id FROM ledger_entries e '
          'JOIN transactions t ON t.id = e.transaction_id WHERE t.deleted_at IS NULL '
          'GROUP BY e.transaction_id, e.currency_code HAVING SUM(e.amount_minor) <> 0',
        )
        .get();
    final thin = await db
        .customSelect(
          'SELECT t.id AS id FROM transactions t LEFT JOIN ledger_entries e '
          'ON e.transaction_id = t.id GROUP BY t.id HAVING count(e.id) < 2',
        )
        .get();
    return [
      for (final r in unbalanced) 'unbalanced ${r.read<String>('id')}',
      for (final r in thin) 'too few postings ${r.read<String>('id')}',
    ];
  }

  Future<void> close() => db.close();
}

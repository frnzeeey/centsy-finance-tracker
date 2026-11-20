import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// Read-side SQL aggregates for the calculation services (ADR-006: computed
/// from postings, no stored running balances).
///
/// Every query counts only live (non-deleted) transactions of one profile.
/// Results must equal [LedgerAggregator] over [postedEntries] (parity test).
class LedgerQueryRepository {
  LedgerQueryRepository(this._db);

  final CentsyDatabase _db;

  /// Live accounts of [profileId].
  Future<List<AccountInfo>> accountInfos(String profileId) async {
    final rows =
        await (_db.select(_db.accountTable)..where(
              (a) => a.profileId.equals(profileId) & a.deletedAt.isNull(),
            ))
            .get();
    return [
      for (final a in rows)
        AccountInfo(
          id: a.id,
          kind: a.kind,
          currency: Currencies.byCode(a.currencyCode),
          includeInNetWorth: a.includeInNetWorth,
          isSpendable: a.isSpendable,
        ),
    ];
  }

  /// All categories of [profileId], including deleted ones (old postings
  /// may still reference them).
  Future<List<CategoryInfo>> categoryInfos(String profileId) async {
    final rows = await (_db.select(
      _db.categoryTable,
    )..where((c) => c.profileId.equals(profileId))).get();
    return [
      for (final c in rows)
        CategoryInfo(id: c.id, kind: c.kind, parentId: c.parentId),
    ];
  }

  /// Ledger balance per account (entries dated on or before [asOf]; all if
  /// null). Accounts without qualifying entries are absent.
  Future<Map<String, Money>> accountBalances(
    String profileId, {
    CalendarDate? asOf,
  }) async {
    // Uses the partial covering index ledger_entries_live_account_balance:
    // for each of the profile's accounts, one index-only range read.
    // Currency comes from the account row: the entry currency is guaranteed
    // equal by trigger, and selecting e.currency_code would force a table
    // lookup per posting (measured: ~1.1 s instead of a few ms at 100k).
    final rows = await _db
        .customSelect(
          'SELECT e.account_id AS id, a.currency_code AS cur, '
          'SUM(e.amount_minor) AS s '
          'FROM accounts a JOIN ledger_entries e ON e.account_id = a.id '
          'WHERE a.profile_id = ? AND e.is_live = 1 '
          'AND e.account_id IS NOT NULL '
          '${asOf == null ? '' : 'AND e.occurred_on <= ? '}'
          'GROUP BY e.account_id',
          variables: [
            Variable.withString(profileId),
            if (asOf != null) Variable.withString(asOf.toIso()),
          ],
          readsFrom: {_db.accountTable, _db.ledgerEntryTable},
        )
        .get();
    return {
      for (final r in rows)
        r.read<String>('id'): Money(
          r.read<int>('s'),
          Currencies.byCode(r.read<String>('cur')),
        ),
    };
  }

  /// Raw (debit-positive) postings per category within [period].
  Future<Map<String, CurrencyTotals>> categorySums(
    String profileId,
    DatePeriod period,
  ) async {
    // Uses the partial covering index ledger_entries_live_category_period:
    // a range read over the period only.
    final rows = await _db
        .customSelect(
          'SELECT e.category_id AS id, e.currency_code AS cur, '
          'SUM(e.amount_minor) AS s '
          'FROM ledger_entries e '
          'WHERE e.is_live = 1 AND e.category_id IS NOT NULL '
          'AND e.occurred_on BETWEEN ? AND ? '
          // Unary + stops the planner driving from this IN list (which,
          // without ANALYZE stats, scans all history per category).
          'AND +e.category_id IN (SELECT id FROM categories WHERE profile_id = ?) '
          'GROUP BY e.category_id, e.currency_code',
          variables: [
            Variable.withString(period.start.toIso()),
            Variable.withString(period.end.toIso()),
            Variable.withString(profileId),
          ],
          readsFrom: {_db.categoryTable, _db.ledgerEntryTable},
        )
        .get();
    final acc = <String, List<Money>>{};
    for (final r in rows) {
      (acc[r.read<String>('id')] ??= []).add(
        Money(r.read<int>('s'), Currencies.byCode(r.read<String>('cur'))),
      );
    }
    return {for (final e in acc.entries) e.key: CurrencyTotals.of(e.value)};
  }

  /// Every posting of live transactions (for parity checks and the
  /// integrity checker, not for screens). Deliberately reads date and
  /// deleted state from `transactions`, not the copies on the entries, so
  /// parity also verifies the copies.
  Future<List<PostedEntry>> postedEntries(String profileId) async {
    final rows = await _db
        .customSelect(
          'SELECT e.account_id AS a, e.category_id AS c, e.amount_minor AS m, '
          'e.currency_code AS cur, t.occurred_on AS d '
          'FROM transactions t JOIN ledger_entries e ON e.transaction_id = t.id '
          'WHERE t.profile_id = ? AND t.deleted_at IS NULL',
          variables: [Variable.withString(profileId)],
          readsFrom: {_db.transactionTable, _db.ledgerEntryTable},
        )
        .get();
    return [
      for (final r in rows)
        PostedEntry(
          accountId: r.readNullable<String>('a'),
          categoryId: r.readNullable<String>('c'),
          amount: Money(
            r.read<int>('m'),
            Currencies.byCode(r.read<String>('cur')),
          ),
          occurredOn: CalendarDate.parse(r.read<String>('d')),
        ),
    ];
  }
}

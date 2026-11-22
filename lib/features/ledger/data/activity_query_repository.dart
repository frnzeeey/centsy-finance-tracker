import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// An account with its current display balance (money held, or amount
/// owed for liabilities).
final class AccountState {
  const AccountState({required this.row, required this.displayBalance});

  final AccountRow row;
  final Money displayBalance;

  String get id => row.id;
  AccountKind get kind => row.kind;
  Currency get currency => Currencies.byCode(row.currencyCode);
  bool get isLiability => row.accountClass == AccountClass.liability;
  Money? get creditLimit => row.creditLimitMinor == null
      ? null
      : Money(row.creditLimitMinor!, currency);
}

/// One posting of a transaction, with the names needed to show it.
final class ActivityEntry {
  const ActivityEntry({
    required this.amount,
    this.accountId,
    this.accountName,
    this.accountKind,
    this.categoryId,
    this.categoryName,
    this.categoryIcon,
    this.categoryKind,
  });

  /// Signed, debit-positive ledger amount.
  final Money amount;
  final String? accountId;
  final String? accountName;
  final AccountKind? accountKind;
  final String? categoryId;
  final String? categoryName;
  final String? categoryIcon;
  final CategoryKind? categoryKind;
}

/// A live transaction and its postings.
final class Activity {
  const Activity({
    required this.id,
    required this.type,
    required this.occurredOn,
    required this.entries,
    this.payee,
    this.memo,
    this.refundOfId,
  });

  final String id;
  final TransactionType type;
  final CalendarDate occurredOn;
  final String? payee;
  final String? memo;

  /// For refunds: the expense it refunds.
  final String? refundOfId;
  final List<ActivityEntry> entries;
}

/// Live (watchable) reads for the screens. Every stream re-emits when the
/// accounts, categories, transactions or ledger entries change.
class ActivityQueryRepository {
  ActivityQueryRepository(this._db);

  final CentsyDatabase _db;

  Set<ResultSetImplementation<dynamic, dynamic>> get _all => {
    _db.accountTable,
    _db.categoryTable,
    _db.transactionTable,
    _db.ledgerEntryTable,
  };

  /// The profile's accounts (archived included; deleted excluded) in their
  /// sort order, each with its display balance.
  Stream<List<AccountState>> watchAccounts(String profileId) => _db
      .customSelect(
        // Correlated sum: one index-only range read per account on the
        // partial covering index ledger_entries_live_account_balance.
        'SELECT a.*, (SELECT SUM(e.amount_minor) FROM ledger_entries e '
        'WHERE e.account_id = a.id AND e.is_live = 1) AS ledger_balance '
        'FROM accounts a WHERE a.profile_id = ? AND a.deleted_at IS NULL '
        'ORDER BY a.sort_order, a.created_at',
        variables: [Variable.withString(profileId)],
        readsFrom: {_db.accountTable, _db.ledgerEntryTable},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            () {
              final row = _db.accountTable.map(r.data);
              final ledger = Money(
                r.read<int?>('ledger_balance') ?? 0,
                Currencies.byCode(row.currencyCode),
              );
              final liability = row.accountClass == AccountClass.liability;
              return AccountState(
                row: row,
                displayBalance: liability ? -ledger : ledger,
              );
            }(),
        ],
      );

  /// Credit card [card]'s figures on [today] ([CardCalculator.status]),
  /// with its last statement read from the ledger: what was owed at the
  /// end of the statement date and the credits dated after it. No
  /// statement while the card has no transaction on or before that date.
  /// One index-only range read (ledger_entries_live_account_balance).
  Future<CardStatus> cardStatus(AccountState card, CalendarDate today) async {
    final statementDay = card.row.statementDay;
    Money? atStatement;
    Money? credited;
    if (statementDay != null) {
      final closedOn = CardCalculator.lastStatementOn(
        statementDay,
        today,
      ).toIso();
      final r = await _db
          .customSelect(
            // Debit-positive ledger: purchases are credits (negative),
            // payments and refunds debits (positive) on a card.
            'SELECT MIN(occurred_on) AS first_on, '
            'COALESCE(SUM(CASE WHEN occurred_on <= ? THEN amount_minor END), '
            '0) AS at_close, '
            'COALESCE(SUM(CASE WHEN occurred_on > ? AND amount_minor > 0 '
            'THEN amount_minor END), 0) AS credited '
            'FROM ledger_entries WHERE account_id = ? AND is_live = 1',
            variables: [
              Variable.withString(closedOn),
              Variable.withString(closedOn),
              Variable.withString(card.id),
            ],
            readsFrom: {_db.ledgerEntryTable},
          )
          .getSingle();
      final first = r.read<String?>('first_on');
      if (first != null && first.compareTo(closedOn) <= 0) {
        atStatement = Money(-r.read<int>('at_close'), card.currency);
        credited = Money(r.read<int>('credited'), card.currency);
      }
    }
    return CardCalculator.status(
      owed: card.displayBalance,
      today: today,
      creditLimit: card.creditLimit,
      statementDay: statementDay,
      dueDay: card.row.dueDay,
      owedAtStatement: atStatement,
      creditedSinceStatement: credited,
    );
  }

  /// Live transactions, newest first (by date, then entry time), optionally
  /// only those touching [accountId] or recorded by recurring template
  /// [recurringTemplateId], at most [limit].
  Stream<List<Activity>> watchActivity(
    String profileId, {
    String? accountId,
    String? recurringTemplateId,
    int? limit,
  }) => _db
      .customSelect(
        'SELECT t.id, t.type, t.occurred_on, t.payee, t.memo, t.refund_of_id '
        'FROM transactions t WHERE t.profile_id = ? AND t.deleted_at IS NULL '
        "AND t.status = 'posted' "
        '${accountId == null ? '' : 'AND EXISTS (SELECT 1 FROM ledger_entries e '
                  'WHERE e.transaction_id = t.id AND e.account_id = ?) '}'
        '${recurringTemplateId == null ? '' : 'AND t.recurring_template_id = ? '}'
        'ORDER BY t.occurred_on DESC, t.occurred_time DESC, t.created_at DESC '
        '${limit == null ? '' : 'LIMIT $limit'}',
        variables: [
          Variable.withString(profileId),
          if (accountId != null) Variable.withString(accountId),
          if (recurringTemplateId != null)
            Variable.withString(recurringTemplateId),
        ],
        readsFrom: _all,
      )
      .watch()
      .asyncMap(_withEntries);

  Future<List<Activity>> _withEntries(List<QueryRow> txs) async {
    if (txs.isEmpty) return const [];
    final ids = [for (final t in txs) t.read<String>('id')];
    // In chunks: SQLite limits the number of bound variables per query.
    final rows = <QueryRow>[];
    for (var i = 0; i < ids.length; i += _chunk) {
      final chunk = ids.sublist(i, min(i + _chunk, ids.length));
      rows.addAll(
        await _db
            .customSelect(
              'SELECT e.transaction_id AS tx, e.amount_minor AS amt, '
              'e.currency_code AS cur, e.account_id AS acc, a.name AS acc_name, '
              'a.kind AS acc_kind, e.category_id AS cat, c.name AS cat_name, '
              'c.icon AS cat_icon, c.kind AS cat_kind '
              'FROM ledger_entries e '
              'LEFT JOIN accounts a ON a.id = e.account_id '
              'LEFT JOIN categories c ON c.id = e.category_id '
              'WHERE e.transaction_id IN (${List.filled(chunk.length, '?').join(',')}) '
              'ORDER BY e.transaction_id, e.line_no',
              variables: [for (final id in chunk) Variable.withString(id)],
              readsFrom: _all,
            )
            .get(),
      );
    }
    final byTx = <String, List<ActivityEntry>>{};
    for (final r in rows) {
      final accKind = r.read<String?>('acc_kind');
      final catKind = r.read<String?>('cat_kind');
      (byTx[r.read<String>('tx')] ??= []).add(
        ActivityEntry(
          amount: Money(
            r.read<int>('amt'),
            Currencies.byCode(r.read<String>('cur')),
          ),
          accountId: r.read<String?>('acc'),
          accountName: r.read<String?>('acc_name'),
          accountKind: accKind == null ? null : _accountKinds[accKind],
          categoryId: r.read<String?>('cat'),
          categoryName: r.read<String?>('cat_name'),
          categoryIcon: r.read<String?>('cat_icon'),
          categoryKind: catKind == null ? null : _categoryKinds[catKind],
        ),
      );
    }
    return [
      for (final t in txs)
        Activity(
          id: t.read<String>('id'),
          type: _types[t.read<String>('type')]!,
          occurredOn: CalendarDate.parse(t.read<String>('occurred_on')),
          payee: t.read<String?>('payee'),
          memo: t.read<String?>('memo'),
          refundOfId: t.read<String?>('refund_of_id'),
          entries: byTx[t.read<String>('id')] ?? const [],
        ),
    ];
  }

  static const _chunk = 500;

  /// One live transaction by id (editor, details); emits null once it is
  /// deleted.
  Stream<Activity?> watchActivityById(String profileId, String id) => _db
      .customSelect(
        'SELECT t.id, t.type, t.occurred_on, t.payee, t.memo, t.refund_of_id '
        'FROM transactions t WHERE t.profile_id = ? AND t.id = ? '
        'AND t.deleted_at IS NULL',
        variables: [Variable.withString(profileId), Variable.withString(id)],
        readsFrom: _all,
      )
      .watch()
      .asyncMap((rows) async => (await _withEntries(rows)).firstOrNull);

  /// How many live postings use each category (for "most used first").
  Stream<Map<String, int>> watchCategoryUse(String profileId) => _db
      .customSelect(
        'SELECT e.category_id AS id, COUNT(*) AS n FROM ledger_entries e '
        'JOIN categories c ON c.id = e.category_id '
        'WHERE e.is_live = 1 AND c.profile_id = ? GROUP BY e.category_id',
        variables: [Variable.withString(profileId)],
        readsFrom: {_db.ledgerEntryTable, _db.categoryTable},
      )
      .watch()
      .map(
        (rows) => {
          for (final r in rows) r.read<String>('id'): r.read<int>('n'),
        },
      );

  /// Live transactions, newest first, for a long list: at least
  /// [minCount] of them (when there are that many), always ending on a
  /// complete day so per-day totals are never cut short. Optionally only
  /// [types], only those touching [accountId], and only those whose payee,
  /// note, category or account contains [search] (case-insensitive).
  Stream<ActivityPage> watchActivityPage(
    String profileId, {
    required int minCount,
    String? accountId,
    Set<TransactionType>? types,
    String? search,
  }) {
    final q = search?.trim().toLowerCase() ?? '';
    // Typed % and _ are literal: escape them (and the escape character).
    final escaped = q
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final like = '%$escaped%';
    const esc = r" ESCAPE '\'";
    String where(String t) => [
      '$t.profile_id = ?',
      '$t.deleted_at IS NULL',
      "$t.status = 'posted'",
      if (accountId != null)
        'EXISTS (SELECT 1 FROM ledger_entries e WHERE '
            'e.transaction_id = $t.id AND e.account_id = ?)',
      if (types != null)
        '$t.type IN (${List.filled(types.length, '?').join(',')})',
      if (q.isNotEmpty)
        "(lower(coalesce($t.payee, '')) LIKE ?$esc "
            "OR lower(coalesce($t.memo, '')) LIKE ?$esc "
            'OR EXISTS (SELECT 1 FROM ledger_entries e '
            'LEFT JOIN categories c ON c.id = e.category_id '
            'LEFT JOIN accounts a ON a.id = e.account_id '
            'WHERE e.transaction_id = $t.id AND '
            "(lower(coalesce(c.name, '')) LIKE ?$esc "
            "OR lower(coalesce(a.name, '')) LIKE ?$esc)))",
    ].join(' AND ');
    List<Variable<Object>> vars() => [
      Variable.withString(profileId),
      if (accountId != null) Variable.withString(accountId),
      if (types != null)
        for (final type in types) Variable.withString(type.code),
      if (q.isNotEmpty)
        for (var i = 0; i < 4; i++) Variable.withString(like),
    ];
    return _db
        .customSelect(
          'SELECT t.id, t.type, t.occurred_on, t.payee, t.memo, t.refund_of_id '
          'FROM transactions t WHERE ${where('t')} '
          // The date of the [minCount]th row: take every row on or after it.
          'AND t.occurred_on >= coalesce((SELECT t2.occurred_on '
          'FROM transactions t2 WHERE ${where('t2')} '
          "ORDER BY t2.occurred_on DESC LIMIT 1 OFFSET ?), '') "
          'ORDER BY t.occurred_on DESC, t.occurred_time DESC, t.created_at DESC',
          variables: [...vars(), ...vars(), Variable.withInt(minCount - 1)],
          readsFrom: _all,
        )
        .watch()
        .asyncMap((rows) async {
          final items = await _withEntries(rows);
          if (items.length < minCount) {
            return ActivityPage(items, hasMore: false);
          }
          final older = await _db
              .customSelect(
                'SELECT 1 FROM transactions t WHERE ${where('t')} '
                'AND t.occurred_on < ? LIMIT 1',
                variables: [
                  ...vars(),
                  Variable.withString(items.last.occurredOn.toIso()),
                ],
                readsFrom: _all,
              )
              .get();
          return ActivityPage(items, hasMore: older.isNotEmpty);
        });
  }

  static final _types = {for (final v in TransactionType.values) v.code: v};
  static final _accountKinds = {for (final v in AccountKind.values) v.code: v};
  static final _categoryKinds = {
    for (final v in CategoryKind.values) v.code: v,
  };
}

/// A category the user can pick, with the names of its children (whose
/// use counts towards it).
final class CategoryChoice {
  const CategoryChoice({
    required this.id,
    required this.name,
    required this.kind,
    this.icon,
    this.childNames = const [],
    this.childIds = const [],
  });

  final String id;
  final String name;
  final CategoryKind kind;
  final String? icon;
  final List<String> childNames;
  final List<String> childIds;
}

/// Live user categories (no system ones), for pickers and labels.
extension CategoryQueries on ActivityQueryRepository {
  /// Top-level, live, unarchived categories of [kind] in their sort order,
  /// each with its children's names.
  Stream<List<CategoryChoice>> watchCategoryChoices(
    String profileId,
    CategoryKind kind,
  ) {
    final db = _db;
    return (db.select(db.categoryTable)..where(
          (c) =>
              c.profileId.equals(profileId) &
              c.deletedAt.isNull() &
              c.isArchived.equals(false) &
              c.systemKey.isNull() &
              c.kind.equalsValue(kind),
        ))
        .watch()
        .map((rows) {
          final top = [
            for (final r in rows)
              if (r.parentId == null) r,
          ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
          return [
            for (final t in top)
              CategoryChoice(
                id: t.id,
                name: t.name,
                kind: t.kind,
                icon: t.icon,
                childNames: [
                  for (final r in rows)
                    if (r.parentId == t.id) r.name,
                ],
                childIds: [
                  for (final r in rows)
                    if (r.parentId == t.id) r.id,
                ],
              ),
          ];
        });
  }

  /// Every category of the profile by id (names for figures and lists).
  Stream<Map<String, CategoryRow>> watchCategoriesById(String profileId) {
    final db = _db;
    return (db.select(db.categoryTable)
          ..where((c) => c.profileId.equals(profileId)))
        .watch()
        .map((rows) => {for (final r in rows) r.id: r});
  }
}

/// One window of a long transaction list.
final class ActivityPage {
  const ActivityPage(this.items, {required this.hasMore});

  /// Newest first; always whole days.
  final List<Activity> items;

  /// Whether older transactions exist beyond [items].
  final bool hasMore;
}

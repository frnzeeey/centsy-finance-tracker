import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// Exports a profile's transactions as CSV (Free, PRD §5; ADR-033).
///
/// One row per money movement as the user sees it:
/// * a transaction with one account and categories (expense, income,
///   refund, adjustment, opening balance) gives one row per category line,
///   so splits are separate rows sharing a transaction id;
/// * anything else (transfers, card payments, exchanges) gives one row
///   per account line, naming the other account of a two-account move.
///
/// Amounts are signed from the account's side: money out of an account is
/// negative, money in is positive; in a liability (a card) a purchase is
/// negative, because more is owed. Amounts are plain numbers in the
/// currency's own decimals. Deleted transactions are left out. Text is
/// guarded against spreadsheet formulas (CsvWriter).
class CsvExportService {
  CsvExportService(this._db);

  final CentsyDatabase _db;

  static const header = [
    'Date',
    'Time',
    'Type',
    'Account',
    'Amount',
    'Currency',
    'Category',
    'Parent category',
    'Other account',
    'Payee',
    'Note',
    'Status',
    'Transaction ID',
  ];

  static const _writer = CsvWriter(numericColumns: {4});

  /// The CSV text, starting with a byte order mark (for Excel) and the
  /// [header]. [from] and [to] limit the dates (inclusive) when given.
  Future<String> transactionsCsv(
    String profileId, {
    CalendarDate? from,
    CalendarDate? to,
  }) async => (await transactionsExport(profileId, from: from, to: to)).text;

  /// [transactionsCsv] with the number of rows under the header.
  Future<({String text, int rows})> transactionsExport(
    String profileId, {
    CalendarDate? from,
    CalendarDate? to,
  }) async {
    final accounts = {
      for (final a in await (_db.select(
        _db.accountTable,
      )..where((a) => a.profileId.equals(profileId))).get())
        a.id: a,
    };
    final categories = {
      for (final c in await (_db.select(
        _db.categoryTable,
      )..where((c) => c.profileId.equals(profileId))).get())
        c.id: c,
    };
    final query = _db.select(_db.transactionTable)
      ..where((t) => t.profileId.equals(profileId) & t.deletedAt.isNull());
    if (from != null) {
      query.where((t) => t.occurredOn.isBiggerOrEqualValue(from.toString()));
    }
    if (to != null) {
      query.where((t) => t.occurredOn.isSmallerOrEqualValue(to.toString()));
    }
    query.orderBy([
      (t) => OrderingTerm.asc(t.occurredOn),
      (t) => OrderingTerm.asc(t.occurredTime),
      (t) => OrderingTerm.asc(t.createdAt),
      (t) => OrderingTerm.asc(t.id),
    ]);
    final transactions = await query.get();

    final entries = <String, List<LedgerEntryRow>>{};
    final entryQuery =
        _db.select(_db.ledgerEntryTable).join([
            innerJoin(
              _db.transactionTable,
              _db.transactionTable.id.equalsExp(
                _db.ledgerEntryTable.transactionId,
              ),
            ),
          ])
          ..where(
            _db.transactionTable.profileId.equals(profileId) &
                _db.ledgerEntryTable.isLive.equals(true),
          )
          ..orderBy([OrderingTerm.asc(_db.ledgerEntryTable.lineNo)]);
    for (final row in await entryQuery.get()) {
      final e = row.readTable(_db.ledgerEntryTable);
      (entries[e.transactionId] ??= []).add(e);
    }

    final out = StringBuffer(CsvWriter.bom)..write(_writer.row(header));
    var count = 0;
    for (final t in transactions) {
      final lines = entries[t.id] ?? const <LedgerEntryRow>[];
      final accountLines = [
        for (final e in lines)
          if (e.accountId != null) e,
      ];
      final categoryLines = [
        for (final e in lines)
          if (e.categoryId != null) e,
      ];

      void row({
        required LedgerEntryRow account,
        required int amountMinor,
        required String currency,
        String? categoryId,
        String? otherAccountId,
        String? note,
      }) {
        final category = categories[categoryId];
        final parent = categories[category?.parentId];
        final money = Money(amountMinor, Currencies.byCode(currency));
        count++;
        out.write(
          _writer.row([
            t.occurredOn,
            t.occurredTime ?? '',
            typeLabel(t.type),
            accounts[account.accountId]?.name ?? '',
            CsvWriter.amount(money),
            currency,
            category?.name ?? '',
            parent?.name ?? '',
            accounts[otherAccountId]?.name ?? '',
            t.payee ?? '',
            note ?? t.memo ?? '',
            t.status == TransactionStatus.pending ? 'Pending' : 'Posted',
            t.id,
          ]),
        );
      }

      if (accountLines.length == 1 && categoryLines.isNotEmpty) {
        final account = accountLines.single;
        for (final c in categoryLines) {
          row(
            account: account,
            // A category line mirrors the account line (debit-positive):
            // spending is +X on the category, −X on the account.
            amountMinor: -c.amountMinor,
            currency: c.currencyCode,
            categoryId: c.categoryId,
            note: c.memo,
          );
        }
      } else {
        for (final a in accountLines) {
          final others = [
            for (final o in accountLines)
              if (o.accountId != a.accountId) o.accountId,
          ];
          row(
            account: a,
            amountMinor: a.amountMinor,
            currency: a.currencyCode,
            categoryId: categoryLines.length == 1
                ? categoryLines.single.categoryId
                : null,
            otherAccountId: others.length == 1 ? others.single : null,
            note: a.memo,
          );
        }
      }
    }
    return (text: out.toString(), rows: count);
  }

  /// The word a person would use for [type].
  static String typeLabel(TransactionType type) => switch (type) {
    TransactionType.income => 'Income',
    TransactionType.expense => 'Expense',
    TransactionType.transfer => 'Transfer',
    TransactionType.refund => 'Refund',
    TransactionType.adjustment => 'Balance adjustment',
    TransactionType.openingBalance => 'Opening balance',
    TransactionType.cardPayment => 'Card payment',
    TransactionType.debtLend => 'Lent',
    TransactionType.debtCollect => 'Collected',
    TransactionType.debtBorrow => 'Borrowed',
    TransactionType.debtRepay => 'Repaid',
    TransactionType.fx => 'Currency exchange',
  };
}

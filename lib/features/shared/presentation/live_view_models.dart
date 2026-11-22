import 'package:centsy_engine/centsy_engine.dart';

import '../../../core/database/centsy_database.dart';
import '../../budgets/data/budget_repository.dart';
import '../../ledger/data/activity_query_repository.dart';
import 'view_models.dart';

/// Maps ledger reads (ActivityQueryRepository) to the screens' view
/// models. Pure functions: every rule here is unit-tested
/// (live_view_models_test.dart).

/// The next date a card due on [dueDay] of each month falls due, on or
/// after [today]. Days past a month's end fall on its last day (31 → 30
/// in November).
CalendarDate nextDueDate(int dueDay, CalendarDate today) {
  CalendarDate inMonth(int year, int month) {
    final last = DateTime(year, month + 1, 0).day;
    return CalendarDate(year, month, dueDay > last ? last : dueDay);
  }

  final thisMonth = inMonth(today.year, today.month);
  if (thisMonth.compareTo(today) >= 0) return thisMonth;
  return today.month == 12
      ? inMonth(today.year + 1, 1)
      : inMonth(today.year, today.month + 1);
}

AccountSummary accountSummaryOf(AccountState a, CalendarDate today) =>
    AccountSummary(
      id: a.id,
      name: a.row.name,
      kind: a.kind,
      balance: a.displayBalance,
      institution: a.row.institution,
      creditLimit: a.creditLimit,
      dueOn: a.row.dueDay == null ? null : nextDueDate(a.row.dueDay!, today),
      isArchived: a.row.isArchived,
    );

TxKind txKindOf(TransactionType t) => switch (t) {
  TransactionType.expense => TxKind.expense,
  TransactionType.income => TxKind.income,
  TransactionType.refund => TxKind.refund,
  TransactionType.openingBalance ||
  TransactionType.adjustment => TxKind.balance,
  // Transfers, card payments, FX and debt movements move money between
  // the user's own accounts or people: never spending or income here.
  _ => TxKind.transfer,
};

/// One list row for [a]. Titles prefer the payee; transfers read
/// "From → To"; balance entries say what they are.
TransactionListItem listItemOf(Activity a) {
  final kind = txKindOf(a.type);
  final categories = [
    for (final e in a.entries)
      if (e.categoryId != null && e.categoryKind != CategoryKind.equity) e,
  ];
  final accounts = [
    for (final e in a.entries)
      if (e.accountId != null) e,
  ];
  // Ledger is debit-positive: the source of a transfer is credited.
  final from = accounts.where((e) => e.amount.isNegative).firstOrNull;
  final to = accounts.where((e) => e.amount.isPositive).firstOrNull;

  final Money amount;
  final String category;
  final String icon;
  final String account;
  String? title = a.payee;
  switch (kind) {
    case TxKind.transfer:
      // The money that moved: with interest on a debt payment, the larger
      // side (paid out, or received) includes it. FX shows what arrived.
      amount =
          from != null &&
              to != null &&
              from.amount.currency == to.amount.currency &&
              from.amount.abs > to.amount.abs
          ? from.amount.abs
          : (to ?? from)!.amount.abs;
      category = switch (a.type) {
        TransactionType.cardPayment => 'Card payment',
        TransactionType.debtLend => 'Lent',
        TransactionType.debtBorrow => 'Borrowed',
        TransactionType.debtRepay => 'Debt payment',
        TransactionType.debtCollect => 'Debt received',
        _ => 'Transfer',
      };
      icon = 'swap_horiz';
      account = from?.accountName ?? '';
      title ??= '${from?.accountName} → ${to?.accountName}';
    case TxKind.balance:
      final entry = accounts.first;
      amount = entry.amount.abs;
      category = a.type == TransactionType.openingBalance
          ? 'Opening balance'
          : 'Balance adjustment';
      icon = 'wallet';
      account = entry.accountName ?? '';
      title ??= category;
    case TxKind.expense || TxKind.income || TxKind.refund:
      amount = Money.sum(
        categories.map((e) => e.amount.abs),
        accounts.first.amount.currency,
      );
      final first = categories.firstOrNull;
      category = categories.length > 1
          ? '${first?.categoryName} +${categories.length - 1}'
          : first?.categoryName ?? '';
      icon = first?.categoryIcon ?? 'more_horiz';
      account = accounts.first.accountName ?? '';
      title ??= a.memo ?? category;
  }
  return TransactionListItem(
    id: a.id,
    date: a.occurredOn,
    title: title,
    category: category,
    categoryIcon: icon,
    account: account,
    amount: amount,
    kind: kind,
    note: a.memo,
    editable:
        a.type == TransactionType.expense ||
        a.type == TransactionType.income ||
        a.type == TransactionType.refund ||
        a.type == TransactionType.transfer,
  );
}

/// Account detail with its register, newest first, each row carrying the
/// account's display balance after it. [activity] must be every live
/// transaction touching the account (the walk starts from the current
/// balance and steps back through each one).
AccountDetailViewModel accountDetailOf(
  AccountState account,
  List<Activity> activity,
  CalendarDate today,
) {
  final rows = <RegisterRow>[];
  var balance = account.displayBalance;
  for (final a in activity) {
    rows.add(RegisterRow(listItemOf(a), balance));
    final ledger = Money.sum([
      for (final e in a.entries)
        if (e.accountId == account.id) e.amount,
    ], account.currency);
    // Balance before = balance after − this transaction's effect.
    balance -= account.isLiability ? -ledger : ledger;
  }
  return AccountDetailViewModel(accountSummaryOf(account, today), rows);
}

/// The Budgets screen's month from the engine's [progress] (null when there
/// is no budget yet, or [month] is before it started). Lines are sorted by
/// category name; categories deleted since keep their name.
BudgetsViewModel budgetsViewModelOf({
  required int year,
  required int month,
  required Currency baseCurrency,
  required BudgetState? budget,
  required BudgetProgress? progress,
  required Map<String, CategoryRow> categories,
}) {
  final currency = budget?.currency ?? baseCurrency;
  final lines =
      [
        for (final p in progress?.lines ?? const <BudgetLineProgress>[])
          BudgetLine(
            categoryId: p.line.categoryId,
            category: categories[p.line.categoryId]?.name ?? 'Category',
            icon: categories[p.line.categoryId]?.icon,
            spent: p.spent,
            limit: p.limit,
            otherCurrencies: [
              for (final m in p.otherCurrencies.parts.values)
                if (!m.isZero) m,
            ],
          ),
      ]..sort(
        (a, b) => a.category.toLowerCase().compareTo(b.category.toLowerCase()),
      );
  return BudgetsViewModel(
    year: year,
    month: month,
    currency: currency,
    lines: lines,
    totalLimit: progress?.totalLimit ?? Money.zero(currency),
    totalSpent: progress?.totalSpent ?? Money.zero(currency),
    hasBudget: budget != null && budget.lines.isNotEmpty,
    startsOn: budget?.startsOn,
  );
}

/// The dashboard's budget lines: the month's lines, most used first.
List<BudgetLine> dashboardBudgetLines(BudgetsViewModel vm) => vm.beforeStart
    ? const []
    : ([...vm.lines]..sort((a, b) {
        final byUse = b.usedBasisPoints.compareTo(a.usedBasisPoints);
        return byUse != 0 ? byUse : a.category.compareTo(b.category);
      }));

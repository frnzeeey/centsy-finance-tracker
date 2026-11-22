import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/data/activity_query_repository.dart';
import '../../shared/presentation/widgets.dart';
import '../data/debt_repository.dart';

/// What the debt screens show, from the stored debts and the ledger.
/// Pure functions: every rule here is unit-tested (debt_view_model_test).

/// What to tell the user when a debt write is refused.
String debtViolationText(DebtViolation v) => switch (v) {
  DebtViolation.invalidCounterparty =>
    'Enter who the debt is with (up to 100 characters).',
  DebtViolation.invalidAmount => 'Enter an amount above zero.',
  DebtViolation.invalidInterestRate =>
    'Enter a yearly rate between 0 and 1000 %, with up to 2 decimals.',
  DebtViolation.invalidNotes => 'Notes can be up to 1000 characters.',
  DebtViolation.notFound => 'This debt or payment no longer exists.',
  DebtViolation.inUse =>
    "Debts with transactions can't be deleted, so your history stays "
        'complete. Archive it instead.',
};

/// "Owed to you" or "You owe".
String debtDirectionLabel(DebtDirection d) => switch (d) {
  DebtDirection.owedToMe => 'Owed to you',
  DebtDirection.iOwe => 'You owe',
};

/// Where a debt stands, in words: "Paid back", "Overpaid by ₱500.00",
/// "Overdue since Mar 1, 2026", "Due Mar 31, 2027 (in 4 days)", or
/// "₱8,000.00 still owed".
String debtStatusText(DebtItem item, CalendarDate today) {
  final p = item.progress;
  final f = MoneyFormatter();
  final dueOn = item.debt.dueOn;
  if (p.overpaid case final over?) return 'Overpaid by ${f.format(over)}';
  if (p.settled) return 'Paid back';
  if (p.overdue) return 'Overdue since ${longDate(dueOn!)}';
  if (p.daysUntilDue != null) {
    return 'Due ${longDate(dueOn!)} (${relativeDays(dueOn, today)})';
  }
  return '${f.format(p.outstanding)} still owed';
}

/// A yearly rate typed as a percentage ("12", "12.5", "0.75"), in basis
/// points. Empty text is no rate. Invalid: more than 2 decimals, not a
/// number, or above 1000 % (the schema's limit).
({int? bps, bool valid}) parseRatePercent(String text) {
  final t = text.trim().replaceAll(',', '.').replaceAll('%', '').trim();
  if (t.isEmpty) return (bps: null, valid: true);
  final match = RegExp(r'^(\d{1,4})(?:\.(\d{0,2}))?$').firstMatch(t);
  if (match == null) return (bps: null, valid: false);
  final whole = int.parse(match.group(1)!);
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final bps = whole * 100 + int.parse(fraction);
  if (bps > 100000) return (bps: null, valid: false);
  return (bps: bps, valid: true);
}

/// Basis points as the percentage the user typed: 1250 → "12.5",
/// 1200 → "12", 1205 → "12.05".
String formatRatePercent(int bps) {
  final whole = bps ~/ 100;
  final fraction = bps % 100;
  if (fraction == 0) return '$whole';
  final digits = fraction.toString().padLeft(2, '0');
  return '$whole.${digits.endsWith('0') ? digits[0] : digits}';
}

/// One debt with the engine's figures for today (DebtCalculator).
final class DebtItem {
  const DebtItem(this.debt, this.progress);

  final DebtState debt;
  final DebtProgress progress;

  String get id => debt.id;
  String get accountId => debt.accountId;
  String get name => debt.counterparty;
  DebtDirection get direction => debt.direction;
  bool get isArchived => debt.isArchived;
}

DebtItem debtItemOf(DebtState d, CalendarDate today) =>
    DebtItem(d, d.progress(today));

/// Debts on the Accounts screen: open ones by direction, with totals.
/// Archived debts are listed with the archived accounts.
final class DebtsViewModel {
  const DebtsViewModel({required this.owedToMe, required this.iOwe});

  /// Oldest first (the order they were added).
  final List<DebtItem> owedToMe;
  final List<DebtItem> iOwe;

  bool get isEmpty => owedToMe.isEmpty && iOwe.isEmpty;

  /// Still owed to you, one amount per currency (never added across
  /// currencies). Overpaid debts count as nothing owed.
  List<Money> get owedToMeTotals => _totals(owedToMe);
  List<Money> get iOweTotals => _totals(iOwe);

  /// Accounts shown here, so the account groups leave them out.
  Set<String> get accountIds => {
    for (final d in [...owedToMe, ...iOwe]) d.accountId,
  };

  static List<Money> _totals(List<DebtItem> items) {
    final byCurrency = <Currency, Money>{};
    for (final i in items) {
      final owed = i.progress.outstanding;
      if (!owed.isPositive) continue;
      byCurrency[owed.currency] =
          (byCurrency[owed.currency] ?? Money.zero(owed.currency)) + owed;
    }
    return byCurrency.values.toList();
  }
}

DebtsViewModel debtsViewModelOf(List<DebtState> debts, CalendarDate today) {
  List<DebtItem> open(DebtDirection d) => [
    for (final x in debts)
      if (!x.isArchived && x.direction == d) debtItemOf(x, today),
  ];
  return DebtsViewModel(
    owedToMe: open(DebtDirection.owedToMe),
    iOwe: open(DebtDirection.iOwe),
  );
}

/// What a transaction did to a debt.
enum DebtEventKind {
  /// An amount owed from before Centsy (opening balance).
  alreadyOwed,

  /// Lent or borrowed through an account.
  lentOrBorrowed,

  /// A repayment recorded on the debt (editable here).
  payment,

  /// A balance correction.
  adjustment,

  /// Anything else that touches the account (a fee charged to the loan,
  /// a plain transfer).
  other,
}

/// One row of a debt's history, in display terms.
final class DebtHistoryRow {
  const DebtHistoryRow({
    required this.transactionId,
    required this.occurredOn,
    required this.kind,
    required this.label,
    required this.amount,
    required this.increases,
    required this.owedAfter,
    this.interest,
    this.accountName,
    this.memo,
  });

  final String transactionId;
  final CalendarDate occurredOn;
  final DebtEventKind kind;

  /// "Lent", "Borrowed", "Received", "Paid back", "Already owed", ...
  final String label;

  /// How much the amount owed changed (positive).
  final Money amount;

  /// It made the debt bigger (lent or borrowed more).
  final bool increases;

  /// Interest paid or received on top (repayments only).
  final Money? interest;

  /// The account the money came from or went to.
  final String? accountName;
  final String? memo;

  /// Still owed after it (negative when overpaid).
  final Money owedAfter;
}

/// The history of [debt], newest first, from every live transaction that
/// touches its account ([activity], newest first). Walks back from what
/// is owed now, like the account register.
List<DebtHistoryRow> debtHistoryOf(DebtState debt, List<Activity> activity) {
  final owedToMe = debt.direction == DebtDirection.owedToMe;
  final rows = <DebtHistoryRow>[];
  var owed = debt.outstanding;
  for (final a in activity) {
    final ledger = Money.sum([
      for (final e in a.entries)
        if (e.accountId == debt.accountId) e.amount,
    ], debt.currency);
    // Receivables are assets (debit raises them); loans are liabilities.
    final change = owedToMe ? ledger : -ledger;
    if (change.isZero) continue;
    final increases = change.isPositive;
    final isPayment =
        a.type == TransactionType.debtRepay ||
        a.type == TransactionType.debtCollect;
    final kind = switch (a.type) {
      TransactionType.openingBalance => DebtEventKind.alreadyOwed,
      TransactionType.adjustment => DebtEventKind.adjustment,
      _ when isPayment => DebtEventKind.payment,
      TransactionType.debtLend ||
      TransactionType.debtBorrow ||
      TransactionType.transfer when increases => DebtEventKind.lentOrBorrowed,
      _ => DebtEventKind.other,
    };
    final interestParts = [
      for (final e in a.entries)
        if (e.categoryId != null && e.categoryKind != CategoryKind.equity)
          e.amount.abs,
    ];
    rows.add(
      DebtHistoryRow(
        transactionId: a.id,
        occurredOn: a.occurredOn,
        kind: kind,
        label: switch (kind) {
          DebtEventKind.alreadyOwed => 'Already owed',
          DebtEventKind.adjustment => 'Adjusted',
          DebtEventKind.other =>
            increases ? 'Added to the debt' : 'Taken off the debt',
          _ when increases => owedToMe ? 'Lent' : 'Borrowed',
          _ => owedToMe ? 'Received' : 'Paid back',
        },
        amount: change.abs,
        increases: increases,
        interest: isPayment && interestParts.isNotEmpty
            ? Money.sum(interestParts, debt.currency)
            : null,
        accountName: a.entries
            .where((e) => e.accountId != null && e.accountId != debt.accountId)
            .firstOrNull
            ?.accountName,
        memo: a.memo,
        owedAfter: owed,
      ),
    );
    owed -= change;
  }
  return rows;
}

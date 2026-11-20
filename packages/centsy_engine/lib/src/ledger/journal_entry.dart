import '../money/currency.dart';
import '../money/money.dart';
import '../time/calendar_date.dart';
import 'ledger_enums.dart';
import 'ledger_exceptions.dart';

/// Text limits, mirrored by CHECK constraints in the database.
abstract final class LedgerLimits {
  static const payee = 200;
  static const memo = 1000;
  static const postingMemo = 500;
}

/// One leg of a transaction. Targets exactly one account or one category.
///
/// Sign convention (debit-positive, FINANCIAL_ENGINE §2): asset `+` = money
/// in; liability `−` = more owed; expense category `+` = spending; income
/// category `−` = earning.
final class Posting {
  Posting.account(String this.accountId, this.amount, {this.memo})
    : categoryId = null;

  Posting.category(String this.categoryId, this.amount, {this.memo})
    : accountId = null;

  final String? accountId;
  final String? categoryId;
  final Money amount;
  final String? memo;

  bool get isAccount => accountId != null;

  @override
  bool operator ==(Object other) =>
      other is Posting &&
      other.accountId == accountId &&
      other.categoryId == categoryId &&
      other.amount == amount &&
      other.memo == memo;

  @override
  int get hashCode => Object.hash(accountId, categoryId, amount, memo);

  @override
  String toString() =>
      'Posting(${accountId != null ? 'acct $accountId' : 'cat $categoryId'}, '
      '$amount)';
}

/// A balanced transaction ready to persist.
///
/// **Invariant L1:** for every currency, postings sum to zero. The only
/// constructor validates this, so an unbalanced `JournalEntry` cannot
/// exist, and the repository only accepts `JournalEntry`.
final class JournalEntry {
  JournalEntry._({
    required this.type,
    required this.occurredOn,
    required this.occurredTime,
    required this.payee,
    required this.memo,
    required this.refundOfId,
    required this.status,
    required this.postings,
  });

  /// Throws [LedgerValidationException] unless the postings are balanced,
  /// non-zero, at least two, and all texts are within limits.
  factory JournalEntry({
    required TransactionType type,
    required CalendarDate occurredOn,
    required List<Posting> postings,
    ClockTime? occurredTime,
    String? payee,
    String? memo,
    String? refundOfId,
    TransactionStatus status = TransactionStatus.posted,
  }) {
    if (postings.length < 2) {
      throw const LedgerValidationException(LedgerViolation.tooFewPostings);
    }
    final sums = <Currency, Money>{};
    for (final p in postings) {
      if (p.amount.isZero) {
        throw const LedgerValidationException(LedgerViolation.zeroAmount);
      }
      _checkLength(p.memo, LedgerLimits.postingMemo, 'posting memo');
      final c = p.amount.currency;
      sums[c] = (sums[c] ?? Money.zero(c)) + p.amount;
    }
    for (final entry in sums.entries) {
      if (!entry.value.isZero) {
        throw LedgerValidationException(
          LedgerViolation.unbalanced,
          'currency ${entry.key.code}',
        );
      }
    }
    final cleanPayee = _clean(payee);
    final cleanMemo = _clean(memo);
    _checkLength(cleanPayee, LedgerLimits.payee, 'payee');
    _checkLength(cleanMemo, LedgerLimits.memo, 'memo');
    if (refundOfId != null && type != TransactionType.refund) {
      throw const LedgerValidationException(
        LedgerViolation.invalidRefundTarget,
        'refundOfId only allowed on refunds',
      );
    }
    return JournalEntry._(
      type: type,
      occurredOn: occurredOn,
      occurredTime: occurredTime,
      payee: cleanPayee,
      memo: cleanMemo,
      refundOfId: refundOfId,
      status: status,
      postings: List.unmodifiable(postings),
    );
  }

  final TransactionType type;
  final CalendarDate occurredOn;
  final ClockTime? occurredTime;
  final String? payee;
  final String? memo;
  final String? refundOfId;
  final TransactionStatus status;
  final List<Posting> postings;

  Set<String> get accountIds => {
    for (final p in postings)
      if (p.accountId != null) p.accountId!,
  };

  Set<String> get categoryIds => {
    for (final p in postings)
      if (p.categoryId != null) p.categoryId!,
  };

  static String? _clean(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  static void _checkLength(String? s, int max, String field) {
    if (s != null && s.length > max) {
      throw LedgerValidationException(
        LedgerViolation.textTooLong,
        '$field > $max chars',
      );
    }
  }
}

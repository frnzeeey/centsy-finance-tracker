import 'package:centsy_engine/centsy_engine.dart';

import '../../shared/presentation/widgets.dart';

/// What the credit card page says about a card's statement and payment
/// (M4.2b, ADR-038). Pure functions: unit-tested in card_view_model_test.

/// Where the payment stands, in words; null when there is nothing to say
/// (no statement and no due date).
/// - "Paid in full" (the statement), "Nothing to pay" (a credit balance
///   on the statement or nothing owed);
/// - "Payment overdue: was due Nov 25";
/// - "Payment due Nov 25 (in 3 days)".
String? cardPaymentText(CardStatus s) {
  final statement = s.statement;
  final dueOn = s.dueOn;
  if (statement != null && statement.paidInFull) {
    return statement.balance.isPositive ? 'Paid in full' : 'Nothing to pay';
  }
  if (!s.amountDue.isPositive) return dueOn == null ? null : 'Nothing to pay';
  if (dueOn == null) return null;
  if (s.overdue) return 'Payment overdue: was due ${shortDate(dueOn)}';
  return 'Payment due ${shortDate(dueOn)} (${relativeDays(dueOn, s.today)})';
}

/// "Statement of Nov 5 · next on Dec 5", or, before the first one, "First
/// statement on Dec 5". Null without a statement day.
String? cardStatementCaption(CardStatus s) {
  final next = s.nextStatementOn;
  if (next == null) return null;
  final statement = s.statement;
  if (statement == null) return 'First statement on ${shortDate(next)}';
  return 'Statement of ${shortDate(statement.closedOn)} · next on '
      '${shortDate(next)}';
}

/// What the Pay button fills in: what is due when something is, else
/// nothing (the user types it).
Money? cardPayAmount(CardStatus? s) =>
    s != null && s.amountDue.isPositive ? s.amountDue : null;

/// The financial audit's own book (M7.1, Phase 7).
///
/// An independent recomputation of every figure Centsy shows, written
/// from FINANCIAL_ENGINE.md alone. It shares no code with the engine or
/// the app: no `Money`, no postings, no `CalendarDate`, no rate book.
/// Dates are `yyyymmdd` integers, amounts plain integers of minor units
/// with the currency's exponent kept here, rates exact fractions of
/// `BigInt`.
///
/// It records what the user did (spent ₱500 from GCash, paid the card)
/// in the user's own terms: the money in an asset account, the amount
/// owed on a liability, spending per expense category, earnings per
/// income category. Nothing here knows the debit-positive sign
/// convention, so a sign or posting mistake in the engine shows up as a
/// difference instead of being repeated.
library;

/// Minor-unit digits of the currencies the audit uses.
const exponents = {'PHP': 2, 'USD': 2, 'JPY': 0, 'KWD': 3};

int ymd(int y, int m, int d) => y * 10000 + m * 100 + d;
int yearOf(int date) => date ~/ 10000;
int monthOf(int date) => date ~/ 100 % 100;
int dayOf(int date) => date % 100;

bool isLeap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

int daysIn(int y, int m) => switch (m) {
  2 => isLeap(y) ? 29 : 28,
  4 || 6 || 9 || 11 => 30,
  _ => 31,
};

/// Day [day] of the month, or its last day when the month is shorter.
int clampedDay(int y, int m, int day) => ymd(y, m, day.clamp(1, daysIn(y, m)));

/// The month [months] after (or before, negative) y-m.
(int, int) addMonths(int y, int m, int months) {
  final index = y * 12 + (m - 1) + months;
  return (index ~/ 12, index % 12 + 1);
}

int lastDayOf(int y, int m) => ymd(y, m, daysIn(y, m));

/// Divides with rounding half away from zero (FINANCIAL_ENGINE §1).
BigInt divideHalfAway(BigInt n, BigInt d) {
  if (d.isNegative) return divideHalfAway(-n, -d);
  final negative = n.isNegative;
  final a = n.abs();
  var q = a ~/ d;
  if ((a - q * d) * BigInt.two >= d) q += BigInt.one;
  return negative ? -q : q;
}

BigInt pow10(int n) => BigInt.from(10).pow(n);

/// A decimal string ("57.125") as an exact fraction.
(BigInt, BigInt) fractionOf(String text) {
  final dot = text.indexOf('.');
  if (dot < 0) return (BigInt.parse(text), BigInt.one);
  final decimals = text.length - dot - 1;
  final digits = text.replaceFirst('.', '');
  return (BigInt.parse(digits), pow10(decimals));
}

/// A plain decimal amount ("-1234.5", "12") in minor units of [code].
int minorOfText(String text, String code) {
  final e = exponents[code]!;
  final negative = text.startsWith('-');
  final body = negative ? text.substring(1) : text;
  final parts = body.split('.');
  final fraction = parts.length > 1 ? parts[1] : '';
  if (fraction.length > e) throw FormatException('too many decimals', text);
  final minor =
      int.parse(parts[0]) * pow10(e).toInt() +
      (fraction.isEmpty ? 0 : int.parse(fraction.padRight(e, '0')));
  return negative ? -minor : minor;
}

class AuditAccount {
  AuditAccount({
    required this.id,
    required this.name,
    required this.currency,
    required this.liability,
    required this.spendable,
    this.inNetWorth = true,
    this.creditLimit,
    this.statementDay,
    this.dueDay,
  });

  final String id;
  final String name;
  final String currency;

  /// Owed money (card, loan) rather than money held.
  final bool liability;
  final bool spendable;
  final bool inNetWorth;
  final int? creditLimit;
  final int? statementDay;
  final int? dueDay;
}

class AuditCategory {
  AuditCategory(this.id, this.name, {required this.income, this.parentId});
  final String id;
  final String name;
  final bool income;
  final String? parentId;
}

/// One thing the user recorded, in their terms.
class AuditTx {
  AuditTx(this.id, this.date);
  final String id;
  final int date;

  /// Per account: the change of its balance as the user reads it (more
  /// money held, or more owed on a liability).
  final balance = <String, int>{};

  /// Per expense category: spending (refunds negative). Per income
  /// category: earnings. With the currency of each line.
  final flows = <(String, String), int>{};

  /// Per debt account: what this transaction lent or borrowed, repaid and
  /// paid or received as interest.
  final debt = <String, ({int more, int repaid, int interest})>{};
}

class AuditRate {
  AuditRate(this.from, this.to, this.text, this.date);
  final String from;
  final String to;
  final String text;
  final int date;
}

/// A total in the base currency: what converts, and what has no rate.
class AuditTotal {
  AuditTotal(this.known, this.unconverted);
  final int known;

  /// Per currency, non-zero amounts that had no rate.
  final Map<String, int> unconverted;

  @override
  String toString() => 'AuditTotal($known, $unconverted)';
}

class AuditBook {
  AuditBook(this.base);

  final String base;
  final accounts = <String, AuditAccount>{};
  final categories = <String, AuditCategory>{};
  final txs = <String, AuditTx>{};

  /// Deleted transactions, kept for undo.
  final deleted = <String, AuditTx>{};
  final rates = <AuditRate>[];

  /// Allocation goals: their set-asides. Linked goals: their account.
  final allocations = <String, int>{};

  void add(AuditTx tx) => txs[tx.id] = tx;

  void replace(AuditTx tx) {
    assert(txs.containsKey(tx.id));
    txs[tx.id] = tx;
  }

  void delete(String id) => deleted[id] = txs.remove(id)!;

  void restore(String id) => txs[id] = deleted.remove(id)!;

  /// Stores a rate between [from] and [to] on [date], replacing any rate
  /// between the two that day in either direction.
  void saveRate(String from, String to, String text, int date) {
    rates.removeWhere(
      (r) =>
          r.date == date &&
          ((r.from == from && r.to == to) || (r.from == to && r.to == from)),
    );
    rates.add(AuditRate(from, to, text, date));
  }

  bool hasRate(String a, String b, int date) => rates.any(
    (r) =>
        r.date == date &&
        ((r.from == a && r.to == b) || (r.from == b && r.to == a)),
  );

  // ---------------------------------------------------------------------
  // Balances
  // ---------------------------------------------------------------------

  /// Display balance of [accountId]: money held, or owed for a liability.
  /// All live transactions, or those dated on or before [asOf].
  int balance(String accountId, {int? asOf}) {
    var sum = 0;
    for (final tx in txs.values) {
      if (asOf != null && tx.date > asOf) continue;
      sum += tx.balance[accountId] ?? 0;
    }
    return sum;
  }

  Map<String, int> _sumBy(
    bool Function(AuditAccount a) include, {
    required int asOf,
  }) {
    final out = <String, int>{};
    for (final a in accounts.values) {
      if (!include(a)) continue;
      out[a.currency] = (out[a.currency] ?? 0) + balance(a.id, asOf: asOf);
    }
    return out;
  }

  Map<String, int> assets(int asOf) =>
      _sumBy((a) => !a.liability && a.inNetWorth, asOf: asOf);

  Map<String, int> owed(int asOf) =>
      _sumBy((a) => a.liability && a.inNetWorth, asOf: asOf);

  Map<String, int> available(int asOf) =>
      _sumBy((a) => !a.liability && a.spendable, asOf: asOf);

  Map<String, int> netWorth(int asOf) {
    final out = Map.of(assets(asOf));
    owed(asOf).forEach((c, v) => out[c] = (out[c] ?? 0) - v);
    return out;
  }

  // ---------------------------------------------------------------------
  // Income and spending
  // ---------------------------------------------------------------------

  String topOf(String categoryId) {
    var c = categories[categoryId]!;
    while (c.parentId != null) {
      c = categories[c.parentId]!;
    }
    return c.id;
  }

  /// Whether [categoryId] is [ancestorId] or below it.
  bool isUnder(String categoryId, String ancestorId) {
    String? c = categoryId;
    while (c != null) {
      if (c == ancestorId) return true;
      c = categories[c]!.parentId;
    }
    return false;
  }

  /// Per category (rolled up to its top-level category when [rollUp]) and
  /// currency: spending or earnings dated [from]..[to].
  Map<String, Map<String, int>> flowsBy({
    required bool income,
    required int from,
    required int to,
    bool rollUp = true,
  }) {
    final out = <String, Map<String, int>>{};
    for (final tx in txs.values) {
      if (tx.date < from || tx.date > to) continue;
      tx.flows.forEach((key, amount) {
        final (categoryId, currency) = key;
        if (categories[categoryId]!.income != income) return;
        final id = rollUp ? topOf(categoryId) : categoryId;
        final byCurrency = out[id] ??= {};
        byCurrency[currency] = (byCurrency[currency] ?? 0) + amount;
      });
    }
    return out;
  }

  /// Total spending or earnings per currency dated [from]..[to].
  Map<String, int> flowTotal({
    required bool income,
    required int from,
    required int to,
  }) {
    final out = <String, int>{};
    for (final byCurrency in flowsBy(
      income: income,
      from: from,
      to: to,
    ).values) {
      byCurrency.forEach((c, v) => out[c] = (out[c] ?? 0) + v);
    }
    return out;
  }

  /// Spending per currency in [categoryId] and below, dated [from]..[to].
  Map<String, int> spentUnder(String categoryId, int from, int to) {
    final out = <String, int>{};
    for (final tx in txs.values) {
      if (tx.date < from || tx.date > to) continue;
      tx.flows.forEach((key, amount) {
        final (c, currency) = key;
        if (!isUnder(c, categoryId)) return;
        out[currency] = (out[currency] ?? 0) + amount;
      });
    }
    return out;
  }

  // ---------------------------------------------------------------------
  // Currencies
  // ---------------------------------------------------------------------

  /// The latest stored rate turning [code] into the base currency on or
  /// before [date], as a fraction (base units per unit of [code]); null
  /// without one. A rate stored the other way is inverted exactly.
  (BigInt, BigInt)? rateOn(String code, int date) {
    AuditRate? best;
    for (final r in rates) {
      final pair =
          (r.from == code && r.to == base) || (r.from == base && r.to == code);
      if (!pair || r.date > date) continue;
      if (best == null || r.date > best.date) best = r;
    }
    if (best == null) return null;
    final (n, d) = fractionOf(best.text);
    return best.from == code ? (n, d) : (d, n);
  }

  /// [minor] units of [code] in base minor units at [rate], rounded half
  /// away from zero.
  int convert(int minor, String code, (BigInt, BigInt) rate) {
    final (n, d) = rate;
    final from = exponents[code]!;
    final to = exponents[base]!;
    return divideHalfAway(
      BigInt.from(minor) * n * pow10(to),
      d * pow10(from),
    ).toInt();
  }

  /// A per-currency total in the base currency on [date]: each currency
  /// converted and rounded on its own, then added; those without a rate
  /// listed instead.
  AuditTotal inBase(Map<String, int> perCurrency, int date) {
    var known = 0;
    final unconverted = <String, int>{};
    perCurrency.forEach((code, amount) {
      if (code == base) {
        known += amount;
        return;
      }
      if (amount == 0) return;
      final rate = rateOn(code, date);
      if (rate == null) {
        unconverted[code] = amount;
      } else {
        known += convert(amount, code, rate);
      }
    });
    return AuditTotal(known, unconverted);
  }

  /// The rate an exchange of [fromMinor] [from] for [toMinor] [to] implies
  /// (units of [to] per unit of [from]), as text with six decimals rounded
  /// half away from zero; null when it rounds to nothing.
  static String? impliedRate(
    int fromMinor,
    String from,
    int toMinor,
    String to,
  ) {
    final q = divideHalfAway(
      BigInt.from(toMinor) * pow10(exponents[from]!) * pow10(6),
      BigInt.from(fromMinor) * pow10(exponents[to]!),
    );
    if (q == BigInt.zero) return null;
    final digits = q.toString().padLeft(7, '0');
    final whole = digits.substring(0, digits.length - 6);
    final fraction = digits
        .substring(digits.length - 6)
        .replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? whole : '$whole.$fraction';
  }

  // ---------------------------------------------------------------------
  // Debts, cards, goals
  // ---------------------------------------------------------------------

  ({int principal, int repaid, int interest}) debtOf(String accountId) {
    var principal = 0, repaid = 0, interest = 0;
    for (final tx in txs.values) {
      final d = tx.debt[accountId];
      if (d == null) continue;
      principal += d.more;
      repaid += d.repaid;
      interest += d.interest;
    }
    return (principal: principal, repaid: repaid, interest: interest);
  }

  /// The latest statement day on or before [today] (days past a month's
  /// end fall on its last day).
  static int lastStatementOn(int statementDay, int today) {
    final y = yearOf(today), m = monthOf(today);
    final thisMonth = clampedDay(y, m, statementDay);
    if (thisMonth <= today) return thisMonth;
    final (py, pm) = addMonths(y, m, -1);
    return clampedDay(py, pm, statementDay);
  }

  /// The first due day strictly after [date].
  static int dueAfter(int dueDay, int date) {
    final y = yearOf(date), m = monthOf(date);
    final same = clampedDay(y, m, dueDay);
    if (same > date) return same;
    final (ny, nm) = addMonths(y, m, 1);
    return clampedDay(ny, nm, dueDay);
  }

  /// The due day on or after [date].
  static int dueOnOrAfter(int dueDay, int date) {
    final y = yearOf(date), m = monthOf(date);
    final same = clampedDay(y, m, dueDay);
    if (same >= date) return same;
    final (ny, nm) = addMonths(y, m, 1);
    return clampedDay(ny, nm, dueDay);
  }

  /// A card's statement on [today]: null before it has anything on or
  /// before the statement date.
  ({int closedOn, int balance, int credited, int remaining, int? dueOn})?
  statementOf(String cardId, int today) {
    final card = accounts[cardId]!;
    final day = card.statementDay;
    if (day == null) return null;
    final closedOn = lastStatementOn(day, today);
    final touched = txs.values.any(
      (t) => t.date <= closedOn && t.balance.containsKey(cardId),
    );
    if (!touched) return null;
    final balance = this.balance(cardId, asOf: closedOn);
    var credited = 0;
    for (final tx in txs.values) {
      final change = tx.balance[cardId];
      if (tx.date > closedOn && change != null && change < 0) {
        credited -= change;
      }
    }
    final left = balance - credited;
    return (
      closedOn: closedOn,
      balance: balance,
      credited: credited,
      remaining: left > 0 ? left : 0,
      dueOn: card.dueDay == null ? null : dueAfter(card.dueDay!, closedOn),
    );
  }

  /// Months from [today]'s month to [targetOn]'s, both counted.
  static int monthsLeft(int today, int targetOn) =>
      (yearOf(targetOn) * 12 + monthOf(targetOn)) -
      (yearOf(today) * 12 + monthOf(today)) +
      1;

  /// [remaining] spread over [months], rounded up to the minor unit.
  static int perMonth(int remaining, int months) =>
      (remaining + months - 1) ~/ months;
}

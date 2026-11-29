import 'package:centsy_engine/centsy_engine.dart';

import 'audit_book.dart';
import 'audit_run.dart';

/// The audit's seeded datasets (M7.1): three people, two years each
/// (January 2025 to a few weeks past "today", 21 November 2026), recorded
/// through the app's services day by day. Seeds make every run the same;
/// a different seed is a different person with the same habits.
typedef Persona = Future<void> Function(AuditRun r);

const auditToday = 20261121;
const _first = 20250102;
const _last = 20261210;

/// Every day from [_first] to [_last], stepping 1–3 days.
Iterable<int> _days(AuditRun r) sync* {
  var (y, m, d) = (yearOf(_first), monthOf(_first), dayOf(_first));
  while (ymd(y, m, d) <= _last) {
    yield ymd(y, m, d);
    d += 1 + r.rng.nextInt(3);
    while (d > daysIn(y, m)) {
      d -= daysIn(y, m);
      (y, m) = addMonths(y, m, 1);
    }
  }
}

/// Each month's [day] (clamped) from January 2025 to [_last].
Iterable<int> _monthly(int day) sync* {
  var (y, m) = (2025, 1);
  while (true) {
    final date = clampedDay(y, m, day);
    if (date > _last) return;
    yield date;
    (y, m) = addMonths(y, m, 1);
  }
}

T _pick<T>(AuditRun r, List<T> xs) => xs[r.rng.nextInt(xs.length)];

int _amount(AuditRun r, int min, int max) => min + r.rng.nextInt(max - min + 1);

/// Edits, deletes, undoes and refunds a few earlier expenses: what people
/// do to fix mistakes. [accounts] and [categories] are what an edit may
/// move an expense to.
Future<void> _fixUps(
  AuditRun r,
  int date,
  List<String> accounts,
  List<String> categories,
) async {
  final roll = r.rng.nextInt(100);
  if (roll < 3 && r.editable.isNotEmpty) {
    final id = _pick(r, r.editable);
    final lines = [(_pick(r, categories), _amount(r, 100, 90000))];
    if (r.rng.nextInt(3) == 0) {
      lines.add((
        _other(r, categories, lines.first.$1),
        _amount(r, 100, 20000),
      ));
    }
    // Moved to another day of the same fortnight, sometimes another account.
    final when = r.book.txs[id]!.date;
    await r.editExpense(id, _pick(r, accounts), lines, when);
  } else if (roll < 5 && r.editable.isNotEmpty) {
    final id = r.editable.removeAt(r.rng.nextInt(r.editable.length));
    await r.delete(id);
  } else if (roll < 6 && r.book.deleted.isNotEmpty) {
    await r.restore(_pick(r, r.book.deleted.keys.toList()));
  } else if (roll < 9 && r.refundable.isNotEmpty) {
    final of = _pick(r, r.refundable.keys.toList());
    final (_, _, amount) = r.refundable[of]!;
    final refundOn = r.book.txs[of]!.date > date ? r.book.txs[of]!.date : date;
    await r.refund(of, 1 + r.rng.nextInt(amount), refundOn);
  }
}

/// A student: cash and GCash, a savings account, small amounts, one
/// automatic bill on the 31st, a budget with a parent category, both kinds
/// of goal and a small loan to a friend.
Future<void> student(AuditRun r) async {
  final cash = await r.account(
    'Cash',
    AccountKind.cash,
    liability: false,
    spendable: true,
    opening: 150000,
  );
  final gcash = await r.account(
    'GCash',
    AccountKind.ewallet,
    liability: false,
    spendable: true,
    opening: 300050,
  );
  final savings = await r.account(
    'Savings',
    AccountKind.savings,
    liability: false,
    spendable: false,
    opening: 2000000,
  );
  final food = await r.category('Food', income: false);
  final dining = await r.category('Dining', income: false, parent: food);
  final snacks = await r.category('Snacks', income: false, parent: food);
  final transport = await r.category('Transport', income: false);
  final school = await r.category('School', income: false);
  final fun = await r.category('Fun', income: false);
  final allowance = await r.category('Allowance', income: true);
  final gigs = await r.category('Gigs', income: true);
  final interest = await r.category('Interest', income: true);

  await r.budget(food, 600000, 20250105);
  await r.budget(transport, 200000, 20250105);
  await r.budget(fun, 150000, 20250105);
  final laptop = await r.goal('Laptop', 6000000, targetOn: 20271231);
  await r.goal('Emergency', 3000000, targetOn: 20260630, linked: savings);
  await r.monthlyBill(
    'Phone plan',
    gcash,
    school,
    59900,
    day: 31,
    createdOn: 20250110,
  );
  final mika = await r.debt(
    'Mika',
    owedToMe: true,
    amount: 100000,
    date: 20250301,
    via: cash,
  );

  final spend = [food, dining, snacks, transport, school, fun];
  final incomes = [
    for (final d in _monthly(1)) d,
    for (final d in _monthly(16)) d,
  ]..sort();
  var nextIncome = 0;
  var mikaPaid = 0;
  for (final date in _days(r)) {
    while (nextIncome < incomes.length && incomes[nextIncome] <= date) {
      await r.income(gcash, [(allowance, 500000)], incomes[nextIncome++]);
    }
    for (var i = 0; i < 1 + r.rng.nextInt(2); i++) {
      final lines = [(_pick(r, spend), _amount(r, 2000, 60000))];
      if (r.rng.nextInt(6) == 0) {
        lines.add((_other(r, spend, lines.first.$1), _amount(r, 500, 9000)));
      }
      await r.expense(_pick(r, [cash, gcash]), lines, date);
    }
    final roll = r.rng.nextInt(100);
    if (roll < 6) {
      await r.transfer(gcash, cash, _amount(r, 20000, 100000), date);
    } else if (roll < 9) {
      await r.transfer(gcash, savings, _amount(r, 50000, 200000), date);
    } else if (roll < 11) {
      await r.income(cash, [(gigs, _amount(r, 30000, 250000))], date);
    } else if (roll < 15) {
      final saved = r.book.allocations[laptop]!;
      final back = saved > 0 && r.rng.nextInt(4) == 0;
      await r.setAside(
        laptop,
        back ? -1 - r.rng.nextInt(saved) : _amount(r, 10000, 90000),
        date,
      );
    } else if (roll < 16 && date <= auditToday) {
      final now = r.book.balance(cash, asOf: date);
      await r.adjustTo(cash, now + _amount(r, -5000, 5000), date);
    } else if (roll < 18 && date >= 20250301 && mikaPaid < 100000) {
      // The last repayment overpays by ₱5: Mika's balance flips.
      final left = 100000 - mikaPaid;
      final part = left <= 30000 ? left + 500 : _amount(r, 10000, 30000);
      await r.repay(
        mika,
        cash,
        part,
        date,
        interest: r.rng.nextBool() ? 0 : _amount(r, 100, 2000),
        interestCategory: interest,
      );
      mikaPaid += part;
    }
    await _fixUps(r, date, [cash, gcash], spend);
  }
}

/// A household: salary into the bank, most spending on two credit cards
/// (statement days 25 and 31) paid from the bank, a car loan from before
/// Centsy with interest, a friend who borrows more and pays back, an
/// investment kept out of net worth, two automatic bills.
Future<void> household(AuditRun r) async {
  final bpi = await r.account(
    'BPI',
    AccountKind.bank,
    liability: false,
    spendable: true,
    opening: 8500000,
  );
  final cash = await r.account(
    'Wallet',
    AccountKind.cash,
    liability: false,
    spendable: true,
    opening: 500000,
  );
  final card = await r.account(
    'Visa',
    AccountKind.creditCard,
    liability: true,
    spendable: false,
    opening: 1200000,
    creditLimit: 10000000,
    statementDay: 25,
    dueDay: 15,
  );
  final card2 = await r.account(
    'Mastercard',
    AccountKind.creditCard,
    liability: true,
    spendable: false,
    creditLimit: 5000000,
    statementDay: 31,
    dueDay: 20,
    openedOn: 20250201,
  );
  final fund = await r.account(
    'Savings',
    AccountKind.savings,
    liability: false,
    spendable: false,
  );
  final stocks = await r.account(
    'Stocks',
    AccountKind.investment,
    liability: false,
    spendable: false,
    inNetWorth: false,
    opening: 10000000,
  );
  final home = await r.category('Home', income: false);
  final utilities = await r.category('Utilities', income: false, parent: home);
  final rent = await r.category('Rent', income: false, parent: home);
  final groceries = await r.category('Groceries', income: false);
  final dining = await r.category('Dining', income: false);
  final shopping = await r.category('Shopping', income: false);
  final kids = await r.category('Kids', income: false);
  final interestPaid = await r.category('Interest paid', income: false);
  final salary = await r.category('Salary', income: true);
  final rewards = await r.category('Rewards', income: true);
  final interestEarned = await r.category('Interest earned', income: true);

  await r.budget(home, 3500000, 20250120);
  await r.budget(groceries, 2500000, 20250120);
  await r.budget(dining, 800000, 20250120);
  await r.goal('House fund', 50000000, targetOn: 20280630, linked: fund);
  final vacation = await r.goal('Vacation', 15000000, targetOn: 20260331);
  await r.monthlyBill('Rent', bpi, rent, 2500000, day: 1, createdOn: 20250115);
  await r.monthlyBill(
    'Internet',
    card,
    utilities,
    169900,
    day: 31,
    createdOn: 20250115,
  );
  final car = await r.debt(
    'Car loan',
    owedToMe: false,
    amount: 80000000,
    date: 20250101,
  );
  final juan = await r.debt(
    'Juan',
    owedToMe: true,
    amount: 500000,
    date: 20250210,
    via: bpi,
  );

  final spend = [utilities, groceries, dining, shopping, kids];
  final paydays = [
    for (final d in _monthly(15)) d,
    for (final d in _monthly(31)) d,
  ]..sort();
  final carPayments = _monthly(5).toList();
  final cardPayments = _monthly(10).toList();
  var (nextPay, nextCar, nextCard) = (0, 0, 0);
  for (final date in _days(r)) {
    while (nextPay < paydays.length && paydays[nextPay] <= date) {
      await r.income(bpi, [(salary, 4500000)], paydays[nextPay++]);
    }
    while (nextCar < carPayments.length && carPayments[nextCar] <= date) {
      final owed = r.book.balance(r.debts[car]!.account);
      if (owed > 0) {
        await r.repay(
          car,
          bpi,
          owed < 1800000 ? owed : 1800000,
          carPayments[nextCar],
          interest: owed ~/ 150,
          interestCategory: interestPaid,
        );
      }
      nextCar++;
    }
    while (nextCard < cardPayments.length && cardPayments[nextCard] <= date) {
      final on = cardPayments[nextCard++];
      for (final c in [card, card2]) {
        final owed = r.book.balance(c, asOf: on);
        if (owed > 0) {
          await r.transfer(
            bpi,
            c,
            r.rng.nextInt(4) == 0 ? owed ~/ 2 : owed,
            on,
          );
        }
      }
    }
    for (var i = 0; i < 1 + r.rng.nextInt(3); i++) {
      final from = r.rng.nextInt(10) < 6
          ? _pick(r, [card, card, card2])
          : _pick(r, [bpi, cash]);
      final lines = [(_pick(r, spend), _amount(r, 5000, 450000))];
      if (r.rng.nextInt(5) == 0) {
        lines.add((_other(r, spend, lines.first.$1), _amount(r, 1000, 80000)));
      }
      await r.expense(from, lines, date);
    }
    final roll = r.rng.nextInt(100);
    if (roll < 4) {
      await r.transfer(bpi, cash, _amount(r, 200000, 800000), date);
    } else if (roll < 7) {
      await r.transfer(bpi, fund, _amount(r, 500000, 2000000), date);
    } else if (roll < 9) {
      await r.income(_pick(r, [card, card2]), [
        (rewards, _amount(r, 1000, 30000)),
      ], date);
    } else if (roll < 11 && date <= auditToday) {
      final now = r.book.balance(stocks, asOf: date);
      await r.adjustTo(stocks, now + _amount(r, -400000, 600000), date);
    } else if (roll < 13) {
      await r.setAside(vacation, _amount(r, 100000, 900000), date);
    } else if (roll < 14 && date >= 20250210) {
      await r.lendOrBorrowMore(juan, bpi, _amount(r, 50000, 300000), date);
    } else if (roll < 16 &&
        date >= 20250210 &&
        r.book.balance(r.debts[juan]!.account) > 0) {
      final owed = r.book.balance(r.debts[juan]!.account);
      await r.repay(
        juan,
        cash,
        owed < 60000 ? owed : _amount(r, 10000, 60000),
        date,
        interest: r.rng.nextBool() ? _amount(r, 100, 5000) : 0,
        interestCategory: interestEarned,
      );
    } else if (roll < 17) {
      // Cash advance: the card pays into the wallet.
      await r.transfer(card2, cash, _amount(r, 100000, 500000), date);
    }
    await _fixUps(r, date, [card, card2, bpi, cash], spend);
  }
}

/// Someone abroad: paid in dollars, spending in pesos, yen and dinars
/// (exponents 2, 0 and 3), exchanges that keep their rate, typed rates
/// each month for the dollar, yen rates only from July 2025 (stored as
/// pesos to yen, read inverted) and dinar rates only from exchanges. Before
/// a currency has a rate its amounts are listed, never added 1:1.
Future<void> abroad(AuditRun r) async {
  final php = await r.account(
    'BDO',
    AccountKind.bank,
    liability: false,
    spendable: true,
    opening: 2500000,
  );
  final usd = await r.account(
    'Chase',
    AccountKind.bank,
    liability: false,
    spendable: true,
    currency: 'USD',
    opening: 350000,
  );
  final jpy = await r.account(
    'Yen wallet',
    AccountKind.cash,
    liability: false,
    spendable: true,
    currency: 'JPY',
    opening: 20000,
  );
  final kwd = await r.account(
    'KFH',
    AccountKind.bank,
    liability: false,
    spendable: true,
    currency: 'KWD',
    opening: 150000,
  );
  final card = await r.account(
    'Amex',
    AccountKind.creditCard,
    liability: true,
    spendable: false,
    currency: 'USD',
    creditLimit: 500000,
    statementDay: 28,
    dueDay: 18,
  );
  final food = await r.category('Food', income: false);
  final travel = await r.category('Travel', income: false);
  final rent = await r.category('Rent', income: false);
  final fees = await r.category('Fees', income: false, parent: travel);
  final salary = await r.category('Salary', income: true);
  final freelance = await r.category('Freelance', income: true);

  await r.budget(food, 1500000, 20250103);
  await r.budget(travel, 2000000, 20250103);
  final lena = await r.debt(
    'Lena',
    owedToMe: true,
    amount: 25000,
    date: 20250405,
    via: usd,
    currency: 'USD',
  );

  for (final date in _monthly(1)) {
    if (date > auditToday) break;
    final m = monthOf(date) + (yearOf(date) - 2025) * 12;
    await r.rate(
      'USD',
      'PHP',
      '${55 + m % 4}.${(m * 37 % 1000).toString().padLeft(3, '0')}',
      date,
    );
    if (date >= 20250701) {
      await r.rate('PHP', 'JPY', '2.${(600 + m * 7).toString()}5', date);
    }
  }
  final paydays = _monthly(28).toList();
  final exchanges = _monthly(5).toList();
  var (nextPay, nextFx) = (0, 0);
  var lenaPaid = 0;
  for (final date in _days(r)) {
    while (nextPay < paydays.length && paydays[nextPay] <= date) {
      await r.income(usd, [(salary, 420000)], paydays[nextPay++]);
    }
    while (nextFx < exchanges.length && exchanges[nextFx] <= date) {
      final on = exchanges[nextFx++];
      final dollars = _amount(r, 50000, 150000);
      // About ₱56 to the dollar, with the odd centavo.
      await r.exchange(
        usd,
        dollars,
        php,
        dollars * 56 + r.rng.nextInt(9999),
        on,
        remember: r.rng.nextInt(3) > 0,
      );
      if (on >= 20250901) {
        final pesos = _amount(r, 500000, 1500000);
        // About 183 pesos to the dinar: fils have three decimals.
        await r.exchange(
          php,
          pesos,
          kwd,
          pesos * 1000 ~/ 18300 + r.rng.nextInt(7),
          on,
          remember: true,
        );
      }
    }
    for (var i = 0; i < 1 + r.rng.nextInt(2); i++) {
      final from = _pick(r, [php, usd, jpy, kwd, card]);
      final code = r.book.accounts[from]!.currency;
      final amount = switch (code) {
        'JPY' => _amount(r, 300, 9000),
        'KWD' => _amount(r, 500, 25000),
        'USD' => _amount(r, 500, 20000),
        _ => _amount(r, 10000, 300000),
      };
      final lines = [
        (_pick(r, [food, food, travel, fees, rent]), amount),
      ];
      if (r.rng.nextInt(6) == 0 && lines.first.$1 != fees) {
        lines.add((fees, amount ~/ 10 + 1));
      }
      await r.expense(from, lines, date);
    }
    final roll = r.rng.nextInt(100);
    if (roll < 3) {
      final to = _pick(r, [php, kwd]);
      await r.income(to, [
        (
          freelance,
          to == kwd ? _amount(r, 10000, 90000) : _amount(r, 100000, 900000),
        ),
      ], date);
    } else if (roll < 6) {
      final owed = r.book.balance(card, asOf: date);
      if (owed > 0) await r.transfer(usd, card, owed, date);
    } else if (roll < 8) {
      await r.exchange(
        usd,
        _amount(r, 2000, 20000),
        jpy,
        _amount(r, 3000, 30000),
        date,
        remember: false,
      );
    } else if (roll < 9 && date >= 20250405 && lenaPaid < 25000) {
      final part = 25000 - lenaPaid < 6000
          ? 25000 - lenaPaid
          : _amount(r, 2000, 6000);
      await r.repay(lena, usd, part, date);
      lenaPaid += part;
    }
    await _fixUps(r, date, [php, usd, card], [food, travel, fees, rent]);
  }
}

const personas = <String, Persona>{
  'student': student,
  'household': household,
  'abroad': abroad,
};

/// One of [xs] other than [not] (a split names each category once).
String _other(AuditRun r, List<String> xs, String not) => _pick(r, [
  for (final x in xs)
    if (x != not) x,
]);

import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';

import '../support/ledger_harness.dart';
import 'audit_book.dart';

/// Records a person's activity through Centsy's own services (the code the
/// screens call) and, side by side, in the audit's [AuditBook] in the
/// user's terms (M7.1). Every write goes through the app; the book never
/// reads the database.
class AuditRun {
  AuditRun._(this.h, this.book, this.rng, this.today);

  /// A fresh database with one profile in [base] currency: [into] when
  /// given (an empty encrypted file, for the recovery drills), else in
  /// memory.
  static Future<AuditRun> start({
    required int seed,
    required int today,
    String base = 'PHP',
    CentsyDatabase? into,
  }) async {
    final db =
        into ??
        CentsyDatabase(NativeDatabase.memory(setup: configureConnection));
    final h = LedgerHarness.unseeded(db, FixedClock(1735689600000));
    h.profile = await h.profiles.createProfile();
    return AuditRun._(h, AuditBook(base), Random(seed), today);
  }

  /// The same person and book on [db], a copy of this run's database (a
  /// restored backup, or another device): what the copy shows must equal
  /// the book. Writes through either run go to its own database but to the
  /// one shared book, so use one at a time.
  AuditRun on(CentsyDatabase db) {
    final copy = AuditRun._(
      LedgerHarness.unseeded(db, FixedClock(h.clock.millis))..profile = p,
      book,
      rng,
      today,
    );
    copy.recurringDates.addAll(recurringDates);
    copy.goals.addAll(goals);
    copy.budgetLimits.addAll(budgetLimits);
    copy.budgetStart = budgetStart;
    copy.debts.addAll(debts);
    copy.editable.addAll(editable);
    copy.refundable.addAll(refundable);
    copy._bills.addAll(_bills);
    return copy;
  }

  final LedgerHarness h;
  final AuditBook book;
  final Random rng;

  /// The audit's "today" (`yyyymmdd`).
  final int today;

  String get p => h.profile;

  /// Recurring templates and the dates the book expects them to record.
  final recurringDates = <String, List<int>>{};

  /// Goals by id with what the book needs: target, date, linked account.
  final goals = <String, ({int target, int? targetOn, String? account})>{};

  /// Budget limits by category id (base currency) and the first month.
  final budgetLimits = <String, int>{};
  int? budgetStart;

  /// Debts: id → account id and direction.
  final debts = <String, ({String account, bool owedToMe})>{};

  /// Expenses that may be edited or deleted (none refunded).
  final editable = <String>[];

  /// Expenses with their account and first line, for refunds.
  final refundable = <String, (String, String, int)>{};

  static CalendarDate dateOf(int d) =>
      CalendarDate(yearOf(d), monthOf(d), dayOf(d));

  static int intOf(CalendarDate d) => ymd(d.year, d.month, d.day);

  static Currency currencyOf(String code) => Currencies.byCode(code);

  Money money(int minor, String code) => Money(minor, currencyOf(code));

  Money moneyOf(String accountId, int minor) =>
      money(minor, book.accounts[accountId]!.currency);

  // ---------------------------------------------------------------------
  // Set-up
  // ---------------------------------------------------------------------

  Future<String> account(
    String name,
    AccountKind kind, {
    required bool liability,
    required bool spendable,
    String currency = 'PHP',
    int opening = 0,
    int openedOn = 20250101,
    bool inNetWorth = true,
    int? creditLimit,
    int? statementDay,
    int? dueDay,
  }) async {
    final c = currencyOf(currency);
    final String id;
    if (inNetWorth && spendable == kind.spendableByDefault) {
      id = await h.accountService.create(
        profileId: p,
        name: name,
        kind: kind,
        currency: c,
        openedOn: dateOf(openedOn),
        openingBalance: opening == 0 ? null : Money(opening, c),
        creditLimit: creditLimit == null ? null : Money(creditLimit, c),
        statementDay: statementDay,
        dueDay: dueDay,
      );
    } else {
      id = await h.accountsRepo.create(
        profileId: p,
        name: name,
        kind: kind,
        currency: c,
        isSpendable: spendable,
        includeInNetWorth: inNetWorth,
      );
      if (opening != 0) {
        await h.service.record(
          p,
          OpeningBalanceDraft(
            accountId: id,
            balance: Money(opening, c),
            occurredOn: dateOf(openedOn),
          ),
        );
      }
    }
    book.accounts[id] = AuditAccount(
      id: id,
      name: name,
      currency: currency,
      liability: liability,
      spendable: spendable,
      inNetWorth: inNetWorth,
      creditLimit: creditLimit,
      statementDay: statementDay,
      dueDay: dueDay,
    );
    if (opening != 0) {
      final ids = await h.db
          .customSelect(
            'SELECT DISTINCT transaction_id AS t FROM ledger_entries '
            'WHERE account_id = ?',
            variables: [Variable.withString(id)],
          )
          .get();
      final tx = AuditTx(ids.single.read<String>('t'), openedOn)
        ..balance[id] = opening;
      book.add(tx);
    }
    return id;
  }

  Future<String> category(
    String name, {
    required bool income,
    String? parent,
  }) async {
    final id = await h.addCategory(
      p,
      name,
      income ? CategoryKind.income : CategoryKind.expense,
      parentId: parent,
    );
    book.categories[id] = AuditCategory(
      id,
      name,
      income: income,
      parentId: parent,
    );
    return id;
  }

  // ---------------------------------------------------------------------
  // Effects in the user's terms
  // ---------------------------------------------------------------------

  /// Money leaves [accountId]: less held, or more owed.
  void _out(AuditTx tx, String accountId, int amount) {
    final liability = book.accounts[accountId]!.liability;
    tx.balance[accountId] =
        (tx.balance[accountId] ?? 0) + (liability ? amount : -amount);
  }

  /// Money arrives in [accountId]: more held, or less owed.
  void _in(AuditTx tx, String accountId, int amount) =>
      _out(tx, accountId, -amount);

  void _flow(AuditTx tx, String categoryId, String currency, int amount) {
    final key = (categoryId, currency);
    tx.flows[key] = (tx.flows[key] ?? 0) + amount;
  }

  // ---------------------------------------------------------------------
  // What the user does
  // ---------------------------------------------------------------------

  AuditTx _expenseTx(
    String id,
    String accountId,
    List<(String, int)> lines,
    int date,
  ) {
    final tx = AuditTx(id, date);
    final currency = book.accounts[accountId]!.currency;
    var total = 0;
    for (final (c, amount) in lines) {
      _flow(tx, c, currency, amount);
      total += amount;
    }
    _out(tx, accountId, total);
    return tx;
  }

  ExpenseDraft _expenseDraft(
    String accountId,
    List<(String, int)> lines,
    int date,
  ) => ExpenseDraft(
    accountId: accountId,
    lines: [
      for (final (c, amount) in lines)
        CategoryLine(c, moneyOf(accountId, amount)),
    ],
    occurredOn: dateOf(date),
  );

  Future<String> expense(
    String accountId,
    List<(String, int)> lines,
    int date,
  ) async {
    final id = await h.service.record(p, _expenseDraft(accountId, lines, date));
    book.add(_expenseTx(id, accountId, lines, date));
    if (rng.nextBool()) {
      editable.add(id);
    } else {
      refundable[id] = (accountId, lines.first.$1, lines.first.$2);
    }
    return id;
  }

  Future<void> editExpense(
    String id,
    String accountId,
    List<(String, int)> lines,
    int date,
  ) async {
    await h.service.edit(p, id, _expenseDraft(accountId, lines, date));
    book.replace(_expenseTx(id, accountId, lines, date));
  }

  Future<void> delete(String id) async {
    await h.service.delete(p, id);
    book.delete(id);
  }

  Future<void> restore(String id) async {
    await h.service.restore(p, id);
    book.restore(id);
  }

  Future<String> income(
    String accountId,
    List<(String, int)> lines,
    int date,
  ) async {
    final id = await h.service.record(
      p,
      IncomeDraft(
        accountId: accountId,
        lines: [
          for (final (c, amount) in lines)
            CategoryLine(c, moneyOf(accountId, amount)),
        ],
        occurredOn: dateOf(date),
      ),
    );
    final tx = AuditTx(id, date);
    final currency = book.accounts[accountId]!.currency;
    var total = 0;
    for (final (c, amount) in lines) {
      _flow(tx, c, currency, amount);
      total += amount;
    }
    _in(tx, accountId, total);
    book.add(tx);
    return id;
  }

  /// A refund of part of expense [of], into the same account, to the same
  /// category, on [date].
  Future<String> refund(String of, int amount, int date) async {
    final (accountId, categoryId, _) = refundable.remove(of)!;
    final id = await h.service.record(
      p,
      RefundDraft(
        accountId: accountId,
        lines: [CategoryLine(categoryId, moneyOf(accountId, amount))],
        occurredOn: dateOf(date),
        refundOfId: of,
      ),
    );
    final tx = AuditTx(id, date);
    _flow(tx, categoryId, book.accounts[accountId]!.currency, -amount);
    _in(tx, accountId, amount);
    book.add(tx);
    return id;
  }

  Future<String> transfer(String from, String to, int amount, int date) async {
    final id = await h.service.record(
      p,
      TransferDraft(
        fromAccountId: from,
        toAccountId: to,
        amount: moneyOf(from, amount),
        occurredOn: dateOf(date),
      ),
    );
    final tx = AuditTx(id, date);
    _out(tx, from, amount);
    _in(tx, to, amount);
    book.add(tx);
    return id;
  }

  /// Exchanges between accounts in two currencies; keeps the rate when
  /// [remember] (the app then stores it as of [date] unless ahead of
  /// today).
  Future<String> exchange(
    String from,
    int fromAmount,
    String to,
    int toAmount,
    int date, {
    required bool remember,
  }) async {
    final result = await h.exchanges.record(
      p,
      FxTransferDraft(
        fromAccountId: from,
        fromAmount: moneyOf(from, fromAmount),
        toAccountId: to,
        toAmount: moneyOf(to, toAmount),
        occurredOn: dateOf(date),
      ),
      rememberRate: remember,
      today: dateOf(today),
    );
    final tx = AuditTx(result.transactionId, date);
    _out(tx, from, fromAmount);
    _in(tx, to, toAmount);
    book.add(tx);
    final fromCode = book.accounts[from]!.currency;
    final toCode = book.accounts[to]!.currency;
    final implied = AuditBook.impliedRate(
      fromAmount,
      fromCode,
      toAmount,
      toCode,
    );
    if (remember && date <= today && implied != null) {
      book.saveRate(fromCode, toCode, implied, date);
    }
    return result.transactionId;
  }

  /// A rate typed in Settings: [text] units of [to] per unit of [from].
  Future<void> rate(String from, String to, String text, int date) async {
    await h.rates.save(
      p,
      ExchangeRate.parse(currencyOf(from), currencyOf(to), text),
      asOf: dateOf(date),
      today: dateOf(today),
    );
    book.saveRate(from, to, text, date);
  }

  /// "Set the balance to": an adjustment so the balance on [date] reads
  /// [target].
  Future<void> adjustTo(String accountId, int target, int date) async {
    final id = await h.service.adjustBalanceTo(
      p,
      accountId,
      moneyOf(accountId, target),
      on: dateOf(date),
    );
    final delta = target - book.balance(accountId, asOf: date);
    if (delta == 0) {
      if (id != null) throw StateError('adjusted with nothing to change');
      return;
    }
    if (id == null) throw StateError('no adjustment for $delta');
    book.add(AuditTx(id, date)..balance[accountId] = delta);
  }

  // ---------------------------------------------------------------------
  // Debts
  // ---------------------------------------------------------------------

  Future<String> debt(
    String counterparty, {
    required bool owedToMe,
    required int amount,
    required int date,
    String? via,
    String currency = 'PHP',
  }) async {
    final id = await h.debtService.create(
      profileId: p,
      direction: owedToMe ? DebtDirection.owedToMe : DebtDirection.iOwe,
      counterparty: counterparty,
      amount: money(amount, currency),
      occurredOn: dateOf(date),
      viaAccountId: via,
    );
    final row = await h.db
        .customSelect(
          'SELECT account_id AS a FROM debts WHERE id = ?',
          variables: [Variable.withString(id)],
        )
        .getSingle();
    final accountId = row.read<String>('a');
    book.accounts[accountId] = AuditAccount(
      id: accountId,
      name: counterparty,
      currency: currency,
      liability: !owedToMe,
      spendable: false,
    );
    debts[id] = (account: accountId, owedToMe: owedToMe);
    final txId =
        (await h.db
                .customSelect(
                  'SELECT DISTINCT transaction_id AS t FROM ledger_entries WHERE account_id = ?',
                  variables: [Variable.withString(accountId)],
                )
                .get())
            .single
            .read<String>('t');
    final tx = AuditTx(txId, date)
      ..balance[accountId] = amount
      ..debt[accountId] = (more: amount, repaid: 0, interest: 0);
    if (via != null) {
      // Lending takes the money out of [via]; borrowing puts it in.
      owedToMe ? _out(tx, via, amount) : _in(tx, via, amount);
    }
    book.add(tx);
    return id;
  }

  Future<void> lendOrBorrowMore(
    String debtId,
    String via,
    int amount,
    int date,
  ) async {
    final d = debts[debtId]!;
    final id = await h.debtService.addMore(
      profileId: p,
      debtId: debtId,
      amount: moneyOf(d.account, amount),
      accountId: via,
      occurredOn: dateOf(date),
    );
    final tx = AuditTx(id, date)
      ..balance[d.account] = amount
      ..debt[d.account] = (more: amount, repaid: 0, interest: 0);
    d.owedToMe ? _out(tx, via, amount) : _in(tx, via, amount);
    book.add(tx);
  }

  /// A repayment of [principal] with [interest] on top: paid from [via]
  /// on a loan, received into it on money owed to me.
  Future<void> repay(
    String debtId,
    String via,
    int principal,
    int date, {
    int interest = 0,
    String? interestCategory,
  }) async {
    final d = debts[debtId]!;
    final id = await h.debtService.recordPayment(
      profileId: p,
      debtId: debtId,
      principal: moneyOf(d.account, principal),
      accountId: via,
      occurredOn: dateOf(date),
      interest: interest == 0 ? null : moneyOf(d.account, interest),
      interestCategoryId: interest == 0 ? null : interestCategory,
    );
    final tx = AuditTx(id, date)
      ..balance[d.account] = -principal
      ..debt[d.account] = (more: 0, repaid: principal, interest: interest);
    if (d.owedToMe) {
      _in(tx, via, principal + interest);
    } else {
      _out(tx, via, principal + interest);
    }
    if (interest != 0) {
      _flow(tx, interestCategory!, book.accounts[via]!.currency, interest);
    }
    book.add(tx);
  }

  // ---------------------------------------------------------------------
  // Goals, budgets, recurring
  // ---------------------------------------------------------------------

  Future<String> goal(
    String name,
    int target, {
    int? targetOn,
    String? linked,
  }) async {
    final id = await h.goals.create(
      profileId: p,
      name: name,
      target: linked == null
          ? money(target, book.base)
          : moneyOf(linked, target),
      mode: linked == null ? GoalMode.allocations : GoalMode.linkedAccount,
      linkedAccountId: linked,
      targetOn: targetOn == null ? null : dateOf(targetOn),
    );
    goals[id] = (target: target, targetOn: targetOn, account: linked);
    book.allocations[id] = 0;
    return id;
  }

  /// Sets aside [amount] (negative takes back) for allocation goal [id].
  Future<void> setAside(String id, int amount, int date) async {
    await h.goals.allocate(
      profileId: p,
      goalId: id,
      amount: money(amount, book.base),
      on: dateOf(date),
    );
    book.allocations[id] = book.allocations[id]! + amount;
  }

  Future<void> budget(String categoryId, int limit, int on) async {
    await h.budgets.setLimit(
      profileId: p,
      categoryId: categoryId,
      limit: money(limit, book.base),
      today: dateOf(on),
    );
    budgetLimits[categoryId] = limit;
    budgetStart ??= on ~/ 100 * 100 + 1;
  }

  /// A monthly automatic expense on [day] (clamped to the month's end),
  /// created on [createdOn]. The book lists the dates it should record.
  Future<String> monthlyBill(
    String name,
    String accountId,
    String categoryId,
    int amount, {
    required int day,
    required int createdOn,
  }) async {
    final id = await h.recurring.create(
      p,
      RecurringInput(
        name: name,
        type: TransactionType.expense,
        accountId: accountId,
        categoryId: categoryId,
        amount: moneyOf(accountId, amount),
        rule: RecurrenceRule.monthly(day: day),
        startsOn: dateOf(createdOn),
        autoPost: true,
      ),
      today: dateOf(createdOn),
    );
    final dates = <int>[];
    var (y, m) = (yearOf(createdOn), monthOf(createdOn));
    while (true) {
      final due = clampedDay(y, m, day);
      if (due > today) break;
      if (due >= createdOn) dates.add(due);
      (y, m) = addMonths(y, m, 1);
    }
    recurringDates[id] = dates;
    _bills[id] = (accountId, categoryId, amount);
    return id;
  }

  final _bills = <String, (String, String, int)>{};

  /// Records what automatic templates owe up to today, as the app does on
  /// start, until nothing is left (each run records at most 100). Returns
  /// the dates recorded per template, read back from the database.
  Future<Map<String, List<int>>> runRecurring() async {
    final recorded = <String>[];
    while (true) {
      final report = await h.recurringService.generateDue(
        p,
        today: dateOf(today),
      );
      if (report.failed.isNotEmpty) {
        throw StateError('failed: ${report.failed}');
      }
      if (report.recorded.isEmpty) break;
      recorded.addAll(report.recorded);
    }
    final out = <String, List<int>>{};
    for (final id in recorded) {
      final row = await h.db
          .customSelect(
            'SELECT occurred_on AS d, recurring_template_id AS t FROM transactions WHERE id = ?',
            variables: [Variable.withString(id)],
          )
          .getSingle();
      final date = intOf(CalendarDate.parse(row.read<String>('d')));
      final template = row.read<String>('t');
      (out[template] ??= []).add(date);
      final (accountId, categoryId, amount) = _bills[template]!;
      book.add(_expenseTx(id, accountId, [(categoryId, amount)], date));
    }
    return out;
  }

  /// Every automatic template's recorded dates, as the database holds them
  /// (live transactions, oldest first).
  Future<Map<String, List<int>>> recordedRecurringDates() async {
    final out = <String, List<int>>{};
    final rows = await h.db
        .customSelect(
          'SELECT occurred_on AS d, recurring_template_id AS t '
          'FROM transactions WHERE recurring_template_id IS NOT NULL '
          'AND deleted_at IS NULL ORDER BY occurred_on, id',
        )
        .get();
    for (final row in rows) {
      (out[row.read<String>('t')] ??= []).add(
        intOf(CalendarDate.parse(row.read<String>('d'))),
      );
    }
    return out;
  }

  Future<void> close() => h.close();
}

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

CalendarDate d(int m, int day) => CalendarDate(2026, m, day);

/// Credit card statements read from the ledger (M4.2, R-02): statement
/// balance, credits since, due date and available credit, through
/// ActivityQueryRepository.cardStatus.
void main() {
  late LedgerHarness h;
  late String p;
  late String card;
  setUp(() async {
    h = await LedgerHarness.create();
    p = h.profile;
    card = await h.accountsRepo.create(
      profileId: p,
      name: 'Visa',
      kind: AccountKind.creditCard,
      currency: Currencies.php,
      creditLimit: php(5000000),
      statementDay: 5,
      dueDay: 25,
    );
  });
  tearDown(() => h.db.close());

  Future<String> buy(int minor, CalendarDate on, {String cat = 'shopping'}) =>
      h.service.record(
        p,
        ExpenseDraft(
          accountId: card,
          lines: [CategoryLine(h.cat[cat]!, php(minor))],
          occurredOn: on,
        ),
      );

  Future<String> pay(int minor, CalendarDate on) => h.service.record(
    p,
    TransferDraft(
      fromAccountId: h.acct['bpi']!,
      toAccountId: card,
      amount: php(minor),
      occurredOn: on,
    ),
  );

  Future<AccountState> state() async =>
      (await h.activity.watchAccounts(p).first).singleWhere(
        (a) => a.id == card,
      );

  Future<CardStatus> status(CalendarDate today) async =>
      h.activity.cardStatus(await state(), today);

  test(
    'statement partly paid, then new purchases and a refund: what is '
    'left of the statement is due; purchase + payment is one expense',
    () async {
      await buy(300000, d(10, 20)); // previous statement
      await buy(500000, d(11, 3));
      await buy(80000, d(11, 5)); // on the statement day: on the statement
      await pay(300000, d(11, 10));
      final later = await buy(120000, d(11, 12)); // next statement
      await h.service.record(
        p,
        RefundDraft(
          accountId: card,
          lines: [CategoryLine(h.cat['shopping']!, php(20000))],
          refundOfId: later,
          occurredOn: d(11, 14),
        ),
      );
      final deleted = await pay(100000, d(11, 15));
      await h.service.delete(p, deleted);

      final s = await status(d(11, 22));
      expect(s.owed, php(300000 + 500000 + 80000 - 300000 + 120000 - 20000));
      final st = s.statement!;
      expect(st.closedOn, d(11, 5));
      expect(st.balance, php(880000));
      expect(st.credited, php(320000), reason: 'payment + refund, not deleted');
      expect(st.remaining, php(560000));
      expect(s.amountDue, php(560000));
      expect(s.dueOn, d(11, 25));
      expect(s.daysUntilDue, 3);
      expect(s.overdue, isFalse);
      expect(s.nextStatementOn, d(12, 5));
      expect(s.availableCredit, php(5000000) - s.owed);

      // R-02: the payment is a card payment (a transfer), never spending.
      expect(
        await h.categoryTotal('shopping'),
        300000 + 500000 + 80000 + 120000 - 20000,
      );
      final types = await h.db
          .customSelect(
            "SELECT type FROM transactions WHERE type = 'card_payment' "
            'AND deleted_at IS NULL',
          )
          .get();
      expect(types, hasLength(1));
    },
  );

  test(
    'paid in full, then overdue once a later statement goes unpaid',
    () async {
      await buy(500000, d(10, 28));
      await pay(500000, d(11, 20));
      final paid = await status(d(11, 22));
      expect(paid.statement!.paidInFull, isTrue);
      expect(paid.amountDue, php(0));
      expect(paid.daysUntilDue, isNull);

      await buy(250000, d(11, 30));
      final unpaid = await status(d(12, 27));
      expect(unpaid.statement!.closedOn, d(12, 5));
      expect(unpaid.statement!.balance, php(250000));
      expect(unpaid.dueOn, d(12, 25));
      expect(unpaid.overdue, isTrue);
      expect(unpaid.daysUntilDue, -2);
    },
  );

  test('no transactions by the statement date: no statement yet; what is '
      'owed is due on the due day', () async {
    await buy(450000, d(11, 10));
    final s = await status(d(11, 22));
    expect(s.statement, isNull);
    expect(s.dueOn, d(11, 25));
    expect(s.amountDue, php(450000));
    expect(s.nextStatementOn, d(12, 5));
  });

  test('statement day 31 closes on Nov 30, including that day', () async {
    final id = await h.accountsRepo.create(
      profileId: p,
      name: 'Month end',
      kind: AccountKind.creditCard,
      currency: Currencies.php,
      statementDay: 31,
      dueDay: 31,
    );
    await h.service.record(
      p,
      ExpenseDraft(
        accountId: id,
        lines: [CategoryLine(h.cat['food']!, php(10000))],
        occurredOn: d(11, 30),
      ),
    );
    final a = (await h.activity.watchAccounts(p).first).singleWhere(
      (a) => a.id == id,
    );
    final s = await h.activity.cardStatus(a, d(11, 30));
    expect(s.statement!.closedOn, d(11, 30));
    expect(s.statement!.balance, php(10000));
    expect(s.dueOn, d(12, 31));
    expect(s.nextStatementOn, d(12, 31));
  });

  test('a card without statement or due day: owed and credit only', () async {
    await buy(10000, d(11, 1));
    final a = (await h.activity.watchAccounts(p).first).singleWhere(
      (a) => a.id == h.acct['card'],
    );
    final s = await h.activity.cardStatus(a, d(11, 22));
    expect(s.statement, isNull);
    expect(s.dueOn, isNull);
    expect(s.availableCredit, isNull);
    expect(s.owed, php(0));
  });

  group('payment reminder setting', () {
    final refused = throwsA(
      isA<AccountValidationException>().having(
        (e) => e.violation,
        'violation',
        AccountViolation.invalidCardDetails,
      ),
    );

    test('stored on cards, kept by an edit that passes it', () async {
      final id = await h.accountsRepo.create(
        profileId: p,
        name: 'Mastercard',
        kind: AccountKind.creditCard,
        currency: Currencies.php,
        dueDay: 15,
        dueReminderDays: 3,
      );
      Future<int?> stored() async => (await h.activity.watchAccounts(p).first)
          .singleWhere((a) => a.id == id)
          .row
          .dueReminderDays;
      expect(await stored(), 3);
      await h.accountsRepo.update(
        profileId: p,
        id: id,
        name: 'Mastercard',
        isSpendable: false,
        includeInNetWorth: true,
        dueDay: 15,
        dueReminderDays: 0,
      );
      expect(await stored(), 0);
      await h.accountsRepo.update(
        profileId: p,
        id: id,
        name: 'Mastercard',
        isSpendable: false,
        includeInNetWorth: true,
        dueDay: 15,
      );
      expect(await stored(), isNull, reason: 'null turns it off');
    });

    test('refused on other accounts and outside 0..30 days', () async {
      expect(
        () => h.accountsRepo.create(
          profileId: p,
          name: 'Bank',
          kind: AccountKind.bank,
          currency: Currencies.php,
          dueReminderDays: 1,
        ),
        refused,
      );
      for (final days in [-1, 31]) {
        expect(
          () => h.accountService.create(
            profileId: p,
            name: 'Card',
            kind: AccountKind.creditCard,
            currency: Currencies.php,
            openedOn: d(11, 22),
            dueReminderDays: days,
          ),
          refused,
        );
      }
    });
  });
}

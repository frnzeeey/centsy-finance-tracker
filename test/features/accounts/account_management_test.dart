import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/accounts/application/account_service.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

/// A ledger whose writes always fail (to prove account creation rolls back).
class _FailingLedger extends LedgerService {
  _FailingLedger(super.repo);

  @override
  Future<String> record(String profileId, TransactionDraft draft) async =>
      throw StateError('ledger write failed');
}

void main() {
  late LedgerHarness h;
  setUp(() async => h = await LedgerHarness.create());
  tearDown(() => h.db.close());

  Future<AccountState> account(String id) async =>
      (await h.activity.watchAccounts(h.profile).first).singleWhere(
        (a) => a.id == id,
      );

  Matcher violation(AccountViolation v) => isA<AccountValidationException>()
      .having((e) => e.violation, 'violation', v);

  group('create with opening balance', () {
    test('asset, overdrawn asset and liability show their display balance; '
        'never income or spending', () async {
      final wallet = await h.accountService.create(
        profileId: h.profile,
        name: 'Wallet',
        kind: AccountKind.cash,
        currency: Currencies.php,
        openedOn: day,
        openingBalance: php(235000),
      );
      final bank = await h.accountService.create(
        profileId: h.profile,
        name: 'Overdrawn',
        kind: AccountKind.bank,
        currency: Currencies.php,
        openedOn: day,
        openingBalance: php(-5000),
      );
      final card = await h.accountService.create(
        profileId: h.profile,
        name: 'Visa',
        kind: AccountKind.creditCard,
        currency: Currencies.php,
        openedOn: day,
        openingBalance: php(874000),
        creditLimit: php(5000000),
      );
      expect((await account(wallet)).displayBalance, php(235000));
      expect((await account(bank)).displayBalance, php(-5000));
      final visa = await account(card);
      expect(visa.displayBalance, php(874000), reason: 'amount owed');
      expect(visa.creditLimit, php(5000000));

      final flow = await h.summary.cashFlow(h.profile, DatePeriod(day, day));
      expect(flow.income.isZero && flow.expenses.isZero, isTrue);
      final sheet = await h.summary.balanceSheet(h.profile, asOf: day);
      expect(sheet.netWorth.of(Currencies.php), php(235000 - 5000 - 874000));
    });

    test('zero opening balance records no transaction', () async {
      await h.accountService.create(
        profileId: h.profile,
        name: 'Empty',
        kind: AccountKind.ewallet,
        currency: Currencies.php,
        openedOn: day,
        openingBalance: php(0),
      );
      expect(await h.activity.watchActivity(h.profile).first, isEmpty);
    });

    test('opening balance in another currency is refused', () async {
      expect(
        () => h.accountService.create(
          profileId: h.profile,
          name: 'Mixed',
          kind: AccountKind.cash,
          currency: Currencies.php,
          openedOn: day,
          openingBalance: usd(100),
        ),
        throwsA(isA<CurrencyMismatchException>()),
      );
    });

    test('a failed opening balance leaves no account behind', () async {
      final before = (await h.activity.watchAccounts(h.profile).first).length;
      final failing = AccountService(
        h.accountsRepo,
        _FailingLedger(h.repo),
        h.repo,
      );
      await expectLater(
        failing.create(
          profileId: h.profile,
          name: 'Half made',
          kind: AccountKind.cash,
          currency: Currencies.php,
          openedOn: day,
          openingBalance: php(100),
        ),
        throwsStateError,
      );
      final after = await h.activity.watchAccounts(h.profile).first;
      expect(after, hasLength(before));
      expect(after.map((a) => a.row.name), isNot(contains('Half made')));
    });

    test('new accounts go to the end of the list', () async {
      final id = await h.accountService.create(
        profileId: h.profile,
        name: 'Last',
        kind: AccountKind.cash,
        currency: Currencies.php,
        openedOn: day,
      );
      final all = await h.activity.watchAccounts(h.profile).first;
      expect(all.last.id, id);
    });
  });

  group('edit, archive, delete', () {
    test('update replaces the editable details', () async {
      final card = h.acct['card']!;
      await h.accountsRepo.update(
        profileId: h.profile,
        id: card,
        name: '  BDO Gold ',
        institution: 'BDO',
        isSpendable: false,
        includeInNetWorth: true,
        creditLimit: php(4000000),
        dueDay: 5,
        statementDay: 10,
      );
      final row = (await account(card)).row;
      expect(row.name, 'BDO Gold');
      expect(row.institution, 'BDO');
      expect(row.creditLimitMinor, 4000000);
      expect(row.dueDay, 5);
      expect(row.version, 2);
      expect(row.kind, AccountKind.creditCard, reason: 'kind is fixed');
    });

    test('invalid names and card details on other kinds are refused', () {
      expect(
        () => h.accountsRepo.update(
          profileId: h.profile,
          id: h.acct['cash']!,
          name: '   ',
          isSpendable: true,
          includeInNetWorth: true,
        ),
        throwsA(violation(AccountViolation.invalidName)),
      );
      expect(
        () => h.accountsRepo.update(
          profileId: h.profile,
          id: h.acct['cash']!,
          name: 'Cash',
          isSpendable: true,
          includeInNetWorth: true,
          dueDay: 5,
        ),
        throwsA(violation(AccountViolation.invalidCardDetails)),
      );
      expect(
        () => h.accountsRepo.update(
          profileId: 'someone-else',
          id: h.acct['cash']!,
          name: 'Cash',
          isSpendable: true,
          includeInNetWorth: true,
        ),
        throwsA(violation(AccountViolation.notFound)),
      );
    });

    test('archive keeps balance and history; unarchive restores it', () async {
      final cash = h.acct['cash']!;
      await h.service.record(
        h.profile,
        ExpenseDraft(
          accountId: cash,
          lines: [CategoryLine(h.cat['food']!, php(500))],
          occurredOn: day,
        ),
      );
      await h.accountsRepo.setArchived(h.profile, cash, archived: true);
      final archived = await account(cash);
      expect(archived.row.isArchived, isTrue);
      expect(archived.displayBalance, php(-500));
      await h.accountsRepo.setArchived(h.profile, cash, archived: false);
      expect((await account(cash)).row.isArchived, isFalse);
    });

    test(
      'unused accounts can be deleted; used ones must be archived',
      () async {
        final gcash = h.acct['gcash']!;
        await h.accountsRepo.delete(h.profile, gcash);
        final ids = (await h.activity.watchAccounts(h.profile).first).map(
          (a) => a.id,
        );
        expect(ids, isNot(contains(gcash)));

        final cash = h.acct['cash']!;
        final tx = await h.service.record(
          h.profile,
          ExpenseDraft(
            accountId: cash,
            lines: [CategoryLine(h.cat['food']!, php(500))],
            occurredOn: day,
          ),
        );
        expect(
          () => h.accountsRepo.delete(h.profile, cash),
          throwsA(violation(AccountViolation.inUse)),
        );
        // A deleted transaction can be restored, so it still counts.
        await h.service.delete(h.profile, tx);
        expect(
          () => h.accountsRepo.delete(h.profile, cash),
          throwsA(violation(AccountViolation.inUse)),
        );
      },
    );
  });

  group('activity', () {
    test('newest first, with names; filtered by account; limited', () async {
      final cash = h.acct['cash']!;
      final bpi = h.acct['bpi']!;
      await h.service.record(
        h.profile,
        IncomeDraft(
          accountId: bpi,
          lines: [CategoryLine(h.cat['salary']!, php(3000000))],
          occurredOn: CalendarDate(2026, 11, 15),
          payee: 'Employer',
        ),
      );
      await h.service.record(
        h.profile,
        TransferDraft(
          fromAccountId: bpi,
          toAccountId: cash,
          amount: php(200000),
          occurredOn: CalendarDate(2026, 11, 18),
        ),
      );
      await h.service.record(
        h.profile,
        ExpenseDraft(
          accountId: cash,
          lines: [CategoryLine(h.cat['food']!, php(28900))],
          occurredOn: day,
          payee: 'Jollibee',
        ),
      );

      final all = await h.activity.watchActivity(h.profile).first;
      expect(all.map((a) => a.type), [
        TransactionType.expense,
        TransactionType.transfer,
        TransactionType.income,
      ]);
      final lunch = all.first;
      expect(lunch.payee, 'Jollibee');
      expect(lunch.occurredOn, day);
      final food = lunch.entries.singleWhere((e) => e.categoryId != null);
      expect(food.categoryName, 'food');
      expect(food.amount, php(28900));
      final paid = lunch.entries.singleWhere((e) => e.accountId != null);
      expect(paid.accountName, 'cash');
      expect(paid.accountKind, AccountKind.cash);
      expect(paid.amount, php(-28900), reason: 'debit-positive ledger sign');

      final cashOnly = await h.activity
          .watchActivity(h.profile, accountId: cash)
          .first;
      expect(cashOnly.map((a) => a.type), [
        TransactionType.expense,
        TransactionType.transfer,
      ]);
      expect(
        await h.activity.watchActivity(h.profile, limit: 1).first,
        hasLength(1),
      );
    });

    test('streams update when the ledger changes', () async {
      final updates = h.activity.watchActivity(h.profile);
      final balances = h.activity
          .watchAccounts(h.profile)
          .map(
            (all) =>
                all.singleWhere((a) => a.id == h.acct['cash']).displayBalance,
          );
      final activityDone = expectLater(
        updates.map((xs) => xs.length),
        emitsInOrder([0, 1]),
      );
      final balanceDone = expectLater(
        balances,
        emitsInOrder([php(0), php(-500)]),
      );
      await Future<void>.delayed(Duration.zero);
      await h.service.record(
        h.profile,
        ExpenseDraft(
          accountId: h.acct['cash']!,
          lines: [CategoryLine(h.cat['food']!, php(500))],
          occurredOn: day,
        ),
      );
      await activityDone;
      await balanceDone;
    });
  });

  group('settings and profile', () {
    test('settings round-trip and overwrite', () async {
      expect(await h.settings.read(SettingKeys.onboardingComplete), isNull);
      await h.settings.write(SettingKeys.onboardingComplete, 'false');
      await h.settings.write(SettingKeys.onboardingComplete, 'true');
      expect(await h.settings.read(SettingKeys.onboardingComplete), 'true');
    });

    test('the primary profile is the oldest live one', () async {
      expect(await h.profiles.primaryProfileId(), h.profile);
    });
  });
}

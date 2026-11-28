import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/accounts/application/account_service.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/debts/application/debt_service.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

/// The Free limit of active asset accounts (FREEMIUM §2–3, D-1, M6.1),
/// enforced in AccountRepository whoever creates the account.
void main() {
  late LedgerHarness h;
  late AccountRepository strict;
  late AccountService strictService;

  setUp(() async {
    // cash, gcash, bpi and usd count; card, loan and juan (receivable)
    // don't.
    h = await LedgerHarness.create();
    strict = AccountRepository(
      h.db,
      clock: h.clock,
      ids: h.ids,
      entitlements: const EntitlementService(enforcesLimits: true),
    );
    strictService = AccountService(strict, h.service, h.repo);
  });
  tearDown(() => h.db.close());

  final refused = throwsA(
    isA<AccountValidationException>().having(
      (e) => e.violation,
      'violation',
      AccountViolation.limitReached,
    ),
  );

  Future<String> add(
    String name, [
    AccountKind kind = AccountKind.ewallet,
    AccountRepository? repo,
  ]) => (repo ?? strict).create(
    profileId: h.profile,
    name: name,
    kind: kind,
    currency: Currencies.php,
  );

  test(
    'counts live, unarchived asset accounts one spends or saves from',
    () async {
      expect(await strict.activeCount(h.profile), 4);
      await h.accountsRepo.setArchived(
        h.profile,
        h.acct['gcash']!,
        archived: true,
      );
      expect(await strict.activeCount(h.profile), 3);
      final spare = await add('Spare');
      await strict.delete(h.profile, spare);
      expect(await strict.activeCount(h.profile), 3);
    },
  );

  test('the 5th is created, the 6th refused, and nothing is written', () async {
    await add('Maya');
    expect(await strict.activeCount(h.profile), 5);
    final before = await h.db.select(h.db.accountTable).get();
    for (final kind in EntitlementService.countedAccountKinds) {
      await expectLater(add('One more', kind), refused, reason: '$kind');
    }
    expect(
      await h.db.select(h.db.accountTable).get(),
      hasLength(before.length),
    );
  });

  test('cards, loans, other liabilities and debts are never limited', () async {
    await add('Maya');
    for (final kind in [
      AccountKind.creditCard,
      AccountKind.loan,
      AccountKind.otherLiability,
      AccountKind.receivable,
    ]) {
      await add('Free ${kind.code}', kind);
    }
    final debts = DebtService(h.debts, strict, h.service, h.repo);
    for (final direction in DebtDirection.values) {
      await debts.create(
        profileId: h.profile,
        direction: direction,
        counterparty: 'Ana ${direction.code}',
        amount: php(50000),
        occurredOn: day,
      );
    }
    expect(await strict.activeCount(h.profile), 5);
  });

  test('a refused account with an opening balance leaves no entry', () async {
    await add('Maya');
    final entries = await h.db.select(h.db.ledgerEntryTable).get();
    await expectLater(
      strictService.create(
        profileId: h.profile,
        name: 'Savings',
        kind: AccountKind.savings,
        currency: Currencies.php,
        openedOn: day,
        openingBalance: php(100000),
      ),
      refused,
    );
    expect(
      await h.db.select(h.db.ledgerEntryTable).get(),
      hasLength(entries.length),
    );
  });

  test(
    'archiving frees a slot; bringing one back counts like a new one',
    () async {
      final maya = await add('Maya');
      await strict.setArchived(h.profile, maya, archived: true);
      final other = await add('Other');
      await expectLater(
        strict.setArchived(h.profile, maya, archived: false),
        refused,
      );
      await strict.setArchived(h.profile, other, archived: true);
      await strict.setArchived(h.profile, maya, archived: false);
      expect(await strict.activeCount(h.profile), 5);
      // Archiving again, and archived accounts of free kinds, never ask.
      await strict.setArchived(h.profile, maya, archived: true);
      await strict.setArchived(h.profile, h.acct['card']!, archived: true);
      await strict.setArchived(h.profile, maya, archived: false);
      await strict.setArchived(h.profile, h.acct['card']!, archived: false);
    },
  );

  test('over the limit (a downgrade): every account keeps working', () async {
    for (var i = 0; i < 4; i++) {
      await add('Extra $i', AccountKind.bank, h.accountsRepo);
    }
    expect(await strict.activeCount(h.profile), 8);
    final extra = h.acct['bpi']!;
    await strict.update(
      profileId: h.profile,
      id: extra,
      name: 'BPI Savings',
      isSpendable: true,
      includeInNetWorth: true,
    );
    await strict.rename(h.profile, extra, 'BPI');
    await strict.setArchived(h.profile, extra, archived: true);
    await h.service.record(
      h.profile,
      ExpenseDraft(
        accountId: h.acct['cash']!,
        lines: [CategoryLine(h.cat['food']!, php(1500))],
        occurredOn: day,
      ),
    );
    await expectLater(add('Ninth'), refused);
  });

  test('Pro, lifetime or not enforced: no limit', () async {
    for (final plan in const [
      EntitlementService(tier: Tier.pro, enforcesLimits: true),
      EntitlementService(tier: Tier.lifetime, enforcesLimits: true),
      EntitlementService(),
    ]) {
      final repo = AccountRepository(
        h.db,
        clock: h.clock,
        ids: h.ids,
        entitlements: plan,
      );
      await add(
        'A ${plan.tier.name} ${plan.enforcesLimits}',
        AccountKind.bank,
        repo,
      );
    }
    expect(await strict.activeCount(h.profile), 7);
  });
}

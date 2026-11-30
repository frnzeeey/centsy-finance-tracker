import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

void main() {
  late LedgerHarness h;
  setUp(() async => h = await LedgerHarness.create());
  tearDown(() => h.db.close());

  /// [perDay] expenses on each of [days] days ending on 2026-11-21.
  Future<void> seed({required int days, int perDay = 3}) async {
    for (var d = 0; d < days; d++) {
      final date = CalendarDate.today(
        DateTime(2026, 11, 21).subtract(Duration(days: d)),
      );
      for (var i = 0; i < perDay; i++) {
        await h.service.record(
          h.profile,
          ExpenseDraft(
            accountId: h.acct['cash']!,
            lines: [CategoryLine(h.cat['food']!, php(100 + i))],
            occurredOn: date,
            payee: 'Shop $d-$i',
          ),
        );
      }
    }
  }

  Future<ActivityPageResult> page(
    int minCount, {
    Set<TransactionType>? types,
    String? search,
  }) async {
    final p = await h.activity
        .watchActivityPage(
          h.profile,
          minCount: minCount,
          types: types,
          search: search,
        )
        .first;
    return (items: p.items, hasMore: p.hasMore);
  }

  test('pages hold at least the asked count, always whole days', () async {
    await seed(days: 10); // 30 transactions, 3 a day
    final first = await page(7);
    // 7 reaches into the third day: all of that day is included.
    expect(first.items, hasLength(9));
    expect(first.hasMore, isTrue);
    final dates = first.items.map((a) => a.occurredOn).toSet();
    expect(dates, hasLength(3));

    final all = await page(100);
    expect(all.items, hasLength(30));
    expect(all.hasMore, isFalse);
  });

  test('newest first; more than 500 in a page (chunked lookup)', () async {
    await seed(days: 220); // 660 transactions
    final big = await page(600);
    expect(big.items.length, greaterThanOrEqualTo(600));
    expect(big.items.every((a) => a.entries.length == 2), isTrue);
    for (var i = 1; i < big.items.length; i++) {
      expect(
        big.items[i - 1].occurredOn.compareTo(big.items[i].occurredOn),
        greaterThanOrEqualTo(0),
      );
    }
  });

  test('filters by type and searches payee, note, category, account', () async {
    await seed(days: 2);
    await h.service.record(
      h.profile,
      IncomeDraft(
        accountId: h.acct['bpi']!,
        lines: [CategoryLine(h.cat['salary']!, php(3000000))],
        occurredOn: day,
        payee: 'Employer',
        memo: 'November pay',
      ),
    );
    expect(
      (await page(50, types: {TransactionType.income})).items,
      hasLength(1),
    );
    expect((await page(50, search: 'shop 1-')).items, hasLength(3));
    expect(
      (await page(50, search: 'NOVEMBER')).items,
      hasLength(1),
      reason: 'note',
    );
    expect(
      (await page(50, search: 'salary')).items,
      hasLength(1),
      reason: 'category',
    );
    expect(
      (await page(50, search: 'bpi')).items,
      hasLength(1),
      reason: 'account',
    );
    expect((await page(50, search: 'nothing like it')).items, isEmpty);
  });

  test('typed % and _ are matched literally', () async {
    await h.service.record(
      h.profile,
      ExpenseDraft(
        accountId: h.acct['cash']!,
        lines: [CategoryLine(h.cat['food']!, php(100))],
        occurredOn: day,
        payee: '50% off_sale',
      ),
    );
    await h.service.record(
      h.profile,
      ExpenseDraft(
        accountId: h.acct['cash']!,
        lines: [CategoryLine(h.cat['food']!, php(100))],
        occurredOn: day,
        payee: '500 offXsale',
      ),
    );
    expect((await page(50, search: '50%')).items.single.payee, '50% off_sale');
    expect(
      (await page(50, search: 'off_s')).items.single.payee,
      '50% off_sale',
    );
  });

  test('an account register pages by whole days (M7.3)', () async {
    await seed(days: 10); // 30 cash expenses, 3 a day
    await h.service.record(
      h.profile,
      IncomeDraft(
        accountId: h.acct['bpi']!,
        lines: [CategoryLine(h.cat['salary']!, php(3000000))],
        occurredOn: day,
      ),
    );
    Future<ActivityPage> register(
      int minCount, {
      Set<TransactionType>? types,
    }) => h.activity
        .watchActivityPage(
          h.profile,
          minCount: minCount,
          accountId: h.acct['cash'],
          types: types,
        )
        .first;

    final first = await register(7);
    expect(first.items, hasLength(9), reason: 'the third day whole');
    expect(first.hasMore, isTrue);
    expect(first.items.map((a) => a.occurredOn).toSet(), hasLength(3));
    final all = await register(100);
    expect(all.items, hasLength(30));
    expect(all.hasMore, isFalse);
    expect(
      all.items.take(9).map((a) => a.id),
      first.items.map((a) => a.id),
      reason: 'the first page is the newest part, in the same order',
    );
    final exact = await register(30);
    expect(exact.items, hasLength(30));
    expect(exact.hasMore, isFalse);
    // With a filter the general query runs: same rows.
    final filtered = await register(100, types: {TransactionType.expense});
    expect(
      filtered.items.map((a) => a.id),
      all.items.map((a) => a.id),
      reason: 'the same order, ties included (entered later first)',
    );
    expect(
      await h.activity
          .watchActivity(h.profile, accountId: h.acct['cash'])
          .first
          .then((x) => x.map((a) => a.id)),
      all.items.map((a) => a.id),
    );
  });

  // M7.3 rewrote the account filter, the name search and the category
  // counts for speed (IN instead of a correlated EXISTS, the covering
  // index); these pin what they return.
  group('account filter, name search and category use', () {
    late String transfer;
    late String deleted;
    setUp(() async {
      await seed(days: 2); // 6 cash expenses on food
      transfer = await h.service.record(
        h.profile,
        TransferDraft(
          fromAccountId: h.acct['bpi']!,
          toAccountId: h.acct['cash']!,
          amount: php(50000),
          occurredOn: day,
        ),
      );
      await h.service.record(
        h.profile,
        IncomeDraft(
          accountId: h.acct['bpi']!,
          lines: [CategoryLine(h.cat['salary']!, php(3000000))],
          occurredOn: day,
        ),
      );
      deleted = await h.service.record(
        h.profile,
        ExpenseDraft(
          accountId: h.acct['bpi']!,
          lines: [CategoryLine(h.cat['food']!, php(700))],
          occurredOn: day,
        ),
      );
      await h.service.delete(h.profile, deleted);
    });

    test('an account sees every live transaction posted to it', () async {
      final cash = await h.activity
          .watchActivity(h.profile, accountId: h.acct['cash'])
          .first;
      expect(cash, hasLength(7)); // 6 expenses + the transfer in
      final bpi = await h.activity
          .watchActivityPage(h.profile, minCount: 50, accountId: h.acct['bpi'])
          .first;
      expect(bpi.items.map((a) => a.id), contains(transfer));
      expect(bpi.items.map((a) => a.id), isNot(contains(deleted)));
      expect(bpi.items, hasLength(2)); // the transfer out + the income
    });

    test('a name search finds both sides of a transfer', () async {
      expect(
        (await page(50, search: 'bpi')).items.map((a) => a.id).toSet(),
        hasLength(2),
        reason: 'the transfer and the income, not the deleted expense',
      );
      expect(
        (await page(50, search: 'cash')).items.map((a) => a.id),
        contains(transfer),
        reason: 'the receiving account',
      );
      expect(
        (await page(50, search: 'food', types: {TransactionType.income})).items,
        isEmpty,
      );
    });

    test('category use counts live postings only', () async {
      final use = await h.activity.watchCategoryUse(h.profile).first;
      expect(use[h.cat['food']], 6);
      expect(use[h.cat['salary']], 1);
      expect(use.keys, isNot(contains(null)));
    });
  });

  test('the page updates live', () async {
    await seed(days: 1);
    final counts = h.activity
        .watchActivityPage(h.profile, minCount: 50)
        .map((p) => p.items.length);
    final done = expectLater(counts, emitsInOrder([3, 4]));
    await Future<void>.delayed(Duration.zero);
    await h.service.record(
      h.profile,
      ExpenseDraft(
        accountId: h.acct['cash']!,
        lines: [CategoryLine(h.cat['food']!, php(100))],
        occurredOn: day,
      ),
    );
    await done;
  });
}

typedef ActivityPageResult = ({List<Activity> items, bool hasMore});

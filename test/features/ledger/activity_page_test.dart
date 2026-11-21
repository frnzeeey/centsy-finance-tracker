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

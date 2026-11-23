import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/application/currency_exchange_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

CalendarDate nov(int d) => CalendarDate(2026, 11, d);

/// Currency exchanges that can keep their rate (M4.4a, ADR-040;
/// FINANCIAL_ENGINE §3 "Convert"): both written or neither.
void main() {
  late LedgerHarness h;
  late String p;
  final today = nov(21);

  setUp(() async {
    h = await LedgerHarness.create();
    p = h.profile;
  });
  tearDown(() => h.close());

  FxTransferDraft exchange(int usdMinor, int phpMinor, CalendarDate on) =>
      FxTransferDraft(
        fromAccountId: h.acct['usd']!,
        fromAmount: usd(usdMinor),
        toAccountId: h.acct['bpi']!,
        toAmount: php(phpMinor),
        occurredOn: on,
      );

  Future<Map<String, Money>> balances() async {
    final sheet = await h.summary.balanceSheet(p, asOf: null);
    return {
      'usd': sheet.displayBalances[h.acct['usd']]!,
      'bpi': sheet.displayBalances[h.acct['bpi']]!,
    };
  }

  test('records the exchange and keeps its rate as of its date', () async {
    final result = await h.exchanges.record(
      p,
      exchange(10000, 581250, nov(20)),
      rememberRate: true,
      today: today,
    );
    expect(await balances(), {'usd': usd(-10000), 'bpi': php(581250)});
    final tx = await h.repo.findTransaction(p, result.transactionId);
    expect(tx!.type, TransactionType.fx);
    final stored = (await h.rates.all(p)).single;
    expect(stored.id, result.rateId);
    expect(stored.asOf, nov(20));
    expect(stored.rate.rateText, '58.125');
    expect(stored.rate.base, Currencies.usd);
  });

  test('without remembering, only the exchange is written', () async {
    final result = await h.exchanges.record(
      p,
      exchange(10000, 581250, nov(20)),
      rememberRate: false,
      today: today,
    );
    expect(result.rateId, isNull);
    expect(await h.rates.all(p), isEmpty);
    expect(await balances(), {'usd': usd(-10000), 'bpi': php(581250)});
  });

  test('a later exchange the same day replaces that day\x27s rate', () async {
    await h.exchanges.record(
      p,
      exchange(10000, 580000, nov(20)),
      rememberRate: true,
      today: today,
    );
    await h.exchanges.record(
      p,
      exchange(10000, 590000, nov(20)),
      rememberRate: true,
      today: today,
    );
    expect((await h.rates.all(p)).single.rate.rateText, '59');
  });

  test('an exchange dated after today keeps no rate', () async {
    final result = await h.exchanges.record(
      p,
      exchange(10000, 580000, nov(25)),
      rememberRate: true,
      today: today,
    );
    expect(result.rateId, isNull);
    expect(await h.rates.all(p), isEmpty);
    expect(await h.repo.findTransaction(p, result.transactionId), isNotNull);
  });

  test('a refused exchange writes no rate either', () async {
    // Both accounts in pesos: use a transfer.
    final bad = FxTransferDraft(
      fromAccountId: h.acct['cash']!,
      fromAmount: php(100),
      toAccountId: h.acct['bpi']!,
      toAmount: php(100),
      occurredOn: nov(20),
    );
    await expectLater(
      h.exchanges.record(p, bad, rememberRate: true, today: today),
      throwsA(isA<LedgerValidationException>()),
    );
    expect(await h.rates.all(p), isEmpty);
  });

  test('the rate an exchange used', () {
    expect(
      CurrencyExchangeService.rateOf(exchange(10000, 581250, nov(1)))!.rateText,
      '58.125',
    );
    expect(
      CurrencyExchangeService.rateOf(exchange(999999999, 1, nov(1))),
      isNull,
    );
  });
}

import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Random valid drafts must always produce balanced entries whose effect on
/// each account matches an independent model of what the user asked for.
void main() {
  const iterations = 3000;
  const phpAccounts = ['cash', 'gcash', 'bpi', 'card', 'card2', 'loan', 'juan'];
  const expenseCats = ['food', 'shopping', 'groceries', 'household', 'fees'];
  const incomeCats = ['salary', 'rewards'];
  final liabilities = {'card', 'card2', 'loan'};

  for (final seed in [7, 99, 20261121]) {
    test('seed $seed: balanced + account effects match model', () {
      final rng = Random(seed);
      int amt() => rng.nextInt(10000000) + 1;
      String pick(List<String> xs) => xs[rng.nextInt(xs.length)];
      List<String> pickDistinct(List<String> xs, int n) =>
          (List.of(xs)..shuffle(rng)).take(n).toList();

      for (var i = 0; i < iterations; i++) {
        late TransactionDraft draft;
        // Expected change in *ledger* balance per account.
        final expected = <String, int>{};
        void add(String id, int v) => expected[id] = (expected[id] ?? 0) + v;

        switch (rng.nextInt(7)) {
          case 0 || 1 || 2:
            final cats = pickDistinct(
              rng.nextBool() ? expenseCats : incomeCats,
              rng.nextInt(3) + 1,
            );
            final isIncome = incomeCats.contains(cats.first);
            final isRefund = !isIncome && rng.nextInt(4) == 0;
            final lines = [for (final c in cats) CategoryLine(c, php(amt()))];
            final total = lines.fold(0, (s, l) => s + l.amount.minorUnits);
            final acc = pick(phpAccounts);
            draft = isIncome
                ? IncomeDraft(accountId: acc, lines: lines, occurredOn: day)
                : isRefund
                ? RefundDraft(accountId: acc, lines: lines, occurredOn: day)
                : ExpenseDraft(accountId: acc, lines: lines, occurredOn: day);
            add(acc, (isIncome || isRefund) ? total : -total);
          case 3:
            final pair = pickDistinct(phpAccounts, 2);
            final x = amt();
            draft = TransferDraft(
              fromAccountId: pair[0],
              toAccountId: pair[1],
              amount: php(x),
              occurredOn: day,
            );
            add(pair[0], -x);
            add(pair[1], x);
          case 4:
            final acc = pick(phpAccounts);
            final x = amt() * (rng.nextBool() ? 1 : -1);
            draft = rng.nextBool()
                ? OpeningBalanceDraft(
                    accountId: acc,
                    balance: php(x),
                    occurredOn: day,
                  )
                : AdjustmentDraft(
                    accountId: acc,
                    delta: php(x),
                    occurredOn: day,
                  );
            add(acc, liabilities.contains(acc) ? -x : x);
          case 5 when rng.nextBool():
            // Collecting on the receivable, interest as income.
            final to = pick(['cash', 'gcash', 'bpi']);
            final p = amt();
            final withInterest = rng.nextBool();
            final interest = withInterest ? amt() : 0;
            draft = DebtCollectionDraft(
              debtAccountId: 'juan',
              toAccountId: to,
              principal: php(p),
              interest: withInterest ? php(interest) : null,
              interestCategoryId: withInterest ? 'rewards' : null,
              occurredOn: day,
            );
            add('juan', -p);
            add(to, p + interest);
          case 5:
            final from = pick(['cash', 'gcash', 'bpi']);
            final debt = pick(liabilities.toList());
            final p = amt();
            final withInterest = rng.nextBool();
            final interest = withInterest ? amt() : 0;
            draft = DebtRepaymentDraft(
              fromAccountId: from,
              debtAccountId: debt,
              principal: php(p),
              interest: withInterest ? php(interest) : null,
              interestCategoryId: withInterest ? 'interest' : null,
              occurredOn: day,
            );
            add(from, -(p + interest));
            add(debt, p);
          default:
            final usdAmt = amt();
            final phpAmt = amt();
            draft = FxTransferDraft(
              fromAccountId: 'usd',
              fromAmount: usd(usdAmt),
              toAccountId: 'bpi',
              toAmount: php(phpAmt),
              occurredOn: day,
            );
            add('usd', -usdAmt);
            add('bpi', phpAmt);
        }

        final e = build(draft);

        // L1: per-currency sums are zero.
        final sums = <String, int>{};
        for (final p in e.postings) {
          sums[p.amount.currency.code] =
              (sums[p.amount.currency.code] ?? 0) + p.amount.minorUnits;
        }
        expect(
          sums.values.every((v) => v == 0),
          isTrue,
          reason: 'seed=$seed i=$i',
        );

        // Account effects equal the model.
        final actual = <String, int>{};
        for (final p in e.postings.where((p) => p.isAccount)) {
          actual[p.accountId!] =
              (actual[p.accountId!] ?? 0) + p.amount.minorUnits;
        }
        expected.removeWhere((_, v) => v == 0);
        expect(
          actual,
          expected,
          reason: 'seed=$seed i=$i ${draft.runtimeType}',
        );

        // Transfers and debt movements never touch income/expense.
        if (draft is TransferDraft) {
          expect(e.postings.every((p) => p.isAccount), isTrue);
        }
        // Equity postings appear only for opening/adjustment/fx.
        final usesEquity = e.categoryIds.any(
          (id) => const {'opening', 'adjust', 'fx'}.contains(id),
        );
        expect(
          usesEquity,
          draft is OpeningBalanceDraft ||
              draft is AdjustmentDraft ||
              draft is FxTransferDraft,
        );
      }
    });
  }
}

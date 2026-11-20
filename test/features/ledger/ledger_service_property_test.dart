import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

/// Random sequences of record / edit / delete / restore against the real
/// database. After every step, stored balances must equal an independent
/// model built from the drafts, and every live transaction must balance.
void main() {
  const steps = 250;

  for (final seed in [3, 1121, 20261121]) {
    test('seed $seed: DB balances match the model after every step', () async {
      final h = await LedgerHarness.create();
      addTearDown(h.close);
      final p = h.profile;
      final rng = Random(seed);

      const phpAccounts = ['cash', 'gcash', 'bpi', 'card', 'loan', 'juan'];
      const expenseCats = ['food', 'shopping', 'groceries', 'household'];
      const incomeCats = ['salary', 'rewards'];
      int amt() => rng.nextInt(5000000) + 1;
      T pick<T>(List<T> xs) => xs[rng.nextInt(xs.length)];

      /// Draft plus its expected ledger effect per account name.
      (TransactionDraft, Map<String, int>) randomDraft() {
        final effect = <String, int>{};
        void add(String a, int v) => effect[a] = (effect[a] ?? 0) + v;
        switch (rng.nextInt(6)) {
          case 0 || 1:
            final cats = (List.of(
              expenseCats,
            )..shuffle(rng)).take(rng.nextInt(2) + 1).toList();
            final lines = [
              for (final c in cats) CategoryLine(h.cat[c]!, php(amt())),
            ];
            final total = lines.fold(0, (s, l) => s + l.amount.minorUnits);
            final a = pick(phpAccounts);
            add(a, -total);
            return (
              ExpenseDraft(
                accountId: h.acct[a]!,
                lines: lines,
                occurredOn: day,
              ),
              effect,
            );
          case 2:
            final x = amt();
            final a = pick(phpAccounts);
            add(a, x);
            return (
              IncomeDraft(
                accountId: h.acct[a]!,
                lines: [CategoryLine(h.cat[pick(incomeCats)]!, php(x))],
                occurredOn: day,
              ),
              effect,
            );
          case 3:
            final pair = (List.of(phpAccounts)..shuffle(rng)).take(2).toList();
            final x = amt();
            add(pair[0], -x);
            add(pair[1], x);
            return (
              TransferDraft(
                fromAccountId: h.acct[pair[0]]!,
                toAccountId: h.acct[pair[1]]!,
                amount: php(x),
                occurredOn: day,
              ),
              effect,
            );
          case 4:
            final a = pick(phpAccounts);
            final x = amt() * (rng.nextBool() ? 1 : -1);
            add(a, h.isLiability(h.acct[a]!) ? -x : x);
            return (
              rng.nextBool()
                  ? OpeningBalanceDraft(
                      accountId: h.acct[a]!,
                      balance: php(x),
                      occurredOn: day,
                    )
                  : AdjustmentDraft(
                      accountId: h.acct[a]!,
                      delta: php(x),
                      occurredOn: day,
                    ),
              effect,
            );
          default:
            final u = amt();
            final x = amt();
            add('usd', -u);
            add('bpi', x);
            return (
              FxTransferDraft(
                fromAccountId: h.acct['usd']!,
                fromAmount: usd(u),
                toAccountId: h.acct['bpi']!,
                toAmount: php(x),
                occurredOn: day,
              ),
              effect,
            );
        }
      }

      final effects = <String, Map<String, int>>{}; // txn id -> effect
      final live = <String>{};
      final deleted = <String>{};

      for (var step = 0; step < steps; step++) {
        h.clock.advance(
          Duration(seconds: rng.nextInt(120) - 30),
        ); // can go back
        final op = rng.nextInt(10);
        if (op < 5 || live.isEmpty) {
          final (d, e) = randomDraft();
          final id = await h.service.record(p, d);
          effects[id] = e;
          live.add(id);
        } else if (op < 8) {
          final id = pick(live.toList());
          final (d, e) = randomDraft();
          await h.service.edit(p, id, d);
          effects[id] = e;
        } else if (op < 9) {
          final id = pick(live.toList());
          await h.service.delete(p, id);
          live.remove(id);
          deleted.add(id);
        } else if (deleted.isNotEmpty) {
          final id = pick(deleted.toList());
          await h.service.restore(p, id);
          deleted.remove(id);
          live.add(id);
        }

        final expected = <String, int>{};
        for (final id in live) {
          effects[id]!.forEach((a, v) => expected[a] = (expected[a] ?? 0) + v);
        }
        for (final a in [...phpAccounts, 'usd']) {
          expect(
            await h.ledger(a),
            expected[a] ?? 0,
            reason: 'seed=$seed step=$step account=$a',
          );
        }
        expect(
          await h.integrityProblems(),
          isEmpty,
          reason: 'seed=$seed step=$step',
        );
      }

      // Transfers never leak into income/expense: category totals equal the
      // sum of expense/income lines only (checked via global zero-sum).
      final global = await h.db
          .customSelect(
            'SELECT e.currency_code AS c, SUM(e.amount_minor) AS s FROM ledger_entries e '
            'JOIN transactions t ON t.id = e.transaction_id WHERE t.deleted_at IS NULL '
            'GROUP BY e.currency_code',
          )
          .get();
      for (final r in global) {
        expect(r.read<int>('s'), 0, reason: 'global ${r.read<String>('c')}');
      }
      expect(
        (await LedgerIntegrityService(h.db).check()).isHealthy,
        isTrue,
        reason: 'seed=',
      );
    });
  }
}

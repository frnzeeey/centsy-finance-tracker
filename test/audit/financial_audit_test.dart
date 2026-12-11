import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'audit_book.dart' show AuditBook;
import 'audit_check.dart';
import 'audit_personas.dart';
import 'audit_run.dart';

/// M7.1 financial audit (Phase 7): every figure the screens show, on two
/// years of a person's data, equals an independent recomputation from
/// what the person did ([AuditBook], which shares no code with the engine).
///
/// Covered: the dashboard (available, assets, owed, net worth, other
/// currencies, the month's income and spending, where it went, account
/// cards), every account's balance and register, credit cards (owed,
/// available credit, statement, due date), every month of the budget,
/// goals, debts, every month of Analytics with its categories, the year
/// reports (whole year, so far, each month, categories), the CSV export,
/// automatic recurring bills, and the integrity check.
///
/// More people: `CENTSY_AUDIT_SEEDS=1,2,3` runs each persona once per seed.
void main() {
  final seeds = (Platform.environment['CENTSY_AUDIT_SEEDS'] ?? '7')
      .split(',')
      .map((s) => int.parse(s.trim()));
  for (final MapEntry(key: name, value: persona) in personas.entries) {
    for (final seed in seeds) {
      test('financial audit: $name (seed $seed) — every figure on screen '
          'equals the independent recomputation', () async {
        final r = await AuditRun.start(seed: seed, today: auditToday);
        addTearDown(r.close);
        await persona(r);
        final audit = AuditCheck(r);
        await audit.run();
        // ignore: avoid_print
        print(
          'AUDIT $name seed $seed: ${r.book.txs.length} transactions, '
          '${audit.checked} figures checked, '
          '${audit.differences.length} differences',
        );
        expect(audit.differences.take(40).toList(), isEmpty);
        expect(audit.checked, greaterThan(1000));
      }, timeout: const Timeout(Duration(minutes: 5)));
    }
  }

  // The audit must catch what parity tests cannot: a ledger that balances
  // and passes the integrity check, but disagrees with what the person
  // did. Engine and app would agree with each other on these.
  group('the audit notices a ledger that balances but is wrong', () {
    Future<AuditCheck> tampered(
      String sql,
      String Function(AuditRun) pick,
    ) async {
      final r = await AuditRun.start(seed: 7, today: auditToday);
      addTearDown(r.close);
      await student(r);
      await r.h.db.customStatement(sql, [pick(r)]);
      final audit = AuditCheck(r);
      await audit.run();
      return audit;
    }

    String transferOf(AuditRun r) => r.book.txs.values
        .firstWhere(
          (t) =>
              t.flows.isEmpty &&
              {
                for (final a in t.balance.keys) r.book.accounts[a]!.name,
              }.containsAll(['GCash', 'Cash']),
        )
        .id;

    String expenseOf(AuditRun r) => r.book.txs.values
        .firstWhere((t) => t.flows.length == 1 && t.balance.length == 1)
        .id;

    test('a transfer posted the wrong way round', () async {
      final audit = await tampered(
        'UPDATE ledger_entries SET amount_minor = -amount_minor '
        'WHERE transaction_id = ?',
        transferOf,
      );
      final found = audit.differences.join('\n');
      expect(found, contains('balance GCash'));
      expect(found, contains('balance Cash'));
      expect(found, contains('register Cash'));
      expect(found, isNot(contains('net worth')), reason: 'both count in it');
      expect(found, isNot(contains('integrity check')));
    });

    test('spending posted to the wrong category', () async {
      final audit = await tampered(
        // Moved to another expense category of the profile.
        'UPDATE ledger_entries SET category_id = (SELECT c.id FROM '
        'categories c WHERE c.kind = \'expense\' AND c.id <> '
        'ledger_entries.category_id AND c.parent_id IS NULL AND c.name = '
        '\'Fun\' OR (c.name = \'Transport\' AND ledger_entries.category_id = '
        '(SELECT id FROM categories WHERE name = \'Fun\'))) '
        'WHERE transaction_id = ? AND category_id IS NOT NULL',
        expenseOf,
      );
      final found = audit.differences.join('\n');
      expect(found, contains('analytics'));
      expect(found, isNot(contains('balance ')), reason: 'no account moved');
      expect(found, isNot(contains('integrity check')));
    });
  });
}

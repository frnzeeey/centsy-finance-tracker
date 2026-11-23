import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

Money php(int minor) => Money(minor, Currencies.php);
Money usd(int minor) => Money(minor, Currencies.usd);

/// Reconciliation figures (M4.3, ADR-039; TESTING_STRATEGY §2
/// "Reconciliation": completes only when the cleared total equals the
/// statement balance).
void main() {
  ReconciliationProgress progress({
    int statement = 1000000,
    int reconciled = 800000,
    int cleared = 200000,
    int uncleared = -50000,
    Money Function(int)? money,
  }) {
    final m = money ?? php;
    return ReconciliationProgress(
      statementOn: CalendarDate(2026, 11, 5),
      statementBalance: m(statement),
      reconciledBalance: m(reconciled),
      clearedTotal: m(cleared),
      unclearedTotal: m(uncleared),
      clearedCount: 3,
      unclearedCount: 1,
    );
  }

  test('balanced when reconciled + cleared equals the statement', () {
    final p = progress();
    expect(p.clearedBalance, php(1000000));
    expect(p.difference, php(0));
    expect(p.isBalanced, isTrue);
    expect(p.ledgerBalance, php(950000));
  });

  test('the difference is what an adjustment would add', () {
    final short = progress(cleared: 150000);
    expect(short.difference, php(50000));
    expect(short.isBalanced, isFalse);
    final over = progress(cleared: 260000);
    expect(over.difference, php(-60000));
  });

  test('negative balances (an overdrawn account, an overpaid card)', () {
    final p = progress(statement: -2500, reconciled: 0, cleared: -2500);
    expect(p.isBalanced, isTrue);
    expect(
      progress(statement: -2500, reconciled: 0, cleared: 0).difference,
      php(-2500),
    );
  });

  test('one currency; counts not negative', () {
    expect(
      () => ReconciliationProgress(
        statementOn: CalendarDate(2026, 11, 5),
        statementBalance: php(1),
        reconciledBalance: usd(0),
        clearedTotal: php(1),
        unclearedTotal: php(0),
        clearedCount: 1,
        unclearedCount: 0,
      ),
      throwsArgumentError,
    );
    for (final (c, u) in [(-1, 0), (0, -1)]) {
      expect(
        () => ReconciliationProgress(
          statementOn: CalendarDate(2026, 11, 5),
          statementBalance: php(0),
          reconciledBalance: php(0),
          clearedTotal: php(0),
          unclearedTotal: php(0),
          clearedCount: c,
          unclearedCount: u,
        ),
        throwsArgumentError,
      );
    }
    expect(progress(money: usd).difference, usd(0));
  });

  test('status codes are stable', () {
    expect(ReconciliationStatus.values.map((s) => s.code), [
      'in_progress',
      'completed',
    ]);
  });
}

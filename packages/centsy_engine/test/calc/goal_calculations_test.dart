import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

Money p(int minor) => Money(minor, Currencies.php);

void main() {
  const calc = GoalCalculator();
  final today = CalendarDate(2026, 11, 22);

  GoalProgress at(int saved, {int target = 1000000, CalendarDate? on}) => calc
      .progress(target: p(target), saved: p(saved), today: today, targetOn: on);

  test('share saved, remaining, reached', () {
    final g = at(250000);
    expect(g.usedBasisPoints, 2500);
    expect(g.remaining, p(750000));
    expect(g.reached, isFalse);
    expect(g.perMonthNeeded, isNull, reason: 'no target date');
    expect(g.monthsLeft, isNull);
    expect(g.overdue, isFalse);

    final done = at(1200000);
    expect(done.reached, isTrue);
    expect(done.remaining, p(0));
    expect(done.usedBasisPoints, 12000);
    expect(at(1000000).reached, isTrue, reason: 'exactly the target');
  });

  test('an overdrawn linked account: negative saved, 0 %', () {
    final g = at(-5000);
    expect(g.usedBasisPoints, 0);
    expect(g.remaining, p(1005000));
  });

  test('per month to reach a target date, this month included, rounded '
      'up', () {
    // Nov → Apr: 6 months; 750,000.00 left → 125,000.00 a month.
    final g = at(250000, on: CalendarDate(2027, 4, 30));
    expect(g.monthsLeft, 6);
    expect(g.perMonthNeeded, p(125000));
    // 1,000.00 over 3 months: 333.34 (rounded up, never short).
    final r = at(0, target: 100000, on: CalendarDate(2027, 1, 1));
    expect(r.monthsLeft, 3);
    expect(r.perMonthNeeded, p(33334));
    expect(r.perMonthNeeded!.times(3) >= p(100000), isTrue);
  });

  test('target this month: the whole remainder now', () {
    final g = at(400000, on: CalendarDate(2026, 11, 30));
    expect(g.monthsLeft, 1);
    expect(g.perMonthNeeded, p(600000));
  });

  test('reached: no monthly amount, months still shown', () {
    final g = at(1000000, on: CalendarDate(2027, 1, 1));
    expect(g.perMonthNeeded, isNull);
    expect(g.monthsLeft, 3);
    expect(g.overdue, isFalse);
  });

  test('past the target date and not reached: overdue', () {
    final g = at(100, on: CalendarDate(2026, 11, 21));
    expect(g.overdue, isTrue);
    expect(g.perMonthNeeded, isNull);
    expect(g.monthsLeft, isNull);
    expect(at(1000000, on: CalendarDate(2026, 1, 1)).overdue, isFalse);
  });

  test('invalid targets and mixed currencies are refused', () {
    expect(() => at(0, target: 0), throwsArgumentError);
    expect(() => at(0, target: -1), throwsArgumentError);
    expect(
      () => calc.progress(
        target: p(100),
        saved: Money(100, Currencies.usd),
        today: today,
      ),
      throwsA(isA<CurrencyMismatchException>()),
    );
  });

  test('codes are stable', () {
    expect(GoalMode.values.map((m) => m.code), [
      'linked_account',
      'allocations',
    ]);
    expect(GoalStatus.values.map((s) => s.code), [
      'active',
      'achieved',
      'archived',
    ]);
  });
}

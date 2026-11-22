import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/recurring/application/recurring_service.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';
import 'package:centsy_finance_tracker/features/recurring/presentation/recurring_runner.dart';
import 'package:centsy_finance_tracker/features/recurring/presentation/recurring_view_model.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarDate d(String iso) => CalendarDate.parse(iso);
final today = d('2026-11-21'); // a Saturday

RecurringTemplate template(
  String name, {
  CalendarDate? next,
  bool paused = false,
  bool auto = false,
  bool broken = false,
  TransactionType type = TransactionType.expense,
  String? icon,
}) => RecurringTemplate(
  id: name,
  input: RecurringInput(
    name: name,
    type: type,
    accountId: 'a',
    amount: Money(100000, Currencies.php),
    rule: RecurrenceRule.monthly(day: 1),
    startsOn: d('2026-01-01'),
    autoPost: auto,
  ),
  nextDueOn: next,
  isPaused: paused,
  accountName: 'BPI',
  categoryIcon: icon,
  missingReference: broken,
);

void main() {
  test('ordinals', () {
    expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 31, 101, 111].map(ordinal), [
      '1st',
      '2nd',
      '3rd',
      '4th',
      '11th',
      '12th',
      '13th',
      '21st',
      '22nd',
      '23rd',
      '31st',
      '101st',
      '111th',
    ]);
  });

  group('schedule in words', () {
    final start = d('2026-03-05'); // a Thursday
    String text(RecurrenceRule r) => scheduleText(r, start);

    test('daily', () {
      expect(
        text(RecurrenceRule(frequency: RecurrenceFrequency.daily)),
        'Every day',
      );
      expect(
        text(RecurrenceRule(frequency: RecurrenceFrequency.daily, interval: 3)),
        'Every 3 days',
      );
    });

    test('weekly: chosen days in week order, else the start weekday', () {
      expect(text(RecurrenceRule.weekly()), 'Weekly on Thu');
      expect(
        text(RecurrenceRule.weekly(interval: 2, weekdays: {7, 1, 4})),
        'Every 2 weeks on Mon, Thu, Sun',
      );
    });

    test('monthly: the start day by default; late days explained', () {
      expect(text(RecurrenceRule.monthly()), 'Monthly on the 5th');
      expect(
        text(RecurrenceRule.monthly(interval: 3, day: 28)),
        'Every 3 months on the 28th',
      );
      expect(
        text(RecurrenceRule.monthly(day: 29)),
        'Monthly on the 29th (last day in shorter months)',
      );
    });

    test('yearly: the start date', () {
      expect(
        text(RecurrenceRule(frequency: RecurrenceFrequency.yearly)),
        'Every year on Mar 5',
      );
      expect(
        scheduleText(
          RecurrenceRule(frequency: RecurrenceFrequency.yearly, interval: 2),
          d('2024-02-29'),
        ),
        'Every 2 years on Feb 29',
      );
    });
  });

  test('next due in words', () {
    String text(RecurringTemplate t) => nextDueText(t, today);
    expect(
      text(template('a', next: d('2026-11-30'))),
      'Due Nov 30 · in 9 days',
    );
    expect(
      text(template('a', next: d('2026-11-30'), auto: true)),
      'Records Nov 30 · in 9 days',
    );
    expect(text(template('a', next: today)), 'Due today');
    expect(text(template('a', next: today, auto: true)), 'Records today');
    // Automatic but unable to record: it waits like a manual one.
    expect(
      text(template('a', next: today, auto: true, broken: true)),
      'Due today',
    );
    expect(
      text(template('a', next: d('2026-11-18'), auto: true)),
      'Due Nov 18 · 3 days ago',
    );
    expect(text(template('a', next: today, paused: true)), 'Paused');
    expect(text(template('a')), 'Ended');
  });

  test('grouped by what they need', () {
    final vm = recurringViewModelOf(
      [
        template('overdue', next: d('2026-11-01')),
        template('today', next: today, auto: true),
        template('soon', next: d('2026-11-22')),
        template('paused', next: d('2026-11-22'), paused: true),
        template('ended'),
        template('paused-ended', paused: true),
      ],
      today: today,
      freeLimit: 3,
    );
    List<String> names(List<RecurringTemplate> ts) => [
      for (final t in ts) t.name,
    ];
    expect(names(vm.due), ['overdue', 'today']);
    expect(names(vm.upcoming), ['soon']);
    expect(names(vm.paused), ['paused', 'paused-ended']);
    expect(names(vm.ended), ['ended']);
    expect(vm.activeCount, 3);
    expect(vm.overLimit, isFalse);
    expect(vm.isEmpty, isFalse);
    final more = recurringViewModelOf(
      [for (var i = 0; i < 4; i++) template('$i', next: today)],
      today: today,
      freeLimit: 3,
    );
    expect(more.overLimit, isTrue);
    expect(
      recurringViewModelOf(const [], today: today, freeLimit: null).overLimit,
      isFalse,
    );
  });

  group('coming up on the dashboard', () {
    test('active ones due within two weeks, next first, at most five', () {
      final bills = upcomingBillsOf([
        template('late', next: d('2026-12-06')), // day 15: outside
        template('edge', next: d('2026-12-05')), // day 14: inside
        template('b', next: d('2026-11-25')),
        template('a', next: d('2026-11-19')), // overdue
        template('paused', next: d('2026-11-22'), paused: true),
        template('ended'),
        template('c', next: d('2026-11-26')),
        template('d', next: d('2026-11-27')),
        template('e', next: d('2026-11-28')),
      ], today);
      expect([for (final b in bills) b.title], ['a', 'b', 'c', 'd', 'e']);
      expect(bills.first.needsAction, isTrue);
      expect(bills.first.caption, 'Due Nov 19 · 2 days ago');
      expect(bills[1].needsAction, isFalse);
      expect(bills.first.templateId, 'a');
      final edge = upcomingBillsOf([
        template('edge', next: d('2026-12-05')),
        template('late', next: d('2026-12-06')),
      ], today);
      expect([for (final b in edge) b.title], ['edge']);
    });

    test('kind and icon follow the template', () {
      final bills = upcomingBillsOf([
        template('pay', next: today, type: TransactionType.income),
        template('move', next: today, type: TransactionType.transfer),
        template('rent', next: today, icon: 'home'),
        template('misc', next: today),
      ], today);
      expect(
        [for (final b in bills) b.kind],
        [TxKind.income, TxKind.transfer, TxKind.expense, TxKind.expense],
      );
      expect(
        [for (final b in bills) b.icon],
        ['payments', 'swap_horiz', 'home', 'receipt_long'],
      );
    });
  });

  test('what a generation run tells the user', () {
    const names = {'n': 'Netflix', 's': 'Spotify'};
    expect(generationMessage(GenerationReport.empty, names), isNull);
    expect(
      generationMessage(
        const GenerationReport(recorded: ['x'], failed: {}),
        names,
      ),
      '1 recurring transaction recorded',
    );
    expect(
      generationMessage(
        const GenerationReport(recorded: ['x', 'y'], failed: {}),
        names,
      ),
      '2 recurring transactions recorded',
    );
    expect(
      generationMessage(
        const GenerationReport(recorded: [], failed: {'n': null}),
        names,
      ),
      "Couldn't record Netflix: an account or category was deleted",
    );
    expect(
      generationMessage(
        const GenerationReport(recorded: ['x'], failed: {'n': null, 's': null}),
        names,
      ),
      '1 recurring transaction recorded. '
      "Couldn't record 2 recurring items: an account or category was deleted",
    );
  });
}

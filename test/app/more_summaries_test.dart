import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/shell/more_summaries.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/sample_goals.dart';
import '../support/sample_recurring.dart';

/// The More sheet's one-line summaries (redesign v2 D2): counts and
/// shares from the screens' own view models, never amounts.
void main() {
  const php = Currencies.php;
  Money p(int pesos) => Money(pesos * 100, php);
  final today = CalendarDate(2026, 11, 20);

  AccountSummary account(
    String name, {
    bool archived = false,
    CalendarDate? dueOn,
  }) => AccountSummary(
    id: name,
    name: name,
    kind: dueOn == null ? AccountKind.bank : AccountKind.creditCard,
    balance: p(100),
    dueOn: dueOn,
    isArchived: archived,
  );

  group('accounts', () {
    test('counts open accounts; archived ones do not count', () {
      expect(accountsSummary([], today), 'No accounts yet');
      expect(accountsSummary([account('a')], today), '1 account');
      expect(
        accountsSummary([
          account('a'),
          account('b'),
          account('c', archived: true),
        ], today),
        '2 accounts',
      );
      expect(
        accountsSummary([account('c', archived: true)], today),
        'No accounts yet',
      );
    });

    test('payments due within a week, from today', () {
      expect(
        accountsSummary([
          account('a'),
          account('today', dueOn: today),
          account('week', dueOn: today.addDays(dueSoonDays)),
          account('later', dueOn: today.addDays(dueSoonDays + 1)),
          account('past', dueOn: today.addDays(-1)),
        ], today),
        '5 accounts · 2 payments due soon',
      );
      expect(
        accountsSummary([account('a', dueOn: today.addDays(3))], today),
        '1 account · 1 payment due soon',
      );
    });
  });

  group('budgets', () {
    BudgetsViewModel month(
      List<(int, int)> lines, {
      bool hasBudget = true,
      CalendarDate? startsOn,
    }) => BudgetsViewModel(
      year: 2026,
      month: 11,
      currency: php,
      lines: [
        for (final (spent, limit) in lines)
          BudgetLine(
            category: 'c$limit',
            icon: null,
            spent: p(spent),
            limit: p(limit),
          ),
      ],
      totalLimit: p(lines.fold(0, (s, l) => s + l.$2)),
      totalSpent: p(lines.fold(0, (s, l) => s + l.$1)),
      hasBudget: hasBudget,
      startsOn: startsOn,
    );

    test('share of the month used, rounded down', () {
      expect(budgetsSummary(month([(0, 1000)])), '0% used this month');
      expect(budgetsSummary(month([(2859, 10000)])), '28% used this month');
    });

    test('categories over their limit', () {
      expect(
        budgetsSummary(month([(1200, 1000), (100, 1000)])),
        '1 category over · 65% used',
      );
      expect(
        budgetsSummary(month([(1200, 1000), (1100, 1000)])),
        '2 categories over · 115% used',
      );
    });

    test('no budget, before it starts, or no limit', () {
      expect(budgetsSummary(month([], hasBudget: false)), 'No limits set');
      expect(
        budgetsSummary(month([(0, 1000)], startsOn: CalendarDate(2026, 12, 1))),
        'No limits set',
      );
      expect(budgetsSummary(month([])), 'No limits set');
    });
  });

  testWidgets('goals and recurring summaries from the sample items', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    await seedSampleGoals(app);
    await seedSampleRecurring(app);
    addTearDown(app.db.close);
    await tester.pumpWidget(
      ProviderScope(overrides: appOverrides(app.db), child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    String summaryOf(String label) =>
        (tester.widget<ListTile>(find.widgetWithText(ListTile, label)).subtitle!
                as Text)
            .data!;
    expect(summaryOf('Savings Goals'), '3 active · 1 done');
    expect(summaryOf('Recurring'), '1 due now · 2 coming up');
  });
}

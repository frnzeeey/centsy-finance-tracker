import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/categories/domain/default_categories.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/widgets.dart';
import 'package:centsy_finance_tracker/features/transactions/presentation/add_transaction_screen.dart';
import 'package:centsy_finance_tracker/features/transactions/presentation/transactions_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_data.dart';

Money php(int minor) => Money(minor, Currencies.php);
const phone = Size(390, 1600);
const desktop = Size(1280, 900);

Future<void> pumpAt(WidgetTester tester, String location, Size size) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  EditableText.debugDeterministicCursor = true;
  addTearDown(() => EditableText.debugDeterministicCursor = false);
  final app = await SeededApp.create();
  addTearDown(app.db.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: appOverrides(app.db, location: app.location(location)),
      child: const CentsyApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Finder appBarTitled(String t) => titledAppBar(t);

/// A type filter on Activity (redesign v2 D5: a segmented control, not
/// chips).
Finder filterSegment(String label) => find.descendant(
  of: find.byType(CentsySegmented<TxFilter>),
  matching: find.text(label),
);

void main() {
  group('sample data is internally consistent', () {
    test('dashboard figures', () {
      final vm = SampleData.dashboard();
      expect(vm.availableToSpend, php(5200000));
      expect(vm.owed, php(874000));
      expect(vm.netWorth, php(4326000));
      expect(vm.monthNet, php(1772400));
      expect(
        Money.sum(vm.spendingByCategory.map((s) => s.amount), Currencies.php),
        vm.monthExpenses,
        reason: 'breakdown adds up to the month total',
      );
      expect(
        vm.budgets.first.category,
        'Shopping',
        reason: 'most used budget first',
      );
    });

    test('account register running balances (hand-checked)', () {
      final bpi = SampleData.accountDetail('bpi')!;
      expect(bpi.register.map((r) => r.transaction.id), [
        't04',
        't05',
        't08',
        't10',
        't11',
      ]);
      expect(bpi.register.map((r) => r.balanceAfter), [
        php(4362950), // now, after the 2,000 transfer out
        php(4562950), // after Meralco
        php(4803950), // after freelance income
        php(4153950), // after salary
        php(1153950), // after the 5,000 card payment
      ]);

      final card = SampleData.accountDetail('bdo-card')!;
      expect(card.register.map((r) => r.balanceAfter), [
        php(874000), // owed now, after SM groceries
        php(639325), // after the refund
        php(689225), // after Shopee (the refund then cut what was owed)
      ]);
      expect(SampleData.accountDetail('nope'), isNull);
    });

    test('display effect per kind', () {
      final cash = SampleData.accounts.first;
      final card = SampleData.accounts.last;
      TransactionListItem t(TxKind k) => TransactionListItem(
        id: 'x',
        date: SampleData.today,
        title: 'x',
        category: 'x',
        categoryIcon: 'x',
        account: 'x',
        amount: php(100),
        kind: k,
      );
      expect(SampleData.displayEffect(t(TxKind.expense), cash), php(-100));
      expect(SampleData.displayEffect(t(TxKind.income), cash), php(100));
      expect(SampleData.displayEffect(t(TxKind.refund), cash), php(100));
      expect(SampleData.displayEffect(t(TxKind.transfer), cash), php(-100));
      expect(SampleData.displayEffect(t(TxKind.expense), card), php(100));
      expect(SampleData.displayEffect(t(TxKind.refund), card), php(-100));
      expect(SampleData.displayEffect(t(TxKind.transfer), card), php(-100));
    });

    test('every stored category icon name has a glyph', () {
      final names = {
        for (final c in [
          ...DefaultCategories.expense,
          ...DefaultCategories.income,
        ]) ...[c.icon, ...c.children.map((x) => x.icon)],
        for (final t in SampleData.transactions) t.categoryIcon,
        for (final b in SampleData.budgets) b.icon,
      };
      expect(
        knownCategoryIconNames.toSet().containsAll(names),
        isTrue,
        reason: '${names.difference(knownCategoryIconNames.toSet())}',
      );
      expect(categoryIcon('unknown'), Symbols.label_rounded);
    });

    test('shiftMonth crosses year boundaries', () {
      expect(shiftMonth(2026, 1, -1), (2025, 12));
      expect(shiftMonth(2026, 12, 1), (2027, 1));
      expect(shiftMonth(2026, 11, -23), (2024, 12));
      expect(shiftMonth(2026, 11, 0), (2026, 11));
    });
  });

  group('dashboard', () {
    testWidgets('labelled figures; accounts open their detail', (tester) async {
      await pumpAt(tester, '/', phone);
      // PRODUCT_REQUIREMENTS §6: each figure under its own plain label.
      expect(find.text('Available to spend'), findsOneWidget);
      // Every sample asset is spendable: what you have equals available
      // to spend, so it is not repeated (redesign v2 D3; shown when they
      // differ, dashboard_v2_test.dart).
      expect(find.text('What you have'), findsNothing);
      expect(find.text('₱52,000.00'), findsOneWidget);
      expect(find.text('Net worth'), findsOneWidget);
      expect(find.text('₱43,260.00'), findsOneWidget);
      expect(find.text('Owed on cards & loans'), findsOneWidget);
      expect(find.text('+₱36,500.00'), findsOneWidget);
      // The engine's figure: seven expenses less the 499.00 refund.
      expect(find.text('−₱7,314.75'), findsOneWidget);
      expect(find.textContaining('other currencies'), findsNothing);
      expect(find.text('Sample data'), findsNothing);
      // Bills have no data source yet: hidden rather than faked.
      expect(find.text('Coming up'), findsNothing);
      // The month's budget, most used first.
      expect(find.text('Budgets'), findsOneWidget);
      expect(find.byType(BudgetProgressBar), findsNWidgets(3));

      // GCash is second in the deck (N4): bring it forward, then open it.
      await tester.tap(
        find.widgetWithIcon(IconButton, Symbols.keyboard_arrow_down_rounded),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(WalletCard, 'GCash'));
      await tester.pumpAndSettle();
      expect(appBarTitled('GCash'), findsOneWidget);
    });

    testWidgets('quick actions open Add preset to their type', (tester) async {
      for (final (label, kind) in [
        ('Add expense', TxKind.expense),
        ('Add income', TxKind.income),
        ('Add transfer', TxKind.transfer),
      ]) {
        await pumpAt(tester, '/', phone);
        await tester.tap(find.bySemanticsLabel(label));
        await tester.pumpAndSettle();
        expect(appBarTitled('New transaction'), findsOneWidget);
        final segments = tester.widget<CentsySegmented<TxKind>>(
          find.byType(CentsySegmented<TxKind>),
        );
        expect(segments.selected, {kind}, reason: label);
      }
    });

    test('add kind from the query: unknown values are expenses', () {
      expect(addKindFromQuery('income'), TxKind.income);
      expect(addKindFromQuery('transfer'), TxKind.transfer);
      expect(addKindFromQuery('refund'), TxKind.expense);
      expect(addKindFromQuery(null), TxKind.expense);
      expect(addKindFromQuery('bogus'), TxKind.expense);
      expect(addTransactionLocation(TxKind.expense), '/add');
      expect(addTransactionLocation(TxKind.income), '/add?kind=income');
    });

    testWidgets('the hero balance shrinks to fit rather than being cut off', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: MoneyText(php(123456789012), size: MoneySize.hero),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.getSize(find.text('₱1,234,567,890.12'));
      final fitted = tester.getRect(find.byType(FittedBox));
      expect(fitted.width, lessThanOrEqualTo(320 - 2 * Space.xl));
      expect(text.width, greaterThan(fitted.width), reason: 'scaled down');
    });

    testWidgets(
      'desktop: recent transaction opens Transactions with it selected',
      (tester) async {
        await pumpAt(tester, '/', desktop);
        await tester.ensureVisible(find.text('Jollibee'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Jollibee'));
        await tester.pumpAndSettle();
        expect(appBarTitled('Activity'), findsOneWidget);
        expect(
          find.text('Dining Out'),
          findsWidgets,
          reason: 'details pane shows the category',
        );
        expect(find.text('No transaction selected'), findsNothing);
      },
    );
  });

  group('transactions', () {
    testWidgets('search and filters', (tester) async {
      await pumpAt(tester, '/transactions', phone);
      int rows() => find.byType(TransactionTile).evaluate().length;
      // The sample transactions plus each account's opening balance.
      expect(
        rows(),
        SampleData.transactions.length + SampleData.accounts.length,
      );

      await tester.enterText(find.byType(TextField), 'grab');
      // Search waits 250 ms after typing stops.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(rows(), 1);
      await tester.enterText(find.byType(TextField), '');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      await tester.tap(filterSegment('Income'));
      await tester.pumpAndSettle();
      expect(rows(), 2);
      await tester.tap(filterSegment('Transfers'));
      await tester.pumpAndSettle();
      expect(rows(), 2);
      await tester.tap(filterSegment('Expenses'));
      await tester.pumpAndSettle();
      expect(rows(), 8, reason: 'expenses include refunds');

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Nothing found'), findsOneWidget);
    });

    test('spent per day: expenses less refunds; no transfers or income', () {
      final items = SampleData.transactions;
      CalendarDate d(int day) => CalendarDate(2026, 11, day);
      Money expected(int day) {
        var m = php(0);
        for (final t in items.where((t) => t.date == d(day))) {
          if (t.kind == TxKind.expense) m += t.amount;
          if (t.kind == TxKind.refund) m -= t.amount;
        }
        return m;
      }

      for (final day in {for (final t in items) t.date.day}) {
        final want = expected(day);
        expect(
          spentOn(d(day), items),
          want.isPositive ? [want] : isEmpty,
          reason: 'Nov $day',
        );
      }
      // Nov 21: Jollibee 289.00 + Grab 214.00.
      expect(spentOn(d(21), items), [php(50300)]);
    });

    testWidgets('groups by day with Today / Yesterday labels', (tester) async {
      await pumpAt(tester, '/transactions', phone);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Thu, Nov 19'), findsOneWidget);
    });

    testWidgets(
      'phone: tapping a transfer opens details; transfers are not spending',
      (tester) async {
        await pumpAt(tester, '/transactions', phone);
        await tester.tap(find.text('BPI → GCash'));
        await tester.pumpAndSettle();
        expect(find.text('Transfer (not spending)'), findsOneWidget);
      },
    );

    testWidgets('desktop: details pane beside the list', (tester) async {
      await pumpAt(tester, '/transactions', desktop);
      expect(find.text('No transaction selected'), findsOneWidget);
      await tester.tap(find.text('Meralco'));
      await tester.pumpAndSettle();
      expect(find.text('Electricity'), findsWidgets);
      expect(find.widgetWithText(OutlinedButton, 'Edit'), findsOneWidget);
    });
  });

  group('accounts', () {
    testWidgets('wallet cards: two per row on phones, groups side by side '
        'on desktop', (tester) async {
      await pumpAt(tester, '/accounts', phone);
      expect(
        find.byType(WalletCard),
        findsNWidgets(SampleData.accounts.length),
      );
      final cash = tester.getRect(
        find.widgetWithText(WalletCard, 'Cash').first,
      );
      final gcash = tester.getRect(find.widgetWithText(WalletCard, 'GCash'));
      expect(gcash.top, cash.top, reason: 'same row');
      expect(gcash.left, greaterThan(cash.right));

      await pumpAt(tester, '/accounts', desktop);
      final have = tester.getRect(find.text('What you have'));
      final owe = tester.getRect(find.text('What you owe'));
      expect(owe.top, have.top);
      expect(owe.left, greaterThan(have.right));
    });

    testWidgets('desktop account detail: history beside the summary', (
      tester,
    ) async {
      await pumpAt(tester, '/accounts/{bdo-card}', desktop);
      final owed = tester.getRect(find.text('Amount owed'));
      final history = tester.getRect(find.text('History'));
      expect(history.left, greaterThan(owed.right));
      expect(history.top, lessThan(owed.bottom));
    });

    testWidgets('groups with totals; credit card detail', (tester) async {
      await pumpAt(tester, '/accounts', phone);
      expect(find.text('What you have'), findsOneWidget);
      expect(find.text('What you owe'), findsOneWidget);
      await tester.tap(find.text('BDO Credit Card'));
      await tester.pumpAndSettle();
      expect(find.text('Amount owed'), findsOneWidget);
      expect(find.text('Available credit'), findsOneWidget);
      expect(find.text('₱41,260.00'), findsOneWidget);
      expect(find.textContaining('Payment due Dec 5'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Credit used: 17 percent of limit'),
        findsOneWidget,
      );
    });

    testWidgets('unknown account shows a friendly empty state', (tester) async {
      await pumpAt(tester, '/accounts/nope', phone);
      expect(find.text('Account not found'), findsOneWidget);
    });
  });

  group('add transaction', () {
    testWidgets('validates before saving', (tester) async {
      await pumpAt(tester, '/add', phone);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pump();
      expect(find.text('Enter an amount'), findsOneWidget);
      expect(find.text('Choose a category'), findsOneWidget);
    });

    testWidgets('transfer needs a different destination account', (
      tester,
    ) async {
      await pumpAt(tester, '/add', phone);
      await tester.tap(find.text('Transfer'));
      await tester.pumpAndSettle();
      expect(find.text('Category'), findsNothing);
      expect(find.textContaining('never counted as spending'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '500');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pump();
      expect(find.text('Choose where the money goes'), findsOneWidget);
    });

    test('categories ordered by use; children count for their parent', () {
      final choices = [
        for (final c in DefaultCategories.expense)
          CategoryChoice(
            id: c.key,
            name: c.name,
            kind: CategoryKind.expense,
            icon: c.icon,
            childNames: [for (final child in c.children) child.name],
            childIds: [for (final child in c.children) child.key],
          ),
      ];
      // Postings per category: Food only through its subcategories.
      final ordered = categoriesByUse({
        'food.dining': 2,
        'food.groceries': 2,
        'shopping': 3,
        'transport.ride': 1,
      }, choices);
      expect(ordered, hasLength(choices.length));
      expect(ordered.toSet(), choices.toSet());
      expect(ordered.take(3).map((c) => c.id), [
        'food', // 4, from its children
        'shopping', // 3
        'transport', // 1
      ]);
      // Unused categories keep their order at the end.
      final unused = ordered.skipWhile((c) => c.id != 'education').toList();
      expect(
        unused.map((c) => c.id),
        containsAllInOrder(['education', 'insurance', 'travel']),
      );
    });

    testWidgets('frequent categories first; the rest in a sheet', (
      tester,
    ) async {
      await pumpAt(tester, '/add', phone);
      final shown = find.byType(CategoryTile).evaluate().length;
      // Two rows (one slot for "All categories"), not all 16.
      expect(shown, lessThan(DefaultCategories.expense.length));
      expect(find.widgetWithText(CategoryTile, 'Travel'), findsNothing);

      await tester.tap(find.widgetWithText(CategoryTile, 'All categories'));
      await tester.pumpAndSettle();
      expect(find.text('All categories'), findsWidgets);
      await tester.tap(find.widgetWithText(CategoryTile, 'Travel'));
      await tester.pumpAndSettle();

      // The sheet closed and Travel is visible and selected in the grid.
      final travel = find.widgetWithText(CategoryTile, 'Travel');
      expect(travel, findsOneWidget);
      expect(tester.widget<CategoryTile>(travel).selected, isTrue);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pump();
      expect(find.text('Choose a category'), findsNothing);
    });

    testWidgets('a valid expense is recorded; undo removes it', (tester) async {
      // Opened the way users do: from the shell, so there is a screen
      // underneath to return to.
      await pumpAt(tester, '/', phone);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '289');
      await tester.tap(find.widgetWithText(CategoryTile, 'Food'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('New transaction'), findsNothing);
      expect(find.text('Expense saved'), findsOneWidget);
      // It is on the dashboard at once (live), as the newest row.
      final recent = find.ancestor(
        of: find.text('Recent'),
        matching: find.byType(ListGroup),
      );
      expect(
        find.descendant(of: recent, matching: find.text('−₱289.00')),
        findsNWidgets(2),
        reason: 'the new Food expense and the sample Jollibee lunch',
      );
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: recent, matching: find.text('−₱289.00')),
        findsOneWidget,
      );
    });
  });
}

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/debts/presentation/debt_screens.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/account_style.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/institution_brands.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_debts.dart';

/// Redesign v2 D6: wallets as objects, a hero figure per account, debt
/// and reconcile pages, the split for card credit and debts, registers as
/// list groups, and the large amount field in the sheets.
Money php(int minor) => Money(minor, Currencies.php);

Future<void> pumpAt(
  WidgetTester tester,
  String location, {
  Size size = const Size(390, 2000),
  double textScale = 1,
  bool debts = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final app = await SeededApp.create();
  if (debts) await seedSampleDebts(app);
  final container = ProviderContainer(
    overrides: appOverrides(app.db, location: app.location(location)),
  );
  addTearDown(() async {
    // Unmount before closing: live queries must not outlive the db.
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await app.db.close();
  });
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const CentsyApp()),
  );
  await tester.pumpAndSettle();
}

Future<void> tapOn(WidgetTester tester, Finder f) async {
  await reveal(tester, f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder heroLabelled(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(HeroStage));

Finder listGroupTitled(String title) => find.byWidgetPredicate(
  (w) => w is ListGroup && w.title == title,
  description: 'ListGroup "$title"',
);

void main() {
  group('Accounts', () {
    testWidgets('wallets are cards in their institution\'s colour, each one '
        'spoken unit', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAt(tester, '/accounts');
      final gcash = find.widgetWithText(WalletCard, 'GCash');
      final surface = find.descendant(
        of: gcash,
        matching: find.byType(ObjectSurface),
      );
      expect(surface, findsOneWidget);
      expect(
        find.descendant(of: gcash, matching: find.byType(Card)),
        findsNothing,
      );
      // GCash's colour, its monogram drawn on it (redesign N3).
      expect(
        tester.widget<ObjectSurface>(surface).color,
        InstitutionBrands.match('GCash')!.color,
      );
      final mark = tester.widget<BrandMonogram>(
        find.descendant(of: gcash, matching: find.byType(BrandMonogram)),
      );
      expect((mark.monogram, mark.outlined), ('G', true));
      // Cash has no institution: the type's card colour and icon.
      final cash = find.widgetWithText(WalletCard, 'Cash').first;
      expect(
        tester.widget<WalletCard>(cash).color,
        accountKindCardColor(AccountKind.cash),
      );
      expect(
        find.descendant(of: cash, matching: find.byType(BrandMonogram)),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^GCash\n.*4,820\.50.*\nE-wallet$')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('groups under section headers with their caption and total', (
      tester,
    ) async {
      await pumpAt(tester, '/accounts');
      for (final (title, caption, total) in [
        ('What you have', 'Cash, e-wallets and bank accounts', '₱52,000.00'),
        ('What you owe', 'Credit cards and loans', '₱8,740.00'),
      ]) {
        final header = find.byWidgetPredicate(
          (w) => w is SectionHeader && w.title == title,
        );
        expect(header, findsOneWidget, reason: title);
        expect(tester.widget<SectionHeader>(header).caption, caption);
        expect(
          find.descendant(of: header, matching: find.text(total)),
          findsOneWidget,
          reason: '$title total on its header',
        );
      }
      expect(
        find.byWidgetPredicate((w) => w is SectionHeader && w.title == 'Debts'),
        findsOneWidget,
      );
    });
  });

  group('account detail', () {
    testWidgets('the balance is the hero; the register is one list group', (
      tester,
    ) async {
      await pumpAt(tester, '/accounts/{cash}');
      final hero = heroLabelled('Balance');
      expect(hero, findsOneWidget);
      expect(tester.widget<HeroStage>(hero).amount, php(235000));
      expect(find.byType(SectionCard), findsNothing, reason: 'no boxes');

      final history = listGroupTitled('History');
      expect(history, findsOneWidget);
      expect(
        tester.widget<ListGroup>(history).dividerIndent,
        ListGroup.iconRowIndent,
      );
      expect(
        find.descendant(of: history, matching: find.byType(TransactionRow)),
        findsNWidgets(2),
        reason: 'opening balance and Mercury Drug',
      );
      expect(find.text('Cash'), findsWidgets, reason: 'type named over it');
    });

    testWidgets('a card\x27s credit is the split: used against available', (
      tester,
    ) async {
      await pumpAt(tester, '/accounts/{bdo-card}');
      final hero = heroLabelled('Amount owed');
      expect(hero, findsOneWidget);
      final split = tester.widget<SplitBar>(
        find.descendant(of: hero, matching: find.byType(SplitBar)),
      );
      // ₱50,000 limit: ₱8,740 used, ₱41,260 available.
      expect(split.first, php(874000));
      expect(split.second, php(4126000));
      expect(split.firstLabel, 'Used');
      expect(split.secondLabel, 'Available');
      expect(
        find.bySemanticsLabel('Credit used: 17 percent of limit'),
        findsOneWidget,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });

  group('debts', () {
    Future<void> openJuan(WidgetTester tester, {double textScale = 1}) async {
      await pumpAt(
        tester,
        '/accounts',
        debts: true,
        textScale: textScale,
        size: textScale > 1 ? const Size(360, 2400) : const Size(390, 2000),
      );
      await tapOn(tester, find.text('Juan').first);
    }

    testWidgets('debt cards are objects with the split', (tester) async {
      await pumpAt(tester, '/accounts', debts: true);
      final juan = find.ancestor(
        of: find.text('Juan'),
        matching: find.byType(DebtCard),
      );
      expect(
        find.descendant(of: juan, matching: find.byType(ObjectSurface)),
        findsOneWidget,
      );
      final split = tester.widget<SplitBar>(
        find.descendant(of: juan, matching: find.byType(SplitBar)),
      );
      expect((split.first, split.second), (php(200000), php(300000)));
    });

    testWidgets('detail: still owed is the hero, with the split; details '
        'and history are list groups', (tester) async {
      await openJuan(tester);
      final hero = heroLabelled('Still owed');
      expect(hero, findsOneWidget);
      expect(tester.widget<HeroStage>(hero).amount, php(300000));
      expect(
        find.descendant(of: hero, matching: find.byType(DebtProgressBar)),
        findsOneWidget,
      );
      expect(listGroupTitled('Details'), findsOneWidget);
      expect(listGroupTitled('History'), findsOneWidget);
      expect(find.byType(SectionCard), findsNothing, reason: 'no boxes');
    });

    testWidgets('detail facts are heard as one: label and value', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openJuan(tester);
      expect(
        find.bySemanticsLabel(RegExp(r'^Lent\n.*5,000\.00')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Yearly interest rate\nNone$')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('360 px at 200 % text: no overflow', (tester) async {
      await openJuan(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(heroLabelled('Still owed'), findsOneWidget);
    });

    testWidgets('the payment and "lend more" sheets use the large amount '
        'field', (tester) async {
      await openJuan(tester);
      await tapOn(
        tester,
        find.widgetWithText(FilledButton, 'Record money received'),
      );
      expect(
        tester.widget<AmountInput>(find.byType(AmountInput)).plain,
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tapOn(tester, find.widgetWithText(OutlinedButton, 'Lend more'));
      expect(
        tester.widget<AmountInput>(find.byType(AmountInput)).plain,
        isTrue,
      );
    });
  });

  group('reconcile', () {
    Future<void> startCash(WidgetTester tester, String balance) async {
      await tester.enterText(
        find.widgetWithText(TextField, 'Closing balance on the statement'),
        balance,
      );
      await tester.pumpAndSettle();
      await tapOn(tester, find.widgetWithText(FilledButton, 'Start'));
    }

    testWidgets('the statement\x27s amount is the large field', (tester) async {
      await pumpAt(tester, '/accounts/{cash}/reconcile');
      expect(
        tester.widget<AmountInput>(find.byType(AmountInput)).plain,
        isTrue,
      );
      expect(find.byType(SectionCard), findsNothing);
    });

    testWidgets('in progress: the difference is the hero (a problem until '
        'it matches); the ticks are one list group', (tester) async {
      await pumpAt(tester, '/accounts/{cash}/reconcile');
      await startCash(tester, '2350');
      final hero = heroLabelled('Difference');
      expect(hero, findsOneWidget);
      expect(tester.widget<HeroStage>(hero).role, MoneyRole.problem);
      final list = find.byWidgetPredicate(
        (w) =>
            w is ListGroup && (w.title ?? '').startsWith('Transactions up to'),
      );
      expect(list, findsOneWidget);
      expect(
        find.descendant(of: list, matching: find.byType(CheckboxListTile)),
        findsNWidgets(2),
      );

      await tapOn(tester, find.widgetWithText(TextButton, 'Tick all'));
      expect(tester.widget<HeroStage>(hero).role, MoneyRole.balance);
      expect(tester.widget<HeroStage>(hero).amount, php(0));
    });

    testWidgets('editing the statement opens an opaque sheet (it holds an '
        'amount)', (tester) async {
      await pumpAt(tester, '/accounts/{cash}/reconcile');
      await startCash(tester, '2350');
      await tapOn(tester, find.widgetWithText(TextButton, 'Edit'));
      expect(find.text('Edit statement'), findsOneWidget);
      final sheet = find.ancestor(
        of: find.text('Edit statement'),
        matching: find.byType(BottomSheet),
      );
      expect(
        find.descendant(of: sheet, matching: find.byType(GlassSurface)),
        findsNothing,
      );
      expect(
        find.descendant(of: sheet, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
    });
  });
}

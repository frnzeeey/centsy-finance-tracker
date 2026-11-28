import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

Money php(int minor) => Money(minor, Currencies.php);

Future<void> pumpThemed(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
}) => tester.pumpWidget(
  MaterialApp(
    theme: buildCentsyTheme(brightness),
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  group('theme', () {
    for (final b in Brightness.values) {
      test(
        '$b: scheme built from tokens, Manrope everywhere, extensions present',
        () {
          final theme = buildCentsyTheme(b);
          final c = b == Brightness.light
              ? CentsyColors.light
              : CentsyColors.dark;
          expect(theme.extension<CentsyColors>(), same(c));
          expect(theme.extension<CentsyText>(), isNotNull);
          expect(theme.colorScheme.primary, c.primary);
          expect(theme.colorScheme.error, c.error);
          expect(theme.colorScheme.onSurface, c.textPrimary);
          expect(theme.colorScheme.onSurfaceVariant, c.textSecondary);
          expect(theme.scaffoldBackgroundColor, c.background);
          final styles = [
            theme.textTheme.displaySmall,
            theme.textTheme.titleLarge,
            theme.textTheme.bodyMedium,
            theme.textTheme.labelMedium,
          ];
          for (final s in styles) {
            expect(s?.fontFamily, centsyFontFamily);
            expect({
              FontWeight.w400,
              FontWeight.w500,
              FontWeight.w600,
              FontWeight.w700,
            }, contains(s?.fontWeight));
          }
          final money = theme.extension<CentsyText>()!;
          for (final s in [
            money.moneyHero,
            money.moneyDisplay,
            money.moneyTitle,
            money.moneyBody,
            money.moneySmall,
          ]) {
            expect(
              s.fontFeatures,
              contains(const FontFeature.tabularFigures()),
            );
          }
        },
      );
    }
  });

  group('MoneyText', () {
    final cases = <(Money, MoneyRole, String, String)>[
      (php(123456), MoneyRole.balance, '₱1,234.56', '1,234.56 Philippine Peso'),
      (
        php(-50000),
        MoneyRole.balance,
        '−₱500.00',
        'minus 500.00 Philippine Peso',
      ),
      (
        php(3000000),
        MoneyRole.income,
        '+₱30,000.00',
        'plus 30,000.00 Philippine Peso',
      ),
      (
        php(50000),
        MoneyRole.expense,
        '−₱500.00',
        'minus 500.00 Philippine Peso',
      ),
      (
        php(-450000),
        MoneyRole.problem,
        '−₱4,500.00',
        'minus 4,500.00 Philippine Peso',
      ),
      (
        Money(1500, Currencies.jpy),
        MoneyRole.balance,
        '¥1,500',
        '1,500 Japanese Yen',
      ),
      (php(0), MoneyRole.expense, '₱0.00', '0.00 Philippine Peso'),
    ];
    for (final (m, role, text, spoken) in cases) {
      testWidgets('$role $m → "$text"', (tester) async {
        await pumpThemed(tester, MoneyText(m, role: role));
        expect(find.text(text), findsOneWidget);
        expect(find.bySemanticsLabel(spoken), findsOneWidget);
      });
    }

    testWidgets('colours: expenses are not red; problems and income are', (
      tester,
    ) async {
      final c = CentsyColors.light;
      Color colorOf(MoneyRole role) {
        final text = tester.widget<Text>(find.byType(Text).last);
        return text.style!.color!;
      }

      for (final (role, expected) in [
        (MoneyRole.expense, c.textPrimary),
        (MoneyRole.balance, c.textPrimary),
        (MoneyRole.income, c.success),
        (MoneyRole.problem, c.error),
        (MoneyRole.muted, c.textSecondary),
      ]) {
        await pumpThemed(tester, MoneyText(php(100), role: role));
        expect(colorOf(role), expected, reason: '$role');
      }
    });

    testWidgets('uses tabular figures at every size', (tester) async {
      for (final size in MoneySize.values) {
        await pumpThemed(tester, MoneyText(php(100), size: size));
        final text = tester.widget<Text>(find.byType(Text));
        expect(
          text.style!.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
      }
    });
  });

  group('AmountInputFormatter', () {
    TextEditingValue v(String s) => TextEditingValue(text: s);
    String type(AmountInputFormatter f, String before, String after) =>
        f.formatEditUpdate(v(before), v(after)).text;

    test('PHP: digits, one point, two decimals, no leading zeros', () {
      final f = AmountInputFormatter(Currencies.php);
      expect(type(f, '', '1'), '1');
      expect(type(f, '12', '12.'), '12.');
      expect(type(f, '12.', '12.5'), '12.5');
      expect(type(f, '12.5', '12.50'), '12.50');
      expect(
        type(f, '12.50', '12.505'),
        '12.50',
        reason: 'third decimal rejected',
      );
      expect(type(f, '12.5', '12.5.'), '12.5');
      expect(type(f, '1', '1a'), '1');
      expect(type(f, '1', '-1'), '1');
      expect(type(f, '0', '05'), '0');
      expect(type(f, '0', '0.'), '0.');
      expect(type(f, '12', '12,'), '12.', reason: 'comma keyboards');
      expect(type(f, '', '.5'), '.5');
      expect(type(f, '1234567890123', '12345678901234'), '1234567890123');
    });

    test('JPY has no decimals; KWD has three', () {
      final jpy = AmountInputFormatter(Currencies.jpy);
      expect(type(jpy, '150', '150.'), '150');
      final kwd = AmountInputFormatter(Currencies.kwd);
      expect(type(kwd, '1.23', '1.234'), '1.234');
      expect(type(kwd, '1.234', '1.2345'), '1.234');
    });

    test('parse produces exact money, null while incomplete', () {
      final f = AmountInputFormatter(Currencies.php);
      expect(f.parse(''), isNull);
      expect(f.parse('.'), isNull);
      expect(f.parse('12.'), php(1200));
      expect(f.parse('.5'), php(50));
      expect(f.parse('1234.56'), php(123456));
      expect(f.parse('0'), php(0));
    });
  });

  group('AmountInput widget', () {
    testWidgets('reports Money as the user types; rejects excess decimals', (
      tester,
    ) async {
      final values = <Money?>[];
      await pumpThemed(
        tester,
        SizedBox(
          width: 300,
          child: AmountInput(currency: Currencies.php, onChanged: values.add),
        ),
      );
      await tester.enterText(find.byType(TextField), '150.75');
      expect(values.last, php(15075));
      await tester.enterText(find.byType(TextField), '');
      expect(values.last, isNull);
      expect(find.text('₱ '), findsOneWidget, reason: 'currency prefix');
    });

    testWidgets('initial value is shown without sign or grouping', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        SizedBox(
          width: 300,
          child: AmountInput(
            currency: Currencies.php,
            initialValue: php(123450),
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('1234.50'), findsOneWidget);
    });

    testWidgets(
      'number keyboard; decimal only when the currency has decimals',
      (tester) async {
        for (final (cur, decimal) in [
          (Currencies.php, true),
          (Currencies.jpy, false),
        ]) {
          await pumpThemed(
            tester,
            SizedBox(
              width: 300,
              child: AmountInput(currency: cur, onChanged: (_) {}),
            ),
          );
          final field = tester.widget<TextField>(find.byType(TextField));
          expect(
            field.keyboardType,
            TextInputType.numberWithOptions(decimal: decimal),
          );
        }
      },
    );
  });

  group('budget progress', () {
    test('percent from exact integers, floor-rounded', () {
      expect(budgetPercent(php(450000), php(1000000)), 45);
      expect(budgetPercent(php(799999), php(1000000)), 79);
      expect(budgetPercent(php(800000), php(1000000)), 80);
      expect(budgetPercent(php(1120000), php(1000000)), 112);
      expect(
        budgetPercent(php(-100), php(1000)),
        -10,
        reason: 'refunds exceeding spend',
      );
      expect(budgetPercent(php(5), php(0)), isNull);
      expect(
        budgetPercent(php(9223372036854775807), php(1)),
        isNotNull,
        reason: 'no overflow',
      );
      expect(
        () => budgetPercent(php(1), Money(1, Currencies.usd)),
        throwsA(isA<CurrencyMismatchException>()),
      );
    });

    test('status thresholds 80% and 100%', () {
      expect(budgetStatus(79), BudgetStatus.onTrack);
      expect(budgetStatus(80), BudgetStatus.nearLimit);
      expect(budgetStatus(99), BudgetStatus.nearLimit);
      expect(budgetStatus(100), BudgetStatus.over);
      expect(budgetStatus(null), BudgetStatus.onTrack);
    });

    testWidgets('shows %, colour band and over/left text; announces status', (
      tester,
    ) async {
      final c = CentsyColors.light;
      Future<LinearProgressIndicator> bar(int spent) async {
        await pumpThemed(
          tester,
          SizedBox(
            width: 320,
            child: BudgetProgressBar(
              label: 'Food',
              spent: php(spent),
              limit: php(100000),
            ),
          ),
        );
        return tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
      }

      expect((await bar(45000)).color, c.primary);
      expect(find.text('45%'), findsOneWidget);
      expect(find.text('₱550.00 left', findRichText: true), findsOneWidget);
      expect(
        find.text('₱450.00 of ₱1,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Food: 45 percent of budget used'),
        findsOneWidget,
      );

      expect((await bar(86000)).color, c.warning);

      final over = await bar(112000);
      expect(over.color, c.error);
      expect(over.value, 1.0, reason: 'bar clamps; text tells the truth');
      expect(find.text('112%'), findsOneWidget);
      expect(find.text('₱120.00 over', findRichText: true), findsOneWidget);
      expect(
        find.bySemanticsLabel('Food: 112 percent of budget used, over budget'),
        findsOneWidget,
      );
    });
  });

  group('cards and badges', () {
    testWidgets('SectionCard title is a semantic header', (tester) async {
      await pumpThemed(
        tester,
        const SectionCard(title: 'Budgets', child: SizedBox(height: 10)),
      );
      final node = tester.getSemantics(find.text('Budgets'));
      expect(node.flagsCollection.isHeader, isTrue);
    });

    testWidgets('ProBadge and EmptyState render with labels', (tester) async {
      await pumpThemed(
        tester,
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProBadge(),
            EmptyState(
              icon: Symbols.inbox_rounded,
              title: 'Nothing yet',
              message: 'Add one.',
            ),
          ],
        ),
      );
      expect(find.bySemanticsLabel('Pro feature'), findsOneWidget);
      expect(find.text('Nothing yet'), findsOneWidget);
    });

    testWidgets('StatTile shows label and money', (tester) async {
      await pumpThemed(
        tester,
        StatTile(label: 'Net worth', value: php(3530000), large: true),
      );
      expect(find.text('Net worth'), findsOneWidget);
      expect(find.text('₱35,300.00'), findsOneWidget);
    });
  });
}

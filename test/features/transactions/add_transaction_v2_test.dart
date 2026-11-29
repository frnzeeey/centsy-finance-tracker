import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/transactions/presentation/add_transaction_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

/// Redesign v2 D4: the Add screen's amount as its centrepiece, category
/// before payee, counters only near the limit, date and split as rows.
Future<void> pumpAdd(
  WidgetTester tester, {
  String location = '/add',
  Size size = const Size(390, 1600),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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

Finder field(String label) => find.widgetWithText(TextField, label);

const payee = 'Payee or description (optional)';
const note = 'Note (optional)';

void main() {
  group('near-limit counter', () {
    test('shows in the last fifth, at least 10 characters', () {
      expect(nearLimitThreshold(200), 40);
      expect(nearLimitThreshold(1000), 200);
      expect(nearLimitThreshold(30), 10);
    });

    test('says how many characters are left', () {
      expect(nearLimitLabel(38), '38 characters left');
      expect(nearLimitLabel(1), '1 character left');
      expect(nearLimitLabel(0), 'No characters left');
    });

    testWidgets('hidden while typing far from the limit; shown near it', (
      tester,
    ) async {
      await pumpAdd(tester);
      expect(find.textContaining('/200'), findsNothing);
      expect(find.textContaining('/1000'), findsNothing);
      expect(find.textContaining('characters left'), findsNothing);

      await tester.enterText(field(payee), 'Jollibee');
      await tester.pump();
      expect(find.textContaining('characters left'), findsNothing);

      await tester.enterText(field(payee), 'x' * 170);
      await tester.pump();
      expect(find.text('30 characters left'), findsOneWidget);

      // The limit itself is unchanged: typing stops at it.
      await tester.enterText(field(payee), 'y' * 250);
      await tester.pump();
      expect(find.text('No characters left'), findsOneWidget);
      expect(
        tester.widget<TextField>(field(payee)).controller!.text,
        hasLength(payeeMaxLength),
      );

      await tester.enterText(field(note), 'z' * 900);
      await tester.pump();
      expect(find.text('100 characters left'), findsOneWidget);
    });
  });

  testWidgets('the amount is a plain hero figure; income is green', (
    tester,
  ) async {
    await pumpAdd(tester);
    final input = tester.widget<AmountInput>(find.byType(AmountInput));
    expect(input.plain, isTrue);
    final text = tester.widget<TextField>(
      find.descendant(
        of: find.byType(AmountInput),
        matching: find.byType(TextField),
      ),
    );
    final context = tester.element(find.byType(AmountInput));
    expect(text.style!.fontSize, context.centsyText.moneyHero.fontSize);
    expect(text.decoration!.border, isA<UnderlineInputBorder>());
    expect(input.color, isNull, reason: 'expenses stay neutral');

    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AmountInput>(find.byType(AmountInput)).color,
      context.centsy.success,
    );
  });

  testWidgets('order: amount, category, account, payee, date, note', (
    tester,
  ) async {
    await pumpAdd(tester);
    double top(Finder f) => tester.getRect(f).top;
    final order = [
      top(find.byType(AmountInput)),
      top(find.text('Category')),
      top(find.text('Paid from')),
      top(field(payee)),
      top(find.text('Date')),
      top(find.text('Split')),
      top(field(note)),
    ];
    expect(order, orderedEquals([...order]..sort()));
  });

  testWidgets('date and split are labelled rows', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpAdd(tester);
    expect(find.byType(ActionChip), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp(r'^Date\nToday$')),
      findsOneWidget,
      reason: 'one spoken unit: what it is and its value',
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Split\nShare this amount between categories$'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Date'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Split'));
    await tester.pumpAndSettle();
    expect(find.text('Split between'), findsOneWidget);
    expect(find.text('Split'), findsNothing, reason: 'the row goes away');
    semantics.dispose();
  });

  testWidgets('a transfer has no split row and no category', (tester) async {
    await pumpAdd(tester, location: '/add?kind=transfer');
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Split'), findsNothing);
    expect(find.text('Category'), findsNothing);
  });

  // Audit B7 (D10): a grid drops a column rather than shrinking one label
  // below its neighbours, and Add picks as many quick picks as fit.
  group('quick picks at full size (B7)', () {
    for (final width in [360.0, 390.0, 412.0, 1280.0]) {
      testWidgets('${width.round()} px: every label at 13 px, two full rows', (
        tester,
      ) async {
        await pumpAdd(tester, size: Size(width, 1600));
        final tiles = find.byType(CategoryTile);
        final full = Theme.of(
          tester.element(tiles.first),
        ).textTheme.labelMedium!.fontSize;
        for (final e in tiles.evaluate()) {
          final label = (e.widget as CategoryTile).label;
          final text = tester.widget<Text>(
            find.descendant(
              of: find.byWidget(e.widget),
              matching: find.text(label),
            ),
          );
          expect(text.style?.fontSize, full, reason: '$label at full size');
        }
        final tops = {
          for (final e in tiles.evaluate())
            tester.getTopLeft(find.byWidget(e.widget)).dy,
        };
        final perRow = tiles.evaluate().length / tops.length;
        expect(tops, hasLength(2), reason: 'two rows of quick picks');
        expect(perRow, perRow.roundToDouble(), reason: 'rows are full');
        debugPrint(
          'B7 ${width.round()} px: ${perRow.round()} columns, '
          '${tiles.evaluate().length - 1} quick picks',
        );
      });
    }

    testWidgets('200 % text: fewer columns, no overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpAdd(tester, size: const Size(390, 2400));
      expect(tester.takeException(), isNull);
      expect(find.byType(CategoryTile), findsNWidgets(6), reason: '3 columns');
    });
  });
}

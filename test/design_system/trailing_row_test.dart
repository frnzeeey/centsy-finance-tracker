import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// TrailingRow and WholeWordsText (M7.5): at 200 % text on a narrow phone,
/// a figure beside a label squeezed it into "Net / wor / th", and labels
/// in narrow slots broke inside words.
void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double width = 300,
    TextDirection direction = TextDirection.ltr,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: buildCentsyTheme(Brightness.light),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );

  RenderTrailingRow row(WidgetTester tester) =>
      tester.renderObject(find.byType(TrailingRow));

  group('TrailingRow', () {
    testWidgets('room: one line, the trailing child at the end', (
      tester,
    ) async {
      await pump(
        tester,
        TrailingRow(
          leading: const Text('Net worth'),
          trailing: const Text('₱5'),
        ),
      );
      expect(row(tester).stacked, isFalse);
      expect(tester.getTopRight(find.text('₱5')).dx, 300);
      expect(
        tester.getTopLeft(find.text('Net worth')).dy,
        tester.getTopLeft(find.text('₱5')).dy,
      );
    });

    testWidgets('no room for the leading word: the trailing child goes '
        'under it, at the start', (tester) async {
      await pump(
        tester,
        width: 120,
        TrailingRow(
          leading: const Text('Transportation'),
          trailing: const Text('₱18,000.00'),
        ),
      );
      expect(row(tester).stacked, isTrue);
      final label = tester.getRect(find.text('Transportation'));
      final amount = tester.getRect(find.text('₱18,000.00'));
      expect(amount.top, greaterThanOrEqualTo(label.bottom));
      expect(amount.left, 0);
    });

    testWidgets('right to left: start and end swap', (tester) async {
      await pump(
        tester,
        direction: TextDirection.rtl,
        TrailingRow(
          leading: const Text('Net worth'),
          trailing: const Text('₱5'),
        ),
      );
      expect(tester.getTopLeft(find.text('₱5')).dx, 0);
      expect(tester.getTopRight(find.text('Net worth')).dx, 300);
    });

    testWidgets('wrapsTrailing: the value wraps beside the label, and goes '
        'under it only when a word of it cannot fit', (tester) async {
      Widget fact() => TrailingRow(
        wrapsTrailing: true,
        leading: const Text('Records'),
        trailing: const Text(
          'When you confirm each one',
          textAlign: TextAlign.end,
        ),
      );
      await pump(tester, fact(), width: 220);
      expect(row(tester).stacked, isFalse);
      expect(tester.getTopRight(find.textContaining('When')).dx, 220);
      await pump(tester, fact(), width: 110);
      expect(row(tester).stacked, isTrue);
    });

    testWidgets('Ellipsizes: a long name shortens beside its amount, but '
        'with no room for its first word the amount goes under it', (
      tester,
    ) async {
      Widget tile() => TrailingRow(
        leading: const Ellipsizes(
          child: Text(
            'Salary from Acme Corporation',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: const Text('+₱25,000.00'),
      );
      await pump(tester, tile());
      expect(row(tester).stacked, isFalse);
      expect(
        tester
            .renderObject<RenderParagraph>(find.textContaining('Salary'))
            .didExceedMaxLines,
        isTrue,
      );
      // 200 % text on a 360 dp phone (M7.5): "Sal…" beside the amount.
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: MaterialApp(
            theme: buildCentsyTheme(Brightness.light),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(width: 250, child: tile()),
              ),
            ),
          ),
        ),
      );
      expect(row(tester).stacked, isTrue);
    });

    testWidgets('intrinsics: as wide as both side by side at most, as the '
        'wider one at least', (tester) async {
      await pump(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: IntrinsicWidth(
            child: TrailingRow(
              leading: const Text('Net worth'),
              trailing: const Text('₱5'),
            ),
          ),
        ),
      );
      final r = row(tester);
      expect(r.size.width, r.getMaxIntrinsicWidth(double.infinity));
      expect(r.stacked, isFalse);
    });
  });

  group('WholeWordsText', () {
    testWidgets('a word wider than its slot is drawn smaller, on one line', (
      tester,
    ) async {
      await pump(tester, width: 60, const WholeWordsText('Transportation'));
      final p = tester.renderObject<RenderParagraph>(
        find.text('Transportation'),
      );
      expect(p.size.width, lessThanOrEqualTo(60));
      expect(
        p.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 14),
        ),
        hasLength(1),
      );
    });

    testWidgets('room for every word: full size, wrapping between words', (
      tester,
    ) async {
      await pump(tester, width: 120, const WholeWordsText('Bills & Utilities'));
      final text = tester.widget<Text>(find.text('Bills & Utilities'));
      expect(text.textScaler, isNull);
    });

    testWidgets('inside a TrailingRow: the row stacks before the text '
        'shrinks', (tester) async {
      await pump(
        tester,
        width: 130,
        TrailingRow(
          leading: const WholeWordsText('Entertainment'),
          trailing: const Text('60%'),
        ),
      );
      expect(row(tester).stacked, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}

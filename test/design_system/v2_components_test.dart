import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Redesign v2 foundations (docs/REDESIGN_V2_AUDIT.md, D1): split-weight
/// money, the split bar, the segmented control and section composition.
void main() {
  Money php(int minor) => Money(minor, Currencies.php);

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    Brightness brightness = Brightness.light,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: buildCentsyTheme(brightness),
      home: Scaffold(
        body: Center(
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    ),
  );

  group('MoneyText.splitParts', () {
    List<(String, bool)> split(String t, {String? symbol = '₱', int d = 2}) =>
        MoneyText.splitParts(t, symbol: symbol, decimals: d);

    test('sign and whole units are major; symbol and decimals minor', () {
      expect(split('₱52,000.00'), [
        ('₱', true),
        ('52,000', false),
        ('.00', true),
      ]);
      expect(split('−₱7,314.75'), [
        ('−', false),
        ('₱', true),
        ('7,314', false),
        ('.75', true),
      ]);
      expect(split('+₱36,500.00').first, ('+', false));
    });

    test('no decimals (JPY), no symbol, alphabetic symbols', () {
      expect(split('¥1,200', symbol: '¥', d: 0), [
        ('¥', true),
        ('1,200', false),
      ]);
      expect(split('52,000.00', symbol: null), [
        ('52,000', false),
        ('.00', true),
      ]);
      expect(split('CHF 10.000', symbol: 'CHF', d: 3), [
        ('CHF ', true),
        ('10', false),
        ('.000', true),
      ]);
    });

    test('the parts always join back to the text', () {
      for (final t in ['₱0.00', '−₱0.05', '₱1', '+₱999,999,999,999.99']) {
        expect(split(t).map((p) => p.$1).join(), t);
      }
    });
  });

  testWidgets('hero money reads as one amount and finds by its text', (
    tester,
  ) async {
    await pump(tester, MoneyText(php(5200000), size: MoneySize.hero));
    expect(find.text('₱52,000.00'), findsOneWidget);
    expect(find.bySemanticsLabel('52,000.00 Philippine Peso'), findsOneWidget);
  });

  group('SplitBar', () {
    test('per-mille share in integers; negatives count as zero', () {
      expect(splitPerMille(php(3650000), php(731475)), 833);
      expect(splitPerMille(php(1), php(0)), 1000);
      expect(splitPerMille(php(-500), php(500)), 0);
      expect(splitPerMille(php(0), php(0)), isNull);
      // Beyond 2^53: still exact.
      expect(
        splitPerMille(php(9000000000000000000), php(1000000000000000000)),
        900,
      );
    });

    testWidgets('one spoken node naming both sides', (tester) async {
      await pump(
        tester,
        SplitBar(
          first: php(3650000),
          second: php(731475),
          firstLabel: 'Money in',
          secondLabel: 'spent',
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(
          'Money in 36,500.00 Philippine Peso, '
          'spent 7,314.75 Philippine Peso',
        ),
        findsOneWidget,
      );
    });

    testWidgets('both zero draws an empty track without a seam', (
      tester,
    ) async {
      for (final b in Brightness.values) {
        await pump(
          tester,
          SplitBar(
            first: php(0),
            second: php(0),
            firstLabel: 'Money in',
            secondLabel: 'spent',
          ),
          brightness: b,
        );
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('CentsySegmented', () {
    testWidgets('selects by tap; the chosen segment is announced', (
      tester,
    ) async {
      var chosen = 'month';
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) => CentsySegmented<String>(
                  segments: const [
                    CentsySegment(value: 'month', label: Text('Month')),
                    CentsySegment(value: 'year', label: Text('Year')),
                  ],
                  selected: {chosen},
                  onSelectionChanged: (s) => setState(() => chosen = s.single),
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.text('Month')),
        matchesSemantics(
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          hasFocusAction: true,
          label: 'Month',
          isFocusable: true,
        ),
      );
      await tester.tap(find.text('Year'));
      await tester.pumpAndSettle();
      expect(chosen, 'year');
      // Equal widths, sized to the widest label.
      expect(
        tester.getSize(
          find.ancestor(of: find.text('Month'), matching: find.byType(InkWell)),
        ),
        tester.getSize(
          find.ancestor(of: find.text('Year'), matching: find.byType(InkWell)),
        ),
      );
      expect(
        tester.getSize(find.byType(CentsySegmented<String>)).height,
        greaterThanOrEqualTo(TouchTarget.min),
      );
    });
  });

  testWidgets('SectionCard: title on the canvas, a header for readers', (
    tester,
  ) async {
    await pump(tester, const SectionCard(title: 'Recent', child: Text('row')));
    expect(
      tester.getSemantics(find.text('Recent')),
      matchesSemantics(label: 'Recent', isHeader: true),
    );
    // The title is above the object surface, not inside it.
    final surface = tester.getRect(find.byType(ObjectSurface));
    expect(tester.getRect(find.text('Recent')).bottom, lessThan(surface.top));
  });
}

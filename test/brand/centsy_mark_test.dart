import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final b in Brightness.values) {
    testWidgets('CentsyLogo renders as one "Centsy" image ($b)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(b),
          home: const Scaffold(body: Center(child: CentsyLogo())),
        ),
      );
      expect(find.bySemanticsLabel('Centsy'), findsOneWidget);
      expect(find.byType(CentsyMark), findsOneWidget);
      expect(tester.takeException(), isNull);

      final context = tester.element(find.byType(CentsyLogo));
      final inks = markInksFor(context);
      final c = context.centsy;
      expect(
        inks[MarkInk.primary],
        b == Brightness.light ? c.primary : c.textPrimary,
      );
      expect(inks.keys.toSet(), MarkInk.values.toSet());
    });
  }

  test('every concept has two arcs, an accent cent where named, valid SVG', () {
    for (final v in CentsyMarkVariant.values) {
      final g = CentsyMarkGeometry.of(v);
      expect(g.arcs, hasLength(2));
      final hasCent = g.dots.any((d) => d.ink == MarkInk.accent);
      expect(hasCent, v != CentsyMarkVariant.splitC);
      final svg = g.toSvg({for (final i in MarkInk.values) i: '#000000'});
      expect(svg, startsWith('<svg'));
      expect(svg, endsWith('</svg>'));
    }
  });

  testWidgets('every concept paints without errors at icon and tiny sizes', (
    tester,
  ) async {
    for (final v in CentsyMarkVariant.values) {
      for (final size in [16.0, 108.0]) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: CentsyMark(
                size: size,
                variant: v,
                inks: {
                  for (final i in MarkInk.values) i: const Color(0xFF4F6352),
                },
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}

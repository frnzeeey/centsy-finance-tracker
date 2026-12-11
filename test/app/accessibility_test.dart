import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show EditableText, MediaQuery, MediaQueryData, RichText, TextScaler;

import '../support/activatable_buttons_guideline.dart';
import '../support/app_harness.dart';
import '../support/sample_goals.dart';
import '../support/sample_recurring.dart';

/// Accessibility sweep over every implemented screen (redesign R6):
/// labelled, large-enough tap targets that a screen reader can activate,
/// and 200 % text without overflow.
///
/// Text contrast is enforced on exact token pairs in contrast_test.dart.
/// Flutter's pixel-sampling `textContrastGuideline` is not used: with
/// the real Manrope font it measures anti-aliased edge pixels (it
/// reported near-black body text as 1.4:1), so it cannot tell real
/// failures from rendering artefacts.
const routes = [
  '/',
  '/transactions',
  '/accounts',
  '/accounts/{bdo-card}',
  '/budgets',
  '/goals',
  '/goals/{goal}',
  '/recurring',
  '/recurring/{rent}',
  '/recurring/new',
  '/add',
  '/analytics',
  '/settings',
];

Future<void> pumpRoute(
  WidgetTester tester,
  String location,
  Size size, {
  double textScale = 1,
  double pixelRatio = 1,
  TextScaler? textScaler,
}) async {
  tester.view
    ..physicalSize = size * pixelRatio
    ..devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final app = await SeededApp.create();
  // {goal}: the sample "Emergency fund" (set aside by hand, with history).
  final goals = await seedSampleGoals(app);
  // {rent}: the sample Rent (due, confirmed by hand).
  final recurring = await seedSampleRecurring(app);
  addTearDown(app.db.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: appOverrides(
        app.db,
        location: app.location(
          location
              .replaceAll('{goal}', goals['Emergency fund']!)
              .replaceAll('{rent}', recurring['Rent']!),
        ),
      ),
      child: textScaler == null
          ? const CentsyApp()
          : MediaQuery(
              data: MediaQueryData.fromView(
                tester.view,
              ).copyWith(textScaler: textScaler),
              child: const CentsyApp(),
            ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Android 14+'s non-linear 200 % text: its own table
/// (FontScaleConverterFactory), interpolated between points, and 100 sp
/// and up as they are. Found on the emulator: a layout threshold scaled
/// like a font size barely grew. Found on a 360 dp emulator (M7.5): the
/// table is not proportional even below 14 sp (12 → 24 but 14 → 26), so
/// shrinking a font size shrinks the drawn text less than intended.
class AndroidLikeScaler extends TextScaler {
  const AndroidLikeScaler();

  static const _sp = [8.0, 10, 12, 14, 18, 20, 24, 30, 100];
  static const _dp = [16.0, 20, 24, 26, 30, 34, 36, 38, 100];

  @override
  double scale(double fontSize) {
    if (fontSize >= 100) return fontSize;
    if (fontSize <= _sp.first) return fontSize * _dp.first / _sp.first;
    var i = 1;
    while (_sp[i] < fontSize) {
      i++;
    }
    final t = (fontSize - _sp[i - 1]) / (_sp[i] - _sp[i - 1]);
    return _dp[i - 1] + t * (_dp[i] - _dp[i - 1]);
  }

  @override
  double get textScaleFactor => 2;
}

void main() {
  walkthroughTests();

  for (final (device, size) in [
    ('phone', const Size(390, 844)),
    ('desktop', const Size(1280, 900)),
  ]) {
    for (final route in routes) {
      testWidgets(
        '$device $route: tap targets labelled, large enough and activatable',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await pumpRoute(tester, route, size);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(
            tester,
            meetsGuideline(activatableButtonsGuideline),
          );
          semantics.dispose();
        },
      );
    }
  }

  for (final (device, size, scaler) in [
    ('phone 360', const Size(360, 800), null),
    ('desktop', const Size(1280, 900), null),
    ('phone 360 non-linear', const Size(360, 800), const AndroidLikeScaler()),
    // The emulator's width (1280 px at 420 dpi), where the bug showed.
    ('phone 488 non-linear', const Size(488, 1000), const AndroidLikeScaler()),
    ('desktop non-linear', const Size(1280, 900), const AndroidLikeScaler()),
    // The largest display size on a phone (M7.5: about 300 dp wide).
    ('phone 300 non-linear', const Size(300, 680), const AndroidLikeScaler()),
  ]) {
    for (final route in routes) {
      testWidgets('$device $route: 200 % text lays out without overflow', (
        tester,
      ) async {
        await pumpRoute(tester, route, size, textScale: 2, textScaler: scaler);
        expect(tester.takeException(), isNull);
        // No word broken across lines ("Net / wor / th", "Expen / se" on a
        // phone, M7.5).
        expect(splitWords(tester), isEmpty, reason: 'words split');
        // Category names are never cut off ("Housi…", "categori…" on a
        // 360 dp emulator, M7.5).
        final cutNames = [
          for (final p in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.byType(CategoryTile),
              matching: find.byType(RichText),
            ),
          ))
            if (p.didExceedMaxLines) p.text.toPlainText(),
        ];
        expect(cutNames, isEmpty, reason: 'category names cut off');
        // Amounts fade rather than overflow, so check them directly: no
        // figure may be cut off.
        final cut = [
          for (final p in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.byType(MoneyText),
              matching: find.byType(RichText),
            ),
          ))
            if (p.debugHasOverflowShader) p.text.toPlainText(),
        ];
        expect(cut, isEmpty, reason: 'amounts cut off');
      });
    }
  }

  // The budget limit sheet (M3.4): opened from a category, at 200 % text,
  // with targets labelled and large enough.
  for (final (device, size, scaler) in [
    ('phone 360', const Size(360, 800), null),
    ('phone 360 non-linear', const Size(360, 800), const AndroidLikeScaler()),
  ]) {
    testWidgets('$device budget limit sheet: 200 % text, targets', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpRoute(
        tester,
        '/budgets',
        size,
        textScale: 2,
        textScaler: scaler,
      );
      final food = find.byWidgetPredicate(
        (w) => w is BudgetProgressBar && w.label == 'Food',
      );
      await tester.ensureVisible(food);
      await tester.tap(food);
      await tester.pumpAndSettle();
      expect(find.text('Food limit'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(activatableButtonsGuideline));
      semantics.dispose();
    });

    // The goal sheets (M3.5): new goal (following an account, so the
    // account chips show) and set aside.
    for (final (sheet, route, open, title) in [
      ('new goal', '/goals', ['New goal', 'Follow an account'], 'BPI Savings'),
      (
        'set aside',
        '/goals/{goal}',
        ['Set aside'],
        'Set aside for Emergency fund',
      ),
      // The record sheet (M3.6).
      ('record', '/recurring/{rent}', ['Record'], 'Record Rent'),
    ]) {
      testWidgets('$device $sheet sheet: 200 % text, targets', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpRoute(tester, route, size, textScale: 2, textScaler: scaler);
        for (final label in open) {
          final f = find.byTooltip(label).evaluate().isNotEmpty
              ? find.byTooltip(label)
              : find.text(label).first;
          await tester.ensureVisible(f);
          await tester.tap(f);
          await tester.pumpAndSettle();
        }
        expect(find.text(title), findsOneWidget, reason: 'sheet open');
        expect(tester.takeException(), isNull);
        // Tapping a lower control scrolls the sheet; how far depends on how
        // its labels wrap at 200 % (redesign v2: segment labels wrap). Bring
        // the first field fully back into view so no target is checked
        // half-clipped at the screen edge.
        final field = find.byType(EditableText);
        if (field.evaluate().isNotEmpty) {
          await tester.ensureVisible(field.first);
          await tester.pumpAndSettle();
        }
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(activatableButtonsGuideline));
        semantics.dispose();
      });
    }
  }
}

/// Screen-reader walk-through of the dashboard: headings in reading order
/// (so "next heading" navigation works) and the hero read label-first.
void walkthroughTests() {
  testWidgets('dashboard: headings in reading order; hero label first', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    // The emulator's width: paired figures sit side by side here.
    await pumpRoute(tester, '/', const Size(488, 3000));
    final headers = <String>[];
    final labels = <String>[];
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.label.isNotEmpty) {
        labels.add(data.label);
        if (data.flagsCollection.isHeader) headers.add(data.label);
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    // Budgets and Coming up (sample recurring items, M3.6) come last.
    expect(
      headers,
      containsAllInOrder([
        'This month',
        'Accounts',
        'Recent',
        'Budgets',
        'Coming up',
      ]),
    );
    final label = labels.indexOf('Available to spend');
    expect(label, isNonNegative);
    expect(
      labels[label + 1],
      '52,000.00 Philippine Peso',
      reason: 'the amount follows its label',
    );
    // Side-by-side figures and legend rows are each one spoken unit.
    // ("What you have" equals the hero in the sample data, so it is not
    // shown, redesign v2 D3.)
    for (final unit in [
      'Net worth\n43,260.00 Philippine Peso',
      'Owed on cards & loans\n8,740.00 Philippine Peso',
      'Money in\nplus 36,500.00 Philippine Peso',
      'Spent\nminus 7,314.75 Philippine Peso',
      // The month's result, in words and figures.
      'Cash flow\nKept 80% of money in\n29,185.25 Philippine Peso',
    ]) {
      expect(labels, contains(unit));
    }
    expect(labels.where((l) => l.startsWith('What you have')), isEmpty);
    // Each breakdown row: "Name, NN%, amount".
    expect(
      labels.where(
        (l) =>
            RegExp(r'^[^\n]+\n\d+%\n[\d,]+\.\d\d Philippine Peso$').hasMatch(l),
      ),
      isNotEmpty,
    );
    semantics.dispose();
  });
}

/// Words on screen drawn across two lines, as "word in text".
List<String> splitWords(WidgetTester tester) => [
  for (final p in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    if (p.attached && p.hasSize)
      for (final m in RegExp(r'\S{2,}').allMatches(p.text.toPlainText()))
        if (_linesOf(p, m.start, m.end) > 1)
          '"${m[0]}" in "${p.text.toPlainText()}"',
];

/// How many lines the text from [start] to [end] is drawn on: boxes on
/// one line overlap vertically, whatever their spans' sizes.
int _linesOf(RenderParagraph p, int start, int end) {
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: end),
  )..sort((a, b) => a.top.compareTo(b.top));
  var lines = 0;
  var bottom = double.negativeInfinity;
  for (final b in boxes) {
    if (b.top >= bottom - 0.5) {
      lines++;
      bottom = b.bottom;
    } else if (b.bottom > bottom) {
      bottom = b.bottom;
    }
  }
  return lines;
}

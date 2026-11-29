import 'package:centsy_finance_tracker/design_system/components/category_icon.dart';
import 'package:centsy_finance_tracker/design_system/components/glass_dock.dart';
import 'package:centsy_finance_tracker/design_system/contrast.dart';
import 'package:centsy_finance_tracker/design_system/tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG 2.2 AA for every token pairing the UI uses (docs/DESIGN_SYSTEM.md §8).
void main() {
  group('contrast math', () {
    test('known values', () {
      expect(
        contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
        closeTo(21, 0.01),
      );
      expect(
        contrastRatio(const Color(0xFF777777), const Color(0xFF777777)),
        closeTo(1, 0.001),
      );
      // #767676 on white is the classic 4.54:1 AA boundary.
      expect(
        contrastRatio(const Color(0xFF767676), const Color(0xFFFFFFFF)),
        closeTo(4.54, 0.01),
      );
    });
  });

  for (final (name, t) in [
    ('light', CentsyColors.light),
    ('dark', CentsyColors.dark),
  ]) {
    group('$name theme', () {
      final backgrounds = {
        'background': t.background,
        'surface': t.surface,
        'surfaceMuted': t.surfaceMuted,
      };

      // Text that appears on any background.
      final textOnAny = {
        'textPrimary': t.textPrimary,
        'textSecondary': t.textSecondary,
        'primary (links, selected labels)': t.primary,
        'success (income)': t.success,
        'savings': t.savings,
        'warning': t.warning,
        'error': t.error,
      };
      for (final fg in textOnAny.entries) {
        for (final bg in backgrounds.entries) {
          test('${fg.key} on ${bg.key} ≥ 4.5', () {
            final r = contrastRatio(fg.value, bg.value);
            expect(
              r,
              greaterThanOrEqualTo(WcagAA.text),
              reason: '${r.toStringAsFixed(2)}:1',
            );
          });
        }
      }

      final onPairs = {
        'onPrimary on primary': (t.onPrimary, t.primary),
        'onPrimaryContainer on primaryContainer': (
          t.onPrimaryContainer,
          t.primaryContainer,
        ),
        'onAccent on accent': (t.onAccent, t.accent),
        'onError on error': (t.onError, t.error),
        'textPrimary on primaryContainer': (t.textPrimary, t.primaryContainer),
        // The dock's raised Add button, both ends of its fill (F1).
        'onPrimary on the raised Add, top': (
          t.onPrimary,
          GlassDock.actionGradient(t).first,
        ),
        'onPrimary on the raised Add, bottom': (
          t.onPrimary,
          GlassDock.actionGradient(t).last,
        ),
      };
      for (final p in onPairs.entries) {
        test('${p.key} ≥ 4.5', () {
          final r = contrastRatio(p.value.$1, p.value.$2);
          expect(
            r,
            greaterThanOrEqualTo(WcagAA.text),
            reason: '${r.toStringAsFixed(2)}:1',
          );
        });
      }

      // Glass is translucent: test text against the glass tint composited
      // over the two extremes of whatever could scroll underneath.
      for (final (under, underName) in [
        (const Color(0xFF000000), 'black'),
        (const Color(0xFFFFFFFF), 'white'),
      ]) {
        final glass = Color.alphaBlend(t.glassFill, under);
        for (final (fg, fgName) in [
          (t.onGlass, 'onGlass'),
          (t.onGlassSecondary, 'onGlassSecondary'),
          // The dock's active place (F7).
          (GlassDock.activeColor(t), 'dock active colour'),
        ]) {
          test('$fgName on glass over $underName ≥ 4.5', () {
            final r = contrastRatio(fg, glass);
            expect(
              r,
              greaterThanOrEqualTo(WcagAA.text),
              reason: '${r.toStringAsFixed(2)}:1',
            );
          });
        }
        // The dock's top-edge sheen (N1) lightens the glass under its
        // icons and labels; tested at full strength, its brightest point.
        final sheen = Color.alphaBlend(
          Colors.white.withValues(
            alpha: t.brightness == Brightness.dark
                ? Glass.sheenDark
                : Glass.sheenLight,
          ),
          glass,
        );
        for (final (fg, fgName) in [
          (t.onGlass, 'onGlass'),
          (t.onGlassSecondary, 'onGlassSecondary'),
          // The dock's active place (F7).
          (GlassDock.activeColor(t), 'dock active colour'),
        ]) {
          test('$fgName on sheened glass over $underName ≥ 4.5', () {
            final r = contrastRatio(fg, sheen);
            expect(
              r,
              greaterThanOrEqualTo(WcagAA.text),
              reason: '${r.toStringAsFixed(2)}:1',
            );
          });
        }
        // Status icons on glass (toasts) are graphics: 3:1. (The sheet's
        // drag handle uses onGlassSecondary, tested above.)
        for (final (fg, fgName) in [
          (t.success, 'success'),
          (t.error, 'error'),
        ]) {
          test('$fgName icon on glass over $underName ≥ 3', () {
            final r = contrastRatio(fg, glass);
            expect(
              r,
              greaterThanOrEqualTo(WcagAA.largeTextAndUi),
              reason: '${r.toStringAsFixed(2)}:1',
            );
          });
        }
      }

      test('tinted icons ≥ 3 on their tint container (CategoryIcon)', () {
        for (final (i, tint) in [
          t.primary,
          t.textSecondary,
          t.savings,
          t.success,
          t.warning,
          t.error,
          ...t.chart,
        ].indexed) {
          final r = contrastRatio(tint, tintContainer(t, tint));
          expect(
            r,
            greaterThanOrEqualTo(WcagAA.largeTextAndUi),
            reason: 'tint #$i ${r.toStringAsFixed(2)}:1',
          );
        }
      });

      test('text on tint containers (wallet cards, status pills) ≥ 4.5', () {
        for (final (i, tint) in [
          t.primary,
          t.textSecondary,
          t.savings,
          t.success,
          t.warning,
          t.error,
          ...t.chart,
        ].indexed) {
          final bg = tintContainer(t, tint);
          for (final fg in [t.textPrimary, t.textSecondary]) {
            final r = contrastRatio(fg, bg);
            expect(
              r,
              greaterThanOrEqualTo(WcagAA.text),
              reason: 'tint #$i ${r.toStringAsFixed(2)}:1',
            );
          }
        }
      });

      test('glass is mostly opaque (≥ 80 %)', () {
        expect(t.glassFill.a, greaterThanOrEqualTo(0.8));
      });

      test('strong borders (inputs) ≥ 3 on background and surface', () {
        for (final bg in [t.background, t.surface]) {
          expect(
            contrastRatio(t.borderStrong, bg),
            greaterThanOrEqualTo(WcagAA.largeTextAndUi),
          );
        }
      });

      test('every chart colour ≥ 3 on surface and background', () {
        for (final (i, c) in t.chart.indexed) {
          for (final bg in [t.surface, t.background]) {
            final r = contrastRatio(c, bg);
            expect(
              r,
              greaterThanOrEqualTo(WcagAA.largeTextAndUi),
              reason: 'chart[$i] ${r.toStringAsFixed(2)}:1',
            );
          }
        }
      });

      test('eight distinct chart colours', () {
        expect(t.chart, hasLength(8));
        expect(t.chart.toSet(), hasLength(8));
      });
    });
  }
}

import 'package:centsy_finance_tracker/design_system/gallery/design_gallery_page.dart';
import 'package:centsy_finance_tracker/design_system/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Regression: on the Android emulator the gallery's first layout pass had
/// a zero width and the page crashed with a negative SizedBox width. The
/// goldens never saw it because they render at fixed sizes.
void main() {
  for (final width in [0.0, 1.0, 40.0, 599.0, 839.0, 840.0]) {
    testWidgets('lays out without errors at width $width', (tester) async {
      tester.view
        ..physicalSize = Size(width, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: const DesignGalleryPage(),
        ),
      );
      await tester.pump();
      final errors = <Object>[];
      Object? e;
      while ((e = tester.takeException()) != null) {
        errors.add(e!);
      }
      // Overflow warnings at absurd widths are expected; assertion
      // failures about invalid constraints are not.
      expect(
        errors.where((e) => '$e'.contains('BoxConstraints has a negative')),
        isEmpty,
      );
    });
  }
}

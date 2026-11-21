@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/design_system/gallery/design_gallery_page.dart';
import 'package:centsy_finance_tracker/design_system/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Golden images of the design gallery: phone and desktop widths, light
/// and dark (docs/MASTER_ROADMAP.md M1.2). Regenerate after intentional
/// visual changes with:
///   flutter test --update-goldens test/design_system/gallery_golden_test.dart
/// Goldens are rendered on Windows; font rasterisation differs per OS, so
/// CI on another OS needs its own baseline.
void main() {
  for (final (label, size) in [
    ('phone', const Size(390, 2400)),
    ('desktop', const Size(1280, 1400)),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets('gallery $label ${brightness.name}', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildCentsyTheme(brightness),
            home: const DesignGalleryPage(),
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(DesignGalleryPage),
          matchesGoldenFile('goldens/gallery_${label}_${brightness.name}.png'),
        );
      });
    }
  }
}

// Renders the logo concept sheet to docs/brand/logo_concepts.png.
// Not part of the normal suite; run on demand:
//   flutter test test/brand/logo_concepts_test.dart --dart-define=RENDER_BRAND=true
import 'dart:io';
import 'dart:ui' as ui;

import 'package:centsy_finance_tracker/design_system/brand/centsy_mark.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _render = bool.fromEnvironment('RENDER_BRAND');

const sage700 = Color(0xFF4F6352);
const sage300 = Color(0xFFA8B5A1);
const ivory = Color(0xFFF5F4F0);
const sand = Color(0xFFC9BBA7);
const rose = Color(0xFFD7A59A);
const charcoal = Color(0xFF343A35);
const nearBlack = Color(0xFF1B1F1C);
const themedBg = Color(0xFFDCE5D7);
const themedInk = Color(0xFF1F2A21);

/// Colour schemes for the launcher tile.
final schemes = <String, (Color, Map<MarkInk, Color>)>{
  'Sage': (
    sage700,
    {MarkInk.primary: ivory, MarkInk.secondary: sage300, MarkInk.accent: sand},
  ),
  'Ivory': (
    ivory,
    {
      MarkInk.primary: sage700,
      MarkInk.secondary: sage300,
      MarkInk.accent: rose,
    },
  ),
  'Dark': (
    nearBlack,
    {MarkInk.primary: ivory, MarkInk.secondary: sage300, MarkInk.accent: sand},
  ),
  'Themed (Android 13)': (
    themedBg,
    {
      MarkInk.primary: themedInk,
      MarkInk.secondary: themedInk,
      MarkInk.accent: themedInk,
    },
  ),
};

/// A launcher tile: the adaptive icon's visible 72/108 region, masked to
/// a rounded square.
class IconTile extends StatelessWidget {
  const IconTile({
    required this.size,
    required this.variant,
    required this.scheme,
    super.key,
  });
  final double size;
  final CentsyMarkVariant variant;
  final (Color, Map<MarkInk, Color>) scheme;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.26),
      border: Border.all(color: const Color(0x1F343A35)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.26),
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: scheme.$1,
          child: OverflowBox(
            maxWidth: size * 108 / 72,
            maxHeight: size * 108 / 72,
            child: CentsyMark(
              size: size * 108 / 72,
              variant: variant,
              inks: scheme.$2,
            ),
          ),
        ),
      ),
    ),
  );
}

Future<ui.Image> renderSmall(
  WidgetTester tester,
  CentsyMarkVariant v,
  double px,
) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: IconTile(size: px, variant: v, scheme: schemes['Sage']!),
        ),
      ),
    ),
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(boundary.toImage))!;
}

void main() {
  testWidgets('render logo concept sheet', (tester) async {
    tester.view
      ..physicalSize = const Size(1600, 1500)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const smallSizes = [16.0, 24.0, 32.0, 48.0];
    final small = <CentsyMarkVariant, List<ui.Image>>{};
    for (final v in CentsyMarkVariant.values) {
      small[v] = [for (final s in smallSizes) await renderSmall(tester, v, s)];
    }

    final sheetKey = GlobalKey();
    const names = {
      CentsyMarkVariant.splitC: 'A · Split C',
      CentsyMarkVariant.twoToneCent: 'B · Two-tone C + cent',
      CentsyMarkVariant.splitCent: 'C · Split C + cent',
    };
    const label = TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 15,
      color: charcoal,
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: sheetKey,
          child: Container(
            color: ivory,
            padding: const EdgeInsets.all(40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Centsy · "Balanced C" concepts',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Launcher tiles show the masked adaptive icon. Small sizes are real 16/24/32/48 px renders, enlarged 4× without smoothing.',
                  style: label,
                ),
                for (final v in CentsyMarkVariant.values) ...[
                  const SizedBox(height: 36),
                  Text(
                    names[v]!,
                    style: label.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final e in schemes.entries) ...[
                        Column(
                          children: [
                            IconTile(size: 150, variant: v, scheme: e.value),
                            const SizedBox(height: 6),
                            Text(e.key, style: label.copyWith(fontSize: 13)),
                          ],
                        ),
                        const SizedBox(width: 22),
                      ],
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 92,
                                height: 92,
                                child: OverflowBox(
                                  maxWidth: 170,
                                  maxHeight: 170,
                                  child: CentsyMark(
                                    size: 170,
                                    variant: v,
                                    inks: schemes['Ivory']!.$2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'centsy',
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 44,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -1.2,
                                  color: charcoal,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final (i, img) in small[v]!.indexed) ...[
                                Column(
                                  children: [
                                    RawImage(
                                      image: img,
                                      width: smallSizes[i] * 4,
                                      height: smallSizes[i] * 4,
                                      filterQuality: FilterQuality.none,
                                      fit: BoxFit.fill,
                                    ),
                                    Text(
                                      '${smallSizes[i].round()} px',
                                      style: label.copyWith(fontSize: 12),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 12),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    final boundary =
        sheetKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    final out = File('docs/brand/logo_concepts.png')
      ..parent.createSync(recursive: true);
    out.writeAsBytesSync(bytes!);
  }, skip: !_render);
}

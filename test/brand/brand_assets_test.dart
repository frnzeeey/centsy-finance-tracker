// Brand asset generation and drift check.
//
// Regenerate all platform icons and brand files after changing the mark:
//   flutter test test/brand/brand_assets_test.dart --dart-define=RENDER_BRAND=true
// The "in sync" tests always run, so committed assets can never silently
// diverge from lib/design_system/brand/centsy_mark.dart.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:centsy_finance_tracker/design_system/brand/centsy_mark.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'brand_asset_writers.dart';

const _render = bool.fromEnvironment('RENDER_BRAND');
const _res = 'android/app/src/main/res';

Color _hex(String h) => Color(int.parse('FF${h.substring(1)}', radix: 16));

final geometry = CentsyMarkGeometry.of(appMarkVariant);
final inks = {for (final e in iconInksHex.entries) e.key: _hex(e.value)};

/// Text assets derived from the geometry: path -> content.
final textAssets = <String, String>{
  '$_res/drawable/ic_launcher_foreground.xml': androidVector(geometry),
  '$_res/drawable/ic_launcher_monochrome.xml': androidVector(
    geometry,
    monochrome: true,
  ),
  // A reminder's small icon (M7.5: the full-colour launcher icon showed as
  // a grey square, since Android draws small icons as a silhouette).
  '$_res/drawable/ic_notification.xml': androidVector(
    geometry,
    monochrome: true,
    inset: 26,
    sizeDp: 24,
  ),
  '$_res/mipmap-anydpi-v26/ic_launcher.xml': androidAdaptiveIcon,
  '$_res/values/ic_launcher_background.xml': androidBackgroundColor,
  'docs/brand/centsy_mark.svg': geometry.toSvg({
    MarkInk.primary: '#0F4C5C',
    MarkInk.secondary: '#7FB8BF',
    MarkInk.accent: '#B8862B',
  }),
  'docs/brand/centsy_app_icon.svg': geometry.toSvg(
    iconInksHex,
    background: iconBackgroundHex,
  ),
  'docs/brand/centsy_mark_monochrome.svg': geometry.toSvg({
    for (final ink in MarkInk.values) ink: 'currentColor',
  }),
};

/// Icon tile: [cornerFraction] 0 = full-bleed square (store listings let the
/// platform mask it), > 0 = rounded square with transparent corners.
Widget iconTile(double px, {double cornerFraction = 0.22}) => ClipRRect(
  borderRadius: BorderRadius.circular(px * cornerFraction),
  child: SizedBox.square(
    dimension: px,
    child: ColoredBox(
      color: _hex(iconBackgroundHex),
      child: OverflowBox(
        maxWidth: px * 108 / 72,
        maxHeight: px * 108 / 72,
        child: CentsyMark(
          size: px * 108 / 72,
          variant: appMarkVariant,
          inks: inks,
        ),
      ),
    ),
  ),
);

Future<Uint8List> renderPng(
  WidgetTester tester,
  Widget child,
  Size size,
) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(key: key, child: child),
      ),
    ),
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }))!;
}

void main() {
  group('committed brand assets are in sync with the mark geometry', () {
    for (final e in textAssets.entries) {
      test(e.key, () {
        final f = File(e.key);
        expect(
          f.existsSync(),
          isTrue,
          reason: 'run with --dart-define=RENDER_BRAND=true',
        );
        expect(f.readAsStringSync().replaceAll('\r\n', '\n'), e.value);
      });
    }

    test('Windows .ico holds every size from 16 to 256 px', () {
      final bytes = File(
        'windows/runner/resources/app_icon.ico',
      ).readAsBytesSync();
      final d = ByteData.sublistView(bytes);
      expect(d.getUint16(2, Endian.little), 1, reason: 'icon type');
      final count = d.getUint16(4, Endian.little);
      final sizes = [
        for (var i = 0; i < count; i++)
          d.getUint8(6 + 16 * i) == 0 ? 256 : d.getUint8(6 + 16 * i),
      ];
      expect(sizes, [16, 20, 24, 32, 40, 48, 64, 128, 256]);
      // Each entry is a PNG.
      for (var i = 0; i < count; i++) {
        final offset = d.getUint32(6 + 16 * i + 12, Endian.little);
        expect(bytes.sublist(offset + 1, offset + 4), [0x50, 0x4E, 0x47]);
      }
    });

    test('mark stays inside the adaptive-icon safe zone (r = 33)', () {
      const c = 54.0;
      for (final a in geometry.arcs) {
        expect(a.radius + a.width / 2, lessThanOrEqualTo(33));
        expect((a.cx - c).abs() + (a.cy - c).abs(), 0);
      }
      for (final d in geometry.dots) {
        final dist = Offset(d.cx - c, d.cy - c).distance + d.radius;
        expect(dist, lessThanOrEqualTo(33));
      }
    });
  });

  testWidgets('render brand assets', (tester) async {
    addTearDown(tester.view.reset);
    for (final e in textAssets.entries) {
      File(e.key)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(e.value);
    }

    // Android < 8 legacy launcher PNGs.
    const legacy = {
      'mdpi': 48.0,
      'hdpi': 72.0,
      'xhdpi': 96.0,
      'xxhdpi': 144.0,
      'xxxhdpi': 192.0,
    };
    for (final e in legacy.entries) {
      File('$_res/mipmap-${e.key}/ic_launcher.png').writeAsBytesSync(
        await renderPng(tester, iconTile(e.value), Size(e.value, e.value)),
      );
    }

    // Windows icon.
    final ico = <int, Uint8List>{};
    for (final s in [16, 20, 24, 32, 40, 48, 64, 128, 256]) {
      ico[s] = await renderPng(
        tester,
        iconTile(s.toDouble()),
        Size(s.toDouble(), s.toDouble()),
      );
    }
    File(
      'windows/runner/resources/app_icon.ico',
    ).writeAsBytesSync(buildIco(ico));

    // Windows MSIX logo (M7.6): the package's Start, taskbar and Store
    // tiles are made from it, rounded like the .ico.
    File('windows/runner/resources/msix_logo.png').writeAsBytesSync(
      await renderPng(tester, iconTile(512), const Size(512, 512)),
    );

    // Store listing (full bleed; the store applies its own mask).
    File('docs/brand/play_store_icon_512.png').writeAsBytesSync(
      await renderPng(
        tester,
        iconTile(512, cornerFraction: 0),
        const Size(512, 512),
      ),
    );

    // Lockups for docs and the store listing.
    for (final (name, bg, primary, text) in [
      (
        'light',
        const Color(0xFFF2F4F3),
        const Color(0xFF0F4C5C),
        const Color(0xFF0E1E22),
      ),
      (
        'dark',
        const Color(0xFF0A1517),
        const Color(0xFFE8EFEE),
        const Color(0xFFE8EFEE),
      ),
    ]) {
      final lockup = Container(
        color: bg,
        width: 720,
        height: 240,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 110,
              height: 110,
              child: OverflowBox(
                maxWidth: 200,
                maxHeight: 200,
                child: CentsyMark(
                  size: 200,
                  inks: {
                    MarkInk.primary: primary,
                    MarkInk.secondary: const Color(0xFF7FB8BF),
                    MarkInk.accent: name == 'light'
                        ? const Color(0xFFB8862B)
                        : const Color(0xFFE3B65A),
                  },
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'centsy',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 96,
                height: 1,
                fontWeight: FontWeight.w700,
                letterSpacing: -3.4,
                color: text,
              ),
            ),
          ],
        ),
      );
      File(
        'docs/brand/centsy_lockup_$name.png',
      ).writeAsBytesSync(await renderPng(tester, lockup, const Size(720, 240)));
    }
  }, skip: !_render);
}

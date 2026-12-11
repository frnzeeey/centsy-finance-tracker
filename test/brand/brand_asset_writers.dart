import 'dart:typed_data';

import 'package:centsy_finance_tracker/design_system/brand/centsy_mark.dart';

/// The chosen app mark (M1.3: concept B; redesign v2: on Petrol).
const appMarkVariant = CentsyMarkVariant.twoToneCent;
const iconBackgroundHex = '#0F4C5C'; // Petrol
const iconInksHex = {
  MarkInk.primary: '#F2F4F3', // porcelain
  MarkInk.secondary: '#7FB8BF', // sea glass
  MarkInk.accent: '#E3B65A', // brass
};

String _n(double v) => v.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

/// SVG/VectorDrawable path data for a filled circle.
String circlePathData(MarkDot d) {
  final r = _n(d.radius);
  return 'M${_n(d.cx - d.radius)},${_n(d.cy)} '
      'a$r,$r 0 1,0 ${_n(d.radius * 2)},0 '
      'a$r,$r 0 1,0 ${_n(-d.radius * 2)},0 Z';
}

/// Android VectorDrawable on the 108dp adaptive-icon grid. With
/// [monochrome], every element is white (Android 13+ tints themed icons).
/// [inset] crops the canvas to the mark, drawn at [sizeDp]: a notification's
/// small icon (white on transparent at 24 dp, where the adaptive icon's
/// safe-zone margin would only shrink it).
String androidVector(
  CentsyMarkGeometry g, {
  bool monochrome = false,
  double inset = 0,
  int sizeDp = 108,
}) {
  String color(MarkInk ink) =>
      monochrome ? '#FFFFFFFF' : '#FF${iconInksHex[ink]!.substring(1)}';
  final view = _n(108 - 2 * inset);
  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="utf-8"?>')
    ..writeln('<!-- Generated from lib/design_system/brand/centsy_mark.dart by')
    ..writeln(
      '     test/brand/brand_assets_test.dart. Do not edit by hand. -->',
    )
    ..writeln(
      '<vector xmlns:android="http://schemas.android.com/apk/res/android"',
    )
    ..writeln('    android:width="${sizeDp}dp"')
    ..writeln('    android:height="${sizeDp}dp"')
    ..writeln('    android:viewportWidth="$view"')
    ..writeln('    android:viewportHeight="$view">');
  if (inset != 0) {
    b.writeln(
      '    <group android:translateX="${_n(-inset)}" '
      'android:translateY="${_n(-inset)}">',
    );
  }
  for (final a in g.arcs) {
    b
      ..writeln('    <path')
      ..writeln(
        '        android:pathData="${CentsyMarkGeometry.arcPathData(a)}"',
      )
      ..writeln('        android:strokeColor="${color(a.ink)}"')
      ..writeln('        android:strokeWidth="${_n(a.width)}"')
      ..writeln(
        '        android:strokeLineCap="${a.roundCaps ? 'round' : 'butt'}" />',
      );
  }
  for (final d in g.dots) {
    b
      ..writeln('    <path')
      ..writeln('        android:pathData="${circlePathData(d)}"')
      ..writeln('        android:fillColor="${color(d.ink)}" />');
  }
  if (inset != 0) b.writeln('    </group>');
  b.write('</vector>\n');
  return b.toString();
}

const androidAdaptiveIcon = '''
<?xml version="1.0" encoding="utf-8"?>
<!-- Centsy launcher icon (Android 8+). Monochrome layer = Android 13+ themed icon. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
''';

const androidBackgroundColor =
    '''
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- Sage 700 (docs/BRAND_IDENTITY.md section 4). -->
    <color name="ic_launcher_background">$iconBackgroundHex</color>
</resources>
''';

/// Packs PNG images into a Windows .ico (PNG-compressed entries, supported
/// since Windows Vista). [pngs] maps pixel size to PNG bytes.
Uint8List buildIco(Map<int, Uint8List> pngs) {
  final sizes = pngs.keys.toList()..sort();
  final header = ByteData(6 + 16 * sizes.length)
    ..setUint16(0, 0, Endian.little)
    ..setUint16(2, 1, Endian.little) // icon
    ..setUint16(4, sizes.length, Endian.little);
  var offset = header.lengthInBytes;
  for (final (i, s) in sizes.indexed) {
    final e = 6 + 16 * i;
    final data = pngs[s]!;
    header
      ..setUint8(e, s >= 256 ? 0 : s)
      ..setUint8(e + 1, s >= 256 ? 0 : s)
      ..setUint8(e + 2, 0)
      ..setUint8(e + 3, 0)
      ..setUint16(e + 4, 1, Endian.little)
      ..setUint16(e + 6, 32, Endian.little)
      ..setUint32(e + 8, data.length, Endian.little)
      ..setUint32(e + 12, offset, Endian.little);
    offset += data.length;
  }
  return Uint8List.fromList([
    ...header.buffer.asUint8List(),
    for (final s in sizes) ...pngs[s]!,
  ]);
}

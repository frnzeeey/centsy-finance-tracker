import 'dart:async';

import 'package:centsy_finance_tracker/design_system/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file in test/: loads the real app fonts so
/// golden images show Montserrat and the icon fonts instead of the test
/// font's boxes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadFonts();
  await testMain();
}

Future<void> _loadFonts() async {
  final brand = FontLoader(centsyFontFamily);
  for (final w in ['Regular', 'Medium', 'SemiBold']) {
    brand.addFont(rootBundle.load('assets/fonts/montserrat/Montserrat-$w.ttf'));
  }
  await brand.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  // Material Symbols Rounded (the app's icon set) is a package font.
  final symbols =
      FontLoader(
        'packages/material_symbols_icons/MaterialSymbolsRounded',
      )..addFont(
        rootBundle.load(
          'packages/material_symbols_icons/lib/fonts/MaterialSymbolsRounded.ttf',
        ),
      );
  await symbols.load();
}

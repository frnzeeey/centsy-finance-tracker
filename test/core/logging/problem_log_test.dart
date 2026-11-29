import 'dart:io';

import 'package:centsy_finance_tracker/core/logging/problem_log.dart';
import 'package:flutter_test/flutter_test.dart';

/// An error whose text carries what must not reach a release log.
final class _Leaky implements Exception {
  @override
  String toString() => 'refused: payee "Dr. Reyes" 1,250.00 a@b.example';
}

void main() {
  group('describeProblem', () {
    test('a release build logs where and the type, never the text', () {
      final line = describeProblem(
        'Sync failed',
        _Leaky(),
        StackTrace.current,
        detailed: false,
      );
      expect(line, 'Sync failed (_Leaky)');
    });

    test('other builds log the error and its stack', () {
      final stack = StackTrace.fromString('#0 main');
      expect(
        describeProblem('Sync failed', _Leaky(), stack, detailed: true),
        'Sync failed: ${_Leaky()}\n#0 main',
      );
      expect(
        describeProblem('Sync failed', _Leaky(), null, detailed: true),
        'Sync failed: ${_Leaky()}',
      );
    });

    test('without an error only the words are logged', () {
      expect(
        describeProblem('Checked', null, null, detailed: false),
        'Checked',
      );
    });
  });

  test('nothing in lib/ prints except through logProblem', () {
    // print and debugPrint reach logcat in release builds, so every log
    // line goes through logProblem (SECURITY_REQUIREMENTS §2, ADR-063).
    final call = RegExp(r'(^|[^A-Za-z_.])(print|debugPrint)\(');
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final path = file.path.replaceAll(r'\', '/');
      if (path.endsWith('core/logging/problem_log.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final code = lines[i].split('//').first;
        if (call.hasMatch(code)) offenders.add('$path:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });
}

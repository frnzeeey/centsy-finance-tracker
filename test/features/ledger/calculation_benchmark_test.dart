import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/ledger/application/financial_summary_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_query_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../support/fake_key_store.dart';
import '../../support/large_ledger.dart';

/// PRODUCT_REQUIREMENTS §7: dashboard figures in < 150 ms at 50k
/// transactions. Host run here; device run in integration_test.
///
/// Dataset: 50,000 transactions = 100,000 postings over two years, in an
/// encrypted file database opened the production way (background isolate).
const _budgetMs = 150;

Future<({int sheetMs, int flowMs, int integrityMs, int ledgerCheckMs})>
seedAndMeasure(CentsyDatabase db) async {
  final profile = await seedLargeLedger(db);

  final summary = FinancialSummaryService(LedgerQueryRepository(db));
  final today = CalendarDate(2026, 11, 21);
  final month = DatePeriod.month(2026, 11);

  // Warm up, then take the median of 7 runs.
  await summary.balanceSheet(profile, asOf: today);
  await summary.cashFlow(profile, month);
  int median(List<int> xs) => (xs..sort())[xs.length ~/ 2];
  final sheet = <int>[];
  final flow = <int>[];
  for (var i = 0; i < 7; i++) {
    final sw = Stopwatch()..start();
    await summary.balanceSheet(profile, asOf: today);
    sheet.add(sw.elapsedMilliseconds);
    sw.reset();
    await summary.cashFlow(profile, month, rollUpToParent: true);
    flow.add(sw.elapsedMilliseconds);
  }
  final checker = LedgerIntegrityService(db);
  final sw = Stopwatch()..start();
  final full = await checker.check();
  final fullMs = sw.elapsedMilliseconds;
  sw.reset();
  final ledger = await checker.check(depth: IntegrityCheckDepth.ledgerOnly);
  final ledgerMs = sw.elapsedMilliseconds;
  if (!full.isHealthy || !ledger.isHealthy) {
    throw StateError('benchmark data unhealthy: $full');
  }
  return (
    sheetMs: median(sheet),
    flowMs: median(flow),
    integrityMs: fullMs,
    ledgerCheckMs: ledgerMs,
  );
}

void main() {
  test(
    'dashboard figures at 50k transactions / 100k postings',
    () async {
      final dir = Directory.systemTemp.createTempSync('centsy_bench_');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // best effort on Windows
        }
      });
      final db = await CentsyDatabase.open(
        File(p.join(dir.path, 'bench.db')),
        FakeKeyStore(),
      );
      addTearDown(db.close);

      final r = await seedAndMeasure(db);
      expect(
        await db
            .customSelect('SELECT count(*) AS c FROM ledger_entries')
            .getSingle()
            .then((x) => x.read<int>('c')),
        100000,
      );
      // ignore: avoid_print
      print(
        'BENCH host: balanceSheet=${r.sheetMs}ms cashFlow(month)=${r.flowMs}ms '
        '(budget ${_budgetMs}ms combined), integrity full=${r.integrityMs}ms '
        'ledgerOnly=${r.ledgerCheckMs}ms',
      );
      expect(r.sheetMs + r.flowMs, lessThan(_budgetMs));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

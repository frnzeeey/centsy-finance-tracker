import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/backup/application/csv_export_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/sample_history.dart';

/// CSV export (PRD §5): every live money movement once, signed from the
/// account's side, so each account's rows add up to its balance.
void main() {
  late SeededApp app;
  late LedgerService ledger;
  late CsvExportService export;
  late Map<String, String> categories;

  setUp(() async {
    app = await SeededApp.create();
    await seedSampleHistory(app);
    final clock = FixedClock(1763900000000);
    ledger = LedgerService(
      LedgerRepository(
        app.db,
        clock: clock,
        ids: UuidV7Generator(clock: clock),
      ),
    );
    export = CsvExportService(app.db);
    categories = {
      for (final c in await app.db.select(app.db.categoryTable).get())
        c.name: c.id,
    };
  });
  tearDown(() => app.db.close());

  Money php(int minor) => Money(minor, Currencies.php);

  Future<List<Map<String, String>>> rows({
    CalendarDate? from,
    CalendarDate? to,
  }) async {
    final text = await export.transactionsCsv(
      app.profileId,
      from: from,
      to: to,
    );
    expect(text, startsWith('﻿'));
    final table = parseCsv(text.substring(1));
    expect(table.first, CsvExportService.header);
    return [
      for (final r in table.skip(1))
        {for (final (i, h) in CsvExportService.header.indexed) h: r[i]},
    ];
  }

  test("each account's rows add up to its ledger balance", () async {
    // A split and a deleted transaction on top of the sample history.
    await ledger.record(
      app.profileId,
      ExpenseDraft(
        accountId: app.accountIds['cash']!,
        lines: [
          CategoryLine(categories['Food']!, php(12345)),
          CategoryLine(categories['Transportation']!, php(6789)),
        ],
        occurredOn: CalendarDate(2026, 11, 18),
        payee: 'Split',
      ),
    );
    final gone = await ledger.record(
      app.profileId,
      ExpenseDraft(
        accountId: app.accountIds['cash']!,
        lines: [CategoryLine(categories['Food']!, php(99999))],
        occurredOn: CalendarDate(2026, 11, 18),
        payee: 'Deleted later',
      ),
    );
    await ledger.delete(app.profileId, gone);

    final all = await rows();
    final balances = {
      for (final r
          in await app.db
              .customSelect(
                'SELECT a.name AS name, sum(e.amount_minor) AS total '
                'FROM ledger_entries e JOIN accounts a ON a.id = e.account_id '
                'WHERE e.is_live = 1 GROUP BY a.id',
              )
              .get())
        r.read<String>('name'): r.read<int>('total'),
    };
    final sums = <String, int>{};
    for (final r in all) {
      sums[r['Account']!] = (sums[r['Account']!] ?? 0) + minor(r['Amount']!);
    }
    expect(sums, balances);

    expect(all.where((r) => r['Payee'] == 'Deleted later'), isEmpty);
    final split = all.where((r) => r['Payee'] == 'Split').toList();
    expect(split.map((r) => (r['Category'], r['Amount'])), [
      ('Food', '-123.45'),
      ('Transportation', '-67.89'),
    ]);
    expect(split.map((r) => r['Transaction ID']).toSet(), hasLength(1));
  });

  test(
    'rows: a refund, a child category, a transfer, dates in order',
    () async {
      final all = await rows();
      final refund = all.singleWhere(
        (r) => r['Type'] == 'Refund' && r['Date'] == '2026-10-13',
      );
      expect(refund['Amount'], '550.00');
      expect(refund['Category'], 'Groceries');
      expect(refund['Parent category'], 'Food');
      expect(refund['Currency'], 'PHP');
      expect(refund['Status'], 'Posted');

      final transfer = all.where((r) => r['Type'] == 'Transfer').toList();
      expect(transfer, isNotEmpty);
      final legs = all
          .where((r) => r['Transaction ID'] == transfer.first['Transaction ID'])
          .toList();
      expect(legs, hasLength(2));
      expect(legs[0]['Other account'], legs[1]['Account']);
      expect(legs[1]['Other account'], legs[0]['Account']);
      expect(minor(legs[0]['Amount']!) + minor(legs[1]['Amount']!), 0);

      final dates = [for (final r in all) r['Date']!];
      expect(dates, [...dates]..sort());
    },
  );

  test('a date range and text that looks like a formula', () async {
    await ledger.record(
      app.profileId,
      ExpenseDraft(
        accountId: app.accountIds['cash']!,
        lines: [CategoryLine(categories['Food']!, php(100))],
        occurredOn: CalendarDate(2026, 9, 3),
        payee: '=HYPERLINK("http://x","click")',
        memo: 'lunch, with "friends"',
      ),
    );
    final september = await rows(
      from: CalendarDate(2026, 9, 1),
      to: CalendarDate(2026, 9, 30),
    );
    expect(september.every((r) => r['Date']!.startsWith('2026-09')), isTrue);
    final odd = september.singleWhere((r) => r['Note']!.startsWith('lunch'));
    expect(odd['Payee'], '\'=HYPERLINK("http://x","click")');
    expect(odd['Note'], 'lunch, with "friends"');
    expect(odd['Amount'], '-1.00');
  });

  test('type labels', () {
    for (final t in TransactionType.values) {
      expect(CsvExportService.typeLabel(t), isNotEmpty);
    }
    expect(CsvExportService.typeLabel(TransactionType.fx), 'Currency exchange');
  });

  test('a profile with nothing gives just the header', () async {
    final text = await export.transactionsCsv('no-such-profile');
    expect(text, '﻿${CsvExportService.header.join(',')}\r\n');
  });
}

/// A peso amount as written ("-1234.50") in centavos; anything else fails.
int minor(String amount) {
  expect(amount, matches(RegExp(r'^-?\d+\.\d{2}$')));
  return int.parse(amount.replaceAll('.', ''));
}

/// A small RFC 4180 reader for checking the export.
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"' && i + 1 < text.length && text[i + 1] == '"') {
        field.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(field.toString());
      field.clear();
    } else if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') {
      row.add(field.toString());
      field.clear();
      rows.add(row);
      row = <String>[];
      i++;
    } else {
      field.write(c);
    }
  }
  return rows;
}

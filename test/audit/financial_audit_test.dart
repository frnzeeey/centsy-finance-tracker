import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/backup/application/csv_export_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import 'audit_book.dart';
import 'audit_personas.dart';
import 'audit_run.dart';

/// M7.1 financial audit (Phase 7): every figure the screens show, on two
/// years of a person's data, equals an independent recomputation from
/// what the person did ([AuditBook], which shares no code with the engine).
///
/// Covered: the dashboard (available, assets, owed, net worth, other
/// currencies, the month's income and spending, where it went, account
/// cards), every account's balance and register, credit cards (owed,
/// available credit, statement, due date), every month of the budget,
/// goals, debts, every month of Analytics with its categories, the year
/// reports (whole year, so far, each month, categories), the CSV export,
/// automatic recurring bills, and the integrity check.
///
/// More people: `CENTSY_AUDIT_SEEDS=1,2,3` runs each persona once per seed.
void main() {
  final seeds = (Platform.environment['CENTSY_AUDIT_SEEDS'] ?? '7')
      .split(',')
      .map((s) => int.parse(s.trim()));
  for (final MapEntry(key: name, value: persona) in personas.entries) {
    for (final seed in seeds) {
      test('financial audit: $name (seed $seed) — every figure on screen '
          'equals the independent recomputation', () async {
        final r = await AuditRun.start(seed: seed, today: auditToday);
        addTearDown(r.close);
        await persona(r);
        final audit = _Audit(r);
        await audit.run();
        // ignore: avoid_print
        print(
          'AUDIT $name seed $seed: ${r.book.txs.length} transactions, '
          '${audit.checked} figures checked, '
          '${audit.differences.length} differences',
        );
        expect(audit.differences.take(40).toList(), isEmpty);
        expect(audit.checked, greaterThan(1000));
      }, timeout: const Timeout(Duration(minutes: 5)));
    }
  }

  // The audit must catch what parity tests cannot: a ledger that balances
  // and passes the integrity check, but disagrees with what the person
  // did. Engine and app would agree with each other on these.
  group('the audit notices a ledger that balances but is wrong', () {
    Future<_Audit> tampered(String sql, String Function(AuditRun) pick) async {
      final r = await AuditRun.start(seed: 7, today: auditToday);
      addTearDown(r.close);
      await student(r);
      await r.h.db.customStatement(sql, [pick(r)]);
      final audit = _Audit(r);
      await audit.run();
      return audit;
    }

    String transferOf(AuditRun r) => r.book.txs.values
        .firstWhere(
          (t) =>
              t.flows.isEmpty &&
              {
                for (final a in t.balance.keys) r.book.accounts[a]!.name,
              }.containsAll(['GCash', 'Cash']),
        )
        .id;

    String expenseOf(AuditRun r) => r.book.txs.values
        .firstWhere((t) => t.flows.length == 1 && t.balance.length == 1)
        .id;

    test('a transfer posted the wrong way round', () async {
      final audit = await tampered(
        'UPDATE ledger_entries SET amount_minor = -amount_minor '
        'WHERE transaction_id = ?',
        transferOf,
      );
      final found = audit.differences.join('\n');
      expect(found, contains('balance GCash'));
      expect(found, contains('balance Cash'));
      expect(found, contains('register Cash'));
      expect(found, isNot(contains('net worth')), reason: 'both count in it');
      expect(found, isNot(contains('integrity check')));
    });

    test('spending posted to the wrong category', () async {
      final audit = await tampered(
        // Moved to another expense category of the profile.
        'UPDATE ledger_entries SET category_id = (SELECT c.id FROM '
        'categories c WHERE c.kind = \'expense\' AND c.id <> '
        'ledger_entries.category_id AND c.parent_id IS NULL AND c.name = '
        '\'Fun\' OR (c.name = \'Transport\' AND ledger_entries.category_id = '
        '(SELECT id FROM categories WHERE name = \'Fun\'))) '
        'WHERE transaction_id = ? AND category_id IS NOT NULL',
        expenseOf,
      );
      final found = audit.differences.join('\n');
      expect(found, contains('analytics'));
      expect(found, isNot(contains('balance ')), reason: 'no account moved');
      expect(found, isNot(contains('integrity check')));
    });
  });
}

class _Audit {
  _Audit(this.r);

  final AuditRun r;
  AuditBook get book => r.book;
  int get today => r.today;
  String get base => book.base;

  final differences = <String>[];
  var checked = 0;

  void same(String what, Object? app, Object? audit) {
    checked++;
    if (app != audit) differences.add('$what: app $app, audit $audit');
  }

  /// [m] as "minor CODE", to compare with the book's integers.
  static String text(Money m) => '${m.minorUnits} ${m.currency.code}';

  String inBase(int minor) => '$minor $base';

  String of(int minor, String code) => '$minor $code';

  late final ProviderContainer container;

  Future<T> read<T>(ProviderListenable<Future<T>> provider) =>
      container.listen(provider, (_, _) {}).read();

  /// The rate date of a period: its last day, or today while it is ahead.
  int rateDate(int lastDay) => lastDay > today ? today : lastDay;

  Future<void> run() async {
    expect(
      AuditRun.dateOf(today),
      sampleToday,
      reason: 'the app runs on the audit day',
    );
    await recurring();
    await r.h.settings.write(SettingKeys.onboardingComplete, 'true');
    container = ProviderContainer(overrides: appOverrides(r.h.db));
    try {
      await container.read(sessionProvider.future);
      await integrity();
      await dashboard();
      await accounts();
      await cards();
      await budgets();
      await goals();
      await debts();
      await months();
      await years();
      await csv();
    } finally {
      container.dispose();
    }
  }

  Future<void> recurring() async {
    final recorded = await r.runRecurring();
    for (final MapEntry(key: id, value: dates) in r.recurringDates.entries) {
      same(
        'recurring $id dates',
        (recorded[id] ?? const []).join(','),
        dates.join(','),
      );
    }
  }

  Future<void> integrity() async {
    final report = await LedgerIntegrityService(r.h.db).check();
    same(
      'integrity check',
      report.toString().startsWith('IntegrityReport(healthy'),
      true,
    );
  }

  Future<void> dashboard() async {
    final vm = await read(dashboardLiveProvider.future);
    same(
      'available to spend',
      text(vm.availableToSpend),
      inBase(book.inBase(book.available(today), today).known),
    );
    same(
      'assets',
      text(vm.assets),
      inBase(book.inBase(book.assets(today), today).known),
    );
    same(
      'owed',
      text(vm.owed),
      inBase(book.inBase(book.owed(today), today).known),
    );
    final worth = book.inBase(book.netWorth(today), today);
    same('net worth', text(vm.netWorth), inBase(worth.known));
    same(
      'other currencies',
      {
        for (final m in vm.otherCurrencies) m.currency.code: m.minorUnits,
      }.sorted,
      worth.unconverted.sorted,
    );
    final (from, to) = (
      ymd(yearOf(today), monthOf(today), 1),
      lastDayOf(yearOf(today), monthOf(today)),
    );
    same(
      'month income',
      text(vm.monthIncome),
      inBase(
        book
            .inBase(book.flowTotal(income: true, from: from, to: to), today)
            .known,
      ),
    );
    same(
      'month spending',
      text(vm.monthExpenses),
      inBase(
        book
            .inBase(book.flowTotal(income: false, from: from, to: to), today)
            .known,
      ),
    );

    // Where it went: positive top-level categories, largest first, the
    // fifth onwards as "Other" when there are more than five.
    final slices =
        <(String, int)>[
          for (final MapEntry(key: id, value: amounts)
              in book.flowsBy(income: false, from: from, to: to).entries)
            if (book.inBase(amounts, today).known > 0)
              (book.categories[id]!.name, book.inBase(amounts, today).known),
        ]..sort(
          (a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1),
        );
    final expected = slices.length <= 5
        ? slices
        : [
            ...slices.take(4),
            ('Other', slices.skip(4).fold(0, (s, x) => s + x.$2)),
          ];
    same(
      'where it went',
      [
        for (final s in vm.spendingByCategory)
          '${s.category} ${s.amount.minorUnits}',
      ].join('; '),
      [for (final (n, v) in expected) '$n $v'].join('; '),
    );
    for (final a in vm.accounts) {
      same(
        'dashboard card ${a.name}',
        text(a.balance),
        of(book.balance(a.id), book.accounts[a.id]!.currency),
      );
    }
  }

  Future<void> accounts() async {
    final list = await read(accountListProvider.future);
    same(
      'accounts listed',
      list.map((a) => a.id).toSet().length,
      book.accounts.length,
    );
    for (final a in list) {
      final mine = book.accounts[a.id]!;
      same(
        'balance ${a.name}',
        text(a.balance),
        of(book.balance(a.id), mine.currency),
      );
      // The whole register (it pages on screen, M7.3), and its first page:
      // the newest rows with the very same balances.
      final detail = (await read(
        accountDetailLiveProvider((accountId: a.id, count: 1 << 30)).future,
      ))!;
      final rows = detail.register;
      same('register complete ${a.name}', detail.hasMore, false);
      final first = (await read(
        accountDetailLiveProvider((accountId: a.id, count: 5)).future,
      ))!;
      same(
        'register first page ${a.name}',
        [
          for (final r in first.register)
            (r.transaction.id, r.balanceAfter.minorUnits),
        ].toString(),
        [
          for (final r in rows.take(first.register.length))
            (r.transaction.id, r.balanceAfter.minorUnits),
        ].toString(),
      );
      same(
        'register first page more ${a.name}',
        first.hasMore,
        rows.length > first.register.length,
      );
      final touching = book.txs.values
          .where((t) => t.balance.containsKey(a.id))
          .length;
      same('register rows ${a.name}', rows.length, touching);
      for (var i = 0; i < rows.length; i++) {
        final tx = book.txs[rows[i].transaction.id];
        if (tx == null) {
          same(
            'register ${a.name} row $i',
            rows[i].transaction.id,
            'a live transaction',
          );
          continue;
        }
        final after = i + 1 < rows.length
            ? rows[i + 1].balanceAfter.minorUnits
            : 0;
        same(
          'register ${a.name} ${tx.date} change',
          rows[i].balanceAfter.minorUnits - after,
          tx.balance[a.id],
        );
      }
      if (rows.isNotEmpty) {
        same(
          'register ${a.name} newest balance',
          text(rows.first.balanceAfter),
          of(book.balance(a.id), mine.currency),
        );
      }
    }
  }

  Future<void> cards() async {
    final statuses = await read(cardStatusesProvider.future);
    final cards = book.accounts.values.where(
      (a) => a.creditLimit != null || a.statementDay != null,
    );
    same('cards', statuses.length, cards.length);
    for (final card in cards) {
      final s = statuses[card.id]!;
      final owed = book.balance(card.id);
      same('${card.name} owed', text(s.owed), of(owed, card.currency));
      same(
        '${card.name} available credit',
        s.availableCredit?.minorUnits,
        card.creditLimit! - owed,
      );
      final statement = book.statementOf(card.id, today);
      same(
        '${card.name} has statement',
        s.statement != null,
        statement != null,
      );
      if (statement != null && s.statement != null) {
        final st = s.statement!;
        same(
          '${card.name} statement date',
          AuditRun.intOf(st.closedOn),
          statement.closedOn,
        );
        same(
          '${card.name} statement balance',
          st.balance.minorUnits,
          statement.balance,
        );
        same(
          '${card.name} credited since',
          st.credited.minorUnits,
          statement.credited,
        );
        same(
          '${card.name} left to pay',
          st.remaining.minorUnits,
          statement.remaining,
        );
        same(
          '${card.name} statement due',
          st.dueOn == null ? null : AuditRun.intOf(st.dueOn!),
          statement.dueOn,
        );
      }
    }
  }

  Future<void> budgets() async {
    final start = r.budgetStart;
    if (start == null) return;
    var (y, m) = (yearOf(start), monthOf(start));
    final (endY, endM) = addMonths(yearOf(today), monthOf(today), 1);
    while (y * 12 + m <= endY * 12 + endM) {
      final vm = await read(budgetMonthProvider((y, m)).future);
      final (from, to) = (ymd(y, m, 1), lastDayOf(y, m));
      var total = 0;
      same('budget $y-$m lines', vm.lines.length, r.budgetLimits.length);
      for (final line in vm.lines) {
        final spent = book.spentUnder(line.categoryId, from, to);
        final mine = spent[base] ?? 0;
        total += mine;
        final name = book.categories[line.categoryId]!.name;
        same('budget $y-$m $name spent', text(line.spent), inBase(mine));
        same(
          'budget $y-$m $name limit',
          text(line.limit),
          inBase(r.budgetLimits[line.categoryId]!),
        );
        same(
          'budget $y-$m $name other currencies',
          {
            for (final o in line.otherCurrencies) o.currency.code: o.minorUnits,
          }.sorted,
          {
            for (final e in spent.entries)
              if (e.key != base && e.value != 0) e.key: e.value,
          }.sorted,
        );
      }
      same('budget $y-$m total spent', text(vm.totalSpent), inBase(total));
      same(
        'budget $y-$m total limit',
        text(vm.totalLimit),
        inBase(r.budgetLimits.values.fold(0, (s, v) => s + v)),
      );
      (y, m) = addMonths(y, m, 1);
    }
  }

  Future<void> goals() async {
    final vm = await read(goalsViewModelProvider.future);
    final items = [...vm.active, ...vm.done, ...vm.archived];
    same('goals', items.length, r.goals.length);
    for (final item in items) {
      final g = r.goals[item.id]!;
      final saved = g.account == null
          ? book.allocations[item.id]!
          : book.balance(g.account!);
      final reached = saved >= g.target;
      final pr = item.progress;
      same('goal ${item.name} saved', pr.saved.minorUnits, saved);
      same(
        'goal ${item.name} remaining',
        pr.remaining.minorUnits,
        reached ? 0 : g.target - saved,
      );
      same('goal ${item.name} reached', pr.reached, reached);
      final target = g.targetOn;
      same(
        'goal ${item.name} overdue',
        pr.overdue,
        target != null && target < today && !reached,
      );
      if (target != null && !reached) {
        final months = AuditBook.monthsLeft(today, target);
        if (months >= 1) {
          same(
            'goal ${item.name} per month',
            pr.perMonthNeeded?.minorUnits,
            AuditBook.perMonth(g.target - saved, months),
          );
        }
      }
    }
  }

  Future<void> debts() async {
    final vm = await read(debtsViewModelProvider.future);
    final items = [...vm.owedToMe, ...vm.iOwe];
    same('debts', items.length, r.debts.length);
    for (final item in items) {
      final d = r.debts[item.id]!;
      final mine = book.debtOf(d.account);
      final pr = item.progress;
      same(
        'debt ${item.name} direction',
        item.direction == DebtDirection.owedToMe,
        d.owedToMe,
      );
      same(
        'debt ${item.name} lent or borrowed',
        pr.principal.minorUnits,
        mine.principal,
      );
      same('debt ${item.name} repaid', pr.repaid.minorUnits, mine.repaid);
      same('debt ${item.name} interest', pr.interest.minorUnits, mine.interest);
      same(
        'debt ${item.name} outstanding',
        pr.outstanding.minorUnits,
        book.balance(d.account),
      );
      same(
        'debt ${item.name} outstanding = principal − repaid',
        mine.principal - mine.repaid,
        book.balance(d.account),
      );
    }
  }

  Future<void> months() async {
    var (y, m) = (2025, 1);
    final (endY, endM) = addMonths(yearOf(today), monthOf(today), 1);
    while (y * 12 + m <= endY * 12 + endM) {
      final vm = await read(analyticsMonthProvider((y, m)).future);
      final (from, to) = (ymd(y, m, 1), lastDayOf(y, m));
      final at = rateDate(to);
      same(
        'analytics $y-$m income',
        text(vm.current.income),
        inBase(
          book
              .inBase(book.flowTotal(income: true, from: from, to: to), at)
              .known,
        ),
      );
      same(
        'analytics $y-$m spending',
        text(vm.current.expenses),
        inBase(
          book
              .inBase(book.flowTotal(income: false, from: from, to: to), at)
              .known,
        ),
      );
      final (py, pm) = addMonths(y, m, -1);
      final (pFrom, pTo) = (ymd(py, pm, 1), lastDayOf(py, pm));
      final spending = book.flowsBy(income: false, from: from, to: to);
      final before = book.flowsBy(income: false, from: pFrom, to: pTo);
      for (final line in vm.spending) {
        final name = book.categories[line.categoryId]!.name;
        same(
          'analytics $y-$m $name',
          text(line.amount),
          inBase(book.inBase(spending[line.categoryId] ?? const {}, at).known),
        );
        same(
          'analytics $y-$m $name last month',
          text(line.previous),
          inBase(
            book
                .inBase(before[line.categoryId] ?? const {}, rateDate(pTo))
                .known,
          ),
        );
      }
      final shown = {for (final l in vm.spending) l.categoryId};
      for (final MapEntry(key: id, value: amounts) in spending.entries) {
        if (book.inBase(amounts, at).known != 0) {
          same(
            'analytics $y-$m lists ${book.categories[id]!.name}',
            shown.contains(id),
            true,
          );
        }
      }
      (y, m) = addMonths(y, m, 1);
    }
  }

  Future<void> years() async {
    for (final year in [2025, 2026]) {
      final report = await read(
        periodReportProvider(DatePeriod.year(year)).future,
      );
      final (from, to) = (ymd(year, 1, 1), ymd(year, 12, 31));
      final at = rateDate(to);
      same(
        '$year income',
        text(report.current.income),
        inBase(
          book
              .inBase(book.flowTotal(income: true, from: from, to: to), at)
              .known,
        ),
      );
      same(
        '$year spending',
        text(report.current.expenses),
        inBase(
          book
              .inBase(book.flowTotal(income: false, from: from, to: to), at)
              .known,
        ),
      );
      if (to > today) {
        final soFar = report.soFar!;
        same(
          '$year income so far',
          text(soFar.income),
          inBase(
            book
                .inBase(
                  book.flowTotal(income: true, from: from, to: today),
                  today,
                )
                .known,
          ),
        );
        same(
          '$year spending so far',
          text(soFar.expenses),
          inBase(
            book
                .inBase(
                  book.flowTotal(income: false, from: from, to: today),
                  today,
                )
                .known,
          ),
        );
      }
      same('$year months', report.buckets.length, 12);
      for (final b in report.buckets) {
        final p = b.current.period;
        final (bFrom, bTo) = (AuditRun.intOf(p.start), AuditRun.intOf(p.end));
        same(
          '$year bucket $bFrom income',
          text(b.current.income),
          inBase(
            book
                .inBase(
                  book.flowTotal(income: true, from: bFrom, to: bTo),
                  rateDate(bTo),
                )
                .known,
          ),
        );
        same(
          '$year bucket $bFrom spending',
          text(b.current.expenses),
          inBase(
            book
                .inBase(
                  book.flowTotal(income: false, from: bFrom, to: bTo),
                  rateDate(bTo),
                )
                .known,
          ),
        );
      }
      final spending = book.flowsBy(income: false, from: from, to: to);
      final soFar = book.flowsBy(
        income: false,
        from: from,
        to: to > today ? today : to,
      );
      for (final c in report.spending) {
        final name = book.categories[c.categoryId]!.name;
        same(
          '$year $name',
          text(c.amount),
          inBase(book.inBase(spending[c.categoryId] ?? const {}, at).known),
        );
        same(
          '$year $name so far',
          text(c.amountSoFar),
          inBase(
            book
                .inBase(
                  soFar[c.categoryId] ?? const {},
                  rateDate(to > today ? today : to),
                )
                .known,
          ),
        );
      }
    }
  }

  Future<void> csv() async {
    final text = await CsvExportService(r.h.db).transactionsCsv(r.p);
    final lines = text
        .replaceFirst('﻿', '')
        .split(RegExp(r'\r?\n'))
        .where((l) => l.isNotEmpty)
        .toList();
    final header = _fields(lines.first);
    final (account, amount, currency, id) = (
      header.indexOf('Account'),
      header.indexOf('Amount'),
      header.indexOf('Currency'),
      header.indexOf('Transaction ID'),
    );
    final sums = <String, int>{};
    final ids = <String>{};
    for (final line in lines.skip(1)) {
      final f = _fields(line);
      sums[f[account]] =
          (sums[f[account]] ?? 0) + minorOfText(f[amount], f[currency]);
      ids.add(f[id]);
    }
    same('csv transactions', ids.length, book.txs.length);
    for (final a in book.accounts.values) {
      // Rows carry the ledger's signs: a liability's rows add up to minus
      // what is owed.
      final sum = sums[a.name] ?? 0;
      same('csv ${a.name}', a.liability ? -sum : sum, book.balance(a.id));
    }
  }

  /// One CSV line's fields (quotes doubled inside quoted fields).
  static List<String> _fields(String line) {
    final out = <String>[];
    final field = StringBuffer();
    var quoted = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (quoted) {
        if (ch == '"' && i + 1 < line.length && line[i + 1] == '"') {
          field.write('"');
          i++;
        } else if (ch == '"') {
          quoted = false;
        } else {
          field.write(ch);
        }
      } else if (ch == '"') {
        quoted = true;
      } else if (ch == ',') {
        out.add(field.toString());
        field.clear();
      } else {
        field.write(ch);
      }
    }
    out.add(field.toString());
    return out;
  }
}

extension on Map<String, int> {
  /// "JPY 12, USD 5": by currency code, so order never matters.
  String get sorted =>
      (entries.map((e) => '${e.key} ${e.value}').toList()..sort()).join(', ');
}

import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/profile/data/profile_repository.dart';

/// A large ledger for performance work (PRODUCT_REQUIREMENTS §7): one
/// profile, 10 accounts, 15 categories and [transactions] transactions
/// (two postings each) spread over 2025–2026, written in batches straight
/// into the tables (recording 50,000 one by one through the ledger service
/// would take minutes). Deterministic (seed 42). Returns the profile id.
///
/// By default transactions are written in random date order: the file's
/// order and the date order disagree everywhere, the worst case for reads
/// that walk the date index. [chronological] writes them oldest first,
/// as a person entering their spending day by day would (M7.3).
Future<String> seedLargeLedger(
  CentsyDatabase db, {
  int transactions = 50000,
  bool chronological = false,
}) async {
  final clock = FixedClock(1763700000000);
  final ids = UuidV7Generator(clock: clock);
  final profile = await ProfileRepository(
    db,
    clock: clock,
    ids: ids,
  ).createProfile();
  final rng = Random(42);
  final now = clock.nowMillis();

  final accounts = List.generate(10, (_) => ids.newId());
  final categories = List.generate(15, (_) => ids.newId());
  await db.batch((b) {
    for (final (i, a) in accounts.indexed) {
      b.customStatement(
        'INSERT INTO accounts (id, profile_id, name, kind, account_class, currency_code, '
        'is_spendable, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          a,
          profile,
          'A$i',
          i < 8 ? 'bank' : 'credit_card',
          i < 8 ? 'asset' : 'liability',
          'PHP',
          i < 5 ? 1 : 0,
          now,
          now,
        ],
      );
    }
    for (final (i, c) in categories.indexed) {
      b.customStatement(
        'INSERT INTO categories (id, profile_id, name, kind, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?)',
        [c, profile, 'C$i', i < 12 ? 'expense' : 'income', now, now],
      );
    }
  });

  // Drawn in the same order as always, so the default data never changes.
  final drawn = [
    for (var i = 0; i < transactions; i++)
      (
        date: CalendarDate(
          2025 + rng.nextInt(2),
          rng.nextInt(12) + 1,
          rng.nextInt(28) + 1,
        ),
        cat: rng.nextInt(categories.length),
        amount: rng.nextInt(500000) + 1,
        account: accounts[rng.nextInt(accounts.length)],
      ),
  ];
  if (chronological) drawn.sort((a, b) => a.date.compareTo(b.date));

  for (var done = 0; done < transactions; done += 5000) {
    await db.batch((b) {
      for (final t in drawn.skip(done).take(5000)) {
        final tx = ids.newId();
        final d = t.date.toIso();
        final expense = t.cat < 12;
        final signed = expense ? -t.amount : t.amount; // out, or in
        b
          ..customStatement(
            'INSERT INTO transactions (id, profile_id, type, occurred_on, created_at, updated_at) '
            'VALUES (?, ?, ?, ?, ?, ?)',
            [tx, profile, expense ? 'expense' : 'income', d, now, now],
          )
          ..customStatement(
            'INSERT INTO ledger_entries (id, transaction_id, line_no, account_id, '
            'amount_minor, currency_code, occurred_on, is_live) '
            'VALUES (?, ?, 0, ?, ?, ?, ?, 1)',
            [ids.newId(), tx, t.account, signed, 'PHP', d],
          )
          ..customStatement(
            'INSERT INTO ledger_entries (id, transaction_id, line_no, category_id, '
            'amount_minor, currency_code, occurred_on, is_live) '
            'VALUES (?, ?, 1, ?, ?, ?, ?, 1)',
            [ids.newId(), tx, categories[t.cat], -signed, 'PHP', d],
          );
      }
    });
  }

  return profile;
}

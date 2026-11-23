import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// Why a rate could not be saved or deleted.
enum ExchangeRateViolation {
  /// The rate applies from a day after today.
  futureDate,

  /// No live rate with that id in the profile.
  notFound,
}

final class ExchangeRateException implements Exception {
  const ExchangeRateException(this.violation);
  final ExchangeRateViolation violation;

  @override
  String toString() => 'ExchangeRateException(${violation.name})';
}

/// A rate the user stored: 1 [rate].base = [rate] [rate].quote from [asOf].
final class StoredRate {
  const StoredRate({required this.id, required this.rate, required this.asOf});

  final String id;
  final ExchangeRate rate;
  final CalendarDate asOf;

  DatedRate get dated => DatedRate(rate, asOf);
}

/// Exchange rates (schema v8, M4.4, ADR-040). Typed by the user, or taken
/// from a currency exchange they recorded; never fetched.
class ExchangeRateRepository {
  ExchangeRateRepository(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  SimpleSelectStatement<$ExchangeRateTableTable, ExchangeRateRow> _live(
    String profileId,
  ) => _db.select(_db.exchangeRateTable)
    ..where((r) => r.profileId.equals(profileId) & r.deletedAt.isNull())
    ..orderBy([
      (r) => OrderingTerm.asc(r.baseCode),
      (r) => OrderingTerm.asc(r.quoteCode),
      (r) => OrderingTerm.desc(r.asOf),
    ]);

  /// The profile's live rates by pair, newest first within a pair;
  /// re-emitted on every change.
  Stream<List<StoredRate>> watch(String profileId) =>
      _live(profileId).watch().map((rows) => rows.map(_toModel).toList());

  Future<List<StoredRate>> all(String profileId) async =>
      (await _live(profileId).get()).map(_toModel).toList();

  /// Every live rate, for converting totals.
  Future<RateBook> book(String profileId) async => bookOf(await all(profileId));

  /// Stores [rate] from [asOf] on. It replaces any live rate between the
  /// same two currencies on that day, in either direction (the latest one
  /// typed is the one meant). An inverted rate is stored the way it was
  /// written. Returns the rate's id.
  ///
  /// Throws [ExchangeRateException] when [asOf] is after [today].
  Future<String> save(
    String profileId,
    ExchangeRate rate, {
    required CalendarDate asOf,
    required CalendarDate today,
  }) async {
    if (asOf.isAfter(today)) {
      throw const ExchangeRateException(ExchangeRateViolation.futureDate);
    }
    final stored = rate.isInverse ? rate.inverse : rate;
    final base = stored.base.code;
    final quote = stored.quote.code;
    final day = asOf.toIso();
    return _db.transaction(() async {
      final now = _clock.nowMillis();
      final sameDay =
          await (_db.select(_db.exchangeRateTable)..where(
                (r) =>
                    r.profileId.equals(profileId) &
                    r.deletedAt.isNull() &
                    r.asOf.equals(day) &
                    ((r.baseCode.equals(base) & r.quoteCode.equals(quote)) |
                        (r.baseCode.equals(quote) & r.quoteCode.equals(base))),
              ))
              .get();
      final same = sameDay
          .where((r) => r.baseCode == base && r.quoteCode == quote)
          .firstOrNull;
      for (final r in sameDay.where((r) => r.id != same?.id)) {
        await _write(r, ExchangeRateTableCompanion(deletedAt: Value(now)));
      }
      if (same != null) {
        if (same.rate != stored.rateText) {
          await _write(
            same,
            ExchangeRateTableCompanion(rate: Value(stored.rateText)),
          );
        }
        return same.id;
      }
      final id = _ids.newId();
      await _db
          .into(_db.exchangeRateTable)
          .insert(
            ExchangeRateTableCompanion.insert(
              id: id,
              createdAt: now,
              updatedAt: now,
              profileId: profileId,
              baseCode: base,
              quoteCode: quote,
              rate: stored.rateText,
              asOf: day,
            ),
          );
      return id;
    });
  }

  /// Deletes a rate (soft: kept for sync). Totals fall back to the rate
  /// before it, or to listing the currency unconverted.
  Future<void> delete(String profileId, String id) => _db.transaction(() async {
    final row =
        await (_db.select(_db.exchangeRateTable)..where(
              (r) =>
                  r.id.equals(id) &
                  r.profileId.equals(profileId) &
                  r.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw const ExchangeRateException(ExchangeRateViolation.notFound);
    }
    await _write(
      row,
      ExchangeRateTableCompanion(deletedAt: Value(_clock.nowMillis())),
    );
  });

  Future<void> _write(
    ExchangeRateRow row,
    ExchangeRateTableCompanion changes,
  ) async {
    final now = _clock.nowMillis();
    await (_db.update(
      _db.exchangeRateTable,
    )..where((r) => r.id.equals(row.id))).write(
      changes.copyWith(
        updatedAt: Value(now < row.updatedAt ? row.updatedAt : now),
        version: Value(row.version + 1),
      ),
    );
  }

  StoredRate _toModel(ExchangeRateRow row) => StoredRate(
    id: row.id,
    rate: ExchangeRate.parse(
      Currencies.byCode(row.baseCode),
      Currencies.byCode(row.quoteCode),
      row.rate,
    ),
    asOf: CalendarDate.parse(row.asOf),
  );
}

/// A [RateBook] of [rates]. Two rates for a pair on one day cannot be
/// stored (unique index), so this never throws for stored rates.
RateBook bookOf(Iterable<StoredRate> rates) =>
    RateBook([for (final r in rates) r.dated]);

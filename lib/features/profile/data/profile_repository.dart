import 'dart:math' show max;

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// Creates the local profile together with the system (equity) categories
/// every profile must have (opening balances, adjustments, FX clearing).
class ProfileRepository {
  ProfileRepository(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  /// Default names for system categories (localized later via ARB).
  static const systemCategoryNames = {
    SystemCategoryKey.openingBalance: 'Opening Balances',
    SystemCategoryKey.adjustment: 'Balance Adjustments',
    SystemCategoryKey.fxClearing: 'Currency Exchange',
  };

  Future<String> createProfile({
    Currency baseCurrency = Currencies.defaultBase,
    String? displayName,
  }) => _db.transaction(() async {
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.profileTable)
        .insert(
          ProfileTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            baseCurrency: baseCurrency.code,
            displayName: Value(displayName),
          ),
        );
    await ensureSystemCategories(id);
    return id;
  });

  /// Idempotently creates any missing system categories for [profileId].
  /// The base currency of [profileId] (amounts are shown in it).
  Future<Currency> baseCurrencyOf(String profileId) async => Currencies.byCode(
    (await (_db.select(
      _db.profileTable,
    )..where((p) => p.id.equals(profileId))).getSingle()).baseCurrency,
  );

  /// Makes [currency] the base currency of [profileId]. Nothing is
  /// converted: accounts, budgets and goals keep their own currencies.
  Future<void> setBaseCurrency(String profileId, Currency currency) =>
      _db.transaction(() async {
        final row = await (_db.select(
          _db.profileTable,
        )..where((p) => p.id.equals(profileId))).getSingleOrNull();
        if (row == null) throw StateError('No profile $profileId');
        await (_db.update(
          _db.profileTable,
        )..where((p) => p.id.equals(profileId))).write(
          ProfileTableCompanion(
            baseCurrency: Value(currency.code),
            // Never behind the profile's own stamps: it may come from a
            // device whose clock runs ahead (sync).
            updatedAt: Value(max(_clock.nowMillis(), row.updatedAt)),
          ),
        );
      });

  /// The profile this device works with: the oldest live one, or null
  /// before onboarding created it. (One profile per device until cloud
  /// accounts arrive.)
  Future<String?> primaryProfileId() async =>
      (await (_db.select(_db.profileTable)
                ..where((p) => p.deletedAt.isNull())
                ..orderBy([(p) => OrderingTerm.asc(p.createdAt)])
                ..limit(1))
              .getSingleOrNull())
          ?.id;

  Future<void> ensureSystemCategories(String profileId) =>
      _db.transaction(() async {
        final existing =
            await (_db.select(_db.categoryTable)..where(
                  (c) =>
                      c.profileId.equals(profileId) & c.systemKey.isNotNull(),
                ))
                .get();
        final have = {for (final c in existing) c.systemKey};
        final now = _clock.nowMillis();
        for (final key in SystemCategoryKey.values) {
          if (have.contains(key)) continue;
          await _db
              .into(_db.categoryTable)
              .insert(
                CategoryTableCompanion.insert(
                  id: _ids.newId(),
                  createdAt: now,
                  updatedAt: now,
                  profileId: profileId,
                  name: systemCategoryNames[key]!,
                  kind: CategoryKind.equity,
                  systemKey: Value(key),
                ),
              );
        }
      });
}

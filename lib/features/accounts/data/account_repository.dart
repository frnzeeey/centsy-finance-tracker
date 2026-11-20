import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// Minimal account creation (full account management is M3.1).
///
/// Opening balances are not set here: they are ledger transactions, recorded
/// through `LedgerService` with an `OpeningBalanceDraft`.
class AccountRepository {
  AccountRepository(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  Future<String> create({
    required String profileId,
    required String name,
    required AccountKind kind,
    required Currency currency,
    bool? isSpendable,
    bool includeInNetWorth = true,
    String? institution,
    Money? creditLimit,
    int? statementDay,
    int? dueDay,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 100) {
      throw ArgumentError.value(name, 'name', 'Must be 1..100 characters');
    }
    final isCard = kind == AccountKind.creditCard;
    if (!isCard &&
        (creditLimit != null || statementDay != null || dueDay != null)) {
      throw ArgumentError('Credit card fields are only valid for credit cards');
    }
    if (creditLimit != null &&
        (creditLimit.currency != currency || creditLimit.isNegative)) {
      throw ArgumentError.value(creditLimit, 'creditLimit');
    }
    for (final d in [statementDay, dueDay]) {
      if (d != null && (d < 1 || d > 31)) {
        throw ArgumentError.value(d, 'day', 'Must be 1..31');
      }
    }

    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.accountTable)
        .insert(
          AccountTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            name: trimmed,
            kind: kind,
            accountClass: kind.accountClass,
            currencyCode: currency.code,
            isSpendable: Value(isSpendable ?? kind.spendableByDefault),
            includeInNetWorth: Value(includeInNetWorth),
            institution: Value(institution),
            creditLimitMinor: Value(creditLimit?.minorUnits),
            statementDay: Value(statementDay),
            dueDay: Value(dueDay),
          ),
        );
    return id;
  }
}

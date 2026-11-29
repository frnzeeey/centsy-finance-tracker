import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/application/ledger_service.dart';
import '../../ledger/data/ledger_repository.dart';
import '../data/account_repository.dart';

/// Account use cases that touch the ledger as well as the account row.
class AccountService {
  AccountService(this._accounts, this._ledger, this._ledgerRepo);

  final AccountRepository _accounts;
  final LedgerService _ledger;
  final LedgerRepository _ledgerRepo;

  /// Creates an account and, when [openingBalance] is not zero, its
  /// opening-balance entry on [openedOn], in one database transaction:
  /// either both exist or neither does.
  ///
  /// [openingBalance] is a display balance: money held for assets (may be
  /// negative, e.g. an overdrawn bank account), amount owed for
  /// liabilities. It is offset against the system "Opening Balances"
  /// category, so it is never counted as income or spending.
  Future<String> create({
    required String profileId,
    required String name,
    required AccountKind kind,
    required Currency currency,
    required CalendarDate openedOn,
    Money? openingBalance,
    String? institution,
    int? color,
    Money? creditLimit,
    int? statementDay,
    int? dueDay,
    int? dueReminderDays,
  }) {
    if (openingBalance != null && openingBalance.currency != currency) {
      throw CurrencyMismatchException(openingBalance.currency, currency);
    }
    return _ledgerRepo.transaction(() async {
      final id = await _accounts.create(
        profileId: profileId,
        name: name,
        kind: kind,
        currency: currency,
        institution: institution,
        color: color,
        creditLimit: creditLimit,
        statementDay: statementDay,
        dueDay: dueDay,
        dueReminderDays: dueReminderDays,
      );
      if (openingBalance != null && !openingBalance.isZero) {
        await _ledger.record(
          profileId,
          OpeningBalanceDraft(
            accountId: id,
            balance: openingBalance,
            occurredOn: openedOn,
          ),
        );
      }
      return id;
    });
  }
}

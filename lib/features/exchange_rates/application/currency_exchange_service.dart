import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/application/ledger_service.dart';
import '../data/exchange_rate_repository.dart';

/// Recording a currency exchange between two of the user's accounts
/// (M4.4, ADR-040), optionally keeping the rate it used for converting
/// totals.
class CurrencyExchangeService {
  CurrencyExchangeService(this._ledger, this._rates);

  final LedgerService _ledger;
  final ExchangeRateRepository _rates;

  /// The rate [draft] used: 1 unit of what left = what arrived ÷ what left,
  /// to 6 decimals. Null when it cannot be told (see
  /// [ExchangeRate.implied]).
  static ExchangeRate? rateOf(FxTransferDraft draft) =>
      ExchangeRate.implied(draft.fromAmount, draft.toAmount);

  /// Records [draft] (an `fx` transaction through the FX clearing
  /// category). With [rememberRate], also stores its rate as of its date,
  /// replacing any rate between the two currencies that day, unless the
  /// exchange is dated after [today] (rates never apply ahead of time) or
  /// no rate can be told. Both or neither are written.
  ///
  /// Returns the transaction id, and the stored rate's id when one was
  /// stored.
  Future<({String transactionId, String? rateId})> record(
    String profileId,
    FxTransferDraft draft, {
    required bool rememberRate,
    required CalendarDate today,
  }) => _rates.transaction(() async {
    final id = await _ledger.record(profileId, draft);
    final rate = rateOf(draft);
    if (!rememberRate || rate == null || draft.occurredOn.isAfter(today)) {
      return (transactionId: id, rateId: null);
    }
    final rateId = await _rates.save(
      profileId,
      rate,
      asOf: draft.occurredOn,
      today: today,
    );
    return (transactionId: id, rateId: rateId);
  });
}

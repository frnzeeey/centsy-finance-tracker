import '../money/currency.dart';
import '../money/exchange_rate.dart';
import '../time/calendar_date.dart';
import 'currency_totals.dart';

/// A rate the user stored, and the day it applies from.
final class DatedRate {
  const DatedRate(this.rate, this.asOf);

  final ExchangeRate rate;
  final CalendarDate asOf;

  @override
  bool operator ==(Object other) =>
      other is DatedRate && other.rate == rate && other.asOf == asOf;

  @override
  int get hashCode => Object.hash(rate, asOf);

  @override
  String toString() => '$rate (from $asOf)';
}

/// Every stored rate, looked up by date (FINANCIAL_ENGINE §6, M4.4).
///
/// Converting `from` into `to` on a day uses the most recent rate stored on
/// or before it, in either direction: a stored `to → from` rate is inverted
/// exactly. When both directions have a rate, the more recent one wins (the
/// `from → to` one on the same day). Rates stored after the day are never
/// used, and there is no fallback to 1:1.
final class RateBook {
  /// Throws [ArgumentError] when two rates share a pair and a date.
  RateBook(Iterable<DatedRate> rates) {
    final byPair = <String, List<DatedRate>>{};
    for (final r in rates) {
      final list = byPair.putIfAbsent(
        _key(r.rate.base, r.rate.quote),
        () => [],
      );
      if (list.any((o) => o.asOf == r.asOf)) {
        throw ArgumentError(
          'Two ${r.rate.base}/${r.rate.quote} rates on '
          '${r.asOf}',
        );
      }
      list.add(r);
    }
    for (final list in byPair.values) {
      // Newest first.
      list.sort((a, b) => b.asOf.compareTo(a.asOf));
    }
    _byPair = byPair;
  }

  static final RateBook empty = RateBook(const []);

  late final Map<String, List<DatedRate>> _byPair;

  static String _key(Currency base, Currency quote) =>
      '${base.code}>${quote.code}';

  bool get isEmpty => _byPair.isEmpty;

  /// The rate converting [from] into [to] on [on], with the day it was
  /// stored for; null when none applies. An inverted rate keeps the date
  /// of the rate it inverts.
  DatedRate? find(Currency from, Currency to, CalendarDate on) {
    if (from == to) return null;
    final direct = _latest(_key(from, to), on);
    final reverse = _latest(_key(to, from), on);
    if (direct == null) {
      return reverse == null
          ? null
          : DatedRate(reverse.rate.inverse, reverse.asOf);
    }
    if (reverse != null && reverse.asOf.isAfter(direct.asOf)) {
      return DatedRate(reverse.rate.inverse, reverse.asOf);
    }
    return direct;
  }

  DatedRate? _latest(String key, CalendarDate on) {
    for (final r in _byPair[key] ?? const <DatedRate>[]) {
      if (!r.asOf.isAfter(on)) return r;
    }
    return null;
  }

  /// The rates that apply on [on], for converting totals.
  RateProvider on(CalendarDate on) => _RatesOn(this, on);
}

final class _RatesOn implements RateProvider {
  const _RatesOn(this._book, this._on);
  final RateBook _book;
  final CalendarDate _on;

  @override
  ExchangeRate? rate(Currency from, Currency to) =>
      _book.find(from, to, _on)?.rate;
}

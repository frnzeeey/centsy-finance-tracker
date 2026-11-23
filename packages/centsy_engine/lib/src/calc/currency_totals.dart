import '../money/currency.dart';
import '../money/exchange_rate.dart';
import '../money/money.dart';
import '../money/rounding.dart';

/// Supplies exchange rates for converting totals into a base currency.
abstract interface class RateProvider {
  /// A rate converting [from] into [to], or null if none is known.
  ExchangeRate? rate(Currency from, Currency to);
}

/// No rates known.
final class NoRates implements RateProvider {
  const NoRates();
  @override
  ExchangeRate? rate(Currency from, Currency to) => null;
}

/// In-memory [RateProvider].
final class MapRates implements RateProvider {
  MapRates(Iterable<ExchangeRate> rates)
    : _rates = {for (final r in rates) '${r.base.code}>${r.quote.code}': r};
  final Map<String, ExchangeRate> _rates;
  @override
  ExchangeRate? rate(Currency from, Currency to) =>
      _rates['${from.code}>${to.code}'];
}

/// An amount that may span several currencies (e.g. a category used from a
/// PHP and a USD account). Zero parts are dropped.
final class CurrencyTotals {
  CurrencyTotals([Map<Currency, Money> parts = const {}])
    : parts = Map.unmodifiable({
        for (final e in parts.entries)
          if (!e.value.isZero) e.key: e.value,
      }) {
    for (final e in this.parts.entries) {
      if (e.value.currency != e.key) {
        throw ArgumentError('Part keyed ${e.key} holds ${e.value.currency}');
      }
    }
  }

  factory CurrencyTotals.of(Iterable<Money> amounts) {
    final acc = <Currency, Money>{};
    for (final m in amounts) {
      acc[m.currency] = (acc[m.currency] ?? Money.zero(m.currency)) + m;
    }
    return CurrencyTotals(acc);
  }

  static final CurrencyTotals zero = CurrencyTotals();

  /// Non-zero amounts by currency.
  final Map<Currency, Money> parts;

  bool get isZero => parts.isEmpty;

  /// The amount in [currency] (zero if absent).
  Money of(Currency currency) => parts[currency] ?? Money.zero(currency);

  CurrencyTotals operator +(CurrencyTotals other) =>
      CurrencyTotals.of([...parts.values, ...other.parts.values]);

  CurrencyTotals operator -(CurrencyTotals other) => this + (-other);

  CurrencyTotals operator -() =>
      CurrencyTotals({for (final e in parts.entries) e.key: -e.value});

  /// Converts every part into [base]. Each foreign part is converted and
  /// rounded on its own ([RoundingMode.halfAwayFromZero]), then summed.
  ///
  /// If any rate is missing, [ConvertedTotal.total] is null and the caller
  /// must show the per-currency [parts] (or [ConvertedTotal.known] with
  /// [ConvertedTotal.unconverted]). Never assumes 1:1.
  ConvertedTotal convert(Currency base, RateProvider rates) {
    var sum = Money.zero(base);
    final missing = <Currency>{};
    for (final m in parts.values) {
      if (m.currency == base) {
        sum += m;
        continue;
      }
      final rate = rates.rate(m.currency, base);
      if (rate == null) {
        missing.add(m.currency);
      } else {
        sum += rate.convert(m);
      }
    }
    return ConvertedTotal(
      total: missing.isEmpty ? sum : null,
      known: sum,
      parts: parts,
      missingRates: Set.unmodifiable(missing),
    );
  }

  /// The same amount with every part a rate can convert folded into
  /// [base] ([convert]'s `known`), and the parts no rate converts kept
  /// as they are: `of(base)` is the converted figure, the other parts
  /// are what still needs a rate. Never assumes 1:1.
  CurrencyTotals convertedInto(Currency base, RateProvider rates) {
    final c = convert(base, rates);
    return CurrencyTotals({
      base: c.known,
      for (final m in c.unconverted) m.currency: m,
    });
  }

  @override
  bool operator ==(Object other) {
    if (other is! CurrencyTotals || other.parts.length != parts.length) {
      return false;
    }
    for (final e in parts.entries) {
      if (other.parts[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(parts.values);

  @override
  String toString() => parts.isEmpty ? '0' : parts.values.join(' + ');
}

/// Result of converting [CurrencyTotals] into a base currency.
final class ConvertedTotal {
  const ConvertedTotal({
    required this.total,
    required this.known,
    required this.parts,
    required this.missingRates,
  });

  /// Total in the base currency, or null if some rate was missing.
  final Money? total;

  /// The base-currency part plus every part a rate could convert: equal to
  /// [total] when complete. Never shown without [unconverted] beside it.
  final Money known;
  final Map<Currency, Money> parts;
  final Set<Currency> missingRates;

  bool get isComplete => total != null;

  /// The parts no rate could convert, by currency code.
  List<Money> get unconverted =>
      [for (final c in missingRates) parts[c]!]
        ..sort((a, b) => a.currency.code.compareTo(b.currency.code));
}

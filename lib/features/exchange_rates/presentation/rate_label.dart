import 'package:centsy_engine/centsy_engine.dart';

/// [rate] as a sentence with its decimal: "1 USD = 58.125 PHP". An
/// inverted rate (1 base = 1 ÷ rateText quote) reads from its quote, so the
/// inverse of that rate is written the same way.
String rateLabel(ExchangeRate rate) => rate.isInverse
    ? '1 ${rate.quote.code} = ${rate.rateText} ${rate.base.code}'
    : '1 ${rate.base.code} = ${rate.rateText} ${rate.quote.code}';

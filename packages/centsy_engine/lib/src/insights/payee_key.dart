final _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// A payee's text reduced to a key for grouping: lower case, letters and
/// digits only, single spaces. "7-Eleven", "7 ELEVEN " and "7–eleven"
/// share `7 eleven`. Deliberately conservative: "SM Makati" and "SM
/// Megamall" stay apart, so two places are never merged by a guess.
/// Null, empty or punctuation-only text gives an empty key, which matches
/// nothing.
String payeeKey(String? payee) {
  if (payee == null) return '';
  return payee.toLowerCase().replaceAll(_separators, ' ').trim();
}

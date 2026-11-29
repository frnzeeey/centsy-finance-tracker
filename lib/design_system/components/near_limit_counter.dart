import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// How close to its limit a field's text must be before its counter shows:
/// the last fifth of [maxLength] (at least 10 characters).
int nearLimitThreshold(int maxLength) {
  final fifth = maxLength ~/ 5;
  return fifth < 10 ? 10 : fifth;
}

/// A `TextField.buildCounter` that shows nothing until the text is near
/// its limit (redesign v2: "0/200" under every empty field was noise),
/// then says how many characters are left ("38 characters left").
///
/// The limit itself is unchanged: `maxLength` still stops typing at it.
Widget? nearLimitCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) {
  if (maxLength == null) return null;
  final left = maxLength - currentLength;
  if (left > nearLimitThreshold(maxLength)) return null;
  return Text(
    nearLimitLabel(left),
    style: Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: context.centsy.textSecondary),
  );
}

/// "38 characters left", "1 character left", "No characters left".
String nearLimitLabel(int left) => switch (left) {
  <= 0 => 'No characters left',
  1 => '1 character left',
  _ => '$left characters left',
};

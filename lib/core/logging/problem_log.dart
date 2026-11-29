import 'package:flutter/foundation.dart';

/// The app's only log line (SECURITY_REQUIREMENTS §2, "Sensitive data in
/// logs"; ADR-063).
///
/// [what] says where it happened, in fixed words: never amounts, payees,
/// memos, names, emails, tokens or paths. A release build logs only [what]
/// and the error's type, because an error's text can carry data (a
/// server's reply, an address, a value a rule refused); Android keeps it in
/// logcat. Debug and profile builds log the whole error and [stack].
///
/// `print` and `debugPrint` are not used anywhere else in `lib/`
/// (test/core/logging/problem_log_test.dart checks).
void logProblem(String what, [Object? error, StackTrace? stack]) =>
    debugPrint(describeProblem(what, error, stack, detailed: !kReleaseMode));

/// The line [logProblem] writes; [detailed] is false in release builds.
@visibleForTesting
String describeProblem(
  String what,
  Object? error,
  StackTrace? stack, {
  required bool detailed,
}) {
  if (error == null) return what;
  if (!detailed) return '$what (${error.runtimeType})';
  return stack == null ? '$what: $error' : '$what: $error\n$stack';
}

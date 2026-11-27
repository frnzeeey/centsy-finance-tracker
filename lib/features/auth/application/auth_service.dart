import 'package:flutter/foundation.dart';

/// The cloud account this device is signed in to (M5.1). Signing in does
/// not link or upload anything yet: that is guest migration (M5.5).
@immutable
final class SignedInAccount {
  const SignedInAccount({required this.userId, required this.email});

  /// The backend's user id (a UUID).
  final String userId;
  final String email;

  @override
  bool operator ==(Object other) =>
      other is SignedInAccount &&
      other.userId == userId &&
      other.email == email;

  @override
  int get hashCode => Object.hash(userId, email);

  @override
  String toString() => 'SignedInAccount($userId)';
}

/// Why signing in (or staying signed in) did not work.
enum AuthProblem {
  /// Not an email address.
  invalidEmail,

  /// The code is not 6 to 10 digits, wrong, expired or already used.
  /// The server does not say which.
  wrongCode,

  /// Too many codes or tries for now; try again in a while.
  tooManyAttempts,

  /// No connection to the server.
  offline,

  /// The server failed or refused for another reason.
  server,

  /// The sign-in is no longer valid (signed out elsewhere, the account
  /// was deleted, or the session expired). The device is now signed out.
  sessionEnded,
}

final class AuthFailure implements Exception {
  const AuthFailure(this.problem);
  final AuthProblem problem;

  @override
  String toString() => 'AuthFailure(${problem.name})';
}

/// Signing in with a one-time code sent by email (ACCOUNT_AND_AUTHENTICATION
/// §2, ADR-043). Only exists when the build has a backend
/// (BackendConfig); guest mode has no AuthService and no network calls.
abstract interface class AuthService {
  /// The signed-in account, or null. Valid after [restore].
  SignedInAccount? get account;

  /// [account] now, then every change.
  Stream<SignedInAccount?> watch();

  /// Loads the kept sign-in from secure storage. Never goes online.
  Future<void> restore();

  /// Emails a one-time code to [email], creating the account on first
  /// use. Throws [AuthFailure].
  Future<void> sendCode(String email);

  /// Signs in with the [code] sent to [email]. Throws [AuthFailure].
  Future<SignedInAccount> verifyCode(String email, String code);

  /// A current access token for calling the backend, refreshed when it is
  /// about to expire. Throws [AuthFailure]: [AuthProblem.sessionEnded]
  /// (and signs out) when the server no longer accepts the sign-in.
  Future<String> accessToken();

  /// Signs out on this device at once; tells the server when it can.
  /// Never touches the local data.
  Future<void> signOut();

  void dispose();
}

/// [raw] as an email address to send a code to (trimmed, lowercased), or
/// null when it is not one. Deliberately loose: the server has the last
/// word, this only catches typos before going online.
String? normalizeEmail(String raw) {
  final email = raw.trim().toLowerCase();
  if (email.length > 254) return null;
  return RegExp(r'^[^@\s]+@[^@\s.]+(\.[^@\s.]+)+$').hasMatch(email)
      ? email
      : null;
}

/// [raw] as a one-time code (spaces and dashes dropped), or null when it
/// is not 6 to 10 digits (Supabase's code lengths).
String? normalizeCode(String raw) {
  final code = raw.replaceAll(RegExp(r'[\s-]'), '');
  return RegExp(r'^\d{6,10}$').hasMatch(code) ? code : null;
}

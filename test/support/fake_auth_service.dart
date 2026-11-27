import 'dart:async';

import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';

/// Signs in without a server: [validCode] is the only code that works.
/// Records what was asked; [sendProblem] and [verifyProblem] make the
/// next calls fail; [sendGate] holds sending until it completes.
final class FakeAuthService implements AuthService {
  FakeAuthService({this._account});

  SignedInAccount? _account;
  final _changes = StreamController<SignedInAccount?>.broadcast();

  String validCode = '123456';
  AuthProblem? sendProblem;
  AuthProblem? verifyProblem;
  Completer<void>? sendGate;

  /// Addresses codes were sent to, oldest first.
  final sentTo = <String>[];

  /// (email, code) of every sign-in try, oldest first.
  final tries = <(String, String)>[];
  var signOuts = 0;

  @override
  SignedInAccount? get account => _account;

  void _set(SignedInAccount? account) {
    _account = account;
    _changes.add(account);
  }

  @override
  Stream<SignedInAccount?> watch() async* {
    yield _account;
    yield* _changes.stream;
  }

  @override
  Future<void> restore() async {}

  @override
  Future<void> sendCode(String email) async {
    sentTo.add(email);
    await sendGate?.future;
    if (sendProblem case final p?) throw AuthFailure(p);
  }

  @override
  Future<SignedInAccount> verifyCode(String email, String code) async {
    tries.add((email, code));
    if (verifyProblem case final p?) throw AuthFailure(p);
    if (code != validCode) throw const AuthFailure(AuthProblem.wrongCode);
    final account = SignedInAccount(userId: 'user-1', email: email);
    _set(account);
    return account;
  }

  @override
  Future<String> accessToken() async => 'access-token';

  @override
  Future<void> signOut() async {
    signOuts++;
    _set(null);
  }

  @override
  void dispose() => _changes.close();
}

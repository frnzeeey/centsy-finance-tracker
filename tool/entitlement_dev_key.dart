// The local entitlement signing key (M6.2, ADR-056).
//
//   dart run tool/entitlement_dev_key.dart
//
// Makes an Ed25519 key pair for the local Supabase's `entitlement`
// function once, keeping the private key in supabase/functions/.env
// (git-ignored; restart Supabase after it is first written), and prints
// the public key as the app and the live tests take it. Run again, it
// keeps the key and prints the same line. It never prints the private key.
//
// The production key is made the same way for the hosted project in
// Phase 7, its private part set with `supabase secrets set` and its public
// part built into release apps.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/dart.dart';

const _envPath = 'supabase/functions/.env';
const _jwkName = 'CENTSY_ENTITLEMENT_SIGNING_JWK';
const _kidName = 'CENTSY_ENTITLEMENT_KEY_ID';
const _kid = 'dev';

String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

Future<void> main() async {
  final file = File(_envPath);
  final lines = file.existsSync() ? file.readAsLinesSync() : <String>[];
  String? value(String name) => lines
      .where((l) => l.startsWith('$name='))
      .map((l) => l.substring(name.length + 1))
      .firstOrNull;

  var jwk = value(_jwkName);
  var kid = value(_kidName);
  if (jwk == null || kid == null) {
    final random = Random.secure();
    final seed = List<int>.generate(32, (_) => random.nextInt(256));
    final pair = await DartEd25519().newKeyPairFromSeed(seed);
    final public = await pair.extractPublicKey();
    jwk = jsonEncode({
      'kty': 'OKP',
      'crv': 'Ed25519',
      'd': _b64(seed),
      'x': _b64(public.bytes),
    });
    kid = _kid;
    final kept = lines
        .where(
          (l) => !l.startsWith('$_jwkName=') && !l.startsWith('$_kidName='),
        )
        .toList();
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      [...kept, '$_jwkName=$jwk', '$_kidName=$kid', ''].join('\n'),
    );
    stdout.writeln(
      'Wrote a new signing key to $_envPath. Restart Supabase '
      '(npx supabase stop; npx supabase start) so the function uses it.',
    );
  }
  final x = (jsonDecode(jwk) as Map<String, Object?>)['x']! as String;
  stdout
    ..writeln('Public key (safe to share):')
    ..writeln('  --dart-define=CENTSY_ENTITLEMENT_KEYS=$kid:$x')
    ..writeln('Live tests: CENTSY_ENTITLEMENT_KEYS=$kid:$x');
}

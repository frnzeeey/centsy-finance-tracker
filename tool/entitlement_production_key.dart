// The production entitlement signing key (M7.6, ADR-067).
//
//   dart run tool/entitlement_production_key.dart
//
// Makes the Ed25519 key pair that the hosted Supabase project's
// `entitlement` function signs plan tokens with, the same way as the local
// key (tool/entitlement_dev_key.dart, ADR-056), but keeps the private key
// outside the repo, in %USERPROFILE%\keys\centsy-entitlement-production.env.
// That file is in the form `npx supabase secrets set --env-file` takes, so
// the hosted project gets it without the key being typed or pasted.
//
// It prints only the public key, as release builds take it
// (--dart-define=CENTSY_ENTITLEMENT_KEYS=<kid>:<key>). Run again, it keeps
// the key and prints the same line; it never makes a second key over the
// first, since apps already released trust only the key they were built
// with. To rotate, make a new key with a new id and build apps that trust
// both (the define takes a comma-separated list) before the server switches.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/dart.dart';

const _jwkName = 'CENTSY_ENTITLEMENT_SIGNING_JWK';
const _kidName = 'CENTSY_ENTITLEMENT_KEY_ID';

/// The key id, carried in each token so the app picks the key to check.
const _kid = 'prod-2026-12';

String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

Future<void> main() async {
  final home =
      Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
  if (home == null) {
    stderr.writeln('No USERPROFILE or HOME to put the key under.');
    exit(1);
  }
  final file = File(
    [
      home,
      'keys',
      'centsy-entitlement-production.env',
    ].join(Platform.pathSeparator),
  );

  String? jwk;
  String? kid;
  if (file.existsSync()) {
    for (final line in file.readAsLinesSync()) {
      if (line.startsWith('$_jwkName=')) {
        jwk = line.substring(_jwkName.length + 1);
      }
      if (line.startsWith('$_kidName=')) {
        kid = line.substring(_kidName.length + 1);
      }
    }
    if (jwk == null || kid == null) {
      stderr.writeln(
        '${file.path} exists but holds no key. Move it aside and run again.',
      );
      exit(1);
    }
  } else {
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
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('$_jwkName=$jwk\n$_kidName=$kid\n');
    stdout
      ..writeln('Wrote the production signing key to ${file.path}.')
      ..writeln(
        'Back it up (a password manager or an offline copy). If it is lost, '
        'apps already released can no longer check new plans; if it leaks, '
        'anyone can sign a plan those apps accept.',
      );
  }

  final x = (jsonDecode(jwk) as Map<String, Object?>)['x']! as String;
  stdout
    ..writeln('Public key (safe to share; built into release apps):')
    ..writeln('  --dart-define=CENTSY_ENTITLEMENT_KEYS=$kid:$x');
}

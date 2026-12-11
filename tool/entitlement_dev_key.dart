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
// With Play Billing (M6.3, ADR-057) it also writes the local Play
// settings once: a throwaway service account key for a fake Google Play on
// the host, kept only in that file. Since M7.6 (ADR-067) notifications are
// checked as Pub/Sub signed push: the push account, audience and the fake
// Google's key list are added once, and the old URL secret is dropped.
//
// The production key is made by tool/entitlement_production_key.dart
// (M7.6), which keeps its private part outside the repo.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/dart.dart';

const _envPath = 'supabase/functions/.env';
const _jwkName = 'CENTSY_ENTITLEMENT_SIGNING_JWK';
const _kidName = 'CENTSY_ENTITLEMENT_KEY_ID';
const _kid = 'dev';
const _playPackage = 'CENTSY_PLAY_PACKAGE';
const _pushAccount = 'CENTSY_PLAY_PUSH_ACCOUNT';

/// The push identity the fake Google signs as; test/cloud/fake_google_play.dart
/// has the same values.
const localPushAccount = 'rtdn-push@centsy-local.iam.gserviceaccount.com';
const localPushAudience = 'centsy-local-rtdn';

/// Where the live tests run their fake Google Play.
const fakePlayPort = 54390;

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

  // Play Billing (M6.3, ADR-057): the local billing functions talk to the
  // fake Google Play the live tests run on the host, with a throwaway
  // service account key. The real ones are set on the hosted project.
  if (value(_playPackage) == null) {
    final pem = Process.runSync('openssl', [
      'genpkey',
      '-algorithm',
      'RSA',
      '-pkeyopt',
      'rsa_keygen_bits:2048',
    ]);
    if (pem.exitCode != 0) {
      stderr.writeln(
        'openssl is needed for the local Play key (Git Bash has it).',
      );
      exit(1);
    }
    final account = jsonEncode({
      'type': 'service_account',
      'client_email': 'centsy-dev@local.test',
      'private_key': pem.stdout as String,
    });
    final current = file.readAsLinesSync().where((l) => l.isNotEmpty);
    file.writeAsStringSync(
      [
        ...current,
        '$_playPackage=com.frnz.centsy',
        'CENTSY_PLAY_SERVICE_ACCOUNT=$account',
        'CENTSY_PLAY_API_URL=http://host.docker.internal:$fakePlayPort',
        'CENTSY_GOOGLE_TOKEN_URL=http://host.docker.internal:$fakePlayPort/token',
        '',
      ].join('\n'),
    );
    stdout.writeln(
      'Wrote local Play settings to $_envPath (a fake Google Play on port '
      '$fakePlayPort). Restart Supabase so the functions use them.',
    );
  }

  // Signed push (M7.6): added to a file written before it, too.
  final current = file.readAsLinesSync();
  if (!current.any((l) => l.startsWith('$_pushAccount='))) {
    file.writeAsStringSync(
      [
        ...current.where(
          (l) => l.isNotEmpty && !l.startsWith('CENTSY_PLAY_RTDN_SECRET='),
        ),
        '$_pushAccount=$localPushAccount',
        'CENTSY_PLAY_PUSH_AUDIENCE=$localPushAudience',
        'CENTSY_GOOGLE_CERTS_URL='
            'http://host.docker.internal:$fakePlayPort/oauth2/v3/certs',
        '',
      ].join('\n'),
    );
    stdout.writeln(
      'Wrote the local signed-push settings to $_envPath. Restart Supabase '
      'so the functions use them.',
    );
  }

  final x = (jsonDecode(jwk) as Map<String, Object?>)['x']! as String;
  stdout
    ..writeln('Public key (safe to share):')
    ..writeln('  --dart-define=CENTSY_ENTITLEMENT_KEYS=$kid:$x')
    ..writeln('Live tests: CENTSY_ENTITLEMENT_KEYS=$kid:$x');
}

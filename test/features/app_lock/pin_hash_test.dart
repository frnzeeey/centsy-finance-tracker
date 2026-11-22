import 'dart:convert';
import 'dart:math';

import 'package:centsy_finance_tracker/features/app_lock/application/pin_hash.dart';
import 'package:flutter_test/flutter_test.dart';

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('pbkdf2 (HMAC-SHA256)', () {
    // RFC 7914 §11 vectors for PBKDF2-HMAC-SHA256.
    test('matches the published test vectors', () {
      expect(
        _hex(pbkdf2(utf8.encode('passwd'), utf8.encode('salt'), 1, 64)),
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
        '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
      );
      expect(
        _hex(pbkdf2(utf8.encode('Password'), utf8.encode('NaCl'), 80000, 64)),
        '4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56'
        'a1d425a1225833549adb841b51c9b3176a272bdebba1d078478f62b397f33c8d',
      );
    });
  });

  group('PinHash', () {
    test('accepts 4 to 8 digits only', () {
      expect(PinHash.isValid('1234'), isTrue);
      expect(PinHash.isValid('12345678'), isTrue);
      expect(PinHash.isValid('123'), isFalse);
      expect(PinHash.isValid('123456789'), isFalse);
      expect(PinHash.isValid('12a4'), isFalse);
      expect(PinHash.isValid('１２３４'), isFalse); // full-width digits
      expect(() => PinHash.create('12'), throwsArgumentError);
    });

    test('verifies the PIN it was made from and nothing else', () async {
      final record = await PinHash.create('482913', iterations: 10);
      expect(await PinHash.verify('482913', record), isTrue);
      expect(await PinHash.verify('482914', record), isFalse);
      expect(await PinHash.verify('48291', record), isFalse);
    });

    test('never contains the PIN, and salts every record', () async {
      final a = await PinHash.create('48291300', iterations: 10);
      final b = await PinHash.create('48291300', iterations: 10);
      expect(a, isNot(contains('48291300')));
      expect(a, isNot(b));
      expect(a, startsWith(r'pbkdf2-sha256$10$'));
    });

    test(
      'the default cost runs off the UI isolate and still verifies',
      () async {
        final record = await PinHash.create('2580', random: Random(1));
        expect(record, startsWith(r'pbkdf2-sha256$120000$'));
        expect(await PinHash.verify('2580', record), isTrue);
      },
    );

    test('a damaged record matches nothing', () async {
      for (final bad in [
        '',
        'plain',
        r'md5$1$abc$def',
        r'pbkdf2-sha256$x$AAAA$AAAA',
        r'pbkdf2-sha256$0$AAAA$AAAA',
        r'pbkdf2-sha256$1$***$AAAA',
      ]) {
        expect(await PinHash.verify('1234', bad), isFalse, reason: bad);
      }
    });
  });
}

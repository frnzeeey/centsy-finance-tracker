@Tags(['cloud'])
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'cloud_support.dart';

/// The sync functions (M5.2, ADR-044) through the real API, with real
/// sign-in tokens: the calling contract the sync client (M5.3) relies on.
/// The rules themselves are tested in the database:
/// `supabase/tests/sync_server_test.sql` (`npx supabase test db`).
///
/// Run as `test/cloud/auth_live_test.dart` says.
void main() {
  final cloud = Cloud.fromEnvironment();

  setUpAll(Cloud.useRealNetwork);

  const device = '00000000-0000-4000-8000-0000000000d1';
  var serial = 0;
  String uuid() =>
      '01900000-0000-7000-8000-'
      '${(DateTime.now().microsecondsSinceEpoch % 1000000000).toString().padLeft(9, '0')}'
      '${(serial++ % 1000).toString().padLeft(3, '0')}';

  Map<String, Object?> transaction(String id, int amount) => {
    'id': id,
    'type': 'expense',
    'entries': [
      {'account_id': uuid(), 'amount_minor': -amount, 'currency_code': 'PHP'},
      {'category_id': uuid(), 'amount_minor': amount, 'currency_code': 'PHP'},
    ],
  };

  Map<String, Object?> change(String id, int? base, int amount) => {
    'change_id': uuid(),
    'entity': 'transaction',
    'id': id,
    'op': 'upsert',
    'base_server_version': base,
    'payload': transaction(id, amount),
    'hlc': '${DateTime.now().millisecondsSinceEpoch}:0:d1',
  };

  Object? decode(http.Response r) => jsonDecode(r.body);

  test('push, pull, conflicts and isolation through the API', () async {
    final ana = await cloud.signIn(Cloud.newEmail('m52-ana'));
    final ben = await cloud.signIn(Cloud.newEmail('m52-ben'));
    final anaToken = await ana.accessToken();
    final benToken = await ben.accessToken();

    final id = uuid();
    final create = change(id, null, 15000);
    final pushed = await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': [create],
    }, token: anaToken);
    expect(pushed.statusCode, 200, reason: pushed.body);
    expect(decode(pushed), {
      'results': [
        {
          'change_id': create['change_id'],
          'status': 'applied',
          'server_version': 1,
        },
      ],
    });

    // Retrying the same push is safe.
    final again = await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': [create],
    }, token: anaToken);
    expect(
      ((decode(again)! as Map)['results'] as List).single,
      containsPair('status', 'duplicate'),
    );

    final pulled = await cloud.rpc('sync_pull', {
      'since': 0,
      'page_size': 100,
    }, token: anaToken);
    expect(pulled.statusCode, 200, reason: pulled.body);
    final page = decode(pulled)! as Map<String, Object?>;
    expect(page['next_cursor'], 1);
    expect(page['has_more'], false);
    expect(page['resync_required'], false);
    final changes = page['changes']! as List<Object?>;
    expect(changes, hasLength(1));
    expect(changes.single, containsPair('payload', create['payload']));
    expect(changes.single, containsPair('op', 'upsert'));

    // An edit from an older version comes back as a conflict.
    await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': [change(id, 1, 20000)],
    }, token: anaToken);
    final stale = await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': [change(id, 1, 30000)],
    }, token: anaToken);
    final result =
        ((decode(stale)! as Map)['results'] as List).single
            as Map<String, Object?>;
    expect(result['status'], 'conflict');
    expect(result['server_version'], 2);
    expect(
      (((result['server_payload']! as Map)['entries'] as List).last
          as Map)['amount_minor'],
      20000,
    );

    // Another user sees nothing of it.
    final other = await cloud.rpc('sync_pull', {'since': 0}, token: benToken);
    expect((decode(other)! as Map)['changes'], isEmpty);
  }, skip: cloud.skip);

  test('signed out, the functions and tables are closed', () async {
    final push = await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': <Object?>[],
    });
    expect(push.statusCode, anyOf(401, 403), reason: push.body);
    final pull = await cloud.rpc('sync_pull', {'since': 0});
    expect(pull.statusCode, anyOf(401, 403), reason: pull.body);

    // The tables are in a schema the API does not serve, even signed in.
    final ana = await cloud.signIn(Cloud.newEmail('m52-tables'));
    final table = await http.get(
      Uri.parse('${cloud.config!.url}/rest/v1/records?select=*'),
      headers: {
        'apikey': cloud.config!.anonKey,
        'Authorization': 'Bearer ${await ana.accessToken()}',
        'Accept-Profile': 'centsy_sync',
      },
    );
    expect(table.statusCode, isNot(200), reason: table.body);
  }, skip: cloud.skip);

  test('pushes at the same time get distinct versions in order', () async {
    final ana = await cloud.signIn(Cloud.newEmail('m52-race'));
    final token = await ana.accessToken();
    final responses = await Future.wait([
      for (var i = 0; i < 8; i++)
        cloud.rpc('sync_push', {
          'device_id': device,
          'schema_version': 9,
          'changes': [for (var j = 0; j < 5; j++) change(uuid(), null, 100)],
        }, token: token),
    ]);
    final versions = <int>[];
    for (final r in responses) {
      expect(r.statusCode, 200, reason: r.body);
      final batch = [
        for (final x in (decode(r)! as Map)['results'] as List)
          (x as Map)['server_version'] as int,
      ];
      // Each push's versions are consecutive: pushes do not interleave.
      expect(batch, [for (var k = 0; k < 5; k++) batch.first + k]);
      versions.addAll(batch);
    }
    versions.sort();
    expect(versions, [for (var v = 1; v <= 40; v++) v]);

    final page =
        decode(
              await cloud.rpc('sync_pull', {
                'since': 0,
                'page_size': 1000,
              }, token: token),
            )!
            as Map;
    expect((page['changes'] as List).length, 40);
    expect(page['next_cursor'], 40);
  }, skip: cloud.skip);
}

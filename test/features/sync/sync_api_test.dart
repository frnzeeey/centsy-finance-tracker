import 'dart:convert';
import 'dart:io';

import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The HTTP side of the sync client: what it sends, and how each kind of
/// failure is reported (live: test/cloud/sync_live_test.dart).
void main() {
  final config = BackendConfig.parse(
    url: 'http://127.0.0.1:54321',
    anonKey: 'anon-key',
    allowLocalHttp: true,
  )!;

  SupabaseSyncApi api(
    Future<http.Response> Function(http.Request) handler, {
    Future<String> Function()? token,
  }) => SupabaseSyncApi(
    config,
    token ?? () async => 'user-token',
    client: MockClient(handler),
  );

  Matcher fails(SyncProblem p) =>
      throwsA(isA<SyncFailure>().having((f) => f.problem, 'problem', p));

  test('push: the RPC with the user token, answers parsed', () async {
    late http.Request sent;
    final results =
        await api((r) async {
          sent = r;
          return http.Response(
            jsonEncode({
              'results': [
                {'change_id': 'c1', 'status': 'applied', 'server_version': 4},
                {
                  'change_id': 'c2',
                  'status': 'duplicate',
                  'first_status': 'conflict',
                  'server_version': 3,
                  'server_deleted': false,
                },
                {
                  'change_id': 'c3',
                  'status': 'rejected',
                  'reason': 'unbalanced',
                },
              ],
            }),
            200,
          );
        }).push(
          deviceId: 'd',
          schemaVersion: 10,
          changes: [
            {'x': 1},
          ],
        );
    expect(sent.url.toString(), 'http://127.0.0.1:54321/rest/v1/rpc/sync_push');
    expect(sent.headers['Authorization'], 'Bearer user-token');
    expect(sent.headers['apikey'], 'anon-key');
    expect(jsonDecode(sent.body), {
      'device_id': 'd',
      'schema_version': 10,
      'changes': [
        {'x': 1},
      ],
    });
    expect(
      [for (final r in results) r.outcome],
      ['applied', 'conflict', 'rejected'],
    );
    expect(results.first.serverVersion, 4);
    expect(results.last.reason, 'unbalanced');
  });

  test('pull: a page parsed', () async {
    final page = await api((r) async {
      expect(jsonDecode(r.body), {'since': 7, 'page_size': 2});
      return http.Response(
        jsonEncode({
          'changes': [
            {
              'entity': 'account',
              'id': 'a',
              'op': 'upsert',
              'server_version': 8,
              'payload': {'id': 'a'},
              'hlc': 'h',
            },
            {
              'entity': 'account',
              'id': 'b',
              'op': 'delete',
              'server_version': 9,
              'payload': null,
              'hlc': 'h',
            },
          ],
          'next_cursor': 9,
          'has_more': true,
          'resync_required': false,
        }),
        200,
      );
    }).pull(since: 7, pageSize: 2);
    expect(page.nextCursor, 9);
    expect(page.hasMore, isTrue);
    expect([for (final r in page.records) r.deleted], [false, true]);
    expect(page.records.first.payload, {'id': 'a'});
  });

  test('failures are reported by kind', () async {
    await expectLater(
      api((_) async => http.Response('{}', 401)).pull(since: 0),
      fails(SyncProblem.signedOut),
    );
    await expectLater(
      api(
        (_) async => http.Response('{"code":"54000"}', 400),
      ).push(deviceId: 'd', schemaVersion: 10, changes: const []),
      fails(SyncProblem.server),
    );
    await expectLater(
      api((_) async => http.Response('not json', 200)).pull(since: 0),
      fails(SyncProblem.server),
    );
    await expectLater(
      api((_) async => http.Response('{"changes": 1}', 200)).pull(since: 0),
      fails(SyncProblem.server),
    );
    await expectLater(
      api(
        (_) async => http.Response('{"results": 1}', 200),
      ).push(deviceId: 'd', schemaVersion: 10, changes: const []),
      fails(SyncProblem.server),
    );
    await expectLater(
      api((_) async => throw const SocketException('down')).pull(since: 0),
      fails(SyncProblem.offline),
    );
    await expectLater(
      api((_) async => throw http.ClientException('reset')).pull(since: 0),
      fails(SyncProblem.offline),
    );
    await expectLater(
      api(
        (_) async => http.Response('{}', 200),
        token: () async => throw StateError('signed out'),
      ).pull(since: 0),
      fails(SyncProblem.signedOut),
    );
  });

  test('the server refusing the plan is notIncluded (M6.2)', () async {
    const refused =
        '{"code":"P0001","message":"not_entitled",'
        '"hint":"Sync and cloud backup need Centsy Pro."}';
    for (final call in <Future<Object?> Function(SupabaseSyncApi)>[
      (a) => a.pull(since: 0),
      (a) => a.push(deviceId: 'd', schemaVersion: 10, changes: const []),
      (a) => a.digest(),
    ]) {
      await expectLater(
        call(api((_) async => http.Response(refused, 400))),
        fails(SyncProblem.notIncluded),
      );
    }
    // Another database error with the same code is still a server problem.
    await expectLater(
      api(
        (_) async => http.Response('{"code":"P0001","message":"boom"}', 400),
      ).pull(since: 0),
      fails(SyncProblem.server),
    );
  });

  test('a server that does not answer in time is offline', () async {
    final slow = SupabaseSyncApi(
      config,
      () async => 't',
      client: MockClient((_) async {
        await Future<void>.delayed(const Duration(seconds: 1));
        return http.Response('{}', 200);
      }),
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(slow.pull(since: 0), fails(SyncProblem.offline));
    slow.close();
  });

  test('failures say what kind, never more', () {
    expect(
      const SyncFailure(SyncProblem.server, 'HTTP 500').toString(),
      'SyncFailure(server: HTTP 500)',
    );
    expect(
      const SyncFailure(SyncProblem.offline).toString(),
      'SyncFailure(offline)',
    );
  });
}

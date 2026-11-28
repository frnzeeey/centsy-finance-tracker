import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../auth/data/backend_config.dart';
import 'sync_digest.dart';

/// Why a sync did not complete.
enum SyncProblem {
  /// No connection to the server (or it did not answer in time).
  offline,

  /// Not signed in, or the sign-in is no longer valid.
  signedOut,

  /// Signed in to another account than the one this data syncs with.
  otherAccount,

  /// The account already holds data from another device's profile.
  /// Joining it needs the merge choices of M5.5.
  cloudHasOtherData,

  /// This device must download everything again (it missed deletions the
  /// server no longer keeps, or the server was reset). Since M5.8b a sync
  /// does that by itself (the full resync, ADR-054); one that could not
  /// finish it leaves it for the next.
  resyncRequired,

  /// The plan does not include sync (EntitlementService, Feature.cloudSync).
  /// Refused on the device before anything is sent, or by the server
  /// (M6.2) when the account has no cloud entitlement; the data here stays
  /// fully usable.
  notIncluded,

  /// The server failed or answered something unexpected.
  server,
}

final class SyncFailure implements Exception {
  const SyncFailure(this.problem, [this.detail]);
  final SyncProblem problem;

  /// For logs and tests only; never shown and never holds financial data.
  final String? detail;

  @override
  String toString() =>
      'SyncFailure(${problem.name}${detail == null ? '' : ': $detail'})';
}

/// The server's answer to one pushed change (CLOUD_SYNC_ARCHITECTURE §3).
final class PushResult {
  const PushResult({
    required this.changeId,
    required this.status,
    this.serverVersion,
    this.reason,
    this.firstStatus,
    this.serverDeleted,
    this.serverHlc,
    this.serverPayload,
  });

  factory PushResult.fromJson(Map<String, Object?> json) => PushResult(
    changeId: json['change_id'] as String? ?? '',
    status: json['status'] as String? ?? '',
    serverVersion: (json['server_version'] as num?)?.toInt(),
    reason: json['reason'] as String?,
    firstStatus: json['first_status'] as String?,
    serverDeleted: json['server_deleted'] as bool?,
    serverHlc: json['server_hlc'] as String?,
    serverPayload: json['server_payload'] as Map<String, Object?>?,
  );

  final String changeId;

  /// `applied`, `duplicate`, `conflict` or `rejected`.
  final String status;
  final int? serverVersion;
  final String? reason;

  /// For a duplicate: the status of the first answer.
  final String? firstStatus;
  final bool? serverDeleted;

  /// For a conflict: the hybrid logical clock stamp of the server's copy.
  final String? serverHlc;
  final Map<String, Object?>? serverPayload;

  /// The outcome, looking through a duplicate to its first answer.
  String get outcome => status == 'duplicate' ? firstStatus ?? '' : status;
}

/// One record from a pull: its latest state on the server.
final class RemoteRecord {
  const RemoteRecord({
    required this.entity,
    required this.id,
    required this.serverVersion,
    required this.deleted,
    required this.hlc,
    this.payload,
  });

  factory RemoteRecord.fromJson(Map<String, Object?> json) => RemoteRecord(
    entity: json['entity']! as String,
    id: json['id']! as String,
    serverVersion: (json['server_version']! as num).toInt(),
    deleted: json['op'] == 'delete',
    hlc: json['hlc'] as String? ?? '',
    payload: json['payload'] as Map<String, Object?>?,
  );

  final String entity;
  final String id;
  final int serverVersion;
  final bool deleted;
  final String hlc;

  /// Null for a deletion.
  final Map<String, Object?>? payload;
}

final class PullPage {
  const PullPage({
    required this.records,
    required this.nextCursor,
    required this.hasMore,
    required this.resyncRequired,
    this.prunedThrough = 0,
  });

  factory PullPage.fromJson(Map<String, Object?> json) => PullPage(
    records: [
      for (final c in json['changes']! as List<Object?>)
        RemoteRecord.fromJson(c! as Map<String, Object?>),
    ],
    nextCursor: (json['next_cursor']! as num).toInt(),
    hasMore: json['has_more']! as bool,
    resyncRequired: json['resync_required']! as bool,
    prunedThrough: (json['pruned_through'] as num?)?.toInt() ?? 0,
  );

  final List<RemoteRecord> records;
  final int nextCursor;
  final bool hasMore;
  final bool resyncRequired;

  /// The newest server version among the tombstones the server has
  /// dropped (M5.8b): a record this device synced at or below it that the
  /// server no longer holds was deleted elsewhere. 0 from a server that
  /// does not say, so nothing is taken as deleted.
  final int prunedThrough;
}

/// The sync server's two calls (ADR-044). Throws [SyncFailure].
abstract interface class SyncApi {
  /// At most 200 [changes], in the shape `nextChanges` builds.
  Future<List<PushResult>> push({
    required String deviceId,
    required int schemaVersion,
    required List<Map<String, Object?>> changes,
  });

  Future<PullPage> pull({required int since, int pageSize = 500});

  /// The integrity digest of what the server holds (CLOUD_SYNC §8,
  /// ADR-054), leaving out the records in [exclude] (entity, id): at most
  /// [maxExcluded] of them.
  Future<SyncDigest> digest({List<(String, String)> exclude = const []});

  static const maxExcluded = 1000;
}

/// [SyncApi] through Supabase's RPC endpoint with the user's access token
/// ([token]; it throws when signed out: a [SyncFailure] it throws is kept,
/// anything else means signed out). Never sends the service key.
final class SupabaseSyncApi implements SyncApi {
  SupabaseSyncApi(
    this._config,
    this._token, {
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client();

  final BackendConfig _config;
  final Future<String> Function() _token;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<List<PushResult>> push({
    required String deviceId,
    required int schemaVersion,
    required List<Map<String, Object?>> changes,
  }) async {
    final body = await _rpc('sync_push', {
      'device_id': deviceId,
      'schema_version': schemaVersion,
      'changes': changes,
    });
    try {
      return [
        for (final r in body['results']! as List<Object?>)
          PushResult.fromJson(r! as Map<String, Object?>),
      ];
    } on Object catch (e) {
      throw SyncFailure(SyncProblem.server, 'push answer: $e');
    }
  }

  @override
  Future<PullPage> pull({required int since, int pageSize = 500}) async {
    final body = await _rpc('sync_pull', {
      'since': since,
      'page_size': pageSize,
    });
    try {
      return PullPage.fromJson(body);
    } on Object catch (e) {
      throw SyncFailure(SyncProblem.server, 'pull answer: $e');
    }
  }

  @override
  Future<SyncDigest> digest({List<(String, String)> exclude = const []}) async {
    final body = await _rpc('sync_digest', {
      'exclude': [
        for (final (entity, id) in exclude) {'entity': entity, 'id': id},
      ],
    });
    try {
      return SyncDigest.fromJson(body);
    } on Object catch (e) {
      throw SyncFailure(SyncProblem.server, 'digest answer: $e');
    }
  }

  Future<Map<String, Object?>> _rpc(
    String name,
    Map<String, Object?> args,
  ) async {
    final String token;
    try {
      token = await _token();
    } on SyncFailure {
      rethrow;
    } on Object catch (e) {
      throw SyncFailure(SyncProblem.signedOut, '$e');
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('${_config.url}/rest/v1/rpc/$name'),
            headers: {
              'apikey': _config.anonKey,
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(args),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const SyncFailure(SyncProblem.offline, 'timed out');
    } on SocketException catch (e) {
      throw SyncFailure(SyncProblem.offline, e.message);
    } on http.ClientException catch (e) {
      throw SyncFailure(SyncProblem.offline, e.message);
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw SyncFailure(SyncProblem.signedOut, 'HTTP ${response.statusCode}');
    }
    if (response.statusCode != 200) {
      // The server's gate on the plan (M6.2, ADR-056): the account has
      // no cloud entitlement, whatever this device believes.
      if (_errorMessage(response.body) == 'not_entitled') {
        throw const SyncFailure(SyncProblem.notIncluded, 'server');
      }
      // The body holds the database error (code and message): no data.
      throw SyncFailure(
        SyncProblem.server,
        'HTTP ${response.statusCode} ${_errorCode(response.body)}',
      );
    }
    try {
      return jsonDecode(response.body) as Map<String, Object?>;
    } on Object {
      throw const SyncFailure(SyncProblem.server, 'not JSON');
    }
  }

  static String? _errorMessage(String body) {
    try {
      return (jsonDecode(body) as Map<String, Object?>)['message'] as String?;
    } on Object {
      return null;
    }
  }

  static String _errorCode(String body) {
    try {
      return '${(jsonDecode(body) as Map<String, Object?>)['code']}';
    } on Object {
      return '';
    }
  }

  void close() => _client.close();
}

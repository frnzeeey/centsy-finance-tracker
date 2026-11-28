import 'dart:convert';

import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';

/// The sync server's rules (ADR-044, supabase/migrations/…_sync_server.sql)
/// in memory, for client tests: per-user versions, conflicts against the
/// base version, duplicate answers by change id, tombstones, and L1 for
/// transactions. Everything crosses as JSON, as over the wire. The real
/// server is tested by supabase/tests/sync_server_test.sql and
/// test/cloud/sync_live_test.dart.
final class FakeSyncServer {
  final _users = <String, _UserData>{};

  /// The next push is applied but its answer is lost (as a dropped
  /// connection): the call throws offline.
  bool loseNextAnswer = false;

  /// Every call fails offline.
  bool offline = false;

  /// Pulls answer `resync_required`.
  bool resync = false;

  /// The push call with this number (counting [pushCalls] from 1) is
  /// applied but its answer is lost: the app was killed, or the connection
  /// dropped, while the server worked.
  int? loseAnswerOfPush;

  /// The push call with this number never reaches the server (the app was
  /// killed while sending it): it throws offline, nothing applied.
  int? dropPush;

  /// The pull call with this number (counting [pullCalls] from 1) fails
  /// offline, as a connection cut between pages.
  int? dropPull;

  var pushCalls = 0;
  var pullCalls = 0;

  SyncApi api(String userId) => _FakeApi(this, userId);

  _UserData _user(String id) => _users.putIfAbsent(id, _UserData.new);

  /// The server's copy of a record (null if it has none).
  Map<String, Object?>? record(String userId, String entity, String id) =>
      _user(userId).records['$entity:$id'];

  int lastVersion(String userId) => _user(userId).lastVersion;

  /// Whether the server holds anything for [userId].
  bool hasUser(String userId) => _users.containsKey(userId);

  /// Deletes everything held for [userId] (its account was deleted).
  void deleteUser(String userId) => _users.remove(userId);

  /// The daily housekeeping (`centsy_sync.prune()`) after [userId]'s
  /// tombstones up to server version [through] passed retention: they are
  /// dropped, and a pull from behind the newest one dropped answers
  /// `resync_required`.
  void pruneTombstones(String userId, {required int through}) {
    final user = _user(userId);
    final pruned = [
      for (final r in user.records.entries)
        if (r.value['op'] == 'delete' &&
            (r.value['server_version']! as int) <= through)
          r.key,
    ];
    for (final key in pruned) {
      final version = user.records.remove(key)!['server_version']! as int;
      if (version > user.prunedThrough) user.prunedThrough = version;
    }
  }

  /// The housekeeping after 30 days: remembered answers are forgotten, so
  /// a change sent again is judged afresh.
  void forgetAnswers(String userId) => _user(userId).processed.clear();

  /// Every change id [userId]'s pushes carried, in order, repeats included.
  List<String> changeIds(String userId) => _user(userId).received;

  List<PushResult> _push(String userId, List<Map<String, Object?>> changes) {
    if (offline) throw const SyncFailure(SyncProblem.offline, 'fake');
    pushCalls++;
    if (pushCalls == dropPush) {
      throw const SyncFailure(SyncProblem.offline, 'never arrived');
    }
    if (changes.length > 200) throw const SyncFailure(SyncProblem.server);
    final wire = jsonDecode(jsonEncode(changes)) as List<Object?>;
    final user = _user(userId);
    final results = <Map<String, Object?>>[];
    for (final c in wire.cast<Map<String, Object?>>()) {
      user.received.add(c['change_id']! as String);
      results.add(_apply(user, c));
    }
    if (pushCalls == loseAnswerOfPush) {
      throw const SyncFailure(SyncProblem.offline, 'answer lost');
    }
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw const SyncFailure(SyncProblem.offline, 'answer lost');
    }
    return [
      for (final r in jsonDecode(jsonEncode(results)) as List<Object?>)
        PushResult.fromJson(r! as Map<String, Object?>),
    ];
  }

  static const _entities = {
    'profile', 'account', 'category', 'transaction', 'debt', 'budget', //
    'savings_goal', 'goal_allocation', 'recurring_template', 'reconciliation',
    'exchange_rate', 'attachment', 'settings', 'device',
  };

  Map<String, Object?> _apply(_UserData user, Map<String, Object?> c) {
    final changeId = c['change_id']! as String;
    final prior = user.processed[changeId];
    if (prior != null) {
      return {...prior, 'status': 'duplicate', 'first_status': prior['status']};
    }
    final entity = c['entity'] as String?;
    final op = c['op'] as String?;
    final payload = c['payload'] as Map<String, Object?>?;
    String? problem;
    if (!_entities.contains(entity)) {
      problem = 'entity_unknown';
    } else if (op != 'upsert' && op != 'delete') {
      problem = 'op_invalid';
    } else if (op == 'upsert' && payload == null) {
      problem = 'payload_invalid';
    } else if (op == 'upsert' && payload!['id'] != c['id']) {
      problem = 'payload_id_mismatch';
    } else if (op == 'upsert' && entity == 'transaction') {
      problem = _transactionProblem(payload!);
    }
    Map<String, Object?> result;
    if (problem != null) {
      result = {'change_id': changeId, 'status': 'rejected', 'reason': problem};
    } else {
      final key = '$entity:${c['id']}';
      final existing = user.records[key];
      final base = c['base_server_version'] as int?;
      if ((existing != null && base != existing['server_version']) ||
          (existing == null && base != null)) {
        result = {
          'change_id': changeId,
          'status': 'conflict',
          'server_version': existing?['server_version'],
          'server_deleted': existing?['op'] == 'delete',
          'server_hlc': existing?['hlc'],
        };
        user.processed[changeId] = result;
        return {...result, 'server_payload': existing?['payload']};
      }
      final version = ++user.lastVersion;
      user.records[key] = {
        'entity': entity,
        'id': c['id'],
        'op': op,
        'server_version': version,
        'payload': op == 'upsert' ? payload : null,
        'schema_version': 10,
        'hlc': c['hlc'],
      };
      result = {
        'change_id': changeId,
        'status': 'applied',
        'server_version': version,
      };
    }
    user.processed[changeId] = result;
    return result;
  }

  static String? _transactionProblem(Map<String, Object?> payload) {
    final entries = payload['entries'];
    if (entries is! List) return 'entries_missing';
    final sums = <String, int>{};
    for (final e in entries.cast<Map<String, Object?>>()) {
      final amount = e['amount_minor'];
      final code = e['currency_code'];
      if (amount is! int || amount == 0 || code is! String) {
        return 'entry_invalid';
      }
      sums[code] = (sums[code] ?? 0) + amount;
    }
    if (entries.length < 2) return 'entries_too_few';
    if (sums.values.any((s) => s != 0)) return 'unbalanced';
    return null;
  }

  PullPage _pull(String userId, int since, int pageSize) {
    if (offline) throw const SyncFailure(SyncProblem.offline, 'fake');
    if (pullCalls == dropPull) {
      throw const SyncFailure(SyncProblem.offline, 'cut between pages');
    }
    final user = _user(userId);
    if (resync ||
        since > user.lastVersion ||
        (since > 0 && since < user.prunedThrough)) {
      return PullPage(
        records: const [],
        nextCursor: since,
        hasMore: false,
        resyncRequired: true,
      );
    }
    final newer =
        user.records.values
            .where((r) => (r['server_version']! as int) > since)
            .toList()
          ..sort(
            (a, b) => (a['server_version']! as int).compareTo(
              b['server_version']! as int,
            ),
          );
    final page = newer.take(pageSize).toList();
    final wire = jsonDecode(jsonEncode(page)) as List<Object?>;
    return PullPage(
      records: [
        for (final r in wire) RemoteRecord.fromJson(r! as Map<String, Object?>),
      ],
      nextCursor: page.isEmpty ? since : page.last['server_version']! as int,
      hasMore: newer.length > page.length,
      resyncRequired: false,
    );
  }
}

final class _UserData {
  var lastVersion = 0;
  var prunedThrough = 0;
  final received = <String>[];
  final records = <String, Map<String, Object?>>{};
  final processed = <String, Map<String, Object?>>{};
}

final class _FakeApi implements SyncApi {
  _FakeApi(this._server, this._user);

  final FakeSyncServer _server;
  final String _user;

  @override
  Future<List<PushResult>> push({
    required String deviceId,
    required int schemaVersion,
    required List<Map<String, Object?>> changes,
  }) async => _server._push(_user, changes);

  @override
  Future<PullPage> pull({required int since, int pageSize = 500}) async {
    _server.pullCalls++;
    return _server._pull(_user, since, pageSize);
  }
}

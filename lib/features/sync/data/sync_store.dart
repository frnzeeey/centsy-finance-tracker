import 'dart:convert';
import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';
import 'sync_api.dart';

/// What syncs, in the order pulled records are written: everything a
/// record can point at comes before it (CLOUD_SYNC_ARCHITECTURE §2,
/// ADR-045). [wire] is the server's name.
enum SyncEntity {
  profile('profile', 'profiles'),
  settings('settings', null),
  account('account', 'accounts'),
  category('category', 'categories'),
  debt('debt', 'debts'),
  exchangeRate('exchange_rate', 'exchange_rates'),
  budget('budget', 'budgets'),
  savingsGoal('savings_goal', 'savings_goals'),
  goalAllocation('goal_allocation', 'goal_allocations'),
  recurringTemplate('recurring_template', 'recurring_templates'),
  reconciliation('reconciliation', 'reconciliations'),
  transaction('transaction', 'transactions');

  const SyncEntity(this.wire, this.table);

  final String wire;

  /// The local table; null for settings (profile-scope app_settings rows).
  final String? table;

  static SyncEntity? byWire(String wire) {
    for (final e in values) {
      if (e.wire == wire) return e;
    }
    return null;
  }
}

/// Counts for the sync status (M5.3b shows them).
final class SyncCounts {
  const SyncCounts({
    required this.pending,
    required this.openIssues,
    required this.resyncRequired,
    this.lastSuccessAt,
  });

  /// Records changed here and not yet confirmed (held conflicts included).
  final int pending;

  /// Conflicts, rejections and records that could not be written here.
  final int openIssues;
  final bool resyncRequired;
  final int? lastSuccessAt;
}

/// What writing a pull did.
final class ApplyReport {
  const ApplyReport({
    required this.applied,
    required this.skipped,
    required this.failed,
  });

  final int applied;

  /// Already here, changed here too (kept for the next push or review),
  /// or of a kind this version does not sync.
  final int skipped;

  /// Could not be written here; kept in sync_conflicts (apply_failed).
  final int failed;
}

/// What the server's answers to a push did.
final class PushReport {
  const PushReport({
    this.applied = 0,
    this.conflicts = 0,
    this.rejected = 0,
    this.unanswered = 0,
  });

  final int applied;
  final int conflicts;
  final int rejected;

  /// Sent but not in the answer: resent as is next time.
  final int unanswered;

  PushReport operator +(PushReport o) => PushReport(
    applied: applied + o.applied,
    conflicts: conflicts + o.conflicts,
    rejected: rejected + o.rejected,
    unanswered: unanswered + o.unanswered,
  );
}

/// The local side of sync (CLOUD_SYNC_ARCHITECTURE, ADR-045): turning it
/// on for a profile, building changes from the outbox the capture triggers
/// fill, recording the server's answers, and writing pulled records.
///
/// Every write of what the server sent runs in one SQLite transaction that
/// holds `applying_remote` in sync_state, so the capture triggers skip it.
class SyncStore {
  SyncStore(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  /// Never sent: the local edit counter, and the server version itself.
  static const _localColumns = {'version', 'server_version'};

  /// The profile's link to the account is per device.
  static const _profileLocalColumns = {'remote_user_id', 'cloud_enabled'};

  /// A posting's parent and its copies of the parent's date and state
  /// (ADR-020) come from the transaction.
  static const _entryParentColumns = {
    'transaction_id',
    'occurred_on',
    'is_live',
  };

  static const _budgetLineLocalColumns = {
    'version',
    'server_version',
    'budget_id',
  };

  final _columns = <String, Set<String>>{};

  // ---------------------------------------------------------------- state

  Future<String?> _state(String key) async =>
      (await _db
              .customSelect(
                'SELECT value FROM sync_state WHERE "key" = ?',
                variables: [Variable(key)],
              )
              .getSingleOrNull())
          ?.read<String>('value');

  Future<void> _setState(String key, String? value) => value == null
      ? _db.customStatement('DELETE FROM sync_state WHERE "key" = ?', [key])
      : _db.customStatement(
          'INSERT INTO sync_state ("key", value) VALUES (?, ?) '
          'ON CONFLICT ("key") DO UPDATE SET value = excluded.value',
          [key, value],
        );

  /// This install's id for the server, made once.
  Future<String> deviceId() => _db.transaction(() async {
    final existing = await _state('device_id');
    if (existing != null) return existing;
    final id = _ids.newId();
    await _setState('device_id', id);
    return id;
  });

  /// The account this database syncs with, or null.
  Future<String?> linkedUser() => _state('user_id');

  /// The last server version pulled.
  Future<int> pullCursor() async =>
      int.parse(await _state('pull_cursor') ?? '0');

  Future<bool> resyncRequired() async =>
      await _state('resync_required') != null;

  Future<void> markResyncRequired() => _setState('resync_required', '1');

  Future<void> markSuccess() =>
      _setState('last_success_at', '${_clock.nowMillis()}');

  /// The profile sync is on for, or null.
  Future<String?> syncedProfileId() async =>
      (await _db
              .customSelect(
                'SELECT id FROM profiles WHERE cloud_enabled = 1 '
                'AND deleted_at IS NULL ORDER BY created_at LIMIT 1',
              )
              .getSingleOrNull())
          ?.read<String>('id');

  Future<SyncCounts> counts() async {
    final row = await _db
        .customSelect(
          'SELECT (SELECT count(*) FROM sync_outbox) AS pending, '
          '(SELECT count(*) FROM sync_conflicts WHERE resolved_at IS NULL) '
          'AS issues',
        )
        .getSingle();
    final last = await _state('last_success_at');
    return SyncCounts(
      pending: row.read<int>('pending'),
      openIssues: row.read<int>('issues'),
      resyncRequired: await resyncRequired(),
      lastSuccessAt: last == null ? null : int.parse(last),
    );
  }

  /// Whether the next push has anything to send (held conflicts and
  /// rejections do not count: they wait for review).
  Future<bool> hasChangesToPush() async =>
      await _db
          .customSelect(
            "SELECT 1 FROM sync_outbox WHERE state = 'pending' LIMIT 1",
          )
          .getSingleOrNull() !=
      null;

  // ------------------------------------------------------------- turning on

  /// Links this database to [userId] without turning capture on: a pulled
  /// profile is then written with sync on (an empty device joining).
  Future<void> link(String userId) async {
    final linked = await linkedUser();
    if (linked != null && linked != userId) {
      throw const SyncFailure(SyncProblem.otherAccount);
    }
    await _setState('user_id', userId);
  }

  /// Turns sync on for [profileId] with [userId]: from now on every change
  /// is captured, and every record the profile has is queued once (the
  /// first upload; on a later turn-on, against the versions it had).
  Future<void> enable(String profileId, String userId) =>
      _db.transaction(() async {
        final profile = await _db
            .customSelect(
              'SELECT remote_user_id FROM profiles WHERE id = ?',
              variables: [Variable(profileId)],
            )
            .getSingleOrNull();
        if (profile == null) throw StateError('No profile $profileId');
        final owner = profile.read<String?>('remote_user_id');
        if (owner != null && owner != userId) {
          throw const SyncFailure(SyncProblem.otherAccount);
        }
        await link(userId);
        await _db.customStatement(
          'UPDATE profiles SET remote_user_id = ?, cloud_enabled = 1 '
          'WHERE id = ?',
          [userId, profileId],
        );
        for (final e in SyncEntity.values) {
          final table = e.table;
          if (table == null || e == SyncEntity.profile) continue;
          final owned = switch (e) {
            SyncEntity.goalAllocation =>
              'goal_id IN (SELECT id FROM savings_goals WHERE profile_id = ?)',
            _ => 'profile_id = ?',
          };
          // Deleted records only when the server has them (to delete).
          await _db.customStatement(
            "INSERT INTO sync_outbox (entity, entity_id) SELECT '${e.wire}', "
            'id FROM $table WHERE $owned AND (deleted_at IS NULL OR '
            'server_version IS NOT NULL) ORDER BY created_at '
            'ON CONFLICT (entity, entity_id) DO NOTHING',
            [profileId],
          );
        }
        final settings = await _db
            .customSelect(
              "SELECT 1 FROM app_settings WHERE scope = 'profile' LIMIT 1",
            )
            .getSingleOrNull();
        if (settings != null) await _enqueue(SyncEntity.settings, profileId);
      });

  /// Turns capture off for [profileId]. Keeps the data, the queue and the
  /// link: turning on again with the same account carries on.
  Future<void> disable(String profileId) => _db.customStatement(
    'UPDATE profiles SET cloud_enabled = 0 WHERE id = ?',
    [profileId],
  );

  Future<void> _enqueue(SyncEntity e, String id) => _db.customStatement(
    'INSERT INTO sync_outbox (entity, entity_id) VALUES (?, ?) '
    'ON CONFLICT (entity, entity_id) DO UPDATE SET '
    'generation = generation + 1',
    [e.wire, id],
  );

  // ------------------------------------------------------------------ push

  /// Up to [limit] changes to push, oldest first. A change sent before and
  /// not answered is sent again exactly (same change id, so the server
  /// answers `duplicate` if it already has it); others are built from the
  /// record as it is now and remembered as sent.
  Future<List<Map<String, Object?>>> nextChanges({int limit = 200}) =>
      _db.transaction(() async {
        final rows =
            await (_db.select(_db.syncOutboxTable)
                  ..where((o) => o.state.equals('pending'))
                  ..orderBy([(o) => OrderingTerm.asc(o.seq)])
                  ..limit(limit))
                .get();
        final changes = <Map<String, Object?>>[];
        final device = await deviceId();
        for (final row in rows) {
          final sent = row.sentChange;
          if (sent != null) {
            changes.add(jsonDecode(sent) as Map<String, Object?>);
            await _bumpAttempts(row.seq);
            continue;
          }
          final entity = SyncEntity.byWire(row.entity)!;
          final current = await _read(entity, row.entityId);
          if (current == null ||
              (current.deleted && current.serverVersion == null)) {
            // Gone, or created and deleted before the server ever had it.
            await _deleteOutbox(row.seq);
            continue;
          }
          final change = <String, Object?>{
            'change_id': _ids.newId(),
            'entity': entity.wire,
            'id': row.entityId,
            'op': current.deleted ? 'delete' : 'upsert',
            'base_server_version': current.serverVersion,
            if (!current.deleted) 'payload': current.payload,
            'hlc': await _tick(current.editedAt, device),
          };
          await (_db.update(
            _db.syncOutboxTable,
          )..where((o) => o.seq.equals(row.seq))).write(
            SyncOutboxTableCompanion(
              sentChangeId: Value(change['change_id']! as String),
              sentGeneration: Value(row.generation),
              sentChange: Value(jsonEncode(change)),
              attempts: Value(row.attempts + 1),
            ),
          );
          changes.add(change);
        }
        return changes;
      });

  Future<void> _bumpAttempts(int seq) => _db.customStatement(
    'UPDATE sync_outbox SET attempts = attempts + 1 WHERE seq = ?',
    [seq],
  );

  Future<void> _deleteOutbox(int seq) =>
      _db.customStatement('DELETE FROM sync_outbox WHERE seq = ?', [seq]);

  /// Records the server's [results]. Applied: the record now has that
  /// server version, and leaves the queue unless it changed again while
  /// in flight (then it is sent again from the new version). A conflict
  /// or rejection is held with both sides in sync_conflicts. A change the
  /// answer does not mention stays sent, to be resent.
  Future<PushReport> recordResults(List<PushResult> results) => _applyingRemote(
    () async {
      var report = const PushReport();
      final byId = {for (final r in results) r.changeId: r};
      final sentRows = await (_db.select(
        _db.syncOutboxTable,
      )..where((o) => o.sentChangeId.isNotNull())).get();
      for (final row in sentRows) {
        final result = byId[row.sentChangeId];
        if (result == null) {
          report += const PushReport(unanswered: 1);
          continue;
        }
        final entity = SyncEntity.byWire(row.entity)!;
        final sent = jsonDecode(row.sentChange!) as Map<String, Object?>;
        switch (result.outcome) {
          case 'applied':
            final version = result.serverVersion;
            if (version == null) {
              report += const PushReport(unanswered: 1);
              continue;
            }
            await _setServerVersion(entity, row.entityId, version);
            if (row.generation == row.sentGeneration) {
              await _deleteOutbox(row.seq);
            } else {
              await _clearSent(row.seq, state: 'pending');
            }
            report += const PushReport(applied: 1);
          case 'conflict':
            await _clearSent(row.seq, state: 'conflict');
            await _recordIssue(
              entity,
              row.entityId,
              kind: 'conflict',
              localPayload: sent['payload'],
              // A repeated answer does not carry the server copy: the
              // next pull fills it in.
              remotePayload: result.serverPayload,
              remoteVersion: result.serverVersion,
              remoteDeleted: result.serverDeleted ?? false,
            );
            report += const PushReport(conflicts: 1);
          case 'rejected':
            await _clearSent(row.seq, state: 'rejected', error: result.reason);
            await _recordIssue(
              entity,
              row.entityId,
              kind: 'rejected',
              reason: result.reason,
              localPayload: sent['payload'],
            );
            report += const PushReport(rejected: 1);
          default:
            report += const PushReport(unanswered: 1);
        }
      }
      return report;
    },
  );

  Future<void> _clearSent(int seq, {required String state, String? error}) =>
      (_db.update(_db.syncOutboxTable)..where((o) => o.seq.equals(seq))).write(
        SyncOutboxTableCompanion(
          state: Value(state),
          sentChangeId: const Value(null),
          sentGeneration: const Value(null),
          sentChange: const Value(null),
          lastError: Value(error),
        ),
      );

  Future<void> _recordIssue(
    SyncEntity entity,
    String id, {
    required String kind,
    String? reason,
    Object? localPayload,
    Object? remotePayload,
    int? remoteVersion,
    bool remoteDeleted = false,
  }) async {
    final open =
        await (_db.select(_db.syncConflictTable)..where(
              (c) =>
                  c.entity.equals(entity.wire) &
                  c.entityId.equals(id) &
                  c.resolvedAt.isNull(),
            ))
            .getSingleOrNull();
    final companion = SyncConflictTableCompanion(
      kind: Value(kind),
      reason: Value(reason),
      localPayload: Value(
        localPayload == null ? null : jsonEncode(localPayload),
      ),
      remotePayload: Value(
        remotePayload == null ? null : jsonEncode(remotePayload),
      ),
      remoteVersion: Value(remoteVersion),
      remoteDeleted: Value(remoteDeleted),
      detectedAt: Value(_clock.nowMillis()),
    );
    if (open == null) {
      await _db
          .into(_db.syncConflictTable)
          .insert(
            companion.copyWith(
              id: Value(_ids.newId()),
              entity: Value(entity.wire),
              entityId: Value(id),
            ),
          );
    } else {
      // Keep what is already known of a side the new event does not carry.
      await (_db.update(
        _db.syncConflictTable,
      )..where((c) => c.id.equals(open.id))).write(
        companion.copyWith(
          localPayload: localPayload == null
              ? const Value.absent()
              : companion.localPayload,
          remotePayload: remotePayload == null && !remoteDeleted
              ? const Value.absent()
              : companion.remotePayload,
          remoteVersion: remoteVersion == null
              ? const Value.absent()
              : companion.remoteVersion,
          reason: reason == null ? const Value.absent() : companion.reason,
        ),
      );
    }
  }

  // ------------------------------------------------------------------ pull

  /// Writes pulled [records] in one transaction, things pointed at first,
  /// and moves the cursor to [nextCursor]. A record is skipped when this
  /// device already has its version, or has changed it too (the push
  /// settles it; a held conflict gets the server's newer side). One that
  /// cannot be written (a local rule refuses it) is retried after the
  /// others, then kept in sync_conflicts as `apply_failed`; it never stops
  /// the rest.
  Future<ApplyReport> applyPulled(
    List<RemoteRecord> records, {
    required int nextCursor,
  }) async {
    final touched = <String>{};
    final report = await _applyingRemote(() async {
      var applied = 0;
      var skipped = 0;
      final todo = <(SyncEntity, RemoteRecord)>[];
      for (final r in records) {
        final e = SyncEntity.byWire(r.entity);
        if (e == null) {
          skipped++; // attachment, device, or newer than this app
        } else {
          todo.add((e, r));
        }
      }
      todo.sort((a, b) {
        final byRank = a.$1.index.compareTo(b.$1.index);
        if (byRank != 0) return byRank;
        // Self-references: parents before subcategories, originals
        // before refunds.
        return _selfRefRank(a.$2).compareTo(_selfRefRank(b.$2));
      });
      final device = await deviceId();
      var pending = todo;
      final errors = <RemoteRecord, Object>{};
      while (pending.isNotEmpty) {
        final failed = <(SyncEntity, RemoteRecord)>[];
        for (final item in pending) {
          final (e, r) = item;
          await _db.customStatement('SAVEPOINT sync_record');
          try {
            final wrote = await _applyOne(e, r);
            await _db.customStatement('RELEASE sync_record');
            errors.remove(r);
            if (wrote) {
              applied++;
              touched.addAll(_tablesOf(e));
            } else {
              skipped++;
            }
          } on Object catch (error) {
            await _db.customStatement('ROLLBACK TO sync_record');
            await _db.customStatement('RELEASE sync_record');
            errors[r] = error;
            failed.add(item);
          }
        }
        // Another round only while it helps (an order the ranks miss).
        if (failed.length == pending.length) break;
        pending = failed;
      }
      for (final (e, r) in pending.where((i) => errors.containsKey(i.$2))) {
        await _recordIssue(
          e,
          r.id,
          kind: 'apply_failed',
          reason: _describe(errors[r]!),
          remotePayload: r.payload,
          remoteVersion: r.serverVersion,
          remoteDeleted: r.deleted,
        );
      }
      for (final r in records) {
        await _receive(r.hlc, device);
      }
      await _setState('pull_cursor', '$nextCursor');
      return ApplyReport(
        applied: applied,
        skipped: skipped,
        failed: errors.length,
      );
    });
    if (touched.isNotEmpty) {
      _db.notifyUpdates({for (final t in touched) TableUpdate(t)});
    }
    return report;
  }

  static int _selfRefRank(RemoteRecord r) {
    final p = r.payload;
    if (p == null) return 0;
    return (p['parent_id'] ?? p['refund_of_id']) == null ? 0 : 1;
  }

  static Iterable<String> _tablesOf(SyncEntity e) => switch (e) {
    SyncEntity.settings => const ['app_settings'],
    SyncEntity.transaction => const ['transactions', 'ledger_entries'],
    SyncEntity.budget => const ['budgets', 'budget_lines'],
    _ => [e.table!],
  };

  /// The kind of error only: SQLite names the rule, never the values.
  static String _describe(Object error) {
    final text = error.toString();
    return text.length <= 300 ? text : text.substring(0, 300);
  }

  Future<bool> _applyOne(SyncEntity e, RemoteRecord r) async {
    final held =
        await (_db.select(_db.syncOutboxTable)
              ..where((o) => o.entity.equals(e.wire) & o.entityId.equals(r.id)))
            .getSingleOrNull();
    if (held != null) {
      if (held.state != 'pending') {
        await _recordIssue(
          e,
          r.id,
          kind: held.state,
          remotePayload: r.payload,
          remoteVersion: r.serverVersion,
          remoteDeleted: r.deleted,
        );
      }
      return false;
    }
    final have = await _serverVersionOf(e, r.id);
    if (have != null && have >= r.serverVersion) return false;

    if (r.deleted) {
      if (e == SyncEntity.settings) {
        await _setState('settings_server_version', '${r.serverVersion}');
      } else {
        // A deletion carries no data: its time is the deleting device's
        // edit time, from the change's HLC (approximate, ADR-045).
        final (wall, _) = _parseHlc(r.hlc);
        final at = wall > 0 ? wall : _clock.nowMillis();
        await _db.customStatement(
          'UPDATE ${e.table} SET deleted_at = COALESCE(deleted_at, ?), '
          'updated_at = MAX(updated_at, ?), server_version = ? WHERE id = ?',
          [at, at, r.serverVersion, r.id],
        );
      }
      return true;
    }

    final payload = r.payload ?? const {};
    if (payload['id'] != r.id) throw const FormatException('payload id');
    switch (e) {
      case SyncEntity.settings:
        await _applySettings(payload, r.serverVersion);
      case SyncEntity.profile:
        await _upsertRow(
          'profiles',
          payload,
          r.serverVersion,
          insertOnly: {
            'cloud_enabled': 1,
            'remote_user_id': await linkedUser(),
          },
        );
      case SyncEntity.transaction:
        await _db.customStatement(
          'DELETE FROM ledger_entries WHERE transaction_id = ?',
          [r.id],
        );
        await _upsertRow('transactions', payload, r.serverVersion);
        final live = payload['deleted_at'] == null ? 1 : 0;
        for (final entry in payload['entries']! as List<Object?>) {
          await _insertRow('ledger_entries', {
            ...(entry! as Map<String, Object?>),
            'transaction_id': r.id,
            'occurred_on': payload['occurred_on'],
            'is_live': live,
          });
        }
      case SyncEntity.budget:
        await _upsertRow('budgets', payload, r.serverVersion);
        for (final line in payload['lines'] as List<Object?>? ?? const []) {
          await _upsertRow('budget_lines', {
            ...(line! as Map<String, Object?>),
            'budget_id': r.id,
          }, null);
        }
      default:
        await _upsertRow(e.table!, payload, r.serverVersion);
    }
    return true;
  }

  Future<void> _applySettings(Map<String, Object?> payload, int version) async {
    final values = payload['values']! as Map<String, Object?>;
    await _db.customStatement(
      "DELETE FROM app_settings WHERE scope = 'profile' AND \"key\" NOT IN "
      '(SELECT value FROM json_each(?))',
      [jsonEncode(values.keys.toList())],
    );
    for (final MapEntry(:key, :value) in values.entries) {
      final v = value! as Map<String, Object?>;
      await _db.customStatement(
        'INSERT INTO app_settings ("key", scope, value, updated_at) '
        "VALUES (?, 'profile', ?, ?) ON CONFLICT (\"key\") DO UPDATE SET "
        'scope = excluded.scope, value = excluded.value, '
        'updated_at = excluded.updated_at',
        [key, v['value'], v['updated_at']],
      );
    }
    await _setState('settings_server_version', '$version');
  }

  Future<Set<String>> _columnsOf(String table) async => _columns[table] ??= {
    for (final r
        in await _db
            .customSelect(
              'SELECT name FROM pragma_table_info(?)',
              variables: [Variable(table)],
            )
            .get())
      r.read<String>('name'),
  };

  /// Inserts or updates [table]'s row with the payload's columns that this
  /// schema has (unknown ones, from a newer app, are ignored; missing ones
  /// keep their default). [insertOnly] is written only for a new row.
  Future<void> _upsertRow(
    String table,
    Map<String, Object?> payload,
    int? serverVersion, {
    Map<String, Object?> insertOnly = const {},
  }) async {
    final cols = await _columnsOf(table);
    final data = <String, Object?>{
      for (final MapEntry(:key, :value) in payload.entries)
        if (cols.contains(key) &&
            !_localColumns.contains(key) &&
            !_profileLocalColumns.contains(key) &&
            value is! List &&
            value is! Map)
          key: value,
      'server_version': ?serverVersion,
    };
    final insert = {...data, ...insertOnly};
    final names = insert.keys.toList();
    final updates = [
      for (final n in data.keys)
        if (n != 'id') '"$n" = excluded."$n"',
    ];
    await _db.customStatement(
      'INSERT INTO $table (${names.map((n) => '"$n"').join(', ')}) '
      'VALUES (${List.filled(names.length, '?').join(', ')}) '
      'ON CONFLICT (id) DO '
      '${updates.isEmpty ? 'NOTHING' : 'UPDATE SET ${updates.join(', ')}'}',
      insert.values.toList(),
    );
  }

  Future<void> _insertRow(String table, Map<String, Object?> row) async {
    final cols = await _columnsOf(table);
    final data = {
      for (final MapEntry(:key, :value) in row.entries)
        if (cols.contains(key)) key: value,
    };
    await _db.customStatement(
      'INSERT INTO $table (${data.keys.map((n) => '"$n"').join(', ')}) '
      'VALUES (${List.filled(data.length, '?').join(', ')})',
      data.values.toList(),
    );
  }

  // ------------------------------------------------------- reading records

  Future<int?> _serverVersionOf(SyncEntity e, String id) async {
    if (e == SyncEntity.settings) {
      final v = await _state('settings_server_version');
      return v == null ? null : int.parse(v);
    }
    return (await _db
            .customSelect(
              'SELECT server_version FROM ${e.table} WHERE id = ?',
              variables: [Variable(id)],
            )
            .getSingleOrNull())
        ?.read<int?>('server_version');
  }

  Future<void> _setServerVersion(SyncEntity e, String id, int version) =>
      e == SyncEntity.settings
      ? _setState('settings_server_version', '$version')
      : _db.customStatement(
          'UPDATE ${e.table} SET server_version = ? WHERE id = ?',
          [version, id],
        );

  /// A record as it is to be sent, or null when there is none.
  Future<_Current?> _read(SyncEntity e, String id) async {
    if (e == SyncEntity.settings) {
      final rows = await _db
          .customSelect(
            'SELECT "key", value, updated_at FROM app_settings '
            "WHERE scope = 'profile' ORDER BY \"key\"",
          )
          .get();
      final version = await _serverVersionOf(e, id);
      return _Current(
        payload: {
          'id': id,
          'values': {
            for (final r in rows)
              r.read<String>('key'): {
                'value': r.read<String>('value'),
                'updated_at': r.read<int>('updated_at'),
              },
          },
        },
        deleted: false,
        serverVersion: version,
        editedAt: rows.fold(0, (m, r) => max(m, r.read<int>('updated_at'))),
      );
    }
    final row = await _db
        .customSelect(
          'SELECT * FROM ${e.table} WHERE id = ?',
          variables: [Variable(id)],
        )
        .getSingleOrNull();
    if (row == null) return null;
    final payload = <String, Object?>{
      for (final MapEntry(:key, :value) in row.data.entries)
        if (!_localColumns.contains(key) &&
            !(e == SyncEntity.profile && _profileLocalColumns.contains(key)))
          key: value,
    };
    if (e == SyncEntity.transaction) {
      payload['entries'] = [
        for (final r
            in await _db
                .customSelect(
                  'SELECT * FROM ledger_entries WHERE transaction_id = ? '
                  'ORDER BY line_no',
                  variables: [Variable(id)],
                )
                .get())
          {
            for (final MapEntry(:key, :value) in r.data.entries)
              if (!_entryParentColumns.contains(key)) key: value,
          },
      ];
    } else if (e == SyncEntity.budget) {
      payload['lines'] = [
        for (final r
            in await _db
                .customSelect(
                  'SELECT * FROM budget_lines WHERE budget_id = ? '
                  'ORDER BY created_at, id',
                  variables: [Variable(id)],
                )
                .get())
          {
            for (final MapEntry(:key, :value) in r.data.entries)
              if (!_budgetLineLocalColumns.contains(key)) key: value,
          },
      ];
    }
    return _Current(
      payload: payload,
      deleted: row.data['deleted_at'] != null,
      serverVersion: row.read<int?>('server_version'),
      editedAt: row.read<int>('updated_at'),
    );
  }

  // ------------------------------------------------------------------ HLC

  /// The next hybrid logical clock stamp for an edit made at [editedAt]
  /// (CLOUD_SYNC_ARCHITECTURE §4): never behind one this device made or
  /// saw. `wall:counter:device`, sortable as text. Display and tie-breaks
  /// only; correctness rests on server versions.
  Future<String> _tick(int editedAt, String device) async {
    final (wall, counter) = _parseHlc(await _state('hlc'));
    final next = editedAt > wall ? (editedAt, 0) : (wall, counter + 1);
    await _setState('hlc', '${next.$1}:${next.$2}');
    return '${next.$1.toString().padLeft(13, '0')}:'
        '${next.$2.toString().padLeft(4, '0')}:$device';
  }

  Future<void> _receive(String hlc, String device) async {
    final (rw, rc) = _parseHlc(hlc);
    final (wall, counter) = _parseHlc(await _state('hlc'));
    if (rw > wall || (rw == wall && rc > counter)) {
      await _setState('hlc', '$rw:$rc');
    }
  }

  static (int, int) _parseHlc(String? text) {
    final parts = text?.split(':');
    if (parts == null || parts.length < 2) return (0, 0);
    return (int.tryParse(parts[0]) ?? 0, int.tryParse(parts[1]) ?? 0);
  }

  /// Runs [body] in one transaction marked `applying_remote`.
  Future<T> _applyingRemote<T>(Future<T> Function() body) =>
      _db.transaction(() async {
        await _setState('applying_remote', '1');
        final result = await body();
        await _setState('applying_remote', null);
        return result;
      });
}

final class _Current {
  const _Current({
    required this.payload,
    required this.deleted,
    required this.serverVersion,
    required this.editedAt,
  });

  final Map<String, Object?> payload;
  final bool deleted;
  final int? serverVersion;
  final int editedAt;
}

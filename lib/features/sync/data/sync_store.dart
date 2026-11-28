import 'dart:convert';
import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';
import 'field_merge.dart';
import 'sync_api.dart';
import 'sync_digest.dart';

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
    this.integrity,
  });

  /// Records changed here and not yet confirmed (held conflicts included).
  final int pending;

  /// Conflicts, rejections and records that could not be written here.
  final int openIssues;
  final bool resyncRequired;
  final int? lastSuccessAt;

  /// The last integrity check (M5.8b), or null before the first.
  final IntegrityStatus? integrity;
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

/// What the last integrity check found (CLOUD_SYNC_ARCHITECTURE §8,
/// ADR-054).
enum IntegrityResult {
  /// This device holds what the server holds.
  ok,

  /// They differed; pulling the differing kinds again repaired it.
  repaired,

  /// They still differ after pulling again. Unless a full resync just
  /// ran, the next sync makes one.
  mismatch,
}

/// The last integrity check, kept in sync_state: when, what it found, and
/// the kinds of record that differed (names only, never values).
final class IntegrityStatus {
  const IntegrityStatus({
    required this.checkedAt,
    required this.result,
    this.entities = const [],
  });

  factory IntegrityStatus.fromJson(Map<String, Object?> json) =>
      IntegrityStatus(
        checkedAt: (json['checked_at']! as num).toInt(),
        result: IntegrityResult.values.byName(json['result']! as String),
        entities: [
          ...(json['entities'] as List<Object?>? ?? const []),
        ].cast<String>(),
      );

  final int checkedAt;
  final IntegrityResult result;

  /// Wire names.
  final List<String> entities;

  Map<String, Object?> toJson() => {
    'checked_at': checkedAt,
    'result': result.name,
    'entities': entities,
  };
}

/// This device's integrity digest and what it leaves out: the records
/// waiting to be sent or for the user (both sides skip them), and the pull
/// cursor it was made at.
final class LocalDigest {
  const LocalDigest({
    required this.digest,
    required this.exclude,
    required this.cursor,
  });

  final SyncDigest digest;

  /// (entity, id).
  final List<(String, String)> exclude;
  final int cursor;
}

/// What a full resync did (ADR-054).
final class ResyncReport {
  const ResyncReport({
    this.written = 0,
    this.deleted = 0,
    this.held = 0,
    this.resent = 0,
    this.failed = 0,
  });

  /// Server versions written here (newer, missing here, or differing).
  final int written;

  /// Synced records the server no longer holds (deleted elsewhere, their
  /// tombstones dropped), deleted or archived here.
  final int deleted;

  /// Of those, edited here: held as "deleted elsewhere, edited here".
  final int held;

  /// Sent again: newer here than on the server, or lost by the server.
  final int resent;

  /// Could not be written here; kept as `apply_failed`.
  final int failed;
}

/// Names of the records a held item can point at, by id, with their
/// currency where they have one (M5.4b).
final class SyncNames {
  const SyncNames({
    this.accounts = const {},
    this.categories = const {},
    this.goals = const {},
  });

  final Map<String, (String, String?)> accounts;
  final Map<String, (String, String?)> categories;
  final Map<String, (String, String?)> goals;
}

/// What the user chose for a held item (M5.4, ADR-047).
enum SyncChoice {
  /// A conflict: this device's version replaces the server's.
  keepMine,

  /// A conflict: the server's version replaces this device's.
  keepTheirs,

  /// A transaction conflict: the server's version stays, and this
  /// device's is kept as a new transaction beside it.
  keepBoth,

  /// A rejected change: send it again. A record that could not be written
  /// here: try writing it again.
  retry,

  /// A rejected change or a record that could not be written here: stop
  /// showing it. This device keeps what it has.
  dismiss,
}

/// How a conflict settles by itself (ADR-047), or [review] when the user
/// has to choose (CLOUD_SYNC_ARCHITECTURE §5).
enum SettleRule {
  /// Money, or a change of what an account is: the user chooses.
  review,

  /// The later edit wins, by the two sides' clock stamps.
  laterWins,

  /// Profile settings: the later value of each setting wins.
  mergeSettings,
}

/// The rule for a conflict on [entity] between [local] and [remote] (a
/// null payload is a deletion).
SettleRule settleRule(
  SyncEntity entity, {
  required Map<String, Object?>? local,
  required Map<String, Object?>? remote,
}) => switch (entity) {
  SyncEntity.transaction ||
  SyncEntity.debt ||
  SyncEntity.goalAllocation ||
  SyncEntity.reconciliation => SettleRule.review,
  SyncEntity.account =>
    (local == null) != (remote == null) ||
            (local != null &&
                remote != null &&
                (local['currency_code'] != remote['currency_code'] ||
                    local['account_class'] != remote['account_class']))
        ? SettleRule.review
        : SettleRule.laterWins,
  SyncEntity.settings => SettleRule.mergeSettings,
  _ => SettleRule.laterWins,
};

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

  /// How often the integrity check runs by itself (CLOUD_SYNC §8).
  static const integrityInterval = Duration(days: 7);

  /// The last integrity check, or null before the first.
  Future<IntegrityStatus?> integrityStatus() async {
    final text = await _state('integrity');
    return text == null
        ? null
        : IntegrityStatus.fromJson(jsonDecode(text) as Map<String, Object?>);
  }

  /// Whether the integrity check is due: never made (after the first
  /// sync), or made [integrityInterval] ago.
  Future<bool> integrityCheckDue() async {
    final last = await integrityStatus();
    return last == null ||
        _clock.nowMillis() - last.checkedAt >= integrityInterval.inMilliseconds;
  }

  /// Records what an integrity check found (names of the differing kinds
  /// only: the log never holds financial values).
  Future<void> recordIntegrity(
    IntegrityResult result, {
    Iterable<String> entities = const [],
  }) => _setState(
    'integrity',
    jsonEncode(
      IntegrityStatus(
        checkedAt: _clock.nowMillis(),
        result: result,
        entities: [...entities]..sort(),
      ).toJson(),
    ),
  );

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
      integrity: await integrityStatus(),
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

  /// The items waiting for the user, oldest first.
  Future<List<SyncConflictRow>> openIssues() =>
      (_db.select(_db.syncConflictTable)
            ..where((c) => c.resolvedAt.isNull())
            ..orderBy([(c) => OrderingTerm.asc(c.detectedAt)]))
          .get();

  /// Items settled without the user (`auto_…`) since [sinceMillis]: what
  /// sync changed on its own, for the sync log.
  Future<List<SyncConflictRow>> settledAutomatically(int sinceMillis) =>
      (_db.select(_db.syncConflictTable)
            ..where(
              (c) =>
                  c.resolution.like('auto_%') &
                  c.resolvedAt.isBiggerOrEqualValue(sinceMillis),
            )
            ..orderBy([(c) => OrderingTerm.desc(c.resolvedAt)]))
          .get();

  /// This device's record of [c] as it is now, in the shape it is sent
  /// in; null when it is not here. A deleted record has `deleted_at`.
  /// What [SyncChoice.keepMine] would send (M5.4b shows it).
  Future<Map<String, Object?>?> currentLocal(SyncConflictRow c) async {
    final e = SyncEntity.byWire(c.entity);
    if (e == null) return null;
    return (await _read(e, c.entityId))?.payload;
  }

  /// The names of this device's accounts, categories and goals, deleted
  /// ones too, for describing held items in words.
  Future<SyncNames> names() async {
    Future<Map<String, (String, String?)>> read(String sql) async => {
      for (final r in await _db.customSelect(sql).get())
        r.read<String>('id'): (
          r.read<String>('name'),
          r.read<String?>('currency_code'),
        ),
    };
    return SyncNames(
      accounts: await read('SELECT id, name, currency_code FROM accounts'),
      categories: await read(
        'SELECT id, name, NULL AS currency_code FROM categories',
      ),
      goals: await read('SELECT id, name, currency_code FROM savings_goals'),
    );
  }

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

  /// The tables whose rows carry a server version (SyncRowColumns).
  static const _serverVersionTables = [
    'profiles',
    'accounts',
    'categories',
    'transactions',
    'budgets',
    'budget_lines',
    'savings_goals',
    'goal_allocations',
    'recurring_templates',
    'debts',
    'reconciliations',
    'exchange_rates',
    'attachments',
  ];

  /// Forgets the account this database synced with (M5.7, ADR-052): it
  /// was deleted, or the user stops syncing with it. Sync is turned off
  /// and every trace of that account goes: the link, the queue, held and
  /// settled items, agreed versions, the cursor and each record's server
  /// version. The data is as if it had never synced, so sync can then be
  /// turned on with any account (the first upload sends everything). The
  /// records themselves, this install's device id and clock stay.
  Future<void> unlink() async {
    await _applyingRemote(() async {
      await _db.customStatement(
        'UPDATE profiles SET cloud_enabled = 0, remote_user_id = NULL',
      );
      for (final table in _serverVersionTables) {
        await _db.customStatement(
          'UPDATE $table SET server_version = NULL '
          'WHERE server_version IS NOT NULL',
        );
      }
      await _db.customStatement('DELETE FROM sync_outbox');
      await _db.customStatement('DELETE FROM sync_conflicts');
      await _db.customStatement('DELETE FROM sync_base');
      await _db.customStatement(
        'DELETE FROM sync_state WHERE "key" NOT IN '
        "('device_id', 'hlc', 'applying_remote')",
      );
    });
    _db.notifyUpdates({
      for (final t in [
        ..._serverVersionTables,
        'sync_outbox',
        'sync_conflicts',
        'sync_base',
        'sync_state',
      ])
        TableUpdate(t),
    });
  }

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
            await _rememberAgreed(
              entity,
              row.entityId,
              version,
              sent['op'] == 'delete' ? null : sent['payload'],
            );
            if (row.generation == row.sentGeneration) {
              await _deleteOutbox(row.seq);
            } else {
              await _clearSent(row.seq, state: 'pending');
            }
            // A rejected change edited and sent again is settled.
            await _closeIssue(entity, row.entityId, 'synced');
            report += const PushReport(applied: 1);
          case 'conflict':
            await _clearSent(row.seq, state: 'conflict');
            final remoteDeleted = result.serverDeleted ?? false;
            await _recordIssue(
              entity,
              row.entityId,
              kind: 'conflict',
              localPayload: sent['payload'],
              localHlc: sent['hlc'] as String?,
              remotePayload: result.serverPayload,
              remoteVersion: result.serverVersion,
              remoteDeleted: remoteDeleted,
              remoteHlc: result.serverHlc,
            );
            // A repeated answer does not carry the server copy: pull it
            // again (the pull skips what this device already has).
            final version = result.serverVersion;
            if (result.serverPayload == null &&
                !remoteDeleted &&
                version != null &&
                version <= await pullCursor()) {
              await _setState('pull_cursor', '${version - 1}');
            }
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
      await _settleAll();
      return report;
    },
  ).whenComplete(_announce);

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
    String? localHlc,
    Object? remotePayload,
    int? remoteVersion,
    bool remoteDeleted = false,
    String? remoteHlc,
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
      localHlc: Value(localHlc),
      remoteHlc: Value(remoteHlc),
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
          localHlc: localHlc == null
              ? const Value.absent()
              : companion.localHlc,
          remoteHlc: remoteHlc == null
              ? const Value.absent()
              : companion.remoteHlc,
          reason: reason == null ? const Value.absent() : companion.reason,
        ),
      );
    }
  }

  /// Marks the open item of a record, if any, resolved with [resolution].
  Future<void> _closeIssue(SyncEntity e, String id, String resolution) =>
      (_db.update(_db.syncConflictTable)..where(
            (c) =>
                c.entity.equals(e.wire) &
                c.entityId.equals(id) &
                c.resolvedAt.isNull(),
          ))
          .write(
            SyncConflictTableCompanion(
              resolvedAt: Value(_clock.nowMillis()),
              resolution: Value(resolution),
            ),
          );

  /// Tables written by what the server sent or a choice, announced once
  /// their transaction is over (plain SQL is invisible to drift streams).
  final _touched = <String>{};

  void _announce() {
    if (_touched.isEmpty) return;
    final tables = {..._touched, 'sync_conflicts', 'sync_outbox'};
    _touched.clear();
    _db.notifyUpdates({for (final t in tables) TableUpdate(t)});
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
    final report = await _applyingRemote(() async {
      final todo = _ordered(records);
      final written = await _writeAll(todo);
      await _receiveAll(records);
      await _setState('pull_cursor', '$nextCursor');
      await _retryFailed(skip: written.failed);
      await _settleAll();
      await _pruneResolved();
      return ApplyReport(
        applied: written.applied,
        // Kinds this version does not sync (attachments, devices, or
        // newer than this app) are skipped too.
        skipped: written.skipped + records.length - todo.length,
        failed: written.failed.length,
      );
    }).whenComplete(_announce);
    return report;
  }

  /// [records] of the kinds this version syncs, in the order they are
  /// written: things pointed at first.
  static List<(SyncEntity, RemoteRecord)> _ordered(
    Iterable<RemoteRecord> records,
  ) => [
    for (final r in records)
      if (SyncEntity.byWire(r.entity) case final e?) (e, r),
  ]..sort(_byRank);

  static int _byRank(
    (SyncEntity, RemoteRecord) a,
    (SyncEntity, RemoteRecord) b,
  ) {
    final byRank = a.$1.index.compareTo(b.$1.index);
    if (byRank != 0) return byRank;
    // Self-references: parents before subcategories, originals before
    // refunds.
    return _selfRefRank(a.$2).compareTo(_selfRefRank(b.$2));
  }

  /// Writes [todo] in order, each record in a savepoint. One a local rule
  /// refuses is tried again after the others, while that helps (an order
  /// the ranks miss), then kept in sync_conflicts as `apply_failed`; it
  /// never stops the rest.
  Future<({int applied, int skipped, Set<String> failed})> _writeAll(
    List<(SyncEntity, RemoteRecord)> todo,
  ) async {
    var applied = 0;
    var skipped = 0;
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
        remoteVersion: r.serverVersion > 0 ? r.serverVersion : null,
        remoteDeleted: r.deleted,
        remoteHlc: r.hlc,
      );
    }
    return (
      applied: applied,
      skipped: skipped,
      failed: {for (final r in errors.keys) r.id},
    );
  }

  /// This device's clock never stamps behind a stamp it has seen.
  Future<void> _receiveAll(Iterable<RemoteRecord> records) async {
    final device = await deviceId();
    for (final r in records) {
      await _receive(r.hlc, device);
    }
  }

  // ---------------------------------------------------------- full resync

  /// The full resync (CLOUD_SYNC_ARCHITECTURE §6, ADR-054): [records] are
  /// everything the server holds (pulled from version 0, up to [cursor]),
  /// and [prunedThrough] the newest tombstone it has dropped. In one
  /// transaction, every record this device synced is set against them:
  ///
  /// - the server's version is written where it is newer, missing here, or
  ///   at the same version but different (unless this device has changed
  ///   the record: the push settles that);
  /// - a record newer here than on the server (the server was restored to
  ///   an older state) is sent again over the server's version;
  /// - a record the server no longer holds, at or below [prunedThrough],
  ///   was deleted elsewhere and its tombstone dropped: it is deleted here
  ///   like a pulled deletion (an account or category still posted to is
  ///   archived and sent back), or, when changed here, held as "deleted
  ///   elsewhere, edited here" for keep mine / keep theirs;
  /// - one above [prunedThrough] the server lost: it is sent again as new.
  ///   Nothing is deleted because the server lost it.
  ///
  /// With [only], just those kinds of record (the targeted re-pull after a
  /// failed integrity check), and the cursor stays; otherwise the cursor
  /// moves to [cursor] and the resync is no longer required.
  Future<ResyncReport> resync(
    List<RemoteRecord> records, {
    required int cursor,
    required int prunedThrough,
    Set<SyncEntity>? only,
  }) => _applyingRemote(() async {
    bool wanted(SyncEntity e) => only == null || only.contains(e);
    final server = {for (final r in records) '${r.entity}:${r.id}': r};
    var written = 0;
    var resent = 0;
    var held = 0;
    final absent = <(SyncEntity, RemoteRecord)>[];
    final failed = <String>{};
    for (final e in SyncEntity.values.where(wanted)) {
      for (final (id, version) in await _syncedIds(e)) {
        final r = server['${e.wire}:$id'];
        if (r == null &&
            (version > prunedThrough ||
                e == SyncEntity.profile ||
                e == SyncEntity.settings)) {
          // Lost by the server (a profile and its settings are never
          // deleted): sent again as new.
          await _forgetServer(e, id);
          if ((await _read(e, id))?.deleted ?? true) {
            await _dropQueued(e, id);
          } else {
            await _supersede(e, id);
            resent++;
          }
          continue;
        }
        if (r == null) {
          // Its deletion, no longer on the server: version 0, dated by
          // nothing.
          absent.add((
            e,
            RemoteRecord(
              entity: e.wire,
              id: id,
              serverVersion: 0,
              deleted: true,
              hlc: '',
            ),
          ));
          continue;
        }
        if (version > r.serverVersion) {
          // This device saw a later version than the server now holds.
          await _setServerVersion(e, id, r.serverVersion);
          await _rememberAgreed(
            e,
            id,
            r.serverVersion,
            r.deleted ? null : r.payload,
          );
          await _supersede(e, id);
          resent++;
        } else if (version == r.serverVersion &&
            await _outboxRow(e, id) == null &&
            !await _same(e, r)) {
          if (await _tryApply(e, r, force: true)) {
            written++;
          } else {
            await _recordIssue(
              e,
              id,
              kind: 'apply_failed',
              reason: 'refused here',
              remotePayload: r.payload,
              remoteVersion: r.serverVersion,
              remoteDeleted: r.deleted,
              remoteHlc: r.hlc,
            );
            failed.add(id);
          }
        }
      }
    }

    final todo = _ordered(records).where((i) => wanted(i.$1)).toList();
    final pulled = await _writeAll(todo);
    written += pulled.applied;
    failed.addAll(pulled.failed);

    // Deleted elsewhere: what points at a record goes before it (an
    // account is archived only if a transaction kept here posts to it).
    absent.sort((a, b) => _byRank(b, a));
    final unchanged = <(SyncEntity, RemoteRecord)>[];
    for (final item in absent) {
      final (e, r) = item;
      final current = await _read(e, r.id);
      if (current == null || current.deleted) {
        await _forgetServer(e, r.id);
        await _dropQueued(e, r.id);
      } else if (await _outboxRow(e, r.id) case final queued?) {
        await _holdDeletedElsewhere(e, r.id, queued, current);
        held++;
      } else {
        unchanged.add(item);
      }
    }
    final deletions = await _writeAll(unchanged);
    failed.addAll(deletions.failed);

    await _receiveAll(records);
    if (only == null) {
      await _setState('pull_cursor', '$cursor');
      await _setState('resync_required', null);
    }
    await _retryFailed(skip: failed);
    await _settleAll();
    await _pruneResolved();
    return ResyncReport(
      written: written,
      deleted: deletions.applied + held,
      held: held,
      resent: resent,
      failed: failed.length,
    );
  }).whenComplete(_announce);

  /// The records of kind [e] this device has synced (with a server
  /// version), deleted ones too: (id, server version).
  Future<List<(String, int)>> _syncedIds(SyncEntity e) async {
    if (e == SyncEntity.settings) {
      final version = await _serverVersionOf(e, '');
      final profile = await syncedProfileId();
      return version == null || profile == null ? [] : [(profile, version)];
    }
    return [
      for (final r
          in await _db
              .customSelect(
                'SELECT id, server_version FROM ${e.table} '
                'WHERE server_version IS NOT NULL',
              )
              .get())
        (r.read<String>('id'), r.read<int>('server_version')),
    ];
  }

  /// Whether this device's record is [r] (both deleted, or the same
  /// fields apart from edit times).
  Future<bool> _same(SyncEntity e, RemoteRecord r) async {
    final current = await _read(e, r.id);
    if (current == null) return false;
    if (r.deleted || current.deleted) return r.deleted && current.deleted;
    return sameRecord(current.payload, r.payload);
  }

  /// The server no longer holds [id]: it has no server version or agreed
  /// version here.
  Future<void> _forgetServer(SyncEntity e, String id) async {
    if (e == SyncEntity.settings) {
      await _setState('settings_server_version', null);
    } else {
      await _db.customStatement(
        'UPDATE ${e.table} SET server_version = NULL WHERE id = ?',
        [id],
      );
    }
    await _rememberAgreed(e, id, 0, null);
    _touched.addAll(_tablesOf(e));
  }

  Future<void> _dropQueued(SyncEntity e, String id) async {
    final queued = await _outboxRow(e, id);
    if (queued != null) await _deleteOutbox(queued.seq);
    await _closeIssue(e, id, 'superseded');
  }

  /// Sends [id] again from the record as it is now; an item held for it,
  /// made against what the server no longer holds, is closed.
  Future<void> _supersede(SyncEntity e, String id) async {
    await _closeIssue(e, id, 'superseded');
    await _requeue(e, id);
  }

  /// [id], changed here ([queued]), was deleted elsewhere and the server
  /// no longer holds even its deletion: held for the user, both sides kept
  /// (keep mine sends it again as new; keep theirs deletes it here).
  Future<void> _holdDeletedElsewhere(
    SyncEntity e,
    String id,
    SyncOutboxRow queued,
    _Current current,
  ) async {
    await _forgetServer(e, id);
    await _clearSent(queued.seq, state: 'conflict');
    await _closeIssue(e, id, 'superseded');
    await _recordIssue(
      e,
      id,
      kind: 'conflict',
      localPayload: current.payload,
      remoteDeleted: true,
    );
  }

  // ------------------------------------------------------ integrity digest

  /// This device's integrity digest (CLOUD_SYNC_ARCHITECTURE §8, ADR-054)
  /// of the live records it has synced, read in one transaction with the
  /// pull cursor. Records waiting to be sent or for the user are left out
  /// (and listed, so the server leaves them out too): they differ from
  /// the server's on purpose until they settle.
  Future<LocalDigest> localDigest() => _db.transaction(() async {
    final exclude = <(String, String)>{
      for (final r
          in await _db
              .customSelect(
                'SELECT entity, entity_id FROM sync_outbox UNION '
                'SELECT entity, entity_id FROM sync_conflicts '
                'WHERE resolved_at IS NULL',
              )
              .get())
        (r.read<String>('entity'), r.read<String>('entity_id')),
    };
    final entities = <String, DigestPart>{};
    for (final e in SyncEntity.values) {
      final List<(String, int)> live;
      if (e == SyncEntity.settings) {
        live = await _syncedIds(e);
      } else {
        live = [
          for (final r
              in await _db
                  .customSelect(
                    'SELECT id, server_version FROM ${e.table} '
                    'WHERE server_version IS NOT NULL AND deleted_at IS NULL',
                  )
                  .get())
            (r.read<String>('id'), r.read<int>('server_version')),
        ];
      }
      entities[e.wire] = DigestPart.of(
        live.where((r) => !exclude.contains((e.wire, r.$1))),
      );
    }
    final skipped = [
      for (final (entity, id) in exclude)
        if (entity == SyncEntity.transaction.wire) id,
    ];
    final balances = {
      for (final r
          in await _db
              .customSelect(
                'SELECT e.account_id, e.currency_code, '
                'SUM(e.amount_minor) AS total FROM ledger_entries e '
                'JOIN transactions t ON t.id = e.transaction_id '
                'WHERE t.server_version IS NOT NULL AND t.deleted_at IS NULL '
                'AND e.account_id IS NOT NULL AND t.id NOT IN '
                '(SELECT value FROM json_each(?)) '
                'GROUP BY e.account_id, e.currency_code',
                variables: [Variable(jsonEncode(skipped))],
              )
              .get())
        SyncDigest.balanceKey(
          r.read<String>('account_id'),
          r.read<String>('currency_code'),
        ): '${r.read<int>('total')}',
    };
    return LocalDigest(
      digest: SyncDigest(entities: entities, balances: balances),
      exclude: exclude.toList(),
      cursor: await pullCursor(),
    );
  });

  /// Writes again the records earlier pulls could not write (a record
  /// they point at may have come since, or this app was updated). One
  /// still refused stays held; one this device has since got a newer
  /// version of, or changed itself, is settled.
  Future<void> _retryFailed({required Set<String> skip}) async {
    final failed =
        await (_db.select(_db.syncConflictTable)..where(
              (c) => c.kind.equals('apply_failed') & c.resolvedAt.isNull(),
            ))
            .get();
    for (final f in failed) {
      if (skip.contains(f.entityId)) continue;
      final e = SyncEntity.byWire(f.entity)!;
      if (await _outboxRow(e, f.entityId) != null) continue;
      if (await _tryApply(e, _remoteOf(f))) {
        await _closeIssue(e, f.entityId, 'applied');
      }
    }
  }

  /// Writes [r] in a savepoint; false (and nothing written) when a local
  /// rule refuses it. [force] as for [_applyOne].
  Future<bool> _tryApply(
    SyncEntity e,
    RemoteRecord r, {
    bool force = false,
  }) async {
    await _db.customStatement('SAVEPOINT sync_retry');
    try {
      await _applyOne(e, r, force: force);
      await _db.customStatement('RELEASE sync_retry');
      return true;
    } on Object {
      await _db.customStatement('ROLLBACK TO sync_retry');
      await _db.customStatement('RELEASE sync_retry');
      return false;
    }
  }

  /// The server's side of a held item, as pulled.
  static RemoteRecord _remoteOf(SyncConflictRow c) => RemoteRecord(
    entity: c.entity,
    id: c.entityId,
    serverVersion: c.remoteVersion ?? 0,
    deleted: c.remoteDeleted,
    hlc: c.remoteHlc ?? '',
    payload: c.remotePayload == null
        ? null
        : jsonDecode(c.remotePayload!) as Map<String, Object?>,
  );

  static Map<String, Object?>? _json(String? text) =>
      text == null ? null : jsonDecode(text) as Map<String, Object?>;

  Future<SyncOutboxRow?> _outboxRow(SyncEntity e, String id) =>
      (_db.select(_db.syncOutboxTable)
            ..where((o) => o.entity.equals(e.wire) & o.entityId.equals(id)))
          .getSingleOrNull();

  /// Resolved items are kept 30 days (the sync log), then removed.
  Future<void> _pruneResolved() => _db.customStatement(
    'DELETE FROM sync_conflicts WHERE resolved_at < ?',
    [_clock.nowMillis() - const Duration(days: 30).inMilliseconds],
  );

  // -------------------------------------------------------------- settling

  /// The entities whose last agreed version is kept for merging (ADR-049):
  /// those that settle by themselves, settings excepted.
  static const mergeable = {
    SyncEntity.profile,
    SyncEntity.account,
    SyncEntity.category,
    SyncEntity.budget,
    SyncEntity.savingsGoal,
    SyncEntity.recurringTemplate,
    SyncEntity.exchangeRate,
  };

  /// Remembers [payload] as the version of [id] both sides agree on at
  /// server [version] (a push of it was applied, or it was written here
  /// from the server); a null payload (deleted) forgets it.
  Future<void> _rememberAgreed(
    SyncEntity e,
    String id,
    int version,
    Object? payload,
  ) async {
    if (!mergeable.contains(e)) return;
    if (payload == null) {
      await _db.customStatement(
        'DELETE FROM sync_base WHERE entity = ? AND entity_id = ?',
        [e.wire, id],
      );
      return;
    }
    await _db.customStatement(
      'INSERT INTO sync_base (entity, entity_id, server_version, payload) '
      'VALUES (?, ?, ?, ?) ON CONFLICT (entity, entity_id) DO UPDATE SET '
      'server_version = excluded.server_version, payload = excluded.payload',
      [e.wire, id, version, jsonEncode(payload)],
    );
  }

  /// The last agreed version of [id], or null when there is none yet.
  Future<Map<String, Object?>?> agreedVersion(SyncEntity e, String id) async =>
      _json(
        (await _db
                .customSelect(
                  'SELECT payload FROM sync_base WHERE entity = ? '
                  'AND entity_id = ?',
                  variables: [Variable(e.wire), Variable(id)],
                )
                .getSingleOrNull())
            ?.read<String>('payload'),
      );

  /// Settles by itself every held conflict whose rule allows it and whose
  /// two sides are known (ADR-047, ADR-049): the two versions merge field
  /// by field when the last agreed version is known, else the later edit
  /// wins; profile settings merge per setting. Runs inside a transaction
  /// marked `applying_remote`.
  Future<void> _settleAll() async {
    final open = await (_db.select(
      _db.syncConflictTable,
    )..where((c) => c.kind.equals('conflict') & c.resolvedAt.isNull())).get();
    for (final c in open) {
      if (c.remotePayload == null && !c.remoteDeleted) continue; // unknown
      final e = SyncEntity.byWire(c.entity)!;
      final local = _json(c.localPayload);
      final remote = _json(c.remotePayload);
      if (await _settleOwnChange(c, e, local: local, remote: remote)) {
        continue;
      }
      switch (settleRule(e, local: local, remote: remote)) {
        case SettleRule.review:
          continue;
        case SettleRule.laterWins:
          final mine = c.localHlc;
          final theirs = c.remoteHlc;
          if (mine == null || theirs == null) continue; // held before v11
          final localLater = mine.compareTo(theirs) > 0;
          if (await _tryMerge(c, e, localLater: localLater)) continue;
          if (localLater) {
            await _keepMine(c, 'auto_mine');
          } else if (!await _tryKeepTheirs(c, 'auto_theirs')) {
            continue; // a local rule refuses it: left for review
          }
        case SettleRule.mergeSettings:
          await _mergeSettings(c, local, remote);
      }
    }
  }

  /// Settles [c] when the server's version is exactly what this device
  /// sent: its own change, applied before but answered as a conflict now
  /// (sent again after the server forgot its answer, or after this device
  /// was restored from an older backup). Not a conflict, and not logged:
  /// this device takes the server's version, or sends its newer edit on
  /// top of it. False when the versions differ.
  Future<bool> _settleOwnChange(
    SyncConflictRow c,
    SyncEntity e, {
    required Map<String, Object?>? local,
    required Map<String, Object?>? remote,
  }) async {
    final same = c.remoteDeleted
        ? local == null
        : local != null && sameRecord(local, remote);
    if (!same) return false;
    final current = await _read(e, c.entityId);
    final unchanged = c.remoteDeleted
        ? current == null || current.deleted
        : current != null &&
              !current.deleted &&
              sameRecord(current.payload, remote);
    if (unchanged && await _tryKeepTheirs(c, 'same')) return true;
    await _keepMine(c, 'same');
    return true;
  }

  /// Merges this device's record and the server's field by field against
  /// their last agreed version (ADR-049) and settles [c]; false, with
  /// nothing changed, when that version is unknown, a side is deleted, or
  /// a local rule refuses the merged record (the whole-record rule then
  /// applies). A merge equal to one side keeps that side.
  Future<bool> _tryMerge(
    SyncConflictRow c,
    SyncEntity e, {
    required bool localLater,
  }) async {
    final remote = _json(c.remotePayload);
    final version = c.remoteVersion;
    if (remote == null || version == null || !mergeable.contains(e)) {
      return false;
    }
    final base = await agreedVersion(e, c.entityId);
    final current = await _read(e, c.entityId);
    if (base == null || current == null || current.deleted) return false;
    final merged = mergeFields(
      base: base,
      local: current.payload,
      remote: remote,
      localLater: localLater,
    );
    if (sameRecord(merged, remote)) {
      return _tryKeepTheirs(c, 'auto_theirs');
    }
    if (sameRecord(merged, current.payload)) {
      await _keepMine(c, 'auto_mine');
      return true;
    }
    await _db.customStatement('SAVEPOINT sync_merge');
    try {
      await _applyOne(
        e,
        RemoteRecord(
          entity: e.wire,
          id: c.entityId,
          serverVersion: version,
          deleted: false,
          hlc: c.remoteHlc ?? '',
          payload: merged,
        ),
        force: true,
      );
      await _db.customStatement('RELEASE sync_merge');
    } on Object {
      await _db.customStatement('ROLLBACK TO sync_merge');
      await _db.customStatement('RELEASE sync_merge');
      return false;
    }
    // Agreed with the server's version until the merge is sent and taken.
    await _rememberAgreed(e, c.entityId, version, remote);
    await _requeue(e, c.entityId);
    // The log names what was kept: the combined record.
    await (_db.update(
      _db.syncConflictTable,
    )..where((r) => r.id.equals(c.id))).write(
      SyncConflictTableCompanion(localPayload: Value(jsonEncode(merged))),
    );
    await _closeIssue(e, c.entityId, 'auto_merged');
    return true;
  }

  /// Each profile setting takes the later of its two values (by its
  /// `updated_at`); one set on one side only is kept.
  Future<void> _mergeSettings(
    SyncConflictRow c,
    Map<String, Object?>? local,
    Map<String, Object?>? remote,
  ) async {
    if (local == null || remote == null) {
      await _tryKeepTheirs(c, 'auto_theirs');
      return;
    }
    Map<String, Object?> valuesOf(Map<String, Object?> p) =>
        (p['values'] as Map<String, Object?>?) ?? const {};
    int at(Object? v) =>
        ((v as Map<String, Object?>?)?['updated_at'] as num? ?? 0).toInt();
    final theirs = valuesOf(remote);
    final merged = {...theirs};
    for (final MapEntry(:key, :value) in valuesOf(local).entries) {
      if (!theirs.containsKey(key) || at(value) > at(theirs[key])) {
        merged[key] = value;
      }
    }
    if (jsonEncode(merged) == jsonEncode(theirs)) {
      await _tryKeepTheirs(c, 'auto_theirs');
      return;
    }
    final version = c.remoteVersion;
    if (version == null) return;
    await _applySettings({'id': c.entityId, 'values': merged}, version);
    _touched.add('app_settings');
    await _requeue(SyncEntity.settings, c.entityId);
    await _closeIssue(SyncEntity.settings, c.entityId, 'auto_merged');
  }

  // --------------------------------------------------------------- choices

  /// Applies the user's [choice] for the open item [issueId] (M5.4,
  /// ADR-047). Returns the new transaction's id for [SyncChoice.keepBoth],
  /// else null. Throws [StateError] for a choice the item does not allow
  /// (see [choicesFor]), and [SyncFailure] (`server`) when a local rule
  /// refuses the server's version; nothing is then changed.
  Future<String?> resolve(String issueId, SyncChoice choice) async {
    final c = await (_db.select(
      _db.syncConflictTable,
    )..where((r) => r.id.equals(issueId))).getSingleOrNull();
    if (c == null || c.resolvedAt != null) {
      throw StateError('No open item $issueId');
    }
    if (!choicesFor(c).contains(choice)) {
      throw StateError('${choice.name} is not a choice for ${c.kind}');
    }
    final e = SyncEntity.byWire(c.entity)!;
    try {
      switch (choice) {
        case SyncChoice.keepMine:
          await _applyingRemote(() => _keepMine(c, 'mine'));
        case SyncChoice.keepTheirs:
          await _applyingRemote(() async {
            if (!await _tryKeepTheirs(c, 'theirs')) {
              throw const SyncFailure(SyncProblem.server, 'refused here');
            }
          });
        case SyncChoice.keepBoth:
          return await _keepBoth(c);
        case SyncChoice.retry when c.kind == 'rejected':
          await _requeue(e, c.entityId);
          await _closeIssue(e, c.entityId, 'retried');
        case SyncChoice.retry:
          await _applyingRemote(() async {
            if (await _outboxRow(e, c.entityId) != null ||
                !await _tryApply(e, _remoteOf(c))) {
              throw const SyncFailure(SyncProblem.server, 'refused here');
            }
            await _closeIssue(e, c.entityId, 'applied');
          });
        case SyncChoice.dismiss:
          if (c.kind == 'rejected') {
            await _db.customStatement(
              'DELETE FROM sync_outbox WHERE entity = ? AND entity_id = ?',
              [e.wire, c.entityId],
            );
          }
          await _closeIssue(e, c.entityId, 'dismissed');
      }
      return null;
    } finally {
      _touched.add('sync_conflicts');
      _announce();
    }
  }

  /// What the user can choose for [c].
  static Set<SyncChoice> choicesFor(SyncConflictRow c) {
    if (c.kind != 'conflict') return {SyncChoice.retry, SyncChoice.dismiss};
    final remoteKnown = c.remotePayload != null || c.remoteDeleted;
    return {
      SyncChoice.keepMine,
      if (remoteKnown) SyncChoice.keepTheirs,
      if (remoteKnown && c.entity == SyncEntity.transaction.wire)
        SyncChoice.keepBoth,
    };
  }

  /// This device's version is sent over the server's: from the server's
  /// version, so the server takes it.
  Future<void> _keepMine(SyncConflictRow c, String resolution) async {
    final e = SyncEntity.byWire(c.entity)!;
    final version = c.remoteVersion;
    if (e == SyncEntity.settings) {
      await _setState('settings_server_version', version?.toString());
    } else {
      await _db.customStatement(
        'UPDATE ${e.table} SET server_version = ? WHERE id = ?',
        [version, c.entityId],
      );
    }
    // This device has now seen the server's version: the next conflict is
    // merged against it.
    if (version != null && (c.remotePayload != null || c.remoteDeleted)) {
      await _rememberAgreed(e, c.entityId, version, _json(c.remotePayload));
    }
    await _requeue(e, c.entityId);
    await _closeIssue(e, c.entityId, resolution);
  }

  /// The server's version is written here and this device's change is
  /// dropped; false (nothing changed) when a local rule refuses it.
  Future<bool> _tryKeepTheirs(SyncConflictRow c, String resolution) async {
    final e = SyncEntity.byWire(c.entity)!;
    final queued = await _outboxRow(e, c.entityId);
    await _db.customStatement('SAVEPOINT sync_theirs');
    try {
      if (queued != null) await _deleteOutbox(queued.seq);
      await _applyOne(e, _remoteOf(c), force: true);
      await _db.customStatement('RELEASE sync_theirs');
    } on Object {
      await _db.customStatement('ROLLBACK TO sync_theirs');
      await _db.customStatement('RELEASE sync_theirs');
      return false;
    }
    await _closeIssue(e, c.entityId, resolution);
    return true;
  }

  /// The server's version of a transaction is kept, and this device's is
  /// copied to a new transaction (new ids; not a recurring occurrence and
  /// not cleared, so it is never counted twice in a reconciliation or a
  /// schedule). Attached files stay with the original.
  Future<String?> _keepBoth(SyncConflictRow c) => _db.transaction(() async {
    final mine = await _read(SyncEntity.transaction, c.entityId);
    String? copyId;
    await _applyingRemote(() async {
      if (!await _tryKeepTheirs(c, 'both')) {
        throw const SyncFailure(SyncProblem.server, 'refused here');
      }
    });
    if (mine != null && !mine.deleted) {
      // Written as an edit made here: captured, and sent as a new record.
      copyId = _ids.newId();
      final now = _clock.nowMillis();
      final p = mine.payload;
      await _upsertRow('transactions', {
        ...p,
        'id': copyId,
        'recurring_template_id': null,
        'recurring_occurrence_key': null,
        'created_at': now,
        'updated_at': now,
      }, null);
      for (final entry in p['entries']! as List<Object?>) {
        await _insertRow('ledger_entries', {
          ...(entry! as Map<String, Object?>),
          'id': _ids.newId(),
          'transaction_id': copyId,
          'occurred_on': p['occurred_on'],
          'is_live': 1,
          'clear_status': 'uncleared',
          'reconciliation_id': null,
        });
      }
      _touched.addAll(_tablesOf(SyncEntity.transaction));
    }
    return copyId;
  });

  /// Queues [id] to be sent (again), from the record as it is now.
  Future<void> _requeue(SyncEntity e, String id) async {
    final row = await _outboxRow(e, id);
    if (row == null) {
      await _enqueue(e, id);
      return;
    }
    await (_db.update(
      _db.syncOutboxTable,
    )..where((o) => o.seq.equals(row.seq))).write(
      SyncOutboxTableCompanion(
        state: const Value('pending'),
        generation: Value(row.generation + 1),
        sentChangeId: const Value(null),
        sentGeneration: const Value(null),
        sentChange: const Value(null),
        lastError: const Value(null),
      ),
    );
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

  /// Writes [r] here; false when skipped. [force] (the user or a rule chose
  /// the server's version) writes it over a local change and whatever
  /// version this device has. A deletion at server version 0 is one the
  /// server no longer holds (its tombstone was dropped, ADR-054): the
  /// record is left without a server version.
  Future<bool> _applyOne(
    SyncEntity e,
    RemoteRecord r, {
    bool force = false,
  }) async {
    if (!force) {
      final held = await _outboxRow(e, r.id);
      if (held != null) {
        if (held.state != 'pending') {
          await _recordIssue(
            e,
            r.id,
            kind: held.state,
            remotePayload: r.payload,
            remoteVersion: r.serverVersion,
            remoteDeleted: r.deleted,
            remoteHlc: r.hlc,
          );
        }
        return false;
      }
      final have = await _serverVersionOf(e, r.id);
      if (have != null && have >= r.serverVersion && r.serverVersion > 0) {
        return false;
      }
    }
    final version = r.serverVersion > 0 ? r.serverVersion : null;
    _touched.addAll(_tablesOf(e));
    await _rememberAgreed(
      e,
      r.id,
      r.serverVersion,
      r.deleted ? null : r.payload,
    );

    if (r.deleted) {
      if (e == SyncEntity.settings) {
        await _setState('settings_server_version', version?.toString());
      } else if ((e == SyncEntity.account || e == SyncEntity.category) &&
          await _stillUsed(e, r.id)) {
        // Deleted on another device while a transaction here uses it
        // (CLOUD_SYNC_ARCHITECTURE §5): archived instead, and sent back
        // so every device archives it (as new when the server no longer
        // holds it).
        await _db.customStatement(
          'UPDATE ${e.table} SET is_archived = 1, updated_at = MAX(updated_at, '
          '?), server_version = ? WHERE id = ?',
          [_clock.nowMillis(), version, r.id],
        );
        await _requeue(e, r.id);
      } else if (version == null) {
        // Its time is gone with the tombstone: now, never before the last
        // edit here.
        await _db.customStatement(
          'UPDATE ${e.table} SET deleted_at = COALESCE(deleted_at, '
          'MAX(updated_at, ?)), updated_at = MAX(updated_at, ?), '
          'server_version = NULL WHERE id = ?',
          [_clock.nowMillis(), _clock.nowMillis(), r.id],
        );
      } else {
        // A deletion carries no data: its time is the deleting device's
        // edit time, from the change's HLC (approximate, ADR-045).
        final (wall, _) = _parseHlc(r.hlc);
        final at = wall > 0 ? wall : _clock.nowMillis();
        await _db.customStatement(
          'UPDATE ${e.table} SET deleted_at = COALESCE(deleted_at, ?), '
          'updated_at = MAX(updated_at, ?), server_version = ? WHERE id = ?',
          [at, at, version, r.id],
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

  /// Whether a live transaction here posts to account or category [id].
  Future<bool> _stillUsed(SyncEntity e, String id) async =>
      await _db
          .customSelect(
            'SELECT 1 FROM ledger_entries WHERE '
            '${e == SyncEntity.account ? 'account_id' : 'category_id'} = ? '
            'AND is_live = 1 LIMIT 1',
            variables: [Variable(id)],
          )
          .getSingleOrNull() !=
      null;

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

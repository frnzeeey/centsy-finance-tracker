import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';
import '../../categories/domain/default_categories.dart';
import '../../ledger/application/ledger_integrity_service.dart';
import 'sync_api.dart';
import 'sync_store.dart';

/// What the account holds, read in full before a device with its own data
/// joins it (ACCOUNT_AND_AUTHENTICATION §3 step 4, M5.5).
final class CloudLook {
  const CloudLook({
    required this.records,
    required this.cursor,
    required this.profileId,
  });

  /// Every record on the account (deletions included), in pull order.
  final List<RemoteRecord> records;

  /// The pull cursor after [records].
  final int cursor;

  /// The account's profile; null when the account holds none.
  final String? profileId;

  /// Whether the account holds a profile other than [localProfileId]:
  /// joining it needs one of the choices of §4.
  bool holdsOtherProfile(String localProfileId) =>
      profileId != null && profileId != localProfileId;

  Iterable<Map<String, Object?>> live(SyncEntity e) sync* {
    for (final r in records) {
      if (r.entity == e.wire && !r.deleted && r.payload != null) {
        yield r.payload!;
      }
    }
  }
}

enum MergeKind { account, category }

/// A record of this device and one of the account that look the same: the
/// same name and currency (and kind) for accounts, the same name and type
/// for categories (ADR-050).
final class MergeMatch {
  const MergeMatch({
    required this.kind,
    required this.localId,
    required this.cloudId,
    required this.name,
    required this.automatic,
    this.detail,
    this.parentLocalId,
  });

  final MergeKind kind;
  final String localId;
  final String cloudId;

  /// The account's name on the account.
  final String name;

  /// Combined without asking: the equity categories every profile has,
  /// and starter categories still under their starter name.
  final bool automatic;

  /// An account's currency code; a category's kind (`expense`, `income`).
  final String? detail;

  /// A subcategory's parent here: it combines only when its parent does.
  final String? parentLocalId;
}

/// What a merge can combine (ACCOUNT_AND_AUTHENTICATION §4 "Merge both").
final class MergePlan {
  const MergePlan({
    required this.localProfileId,
    required this.cloudProfileId,
    required this.matches,
  });

  final String localProfileId;
  final String cloudProfileId;
  final List<MergeMatch> matches;

  Iterable<MergeMatch> get automatic => matches.where((m) => m.automatic);

  /// The matches the user ticks one by one.
  Iterable<MergeMatch> get offered => matches.where((m) => !m.automatic);
}

/// What a merge copied into the new database.
final class MergeSummary {
  const MergeSummary({
    required this.copied,
    required this.combinedAccounts,
    required this.combinedCategories,
    required this.skippedRates,
  });

  /// Rows of this device copied, by table.
  final Map<String, int> copied;
  final int combinedAccounts;
  final int combinedCategories;

  /// This device's exchange rates for a pair and day the account already
  /// has a rate for (the account's is kept).
  final int skippedRates;
}

/// The new database did not come out as expected; it is thrown away and
/// nothing on this device changes. [detail] is for logs; it holds no
/// financial data.
final class MigrationCheckException implements Exception {
  const MigrationCheckException(this.detail);
  final String detail;
  @override
  String toString() => 'MigrationCheckException($detail)';
}

/// Builds the database a device continues with after joining an account
/// that holds another device's data (M5.5, ADR-050): [target] is a new,
/// empty database; [source] is this device's, which is only read.
///
/// [fillFromCloud] writes the account's records into [target] as a sync
/// would, with this device's own device settings and sync identity.
/// [addLocal] then copies this device's records into the account's profile
/// ("Merge both"), so the capture triggers queue each for upload. Without
/// [addLocal] the result is "Use cloud data on this device".
class MigrationBuilder {
  MigrationBuilder({
    required this.source,
    required this.target,
    required Clock clock,
    required IdGenerator ids,
  }) : _store = SyncStore(target, clock: clock, ids: ids);

  final CentsyDatabase source;
  final CentsyDatabase target;
  final SyncStore _store;

  /// Device settings (theme, onboarding, lock…), the device id and clock,
  /// then every record of [look] for [userId].
  Future<ApplyReport> fillFromCloud(CloudLook look, String userId) async {
    for (final row in await _rows(
      source,
      "SELECT * FROM app_settings WHERE scope = 'device'",
    )) {
      await _insert(target, 'app_settings', row);
    }
    for (final row in await _rows(
      source,
      "SELECT * FROM sync_state WHERE key IN ('device_id', 'hlc')",
    )) {
      await _insert(target, 'sync_state', row);
    }
    await _store.link(userId);
    return _store.applyPulled(look.records, nextCursor: look.cursor);
  }

  /// The matches between [localProfileId] here and the account's profile.
  static Future<MergePlan> plan(
    CentsyDatabase source,
    CloudLook look,
    String localProfileId,
  ) async {
    final cloudProfile = look.profileId;
    if (cloudProfile == null) throw StateError('The account has no profile');
    final matches = <MergeMatch>[];

    // Accounts: same name, kind and currency, live and in use on both,
    // without a debt record or reconciliations on either side (those
    // belong to one account's statements and terms).
    final cloudDebts = {
      for (final d in look.live(SyncEntity.debt)) d['account_id'],
    };
    final cloudReconciled = {
      for (final r in look.live(SyncEntity.reconciliation)) r['account_id'],
    };
    final cloudAccounts = [
      for (final a in look.live(SyncEntity.account))
        if (a['deleted_at'] == null &&
            _isFalse(a['is_archived']) &&
            !cloudDebts.contains(a['id']) &&
            !cloudReconciled.contains(a['id']))
          a,
    ];
    final usedCloud = <String>{};
    for (final a in await _rows(
      source,
      'SELECT id, name, kind, currency_code FROM accounts a '
      'WHERE profile_id = ? AND deleted_at IS NULL AND is_archived = 0 '
      'AND NOT EXISTS (SELECT 1 FROM debts d WHERE d.account_id = a.id) '
      'AND NOT EXISTS (SELECT 1 FROM reconciliations r '
      'WHERE r.account_id = a.id) ORDER BY sort_order, created_at',
      [localProfileId],
    )) {
      final twin = cloudAccounts.where(
        (c) =>
            !usedCloud.contains(c['id']) &&
            _sameName(c['name'], a['name']) &&
            c['kind'] == a['kind'] &&
            c['currency_code'] == a['currency_code'],
      );
      if (twin.isEmpty) continue;
      final c = twin.first;
      usedCloud.add(c['id']! as String);
      matches.add(
        MergeMatch(
          kind: MergeKind.account,
          localId: a['id']! as String,
          cloudId: c['id']! as String,
          name: c['name']! as String,
          detail: a['currency_code'] as String?,
          automatic: false,
        ),
      );
    }

    // Categories: the equity ones by their key; others by name and kind
    // at the same level, a subcategory only under a matched parent.
    final cloudCategories = [
      for (final c in look.live(SyncEntity.category))
        if (c['deleted_at'] == null && _isFalse(c['is_archived'])) c,
    ];
    final localCategories = await _rows(
      source,
      'SELECT id, name, kind, parent_id, system_key FROM categories '
      'WHERE profile_id = ? AND deleted_at IS NULL AND is_archived = 0 '
      'ORDER BY parent_id IS NOT NULL, sort_order, created_at',
      [localProfileId],
    );
    final cloudOf = <String, String>{}; // local category → its match
    for (final l in localCategories) {
      final Iterable<Map<String, Object?>> twin;
      final bool automatic;
      if (l['system_key'] != null) {
        twin = cloudCategories.where((c) => c['system_key'] == l['system_key']);
        automatic = true;
      } else {
        final parent = l['parent_id'] as String?;
        if (parent != null && !cloudOf.containsKey(parent)) continue;
        twin = cloudCategories.where(
          (c) =>
              c['system_key'] == null &&
              c['kind'] == l['kind'] &&
              _sameName(c['name'], l['name']) &&
              c['parent_id'] == (parent == null ? null : cloudOf[parent]),
        );
        automatic = _isStarter(
          l['name']! as String,
          l['kind']! as String,
          parent == null
              ? null
              : localCategories.firstWhere((p) => p['id'] == parent)['name']
                    as String?,
        );
      }
      final c = twin.where((c) => !usedCloud.contains(c['id'])).firstOrNull;
      if (c == null) continue;
      usedCloud.add(c['id']! as String);
      cloudOf[l['id']! as String] = c['id']! as String;
      matches.add(
        MergeMatch(
          kind: MergeKind.category,
          localId: l['id']! as String,
          cloudId: c['id']! as String,
          name: c['name']! as String,
          detail: l['kind'] as String?,
          automatic: automatic,
          parentLocalId: l['parent_id'] as String?,
        ),
      );
    }
    return MergePlan(
      localProfileId: localProfileId,
      cloudProfileId: cloudProfile,
      matches: matches,
    );
  }

  /// Copies every record of [plan]'s local profile into the account's
  /// profile in [target] (after [fillFromCloud]). The automatic matches
  /// and the offered ones in [chosen] (local ids) are combined: this
  /// device's postings, budget lines, goals and recurring items move to the
  /// account's record and this device's copy is not kept. Then checks that
  /// every account's balance is the sum of what both sides had.
  Future<MergeSummary> addLocal(
    MergePlan plan, {
    Set<String> chosen = const {},
  }) async {
    final local = plan.localProfileId;
    final account = <String, String>{};
    final category = <String, String>{};
    for (final m in plan.matches) {
      if (!m.automatic && !chosen.contains(m.localId)) continue;
      if (m.kind == MergeKind.account) {
        account[m.localId] = m.cloudId;
      } else if (m.parentLocalId == null ||
          category.containsKey(m.parentLocalId)) {
        // Matches come parents first.
        category[m.localId] = m.cloudId;
      }
    }

    final before = await _balances(target);
    final transactionsBefore = await _count(target, 'transactions');
    final copied = <String, int>{};
    var skippedRates = 0;

    Future<void> copy(
      String table,
      String where, {
      String order = 'created_at',
      bool Function(Map<String, Object?> row)? skip,
    }) async {
      var n = 0;
      for (final row in await _rows(
        source,
        'SELECT * FROM $table WHERE $where ORDER BY $order',
        [local],
      )) {
        if (skip != null && skip(row)) continue;
        await _insert(target, table, _remap(row, account, category, plan));
        n++;
      }
      copied[table] = n;
    }

    String ofProfile(String column) =>
        '$column IN (SELECT id FROM ${switch (column) {
          'budget_id' => 'budgets',
          'goal_id' => 'savings_goals',
          'transaction_id' => 'transactions',
          _ => 'attachments',
        }} WHERE profile_id = ?)';

    await target.transaction(() async {
      await copy(
        'categories',
        'profile_id = ?',
        order: 'parent_id IS NOT NULL, created_at',
        skip: (r) => category.containsKey(r['id']),
      );
      await copy(
        'accounts',
        'profile_id = ?',
        skip: (r) => account.containsKey(r['id']),
      );
      await copy('debts', 'profile_id = ?');
      final rates = {
        for (final r in await _rows(
          target,
          'SELECT base_code, quote_code, as_of FROM exchange_rates '
          'WHERE deleted_at IS NULL',
        ))
          '${r['base_code']}/${r['quote_code']}/${r['as_of']}',
      };
      await copy(
        'exchange_rates',
        'profile_id = ?',
        skip: (r) {
          final taken =
              r['deleted_at'] == null &&
              rates.contains(
                '${r['base_code']}/${r['quote_code']}/${r['as_of']}',
              );
          if (taken) skippedRates++;
          return taken;
        },
      );
      await copy('budgets', 'profile_id = ?');
      await copy('budget_lines', ofProfile('budget_id'));
      await copy('savings_goals', 'profile_id = ?');
      await copy('goal_allocations', ofProfile('goal_id'));
      await copy('recurring_templates', 'profile_id = ?');
      // Completed reconciliations before the entries they hold.
      await copy('reconciliations', 'profile_id = ?');
      await copy(
        'transactions',
        'profile_id = ?',
        order: 'refund_of_id IS NOT NULL, created_at',
      );
      await copy(
        'ledger_entries',
        ofProfile('transaction_id'),
        order: 'transaction_id, line_no',
      );
      await copy('attachments', 'profile_id = ?');
      await copy(
        'attachment_contents',
        ofProfile('attachment_id'),
        order: 'attachment_id',
      );

      // The account's settings win; this device's fill only the gaps.
      final set = {
        for (final r in await _rows(
          target,
          "SELECT key FROM app_settings WHERE scope = 'profile'",
        ))
          r['key'],
      };
      for (final row in await _rows(
        source,
        "SELECT * FROM app_settings WHERE scope = 'profile'",
      )) {
        if (!set.contains(row['key'])) {
          await _insert(target, 'app_settings', row);
        }
      }

      await _check(
        before: before,
        transactionsBefore: transactionsBefore,
        local: local,
        account: account,
      );
    });
    return MergeSummary(
      copied: copied,
      combinedAccounts: account.length,
      combinedCategories: category.length,
      skippedRates: skippedRates,
    );
  }

  /// Every account's balance in [target] is what the account had plus
  /// what this device had (combined accounts add up); every transaction
  /// arrived; and the full data check passes.
  Future<void> _check({
    required Map<String, int> before,
    required int transactionsBefore,
    required String local,
    required Map<String, String> account,
  }) async {
    final expected = {...before};
    final mine = await _balances(
      source,
      where: 'account_id IN (SELECT id FROM accounts WHERE profile_id = ?)',
      args: [local],
    );
    mine.forEach((id, minor) {
      final into = account[id] ?? id;
      expected[into] = (expected[into] ?? 0) + minor;
    });
    final got = await _balances(target);
    for (final id in {...expected.keys, ...got.keys}) {
      if ((expected[id] ?? 0) != (got[id] ?? 0)) {
        throw MigrationCheckException('balance differs for account $id');
      }
    }
    final localTransactions =
        (await _rows(
              source,
              'SELECT COUNT(*) AS n FROM transactions WHERE profile_id = ?',
              [local],
            )).single['n']!
            as int;
    if (await _count(target, 'transactions') !=
        transactionsBefore + localTransactions) {
      throw const MigrationCheckException('transaction count differs');
    }
    await requireHealthy(target);
  }

  /// Throws [MigrationCheckException] when the full data check finds
  /// problems in [db].
  static Future<void> requireHealthy(CentsyDatabase db) async {
    final report = await LedgerIntegrityService(db).check();
    if (!report.isHealthy) {
      throw MigrationCheckException('data check: $report');
    }
  }

  static Map<String, Object?> _remap(
    Map<String, Object?> row,
    Map<String, String> account,
    Map<String, String> category,
    MergePlan plan,
  ) {
    final out = <String, Object?>{};
    row.forEach((column, value) {
      out[column] = switch (column) {
        'profile_id' when value == plan.localProfileId => plan.cloudProfileId,
        'server_version' => null,
        'account_id' ||
        'to_account_id' ||
        'linked_account_id' => account[value] ?? value,
        'category_id' || 'parent_id' => category[value] ?? value,
        _ => value,
      };
    });
    return out;
  }

  static Future<Map<String, int>> _balances(
    CentsyDatabase db, {
    String where = '1',
    List<Object?> args = const [],
  }) async => {
    for (final r in await _rows(
      db,
      'SELECT account_id, SUM(amount_minor) AS minor FROM ledger_entries '
      'WHERE is_live = 1 AND account_id IS NOT NULL AND $where '
      'GROUP BY account_id',
      args,
    ))
      r['account_id']! as String: r['minor']! as int,
  };

  static Future<int> _count(CentsyDatabase db, String table) async =>
      (await _rows(db, 'SELECT COUNT(*) AS n FROM $table')).single['n']! as int;

  static Future<List<Map<String, Object?>>> _rows(
    CentsyDatabase db,
    String sql, [
    List<Object?> args = const [],
  ]) async => [
    for (final r
        in await db
            .customSelect(
              sql,
              variables: [for (final a in args) Variable<String>(a! as String)],
            )
            .get())
      {...r.data},
  ];

  static Future<void> _insert(
    CentsyDatabase db,
    String table,
    Map<String, Object?> row,
  ) {
    final columns = row.keys.toList();
    return db.customStatement(
      'INSERT INTO $table (${columns.map((c) => '"$c"').join(', ')}) '
      'VALUES (${List.filled(columns.length, '?').join(', ')})',
      [for (final c in columns) row[c]],
    );
  }

  static bool _isFalse(Object? v) => v == null || v == false || v == 0;

  static String _norm(Object? name) => (name as String? ?? '')
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ');

  static bool _sameName(Object? a, Object? b) => _norm(a) == _norm(b);

  /// Whether [name] is a starter category of [kind] at this level (under
  /// the starter named [parent], or top level when null).
  static bool _isStarter(String name, String kind, String? parent) {
    final k = CategoryKind.values.where((v) => v.code == kind).firstOrNull;
    if (k == null) return false;
    for (final top in DefaultCategories.of(k)) {
      if (parent == null) {
        if (_sameName(top.name, name)) return true;
      } else if (_sameName(top.name, parent)) {
        if (top.children.any((c) => _sameName(c.name, name))) return true;
      }
    }
    return false;
  }
}

import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../core/database/centsy_database.dart';

/// What kind of inconsistency was found.
enum IntegrityIssueKind {
  /// Postings of a transaction do not sum to zero for some currency (L1).
  unbalancedTransaction,

  /// A transaction has fewer than two postings.
  tooFewPostings,

  /// A posting whose transaction, account or category row does not exist.
  orphanPosting,

  /// A live transaction posts to a soft-deleted account.
  postingToDeletedAccount,

  /// A live transaction posts to a soft-deleted category.
  postingToDeletedCategory,

  /// An account posting in a currency other than the account's.
  currencyMismatch,

  /// A posting's `occurred_on`/`is_live` copy disagrees with its transaction.
  copyMismatch,

  /// A posting references an account or category of another profile.
  crossProfilePosting,

  /// A profile lacks one of its system (equity) categories.
  missingSystemCategory,

  /// A category's parent is nested, system, of another kind or profile.
  invalidCategoryNesting,

  /// A live attachment whose bytes are missing (schema v9).
  attachmentWithoutContent,

  /// Bytes left behind by a removed attachment (schema v9).
  orphanAttachmentContent,

  /// `PRAGMA foreign_key_check` reported a violation.
  foreignKeyViolation,

  /// `PRAGMA quick_check` reported structural corruption.
  storageCorruption,
}

/// One problem. Carries identifiers only, never amounts, payees or memos,
/// so a report is safe to log or show in a support screen.
final class IntegrityIssue {
  const IntegrityIssue(this.kind, this.table, this.rowId);
  final IntegrityIssueKind kind;
  final String table;
  final String rowId;

  @override
  String toString() => '${kind.name}($table:$rowId)';
}

final class IntegrityReport {
  IntegrityReport(this.issues, this.elapsed);
  final List<IntegrityIssue> issues;
  final Duration elapsed;

  bool get isHealthy => issues.isEmpty;

  Set<IntegrityIssueKind> get kinds => {for (final i in issues) i.kind};

  @override
  String toString() => isHealthy
      ? 'IntegrityReport(healthy, ${elapsed.inMilliseconds}ms)'
      : 'IntegrityReport(${issues.length} issues: ${kinds.map((k) => k.name).join(', ')})';
}

/// Thrown by [LedgerIntegrityService.requireHealthy]. Callers must stop the
/// operation (backup, sync upload, migration) and surface the report; the
/// checker never repairs anything (FINANCIAL_ENGINE §7).
final class LedgerIntegrityException implements Exception {
  const LedgerIntegrityException(this.report);
  final IntegrityReport report;
  @override
  String toString() => 'LedgerIntegrityException: $report';
}

/// How much to verify.
enum IntegrityCheckDepth {
  /// Logical ledger checks only. Intended for app start, run in the
  /// background (never blocking the UI).
  ledgerOnly,

  /// Ledger checks plus SQLite `quick_check` and `foreign_key_check` (reads
  /// and decrypts the whole file). Required before backups, after restores
  /// and migrations, and before guest→cloud upload.
  full,
}

/// Read-only verification of the whole database (all profiles).
///
/// Never modifies data; callers stop the operation and surface the report
/// (FINANCIAL_ENGINE §7).
class LedgerIntegrityService {
  LedgerIntegrityService(this._db);

  final CentsyDatabase _db;

  /// At most this many issues are reported per kind (a corrupted database
  /// can produce millions).
  static const maxIssuesPerKind = 100;

  /// Rowids per query in the passes over every transaction and posting
  /// (M7.3): about 75 ms of work at
  /// 200,000 transactions on the host, the longest a screen waits for it.
  @visibleForTesting
  static int postingChunk = 20000;

  /// Every posting with its flags; the caller adds the rowid range, closes
  /// the parenthesis and keeps the flagged rows.
  static const _postingFlags = '''
      SELECT id, orphan, copy, currency, cross_profile, dead_account, dead_category FROM (
        SELECT e.id AS id,
          (t.id IS NULL
            OR (e.account_id IS NOT NULL AND a.id IS NULL)
            OR (e.category_id IS NOT NULL AND c.id IS NULL)) AS orphan,
          (t.id IS NOT NULL AND (e.occurred_on IS NOT t.occurred_on
            OR e.is_live IS NOT (t.deleted_at IS NULL))) AS copy,
          (a.id IS NOT NULL AND e.currency_code <> a.currency_code) AS currency,
          (t.id IS NOT NULL AND (a.profile_id <> t.profile_id
            OR c.profile_id <> t.profile_id)) IS 1 AS cross_profile,
          (t.deleted_at IS NULL AND t.id IS NOT NULL
            AND a.deleted_at IS NOT NULL) AS dead_account,
          (t.deleted_at IS NULL AND t.id IS NOT NULL
            AND c.deleted_at IS NOT NULL) AS dead_category
        FROM ledger_entries e
        LEFT JOIN transactions t ON t.id = e.transaction_id
        LEFT JOIN accounts a ON a.id = e.account_id
        LEFT JOIN categories c ON c.id = e.category_id''';

  Future<IntegrityReport> check({
    IntegrityCheckDepth depth = IntegrityCheckDepth.full,
  }) async {
    final sw = Stopwatch()..start();
    final issues = _IssueCollector();
    const corrupt = IntegrityIssue(
      IntegrityIssueKind.storageCorruption,
      'database',
      '',
    );
    try {
      if (depth == IntegrityCheckDepth.full) {
        // Structural check first: on a damaged file the logical checks are
        // meaningless (and may throw).
        final quick = await _db.customSelect('PRAGMA quick_check').get();
        if (quick.length != 1 || quick.single.data.values.first != 'ok') {
          return IntegrityReport(const [corrupt], sw.elapsed);
        }
        final fk = await _db.customSelect('PRAGMA foreign_key_check').get();
        for (final r in fk) {
          issues.add(
            IntegrityIssueKind.foreignKeyViolation,
            r.read<String>('table'),
            '${r.data['rowid']}',
          );
        }
      }
      await _ledgerChecks(issues);
    } on Exception {
      // "database disk image is malformed" and similar: report, never crash.
      issues.issues.add(corrupt);
    }
    return IntegrityReport(List.unmodifiable(issues.issues), sw.elapsed);
  }

  /// Runs [check] and throws [LedgerIntegrityException] if unhealthy.
  Future<IntegrityReport> requireHealthy({
    IntegrityCheckDepth depth = IntegrityCheckDepth.full,
  }) async {
    final report = await check(depth: depth);
    if (!report.isHealthy) throw LedgerIntegrityException(report);
    return report;
  }

  Future<void> _ledgerChecks(_IssueCollector issues) async {
    Future<void> ids(IntegrityIssueKind kind, String table, String sql) async {
      for (final r in await _db.customSelect(sql).get()) {
        issues.add(kind, table, '${r.data.values.first}');
      }
    }

    // The three passes over every transaction or posting run in chunks of
    // [postingChunk] rowids (M7.3): the database runs one query at a time,
    // and as single statements they held it for up to 1.1 s at 200,000
    // transactions, so a screen opened during the start-up check waited.
    // Rowids are integers, so chunks are fixed steps up to the largest
    // (gaps from deletions only make a chunk smaller); nothing is read to
    // find a chunk's end.
    //
    // [rows] is one chunk's query: rowids after its first variable, up to
    // its second. Stops once [enough] rows are found.
    Future<List<QueryRow>> inChunks({
      required String table,
      required String Function(int limit) rows,
      required int enough,
    }) async {
      final last =
          (await _db
                  .customSelect('SELECT max(rowid) AS m FROM $table')
                  .getSingle())
              .read<int?>('m') ??
          0;
      final found = <QueryRow>[];
      for (
        var after = 0;
        after < last && found.length < enough;
        after += postingChunk
      ) {
        found.addAll(
          await _db
              .customSelect(
                rows(enough - found.length),
                variables: [
                  Variable.withInt(after),
                  Variable.withInt(after + postingChunk),
                ],
              )
              .get(),
        );
      }
      return found;
    }

    // L1 per transaction and currency, including deleted transactions
    // (they can be restored) and postings whose transaction is missing.
    // One sequential pass (NOT INDEXED: ~5x faster than walking the
    // (transaction_id, line_no) index with a row lookup per posting), by
    // ranges of rowid. Each range returns its non-zero sums; a transaction
    // cut by a range edge has a part in each, added up here, so what is
    // still non-zero at the end is exactly what one pass reports.
    final sums = <(String, String), int>{};
    for (final r in await inChunks(
      table: 'ledger_entries',
      rows: (limit) =>
          'SELECT transaction_id AS tx, currency_code AS cur, '
          'SUM(amount_minor) AS s FROM ledger_entries NOT INDEXED '
          'WHERE rowid > ? AND rowid <= ? '
          'GROUP BY transaction_id, currency_code HAVING SUM(amount_minor) <> 0',
      enough: 1 << 62,
    )) {
      final key = (r.read<String>('tx'), r.read<String>('cur'));
      sums[key] = (sums[key] ?? 0) + r.read<int>('s');
    }
    final unbalanced = {
      for (final e in sums.entries)
        if (e.value != 0) e.key.$1,
    }.toList()..sort();
    for (final id in unbalanced.take(maxIssuesPerKind)) {
      issues.add(IntegrityIssueKind.unbalancedTransaction, 'transactions', id);
    }
    // Index-only count per transaction, by ranges of rowid.
    for (final r in await inChunks(
      table: 'transactions',
      rows: (limit) =>
          'SELECT t.id FROM transactions t WHERE t.rowid > ? AND t.rowid <= ? '
          'AND (SELECT count(*) FROM ledger_entries e '
          'WHERE e.transaction_id = t.id) < 2 LIMIT $limit',
      enough: maxIssuesPerKind,
    )) {
      issues.add(
        IntegrityIssueKind.tooFewPostings,
        'transactions',
        r.read<String>('id'),
      );
    }

    // One pass over all postings, by ranges of rowid; each flag reported
    // independently.
    final rows = await inChunks(
      table: 'ledger_entries',
      rows: (limit) =>
          '$_postingFlags WHERE e.rowid > ? AND e.rowid <= ? '
          ') WHERE orphan OR copy OR currency OR cross_profile '
          'OR dead_account OR dead_category LIMIT $limit',
      enough: 10000,
    );
    const flags = {
      'orphan': IntegrityIssueKind.orphanPosting,
      'copy': IntegrityIssueKind.copyMismatch,
      'currency': IntegrityIssueKind.currencyMismatch,
      'cross_profile': IntegrityIssueKind.crossProfilePosting,
      'dead_account': IntegrityIssueKind.postingToDeletedAccount,
      'dead_category': IntegrityIssueKind.postingToDeletedCategory,
    };
    for (final r in rows) {
      for (final f in flags.entries) {
        if (r.readNullable<int>(f.key) == 1) {
          issues.add(f.value, 'ledger_entries', r.read<String>('id'));
        }
      }
    }

    await ids(
      IntegrityIssueKind.missingSystemCategory,
      'profiles',
      'SELECT p.id FROM profiles p WHERE ('
          'SELECT count(DISTINCT c.system_key) FROM categories c '
          'WHERE c.profile_id = p.id AND c.system_key IS NOT NULL '
          'AND c.deleted_at IS NULL) < 3 LIMIT $maxIssuesPerKind',
    );
    await ids(
      IntegrityIssueKind.invalidCategoryNesting,
      'categories',
      'SELECT c.id FROM categories c JOIN categories p ON p.id = c.parent_id '
          'WHERE p.parent_id IS NOT NULL OR p.kind <> c.kind '
          'OR p.profile_id <> c.profile_id OR p.system_key IS NOT NULL '
          'LIMIT $maxIssuesPerKind',
    );

    // Attachments (schema v9): bytes exist exactly while the attachment is
    // live. Sizes are enforced by a trigger, and damaged bytes are caught
    // by the cipher's page check and by the SHA-256 on every read, so the
    // bytes themselves are not read here.
    await ids(
      IntegrityIssueKind.attachmentWithoutContent,
      'attachments',
      'SELECT a.id FROM attachments a WHERE a.deleted_at IS NULL AND NOT '
          'EXISTS (SELECT 1 FROM attachment_contents c '
          'WHERE c.attachment_id = a.id) LIMIT $maxIssuesPerKind',
    );
    await ids(
      IntegrityIssueKind.orphanAttachmentContent,
      'attachment_contents',
      'SELECT c.attachment_id FROM attachment_contents c '
          'LEFT JOIN attachments a ON a.id = c.attachment_id '
          'WHERE a.id IS NULL OR a.deleted_at IS NOT NULL '
          'LIMIT $maxIssuesPerKind',
    );
  }
}

/// Collects issues, capping each kind at
/// [LedgerIntegrityService.maxIssuesPerKind].
final class _IssueCollector {
  final issues = <IntegrityIssue>[];
  final _counts = <IntegrityIssueKind, int>{};

  void add(IntegrityIssueKind kind, String table, String rowId) {
    final n = _counts[kind] ?? 0;
    if (n >= LedgerIntegrityService.maxIssuesPerKind) return;
    _counts[kind] = n + 1;
    issues.add(IntegrityIssue(kind, table, rowId));
  }
}

import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';
import '../../entitlements/entitlement_service.dart';
import '../../ledger/data/ledger_repository.dart';

/// Why a recurring-template write was refused.
enum RecurringViolation {
  /// Name empty or longer than 100 characters.
  invalidName,

  /// Amount zero, negative, or not in the account's currency.
  invalidAmount,

  /// Type other than expense, income or transfer; or accounts and category
  /// that don't fit it (the engine's own rules for recording it).
  invalidDetails,

  /// Ends before it starts, never occurs, or a reminder outside 0..30 days.
  invalidSchedule,

  /// No live template with that id in the profile.
  notFound,

  /// The plan's limit of active templates is reached (EntitlementService).
  limitReached,

  /// The occurrence asked for is no longer the next one (already recorded
  /// or skipped, perhaps in another window).
  notDue,
}

final class RecurringValidationException implements Exception {
  const RecurringValidationException(this.violation, [this.detail]);
  final RecurringViolation violation;

  /// The engine's reason, for [RecurringViolation.invalidDetails].
  final LedgerViolation? detail;

  @override
  String toString() => 'RecurringValidationException(${violation.name})';
}

/// What a template records and when; the same for create and edit.
final class RecurringInput {
  const RecurringInput({
    required this.name,
    required this.type,
    required this.accountId,
    required this.amount,
    required this.rule,
    required this.startsOn,
    this.toAccountId,
    this.categoryId,
    this.payee,
    this.memo,
    this.endsOn,
    this.autoPost = false,
    this.remindDaysBefore,
  });

  final String name;

  /// expense, income or transfer.
  final TransactionType type;
  final String accountId;
  final String? toAccountId;
  final String? categoryId;
  final Money amount;
  final String? payee;
  final String? memo;
  final RecurrenceRule rule;
  final CalendarDate startsOn;
  final CalendarDate? endsOn;
  final bool autoPost;
  final int? remindDaysBefore;
}

/// A live template with the names it shows.
final class RecurringTemplate {
  const RecurringTemplate({
    required this.id,
    required this.input,
    required this.nextDueOn,
    required this.isPaused,
    required this.accountName,
    this.toAccountName,
    this.categoryName,
    this.categoryIcon,
    this.missingReference = false,
  });

  final String id;
  final RecurringInput input;

  /// The next occurrence not yet recorded or skipped; null once ended.
  final CalendarDate? nextDueOn;
  final bool isPaused;
  final String accountName;
  final String? toAccountName;
  final String? categoryName;
  final String? categoryIcon;

  /// An account or the category was deleted: occurrences can't be
  /// recorded until the template is edited.
  final bool missingReference;

  String get name => input.name;
  TransactionType get type => input.type;
  Money get amount => input.amount;
  bool get autoPost => input.autoPost;
  RecurringSchedule get schedule => RecurringSchedule(
    rule: input.rule,
    startsOn: input.startsOn,
    endsOn: input.endsOn,
  );
  bool get ended => nextDueOn == null;

  /// Counted against the plan's limit.
  bool get active => !isPaused && !ended;

  /// The transaction for the occurrence recorded on [on], for [amount]
  /// (default: the template's).
  TransactionDraft draft(CalendarDate on, {Money? amount}) =>
      draftOf(input, on, amount: amount);
}

/// [input] as the engine draft recorded on [on].
TransactionDraft draftOf(
  RecurringInput input,
  CalendarDate on, {
  Money? amount,
}) {
  final value = amount ?? input.amount;
  return switch (input.type) {
    TransactionType.expense => ExpenseDraft(
      accountId: input.accountId,
      lines: [CategoryLine(input.categoryId ?? '', value)],
      occurredOn: on,
      payee: input.payee,
      memo: input.memo,
    ),
    TransactionType.income => IncomeDraft(
      accountId: input.accountId,
      lines: [CategoryLine(input.categoryId ?? '', value)],
      occurredOn: on,
      payee: input.payee,
      memo: input.memo,
    ),
    TransactionType.transfer => TransferDraft(
      fromAccountId: input.accountId,
      toAccountId: input.toAccountId ?? '',
      amount: value,
      occurredOn: on,
      payee: input.payee,
      memo: input.memo,
    ),
    _ => throw const RecurringValidationException(
      RecurringViolation.invalidDetails,
    ),
  };
}

/// Recurring templates (schema v4). Occurrences are written by
/// RecurringService through the ledger.
class RecurringRepository {
  RecurringRepository(
    this._db,
    this._ledger, {
    required this._clock,
    required this._ids,
    this._entitlements = const EntitlementService(),
  });

  final CentsyDatabase _db;
  final LedgerRepository _ledger;
  final Clock _clock;
  final IdGenerator _ids;
  final EntitlementService _entitlements;

  static const _select =
      'SELECT r.*, a.name AS account_name, '
      'a.deleted_at IS NOT NULL AS account_gone, '
      'b.name AS to_account_name, b.deleted_at IS NOT NULL AS to_account_gone, '
      'c.name AS category_name, c.icon AS category_icon, '
      'c.deleted_at IS NOT NULL AS category_gone '
      'FROM recurring_templates r JOIN accounts a ON a.id = r.account_id '
      'LEFT JOIN accounts b ON b.id = r.to_account_id '
      'LEFT JOIN categories c ON c.id = r.category_id ';

  /// Live templates of the profile: next due first, ended ones last.
  Stream<List<RecurringTemplate>> watch(String profileId) => _db
      .customSelect(
        '$_select WHERE r.profile_id = ? AND r.deleted_at IS NULL '
        'ORDER BY r.next_due_on IS NULL, r.next_due_on, r.name, r.id',
        variables: [Variable.withString(profileId)],
        readsFrom: {
          _db.recurringTemplateTable,
          _db.accountTable,
          _db.categoryTable,
        },
      )
      .watch()
      .map((rows) => [for (final r in rows) _template(r)]);

  /// The live template [id], or null.
  Future<RecurringTemplate?> find(String profileId, String id) async {
    final row = await _db
        .customSelect(
          '$_select WHERE r.id = ? AND r.profile_id = ? '
          'AND r.deleted_at IS NULL',
          variables: [Variable.withString(id), Variable.withString(profileId)],
        )
        .getSingleOrNull();
    return row == null ? null : _template(row);
  }

  /// Live, unpaused templates of [profileId] that have not ended.
  Future<List<RecurringTemplate>> active(String profileId) async =>
      (await watch(profileId).first).where((t) => t.active).toList();

  /// Templates counted against the plan's limit.
  Future<int> activeCount(String profileId) async {
    final row = await _db
        .customSelect(
          'SELECT count(*) AS c FROM recurring_templates WHERE profile_id = ? '
          'AND deleted_at IS NULL AND is_paused = 0 AND next_due_on IS NOT NULL',
          variables: [Variable.withString(profileId)],
        )
        .getSingle();
    return row.read<int>('c');
  }

  /// Creates a template; its first occurrence is the first on or after
  /// both its start and [today] (earlier ones are never filled in: they
  /// may already be recorded by hand).
  Future<String> create(
    String profileId,
    RecurringInput input, {
    required CalendarDate today,
  }) => _db.transaction(() async {
    final next = await _validate(profileId, input, today: today);
    await _checkLimit(profileId);
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.recurringTemplateTable)
        .insert(
          RecurringTemplateTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            name: input.name.trim(),
            type: input.type,
            accountId: input.accountId,
            toAccountId: Value(input.toAccountId),
            categoryId: Value(input.categoryId),
            amountMinor: input.amount.minorUnits,
            currencyCode: input.amount.currency.code,
            payee: Value(_blankToNull(input.payee)),
            memo: Value(_blankToNull(input.memo)),
            rule: input.rule.toRrule(),
            startsOn: input.startsOn.toIso(),
            endsOn: Value(input.endsOn?.toIso()),
            nextDueOn: Value(next.toIso()),
            autoPost: Value(input.autoPost),
            remindDaysBefore: Value(input.remindDaysBefore),
          ),
        );
    return id;
  });

  /// Replaces what [id] records and when. A changed schedule restarts
  /// from [today] like a new template; otherwise the next due date stays.
  /// Returns the template as it was (pass it to [restore] to undo).
  Future<RecurringTemplate> update(
    String profileId,
    String id,
    RecurringInput input, {
    required CalendarDate today,
  }) => _db.transaction(() async {
    final old = await _require(profileId, id);
    final first = await _validate(profileId, input, today: today);
    final sameSchedule =
        input.rule == old.input.rule &&
        input.startsOn == old.input.startsOn &&
        input.endsOn == old.input.endsOn;
    await _write(
      id,
      input,
      nextDueOn: sameSchedule ? old.nextDueOn : first,
      isPaused: old.isPaused,
    );
    return old;
  });

  /// Pauses, or resumes from [today] (occurrences missed while paused are
  /// not filled in). Resuming counts against the plan's limit. Returns the
  /// template as it was.
  Future<RecurringTemplate> setPaused(
    String profileId,
    String id, {
    required bool paused,
    required CalendarDate today,
  }) => _db.transaction(() async {
    final old = await _require(profileId, id);
    if (old.isPaused == paused) return old;
    var next = old.nextDueOn;
    if (!paused) {
      next = RecurringCalculator.firstDue(old.schedule, today: today);
      if (next != null) await _checkLimit(profileId);
    }
    await _write(id, old.input, nextDueOn: next, isPaused: paused);
    return old;
  });

  /// Moves the cursor (RecurringService: after recording or skipping).
  Future<void> setNextDue(String id, CalendarDate? next) =>
      _db.transaction(() async {
        final row = await (_db.select(
          _db.recurringTemplateTable,
        )..where((r) => r.id.equals(id))).getSingle();
        await (_db.update(
          _db.recurringTemplateTable,
        )..where((r) => r.id.equals(id))).write(
          RecurringTemplateTableCompanion(
            nextDueOn: Value(next?.toIso()),
            updatedAt: Value(max(_clock.nowMillis(), row.updatedAt)),
            version: Value(row.version + 1),
          ),
        );
      });

  /// Deletes the template (soft). Transactions it recorded stay. Returns
  /// the template (pass it to [restore] to undo).
  Future<RecurringTemplate> delete(String profileId, String id) =>
      _db.transaction(() async {
        final old = await _require(profileId, id);
        final row = await (_db.select(
          _db.recurringTemplateTable,
        )..where((r) => r.id.equals(id))).getSingle();
        final now = max(_clock.nowMillis(), row.updatedAt);
        await (_db.update(
          _db.recurringTemplateTable,
        )..where((r) => r.id.equals(id))).write(
          RecurringTemplateTableCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            version: Value(row.version + 1),
          ),
        );
        return old;
      });

  /// Puts a template back exactly as [snapshot] (undo of edit, pause,
  /// skip, record or delete). Un-deleting an active one counts against
  /// the plan's limit.
  Future<void> restore(String profileId, RecurringTemplate snapshot) =>
      _db.transaction(() async {
        final row =
            await (_db.select(_db.recurringTemplateTable)..where(
                  (r) =>
                      r.id.equals(snapshot.id) & r.profileId.equals(profileId),
                ))
                .getSingleOrNull();
        if (row == null) {
          throw const RecurringValidationException(RecurringViolation.notFound);
        }
        final wasActive =
            row.deletedAt == null && !row.isPaused && row.nextDueOn != null;
        if (snapshot.active && !wasActive) await _checkLimit(profileId);
        await _write(
          snapshot.id,
          snapshot.input,
          nextDueOn: snapshot.nextDueOn,
          isPaused: snapshot.isPaused,
          undelete: true,
        );
      });

  Future<void> _write(
    String id,
    RecurringInput input, {
    required CalendarDate? nextDueOn,
    required bool isPaused,
    bool undelete = false,
  }) async {
    final row = await (_db.select(
      _db.recurringTemplateTable,
    )..where((r) => r.id.equals(id))).getSingle();
    // References are written only when they change: the reference trigger
    // checks any listed column that is set, and pausing or restoring a
    // template whose account was deleted since must still work.
    final refsChanged =
        row.type != input.type ||
        row.accountId != input.accountId ||
        row.toAccountId != input.toAccountId ||
        row.categoryId != input.categoryId ||
        row.currencyCode != input.amount.currency.code;
    Value<T> ref<T>(T value) =>
        refsChanged ? Value(value) : const Value.absent();
    await (_db.update(
      _db.recurringTemplateTable,
    )..where((r) => r.id.equals(id))).write(
      RecurringTemplateTableCompanion(
        name: Value(input.name.trim()),
        type: ref(input.type),
        accountId: ref(input.accountId),
        toAccountId: ref(input.toAccountId),
        categoryId: ref(input.categoryId),
        amountMinor: Value(input.amount.minorUnits),
        currencyCode: ref(input.amount.currency.code),
        payee: Value(_blankToNull(input.payee)),
        memo: Value(_blankToNull(input.memo)),
        rule: Value(input.rule.toRrule()),
        startsOn: Value(input.startsOn.toIso()),
        endsOn: Value(input.endsOn?.toIso()),
        nextDueOn: Value(nextDueOn?.toIso()),
        autoPost: Value(input.autoPost),
        remindDaysBefore: Value(input.remindDaysBefore),
        isPaused: Value(isPaused),
        deletedAt: undelete ? const Value(null) : const Value.absent(),
        updatedAt: Value(max(_clock.nowMillis(), row.updatedAt)),
        version: Value(row.version + 1),
      ),
    );
  }

  /// Checks [input] the way it will be recorded (the engine builds its
  /// first occurrence) and returns that first due date.
  Future<CalendarDate> _validate(
    String profileId,
    RecurringInput input, {
    required CalendarDate today,
  }) async {
    final name = input.name.trim();
    if (name.isEmpty || name.length > 100) {
      throw const RecurringValidationException(RecurringViolation.invalidName);
    }
    if (!input.amount.isPositive) {
      throw const RecurringValidationException(
        RecurringViolation.invalidAmount,
      );
    }
    final remind = input.remindDaysBefore;
    if (remind != null && (remind < 0 || remind > 30)) {
      throw const RecurringValidationException(
        RecurringViolation.invalidSchedule,
      );
    }
    if ((input.payee?.length ?? 0) > 200 || (input.memo?.length ?? 0) > 1000) {
      throw const RecurringValidationException(
        RecurringViolation.invalidDetails,
      );
    }
    final RecurringSchedule schedule;
    try {
      schedule = RecurringSchedule(
        rule: input.rule,
        startsOn: input.startsOn,
        endsOn: input.endsOn,
      );
    } on ArgumentError {
      throw const RecurringValidationException(
        RecurringViolation.invalidSchedule,
      );
    }
    final first = RecurringCalculator.firstDue(schedule, today: today);
    if (first == null) {
      throw const RecurringValidationException(
        RecurringViolation.invalidSchedule,
      );
    }
    final draft = draftOf(input, first);
    final refs = await _ledger.loadRefs(
      profileId,
      accountIds: draft.accountIds,
      categoryIds: draft.categoryIds,
    );
    for (final id in draft.accountIds) {
      final account = refs.account(id);
      if (account != null && account.currency != input.amount.currency) {
        throw const RecurringValidationException(
          RecurringViolation.invalidAmount,
        );
      }
    }
    try {
      const JournalBuilder().build(draft, refs, profileId: profileId);
    } on LedgerValidationException catch (e) {
      throw RecurringValidationException(
        RecurringViolation.invalidDetails,
        e.violation,
      );
    }
    return first;
  }

  Future<RecurringTemplate> _require(String profileId, String id) async {
    final t = await find(profileId, id);
    if (t == null) {
      throw const RecurringValidationException(RecurringViolation.notFound);
    }
    return t;
  }

  Future<void> _checkLimit(String profileId) async {
    if (!_entitlements.canCreate(
      Feature.activeRecurring,
      await activeCount(profileId),
    )) {
      throw const RecurringValidationException(RecurringViolation.limitReached);
    }
  }

  static String? _blankToNull(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  static CalendarDate? _date(String? s) =>
      s == null ? null : CalendarDate.parse(s);

  static RecurringTemplate _template(QueryRow r) {
    final currency = Currencies.byCode(r.read<String>('currency_code'));
    return RecurringTemplate(
      id: r.read<String>('id'),
      input: RecurringInput(
        name: r.read<String>('name'),
        type: enumFromCode(TransactionType.values, r.read<String>('type')),
        accountId: r.read<String>('account_id'),
        toAccountId: r.read<String?>('to_account_id'),
        categoryId: r.read<String?>('category_id'),
        amount: Money(r.read<int>('amount_minor'), currency),
        payee: r.read<String?>('payee'),
        memo: r.read<String?>('memo'),
        rule: RecurrenceRule.parse(r.read<String>('rule')),
        startsOn: CalendarDate.parse(r.read<String>('starts_on')),
        endsOn: _date(r.read<String?>('ends_on')),
        autoPost: r.read<bool>('auto_post'),
        remindDaysBefore: r.read<int?>('remind_days_before'),
      ),
      nextDueOn: _date(r.read<String?>('next_due_on')),
      isPaused: r.read<bool>('is_paused'),
      accountName: r.read<String>('account_name'),
      toAccountName: r.read<String?>('to_account_name'),
      categoryName: r.read<String?>('category_name'),
      categoryIcon: r.read<String?>('category_icon'),
      missingReference:
          r.read<bool>('account_gone') ||
          (r.read<bool?>('to_account_gone') ?? false) ||
          (r.read<bool?>('category_gone') ?? false),
    );
  }
}

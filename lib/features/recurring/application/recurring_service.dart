import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/application/ledger_service.dart';
import '../../ledger/data/ledger_repository.dart';
import '../data/recurring_repository.dart';

/// What one generation run did.
final class GenerationReport {
  const GenerationReport({required this.recorded, required this.failed});

  /// Ids of transactions recorded automatically, oldest first.
  final List<String> recorded;

  /// Templates that couldn't record (an account or category was deleted,
  /// or no longer fits). Their next due date stays, so nothing is lost:
  /// they record once fixed.
  final Map<String, LedgerViolation?> failed;

  static const empty = GenerationReport(recorded: [], failed: {});
}

/// A recorded occurrence and the template as it was (for undo).
final class RecordedOccurrence {
  const RecordedOccurrence(this.transactionId, this.before);
  final String transactionId;
  final RecurringTemplate before;
}

/// Records recurring occurrences (FINANCIAL_ENGINE §3, recurring).
///
/// Runs on app start and resume, not in an OS background job
/// (SYSTEM_ARCHITECTURE: background work). Templates set to record
/// automatically get their due occurrences written, each under its
/// deterministic id; the others wait for the user to record or skip them.
/// Running twice, or after a crash between writes, records nothing twice.
class RecurringService {
  RecurringService(this._templates, this._ledger, this._ledgerRepo);

  final RecurringRepository _templates;
  final LedgerService _ledger;
  final LedgerRepository _ledgerRepo;

  /// Records every due occurrence of automatic templates up to [today].
  /// Each template is its own database transaction: one that fails leaves
  /// the others recorded.
  Future<GenerationReport> generateDue(
    String profileId, {
    required CalendarDate today,
  }) async {
    final recorded = <String>[];
    final failed = <String, LedgerViolation?>{};
    for (final t in await _templates.active(profileId)) {
      if (!t.autoPost) continue;
      try {
        recorded.addAll(
          await _ledgerRepo.transaction(() async {
            // Re-read inside the transaction: another run may have moved
            // the cursor since the list was read.
            final fresh = await _templates.find(profileId, t.id);
            if (fresh == null || !fresh.active || !fresh.autoPost) {
              return const <String>[];
            }
            final due = RecurringCalculator.due(
              fresh.schedule,
              nextDueOn: fresh.nextDueOn,
              today: today,
            );
            final ids = <String>[];
            for (final date in due.dates) {
              final id = await _ledger.recordOccurrence(
                profileId,
                fresh.draft(date),
                templateId: fresh.id,
                dueOn: date,
              );
              if (id != null) ids.add(id);
            }
            if (due.nextDueOn != fresh.nextDueOn) {
              await _templates.setNextDue(fresh.id, due.nextDueOn);
            }
            return ids;
          }),
        );
      } on LedgerValidationException catch (e) {
        failed[t.id] = e.violation;
      }
    }
    return GenerationReport(recorded: recorded, failed: failed);
  }

  /// Records the template's next occurrence, due on [dueOn], dated
  /// [occurredOn] (default: the due date, or [today] if that is later than
  /// today) for [amount] (default: the template's). Allowed ahead of time.
  ///
  /// Throws [RecurringViolation.notDue] if [dueOn] is no longer the next
  /// one (recorded or skipped meanwhile).
  Future<RecordedOccurrence> recordNext(
    String profileId,
    String templateId, {
    required CalendarDate dueOn,
    required CalendarDate today,
    CalendarDate? occurredOn,
    Money? amount,
  }) => _ledgerRepo.transaction(() async {
    final t = await _requireNext(profileId, templateId, dueOn);
    if (amount != null &&
        (!amount.isPositive || amount.currency != t.amount.currency)) {
      throw const RecurringValidationException(
        RecurringViolation.invalidAmount,
      );
    }
    final on = occurredOn ?? (dueOn.isAfter(today) ? today : dueOn);
    final String? id;
    try {
      id = await _ledger.recordOccurrence(
        profileId,
        t.draft(on, amount: amount),
        templateId: t.id,
        dueOn: dueOn,
        revive: true,
      );
    } on LedgerValidationException catch (e) {
      throw RecurringValidationException(
        RecurringViolation.invalidDetails,
        e.violation,
      );
    }
    if (id == null) {
      // Recorded already (live): the cursor was stale.
      throw const RecurringValidationException(RecurringViolation.notDue);
    }
    await _templates.setNextDue(t.id, t.schedule.nextAfter(dueOn));
    return RecordedOccurrence(id, t);
  });

  /// Skips the next occurrence, due on [dueOn]: nothing is recorded.
  /// Returns the template as it was (restore it to undo).
  Future<RecurringTemplate> skipNext(
    String profileId,
    String templateId, {
    required CalendarDate dueOn,
  }) => _ledgerRepo.transaction(() async {
    final t = await _requireNext(profileId, templateId, dueOn);
    await _templates.setNextDue(t.id, t.schedule.nextAfter(dueOn));
    return t;
  });

  /// Undoes [recordNext]: deletes the transaction and puts the occurrence
  /// back as due.
  Future<void> undoRecord(String profileId, RecordedOccurrence recorded) =>
      _ledgerRepo.transaction(() async {
        await _ledger.delete(profileId, recorded.transactionId);
        await _templates.restore(profileId, recorded.before);
      });

  Future<RecurringTemplate> _requireNext(
    String profileId,
    String templateId,
    CalendarDate dueOn,
  ) async {
    final t = await _templates.find(profileId, templateId);
    if (t == null) {
      throw const RecurringValidationException(RecurringViolation.notFound);
    }
    if (t.nextDueOn != dueOn || t.isPaused) {
      throw const RecurringValidationException(RecurringViolation.notDue);
    }
    return t;
  }
}

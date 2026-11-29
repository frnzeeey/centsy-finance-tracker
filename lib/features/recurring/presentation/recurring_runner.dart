import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../core/logging/problem_log.dart';
import '../../../design_system/design_system.dart';
import '../../accounts/application/card_reminders.dart';
import '../../settings/application/preferences.dart';
import '../../shared/presentation/providers.dart';
import '../application/recurring_service.dart';
import '../application/reminders.dart';
import '../data/recurring_repository.dart';

/// What to tell the user after a generation run; null when nothing
/// happened. [names] maps template ids to names.
String? generationMessage(GenerationReport report, Map<String, String> names) {
  final n = report.recorded.length;
  final recorded = n == 0
      ? null
      : n == 1
      ? '1 recurring transaction recorded'
      : '$n recurring transactions recorded';
  if (report.failed.isEmpty) return recorded;
  final failedNames = [for (final id in report.failed.keys) names[id] ?? '?'];
  final failed = failedNames.length == 1
      ? "Couldn't record ${failedNames.single}"
      : "Couldn't record ${failedNames.length} recurring items";
  return [?recorded, '$failed: an account or category was deleted'].join('. ');
}

/// Records due recurring transactions when the app starts and each time
/// it comes back to the foreground (SYSTEM_ARCHITECTURE: background work:
/// no OS background jobs). On resume it also moves "today" forward if the
/// date changed while the app was away.
///
/// It also keeps reminders scheduled (ADR-031): after each run and on any
/// template or credit card change it replans them (recurring items and card
/// payments, M4.2), and a tapped reminder (or one that launched the app)
/// opens its recurring item or card.
///
/// Never blocks or breaks the app: a failed run changes nothing and is
/// retried next time (occurrences are idempotent, ADR-030).
class RecurringRunner extends ConsumerStatefulWidget {
  const RecurringRunner({required this.router, required this.child, super.key});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<RecurringRunner> createState() => _RecurringRunnerState();
}

class _RecurringRunnerState extends ConsumerState<RecurringRunner> {
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<String>? _taps;
  var _running = false;

  /// Reminder updates run one at a time, in order.
  Future<void> _reminders = Future.value();

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    final scheduler = ref.read(reminderSchedulerProvider);
    _taps = scheduler.opened.listen(_openReminder);
    // Any template change (added, edited, recorded, skipped, paused,
    // deleted) replans the reminders.
    ref.listenManual<AsyncValue<List<RecurringTemplate>>>(
      recurringTemplatesProvider,
      (_, next) {
        if (next case AsyncData(:final value)) _replan(templates: value);
      },
    );
    // So does any change to a credit card's figures or reminder setting
    // (a purchase, a payment, an edit), or a new day (M4.2).
    ref.listenManual<AsyncValue<Map<String, CardStatus>>>(
      cardStatusesProvider,
      (_, next) {
        if (next is AsyncData) _replan();
      },
    );
    // So does turning reminders on or off in Settings, or a new date format
    // (reminders say "due on Mon, Nov 30").
    ref.listenManual<AppPreferences?>(
      preferencesProvider.select((p) => p.value),
      (previous, next) {
        if (previous != null &&
            next != null &&
            (previous.remindersOn != next.remindersOn ||
                previous.dateStyle != next.dateStyle)) {
          _replan();
        }
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_openLaunchReminder());
      unawaited(_run());
      unawaited(_purgeAttachments());
    });
  }

  /// Once per start: removes for good the files of transactions deleted
  /// more than 30 days ago (M4.6, ADR-042). Like the rest of this runner it
  /// never blocks or breaks the app: a failure is retried next start.
  Future<void> _purgeAttachments() async {
    try {
      await ref.read(attachmentRepositoryProvider).purgeDeleted();
    } on Object catch (e, s) {
      logProblem('Attachment clean-up failed', e, s);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_taps?.cancel());
    super.dispose();
  }

  void _openReminder(String payload) {
    if (mounted) widget.router.go(reminderLocation(payload));
  }

  Future<void> _openLaunchReminder() async {
    final id = await ref.read(reminderSchedulerProvider).launchedFrom();
    if (id != null) _openReminder(id);
  }

  /// Schedules the reminders the recurring [templates] (default: the
  /// latest loaded) and the credit cards call for, as of now. Waits for
  /// the templates: the plan replaces everything scheduled.
  void _replan({List<RecurringTemplate>? templates}) {
    if (!mounted) return;
    templates ??= ref.read(recurringTemplatesProvider).value;
    if (templates == null) return;
    final scheduler = ref.read(reminderSchedulerProvider);
    final CalendarDate today = ref.read(todayProvider);
    final now = DateTime.fromMillisecondsSinceEpoch(
      ref.read(clockProvider).nowMillis(),
    );
    // Reminders turned off in Settings: cancel everything scheduled.
    final on = ref.read(preferencesProvider).value?.remindersOn ?? true;
    final cards = ref.read(cardStatusesProvider).value;
    final accounts = ref.read(accountStatesProvider).value;
    final plan = on
        ? [
            ...remindersFor(templates, today: today, now: now),
            if (cards != null && accounts != null)
              ...cardRemindersFor(accounts, cards, today: today, now: now),
          ]
        : const <ReminderNotification>[];
    _reminders = _reminders
        .then((_) => scheduler.schedule(plan))
        .catchError((Object e) => logProblem('Reminders failed', e));
  }

  void _onResume() {
    // A new day while the app was in the background: refresh every date.
    ref.invalidate(todayProvider);
    unawaited(_run());
  }

  Future<void> _run() async {
    if (_running || !mounted) return;
    _running = true;
    try {
      final profile = ref.read(profileIdProvider);
      final CalendarDate today = ref.read(todayProvider);
      final repo = ref.read(recurringRepositoryProvider);
      final report = await ref
          .read(recurringServiceProvider)
          .generateDue(profile, today: today);
      if (!mounted) return;
      final templates = await repo.watch(profile).first;
      // "Today" may have moved on since the last plan, even when no
      // template changed.
      _replan(templates: templates);
      final names = {for (final t in templates) t.id: t.name};
      final message = generationMessage(report, names);
      if (message == null || !mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      showToastWith(
        messenger,
        message,
        tone: report.failed.isEmpty ? ToastTone.success : ToastTone.problem,
        actionLabel: report.failed.isEmpty ? 'See' : 'Open',
        onAction: () => report.failed.isEmpty
            ? widget.router.go('/transactions')
            : widget.router.go('/recurring'),
      );
    } catch (e, stack) {
      // Nothing was half-written (one transaction per template); the
      // next start or resume tries again.
      logProblem('Recurring generation failed', e, stack);
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../application/recurring_service.dart';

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
  var _running = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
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
      final names = report.failed.isEmpty
          ? const <String, String>{}
          : {for (final t in await repo.watch(profile).first) t.id: t.name};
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
      debugPrint('Recurring generation failed: $e\n$stack');
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

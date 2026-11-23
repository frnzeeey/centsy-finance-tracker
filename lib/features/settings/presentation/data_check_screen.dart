import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../ledger/application/ledger_integrity_service.dart';
import '../../shared/presentation/widgets.dart' show PageBody;

/// Plain words for each kind of problem the ledger check can find.
String integrityIssueLabel(IntegrityIssueKind k) => switch (k) {
  IntegrityIssueKind.unbalancedTransaction =>
    "A transaction whose amounts don't add up",
  IntegrityIssueKind.tooFewPostings => 'A transaction with a missing side',
  IntegrityIssueKind.orphanPosting =>
    'An entry pointing at something that no longer exists',
  IntegrityIssueKind.postingToDeletedAccount =>
    'A transaction in a deleted account',
  IntegrityIssueKind.postingToDeletedCategory =>
    'A transaction in a deleted category',
  IntegrityIssueKind.currencyMismatch =>
    "An entry in a currency other than its account's",
  IntegrityIssueKind.copyMismatch =>
    'An entry out of step with its transaction',
  IntegrityIssueKind.crossProfilePosting =>
    'An entry linked to another profile',
  IntegrityIssueKind.missingSystemCategory => 'A built-in category is missing',
  IntegrityIssueKind.invalidCategoryNesting =>
    'A category placed under the wrong parent',
  IntegrityIssueKind.attachmentWithoutContent =>
    'An attached file whose contents are missing',
  IntegrityIssueKind.orphanAttachmentContent =>
    'Contents left behind by a removed file',
  IntegrityIssueKind.foreignKeyViolation => 'A broken link between records',
  IntegrityIssueKind.storageCorruption => 'The data file is damaged',
};

/// Calm banner shown on the dashboard when the startup check found a
/// problem. Nothing is blocked; Details explains.
class DataCheckBanner extends ConsumerWidget {
  const DataCheckBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(startupIntegrityProvider).value;
    if (report == null || report.isHealthy) return const SizedBox.shrink();
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            Space.lg,
            Space.md,
            Space.sm,
            Space.md,
          ),
          decoration: BoxDecoration(
            color: tintContainer(c, c.warning),
            borderRadius: Radii.mdAll,
          ),
          child: Row(
            children: [
              Icon(Symbols.warning_rounded, color: c.warning),
              const SizedBox(width: Space.md),
              Expanded(
                child: Text(
                  'Centsy found a problem in your data. Nothing was changed.',
                  style: t.bodyMedium?.copyWith(color: c.textPrimary),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/data-check'),
                child: const Text('Details'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the startup check found, in plain words, with the record ids a
/// support person would need (never amounts, payees or notes).
class DataCheckScreen extends ConsumerWidget {
  const DataCheckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    return Scaffold(
      appBar: AppBar(title: const Text('Data check')),
      body: ref
          .watch(startupIntegrityProvider)
          .when(
            loading: () => const PageBody(child: SkeletonRows(count: 3)),
            error: (_, _) => Center(
              child: ErrorState(
                title: "Couldn't run the check",
                message: 'Your data has not been changed. Try again.',
                onRetry: () => ref.invalidate(startupIntegrityProvider),
              ),
            ),
            data: (report) {
              if (report.isHealthy) {
                return Center(
                  child: EmptyState(
                    icon: Symbols.verified_rounded,
                    title: 'No problems found',
                    message:
                        'Every transaction adds up and every link is in '
                        'place.',
                    action: OutlinedButton(
                      onPressed: () => ref.invalidate(startupIntegrityProvider),
                      child: const Text('Check again'),
                    ),
                  ),
                );
              }
              final byKind = <IntegrityIssueKind, List<IntegrityIssue>>{};
              for (final i in report.issues) {
                (byKind[i.kind] ??= []).add(i);
              }
              final details = report.issues.join('\n');
              return PageBody(
                maxWidth: 720,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Centsy checks its records each time it starts. It '
                      'found something that should not happen. Nothing was '
                      'changed or deleted, and you can keep using the app: '
                      'every new entry is checked as it is saved.',
                      style: t.bodyMedium?.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: Space.xl),
                    SectionCard(
                      title: 'What was found',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final e in byKind.entries)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Space.xs,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      integrityIssueLabel(e.key),
                                      style: t.bodyMedium,
                                    ),
                                  ),
                                  Text(
                                    '${e.value.length}',
                                    style: t.labelLarge,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.lg),
                    Text(
                      'For support: record ids only, no amounts, names or '
                      'notes.',
                      style: t.bodySmall,
                    ),
                    const SizedBox(height: Space.sm),
                    SelectableText(details, style: t.bodySmall),
                    const SizedBox(height: Space.lg),
                    Wrap(
                      spacing: Space.sm,
                      runSpacing: Space.sm,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: details),
                            );
                            if (!context.mounted) return;
                            showToast(context, 'Details copied');
                          },
                          icon: const Icon(Symbols.content_copy_rounded),
                          label: const Text('Copy details'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ref.invalidate(startupIntegrityProvider),
                          icon: const Icon(Symbols.refresh_rounded),
                          label: const Text('Check again'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../cloud_backup/presentation/cloud_backup_messages.dart'
    show cloudBackupTimeLabel;
import '../application/plan_providers.dart';
import '../data/entitlement_api.dart';
import '../entitlement_service.dart';

/// The plan's name as people see it.
String planName(Tier tier) => switch (tier) {
  Tier.free => 'Free',
  Tier.lifetime => 'Centsy Pro, lifetime',
  Tier.pro => 'Centsy Pro',
};

/// What to tell the user when the plan could not be checked. The plan
/// always stays as it was.
String planProblemMessage(EntitlementProblem problem) => switch (problem) {
  EntitlementProblem.offline =>
    "Couldn't reach the server. Your plan stays as it was.",
  EntitlementProblem.signedOut => 'You were signed out. Sign in again.',
  EntitlementProblem.untrusted =>
    "The server's answer couldn't be verified, so it wasn't used. Your "
        'plan stays as it was.',
  EntitlementProblem.server =>
    "Couldn't check your plan right now. Your plan stays as it was.",
};

/// Settings → Account → Plan (M6.2, ADR-056): the signed-in account's
/// plan as the verification server last signed it, when that was, and
/// checking again. Buying Pro comes with M6.3.
class PlanSection extends ConsumerWidget {
  const PlanSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final state = ref.watch(planControllerProvider);
    final tier = ref.watch(planTierProvider);
    final grant = state.grant;
    final proUntil = grant?.until(Tier.pro);
    final detail = switch (tier) {
      Tier.pro when proUntil != null =>
        'Works offline until ${cloudBackupTimeLabel(proUntil)}.',
      Tier.pro => 'Includes sync and cloud backup.',
      Tier.lifetime =>
        'Everything on your devices, for good. Sync and cloud backup need '
            'a subscription.',
      Tier.free => "Centsy Pro isn't available to buy yet.",
    };
    final ended = grant != null && grant.paid && tier == Tier.free;
    return SectionCard(
      title: 'Plan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  tier == Tier.free
                      ? Symbols.person_rounded
                      : Symbols.workspace_premium_rounded,
                  size: IconSizes.lg,
                  color: c.primary,
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(planName(tier), style: t.titleMedium),
                      Text(
                        ended
                            ? 'Your Pro plan needs checking again: '
                                  'connect and check.'
                            : detail,
                        style: t.bodySmall?.copyWith(color: c.textSecondary),
                      ),
                      Text(
                        grant == null
                            ? 'Not checked yet.'
                            : 'Checked ${cloudBackupTimeLabel(grant.issuedAt)}.',
                        style: t.bodySmall?.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (state.problem != null)
            Padding(
              padding: const EdgeInsets.only(top: Space.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  planProblemMessage(state.problem!),
                  style: t.bodyMedium?.copyWith(color: c.error),
                ),
              ),
            ),
          if (ref.watch(planServiceProvider).canCheck) ...[
            const SizedBox(height: Space.lg),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: state.checking
                    ? null
                    : () => ref.read(planControllerProvider.notifier).check(),
                icon: state.checking
                    ? const SizedBox.square(
                        dimension: IconSizes.sm,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Symbols.refresh_rounded),
                label: Text(state.checking ? 'Checking' : 'Check again'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

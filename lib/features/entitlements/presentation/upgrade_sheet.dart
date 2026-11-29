import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/presentation/account_screen.dart' show accountPath;
import '../application/plan_providers.dart';
import '../application/purchase_providers.dart';
import '../entitlement_service.dart';
import 'plan_section.dart';

/// Shows what Centsy Pro adds when the plan stopped something (M6.5,
/// ADR-061): a free limit, a Pro report, sync or cloud backup. [reason]
/// says what was stopped and what still works. Where the store sells
/// (Android, signed in) the products are bought right in the sheet;
/// elsewhere it leads to Settings → Account, to sign in or to the Plan
/// card. Nothing the person has is ever taken away (FREEMIUM §3).
Future<void> showUpgradeSheet(BuildContext context, {required String reason}) =>
    showCentsySheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => UpgradeSheet(reason: reason),
    );

class UpgradeSheet extends ConsumerWidget {
  const UpgradeSheet({required this.reason, super.key});

  final String reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final tier = ref.watch(planTierProvider);
    final purchase = ref.watch(purchaseControllerProvider);
    final signedIn = ref.watch(signedInAccountProvider).value != null;
    final notice = purchase.notice;
    final router = GoRouter.of(context);
    void close() => Navigator.of(context).pop();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Centsy Pro', style: t.headlineSmall),
                  ),
                ),
                const ProBadge(),
              ],
            ),
            const SizedBox(height: Space.sm),
            Text(reason, style: t.bodyMedium),
            const SizedBox(height: Space.lg),
            const _Benefit(
              Symbols.all_inclusive_rounded,
              'No limits on accounts, goals and recurring items',
            ),
            const _Benefit(
              Symbols.query_stats_rounded,
              'Year and custom reports',
            ),
            const _Benefit(
              Symbols.sync_rounded,
              'Sync between your devices, and cloud backup',
            ),
            const SizedBox(height: Space.sm),
            Text(
              'Everything you have keeps working on any plan.',
              style: t.bodySmall?.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: Space.lg),
            if (notice != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.md),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    purchaseNoticeMessage(notice),
                    style: t.bodyMedium?.copyWith(color: c.textSecondary),
                  ),
                ),
              ),
            if (tier == Tier.pro) ...[
              Text('You have Centsy Pro.', style: t.titleMedium),
              const SizedBox(height: Space.md),
              FilledButton(onPressed: close, child: const Text('Done')),
            ] else ...[
              if (purchase.available)
                const PlanOffers()
              else
                FilledButton(
                  onPressed: () {
                    close();
                    router.go(accountPath);
                  },
                  child: Text(signedIn ? 'See plans' : 'Sign in to get Pro'),
                ),
              const SizedBox(height: Space.sm),
              TextButton(onPressed: close, child: const Text('Not now')),
            ],
          ],
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.sm),
    child: Row(
      children: [
        Icon(icon, size: IconSizes.md, color: context.centsy.primary),
        const SizedBox(width: Space.md),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

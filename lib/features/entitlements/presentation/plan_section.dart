import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../cloud_backup/presentation/cloud_backup_messages.dart'
    show cloudBackupTimeLabel;
import '../application/plan_providers.dart';
import '../application/purchase_providers.dart';
import '../data/billing_store.dart';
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

/// What to tell the user about buying or restoring (M6.3).
String purchaseNoticeMessage(PurchaseNotice notice) => switch (notice) {
  PurchaseNotice.confirming => 'Confirming your purchase…',
  PurchaseNotice.pending =>
    'Waiting for your payment. Pro starts as soon as Google Play has it.',
  PurchaseNotice.bought => 'Thank you! Your purchase is confirmed.',
  PurchaseNotice.restored => 'Your purchases are restored.',
  PurchaseNotice.nothingToRestore =>
    'This Google Play account has no Centsy purchases.',
  PurchaseNotice.otherAccount =>
    'This purchase belongs to another Centsy account. Sign in with that '
        'account to use it.',
  PurchaseNotice.offline =>
    "Couldn't reach the server to confirm your purchase. It's kept and "
        'confirmed once you are online (or tap Restore purchases).',
  PurchaseNotice.failed =>
    "Couldn't confirm your purchase right now. It's kept; tap Restore "
        'purchases in a while.',
  PurchaseNotice.invalid => "Google Play doesn't know this purchase.",
  PurchaseNotice.signedOut => 'You were signed out. Sign in again.',
  PurchaseNotice.canceled => 'Purchase canceled. Nothing was charged.',
  PurchaseNotice.storeError =>
    "Google Play couldn't complete the purchase. Nothing was charged.",
  PurchaseNotice.switchedNow =>
    "You're on Pro yearly now. Google Play added the unused part of your "
        'month to the year.',
  PurchaseNotice.switchScheduled =>
    'Pro monthly starts when your paid year ends. Nothing changes until '
        'then.',
};

/// A store product's button label.
String storeItemLabel(StoreProduct p) => switch (p.item) {
  StoreItem.proMonthly => 'Pro monthly · ${p.price}',
  StoreItem.proYearly => 'Pro yearly · ${p.price}',
  StoreItem.lifetime => 'Lifetime · ${p.price}',
};

/// Free, on a device with no store (Windows): how Pro gets here (M6.4).
const noStoreFreeNote =
    'Buy Centsy Pro in Centsy for Android with this account. This device '
    'picks it up from your account, or tap Check again.';

/// Pro, on a device with a store: where to manage it.
const storeManageNote =
    'Manage or cancel your subscription in Google Play → Payments & '
    'subscriptions.';

/// Pro, on a device with no store (Windows): where to manage it (M6.4).
const noStoreManageNote =
    'Manage or cancel your subscription in Google Play on the Android '
    'device you bought it on (Payments & subscriptions).';

/// Settings → Account → Plan (M6.2, ADR-056): the signed-in account's
/// plan as the verification server last signed it, when that was, and
/// checking again; buying Pro, lifetime and restoring purchases where the
/// device has a store (M6.3, ADR-057: Google Play on Android). Where there
/// is no store (Windows), Pro comes through the account: opening the card
/// asks again when the last check is old (M6.4, ADR-060).
class PlanSection extends ConsumerStatefulWidget {
  const PlanSection({super.key});

  @override
  ConsumerState<PlanSection> createState() => _PlanSectionState();
}

class _PlanSectionState extends ConsumerState<PlanSection> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(planControllerProvider.notifier).checkIfStale());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final state = ref.watch(planControllerProvider);
    final purchase = ref.watch(purchaseControllerProvider);
    final hasStore = ref.watch(billingStoreProvider) != null;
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
      Tier.free when hasStore =>
        "Pro adds sync, cloud backup and no limits on what you're tracking.",
      Tier.free => noStoreFreeNote,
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
          if (purchase.notice case final notice?)
            Padding(
              padding: const EdgeInsets.only(top: Space.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  purchaseNoticeMessage(notice),
                  style: t.bodyMedium?.copyWith(
                    color: _troubles.contains(notice)
                        ? c.error
                        : c.textSecondary,
                  ),
                ),
              ),
            ),
          if (purchase.available && tier != Tier.pro) ...[
            const SizedBox(height: Space.lg),
            const PlanOffers(),
          ],
          if (tier == Tier.pro && purchase.available) const _PlanSwitch(),
          if (tier == Tier.pro)
            Padding(
              padding: const EdgeInsets.only(top: Space.sm),
              child: Text(
                purchase.available ? storeManageNote : noStoreManageNote,
                style: t.bodySmall?.copyWith(color: c.textSecondary),
              ),
            ),
          if (ref.watch(planServiceProvider).canCheck) ...[
            const SizedBox(height: Space.lg),
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                OutlinedButton.icon(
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
                if (purchase.available)
                  TextButton(
                    onPressed: purchase.busy
                        ? null
                        : () => ref
                              .read(purchaseControllerProvider.notifier)
                              .restore(),
                    child: const Text('Restore purchases'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The store's products as buy buttons, for the plan the account doesn't
/// have yet (lifetime isn't offered again to lifetime), with what lifetime
/// leaves out: the Plan card and the upgrade sheet (M6.5).
class PlanOffers extends ConsumerWidget {
  const PlanOffers({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchase = ref.watch(purchaseControllerProvider);
    final tier = ref.watch(planTierProvider);
    final c = context.centsy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final p in purchase.products)
              if (!(tier == Tier.lifetime && p.item == StoreItem.lifetime))
                FilledButton(
                  onPressed: purchase.busy
                      ? null
                      : () => ref
                            .read(purchaseControllerProvider.notifier)
                            .buy(p),
                  child: Text(storeItemLabel(p)),
                ),
          ],
        ),
        if (tier == Tier.free &&
            purchase.products.any((p) => p.item == StoreItem.lifetime))
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: Text(
              'Lifetime is everything on your devices, for good, paid '
              'once. Sync and cloud backup need a Pro subscription.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: c.textSecondary),
            ),
          ),
      ],
    );
  }
}

/// The switch button's label.
String planSwitchLabel(StoreProduct to) => switch (to.item) {
  StoreItem.proYearly => 'Switch to yearly · ${to.price}',
  _ => 'Switch to monthly · ${to.price}',
};

/// What switching to [to] costs and when it starts, said before the
/// person taps (M6.5, ADR-061).
String planSwitchNote(StoreProduct to) => switch (to.item) {
  StoreItem.proYearly =>
    'Yearly starts today. Google Play charges ${to.price} now and adds the '
        'unused part of your month to the year.',
  _ =>
    'Monthly starts when your paid year ends and costs ${to.price} a month '
        'from then. Nothing changes until then.',
};

/// Pro bought on this Google Play account for this Centsy account: which
/// subscription it is, and switching to the other one (M6.5, ADR-061).
class _PlanSwitch extends ConsumerWidget {
  const _PlanSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchase = ref.watch(purchaseControllerProvider);
    final current = purchase.subscribed;
    if (current == null) return const SizedBox.shrink();
    final target = current == StoreItem.proMonthly
        ? StoreItem.proYearly
        : StoreItem.proMonthly;
    final to = purchase.products.where((p) => p.item == target).firstOrNull;
    final c = context.centsy;
    final small = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: c.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(top: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            current == StoreItem.proMonthly
                ? 'You pay monthly.'
                : 'You pay yearly.',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          if (purchase.scheduled == target)
            Text('Pro monthly starts when your paid year ends.', style: small)
          else if (to != null) ...[
            const SizedBox(height: Space.sm),
            OutlinedButton(
              onPressed: purchase.busy
                  ? null
                  : () => ref
                        .read(purchaseControllerProvider.notifier)
                        .switchTo(to),
              child: Text(planSwitchLabel(to)),
            ),
            const SizedBox(height: Space.xs),
            Text(planSwitchNote(to), style: small),
          ],
        ],
      ),
    );
  }
}

/// Notices that say something went wrong.
const _troubles = {
  PurchaseNotice.otherAccount,
  PurchaseNotice.offline,
  PurchaseNotice.failed,
  PurchaseNotice.invalid,
  PurchaseNotice.signedOut,
  PurchaseNotice.storeError,
};

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../entitlements/entitlement_service.dart';
import '../../shared/presentation/view_models.dart';

/// What to tell the user when the plan's account limit refuses a write
/// (AccountViolation.limitReached).
String accountLimitText(int? limit) =>
    'The free plan includes ${limit ?? 5} accounts you spend or save from. '
    "Cards, loans and debts don't count. Archive an account first.";

/// How many of [accounts] count against the plan's limit: not archived,
/// of a counted kind (EntitlementService.countedAccountKinds).
int countedAccounts(Iterable<AccountSummary> accounts) => accounts
    .where(
      (a) =>
          !a.isArchived &&
          EntitlementService.countedAccountKinds.contains(a.kind),
    )
    .length;

/// "3 of 5 free accounts", with what to do when the plan is full; nothing
/// when the plan has no limit.
class AccountPlanCounter extends StatelessWidget {
  const AccountPlanCounter(this.usage, {super.key});
  final LimitUsage usage;

  @override
  Widget build(BuildContext context) {
    if (!usage.limited) return const SizedBox.shrink();
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final limit = usage.limit!;
    final note = usage.over
        ? 'The free plan includes $limit. Extra accounts keep working.'
        : usage.full
        ? 'Archive an account to free a slot. Cards, loans and debts '
              "don't count."
        : "Cards, loans and debts don't count.";
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Symbols.account_balance_wallet_rounded,
            size: IconSizes.md,
            color: c.textSecondary,
          ),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  usage.over
                      ? '${usage.count} accounts'
                      : '${usage.count} of $limit free accounts',
                  style: t.labelLarge,
                ),
                Text(
                  note,
                  style: t.bodySmall?.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

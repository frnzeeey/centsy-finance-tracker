import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import 'entitlement_service.dart';
import 'presentation/upgrade_sheet.dart';

/// The "Pro" badge for the card of [feature], or null when Free has it.
Widget? proBadgeFor(EntitlementService plan, Feature feature) =>
    plan.isPro(feature) ? const ProBadge() : null;

/// One line under a Pro feature's introduction: [locked] when the plan
/// doesn't include it, with a way to see Centsy Pro (M6.5); open to
/// everyone while limits are not enforced (until Pro can be bought);
/// nothing when the plan includes it.
class PlanNote extends StatelessWidget {
  const PlanNote(this.plan, this.feature, {required this.locked, super.key});

  final EntitlementService plan;
  final Feature feature;

  /// What to say when the plan doesn't include [feature].
  final String locked;

  @override
  Widget build(BuildContext context) {
    final isLocked = !plan.allows(feature);
    final text = isLocked
        ? locked
        : !plan.includes(feature) && !plan.enforcesLimits
        ? 'Part of Centsy Pro. Open to everyone until Pro is available.'
        : null;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.centsy.textSecondary,
            ),
          ),
          if (isLocked)
            TextButton(
              onPressed: () => showUpgradeSheet(context, reason: locked),
              child: const Text('See Centsy Pro'),
            ),
        ],
      ),
    );
  }
}

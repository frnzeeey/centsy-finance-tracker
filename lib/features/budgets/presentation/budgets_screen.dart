import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';

/// Budgets arrive with M3.4 (monthly limits per category). Until then the
/// screen says so plainly instead of showing figures that are not the
/// user's (product decision, 2026-11-21). The budget components (ring,
/// bars, status counts) are ready in the design system.
class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Budgets')),
    body: Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: const EmptyState(
            icon: Symbols.pie_chart_rounded,
            title: 'Budgets are on the way',
            message:
                'Setting monthly limits per category comes in an update. '
                'Everything you record now will count towards them.',
          ),
        ),
      ),
    ),
  );
}

/// Moves (year, month) by [delta] months, across year boundaries.
(int, int) shiftMonth(int year, int month, int delta) {
  final total = year * 12 + (month - 1) + delta;
  return (total ~/ 12, total % 12 + 1);
}

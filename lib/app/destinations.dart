import 'package:material_ui/material_ui.dart';

/// Top-level sections. The order is the desktop sidebar order and the
/// `Ctrl+1…8` shortcut order (docs/DESIGN_SYSTEM.md §5). Each value is one
/// branch of the router's shell, so its [index] is the branch index.
enum AppDestination {
  dashboard(
    path: '/',
    label: 'Dashboard',
    compactLabel: 'Home',
    icon: Icons.space_dashboard_outlined,
    selectedIcon: Icons.space_dashboard,
  ),
  transactions(
    path: '/transactions',
    label: 'Transactions',
    // "Transactions" wraps onto two lines in a 5-slot bar at 360–390 dp.
    compactLabel: 'Activity',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long,
  ),
  accounts(
    path: '/accounts',
    label: 'Accounts',
    icon: Icons.account_balance_wallet_outlined,
    selectedIcon: Icons.account_balance_wallet,
  ),
  budgets(
    path: '/budgets',
    label: 'Budgets',
    icon: Icons.pie_chart_outline,
    selectedIcon: Icons.pie_chart,
  ),
  analytics(
    path: '/analytics',
    label: 'Analytics',
    compactLabel: 'Reports',
    icon: Icons.insights_outlined,
    selectedIcon: Icons.insights,
  ),
  goals(
    path: '/goals',
    label: 'Savings Goals',
    icon: Icons.savings_outlined,
    selectedIcon: Icons.savings,
  ),
  recurring(
    path: '/recurring',
    label: 'Recurring',
    icon: Icons.event_repeat_outlined,
    selectedIcon: Icons.event_repeat,
  ),
  settings(
    path: '/settings',
    label: 'Settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
  );

  const AppDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this._compactLabel,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String? _compactLabel;

  /// Shorter label for the phone bottom bar.
  String get compactLabel => _compactLabel ?? label;

  /// On phones these sit in the bottom bar; the rest live under "More".
  static const compactBar = [dashboard, transactions, analytics];

  static List<AppDestination> get compactMore => [
    for (final d in values)
      if (!compactBar.contains(d)) d,
  ];
}

/// Route of the add-transaction flow (opened above the shell).
const addTransactionPath = '/add';

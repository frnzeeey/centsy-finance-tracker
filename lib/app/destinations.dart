import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// Top-level sections. The order is the desktop sidebar order and the
/// `Ctrl+1…8` shortcut order (docs/DESIGN_SYSTEM.md §5). Each value is one
/// branch of the router's shell, so its [index] is the branch index.
enum AppDestination {
  dashboard(
    path: '/',
    label: 'Dashboard',
    compactLabel: 'Home',
    icon: Symbols.space_dashboard_rounded,
  ),
  transactions(
    path: '/transactions',
    label: 'Transactions',
    // "Transactions" wraps onto two lines in a 5-slot bar at 360–390 dp.
    compactLabel: 'Activity',
    icon: Symbols.receipt_long_rounded,
  ),
  accounts(
    path: '/accounts',
    label: 'Accounts',
    icon: Symbols.account_balance_wallet_rounded,
  ),
  budgets(path: '/budgets', label: 'Budgets', icon: Symbols.pie_chart_rounded),
  analytics(
    path: '/analytics',
    label: 'Analytics',
    compactLabel: 'Reports',
    icon: Symbols.insights_rounded,
  ),
  goals(path: '/goals', label: 'Savings Goals', icon: Symbols.savings_rounded),
  recurring(
    path: '/recurring',
    label: 'Recurring',
    icon: Symbols.event_repeat_rounded,
  ),
  settings(
    path: '/settings',
    label: 'Settings',
    icon: Symbols.settings_rounded,
  );

  const AppDestination({
    required this.path,
    required this.label,
    required this.icon,
    this._compactLabel,
  });

  final String path;
  final String label;
  final IconData icon;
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

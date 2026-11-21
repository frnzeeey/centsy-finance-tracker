import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../destinations.dart';
import '../layout/window_size.dart';

/// Chooses navigation by window width (docs/DESIGN_SYSTEM.md §4–6):
///
/// * compact: bottom bar Home · Transactions · ＋ · Reports · More
/// * medium: navigation rail with an add button
/// * expanded/large: extended sidebar with "New transaction"
///
/// Also owns Android back behaviour (back from a section returns to Dashboard before exit).
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  AppDestination get _current => AppDestination.values[shell.currentIndex];

  void _go(AppDestination d) =>
      // Re-selecting the current section returns to its first screen.
      shell.goBranch(d.index, initialLocation: d.index == shell.currentIndex);

  void _add(BuildContext context) => context.push(addTransactionPath);

  @override
  Widget build(BuildContext context) {
    final size = WindowSizeClass.of(context);
    final Widget layout = switch (size) {
      WindowSizeClass.compact => _CompactLayout(
        shell: shell,
        current: _current,
        onSelect: _go,
        onAdd: () => _add(context),
      ),
      _ => _RailLayout(
        shell: shell,
        current: _current,
        extended: size.hasSidebar,
        onSelect: _go,
        onAdd: () => _add(context),
      ),
    };

    return PopScope(
      canPop: _current == AppDestination.dashboard,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(AppDestination.dashboard);
      },
      child: layout,
    );
  }
}

class _CompactLayout extends StatelessWidget {
  const _CompactLayout({
    required this.shell,
    required this.current,
    required this.onSelect,
    required this.onAdd,
  });

  final StatefulNavigationShell shell;
  final AppDestination current;
  final ValueChanged<AppDestination> onSelect;
  final VoidCallback onAdd;

  static const _addSlot = 2;
  static const _moreSlot = 4;

  /// Bar slots: Home, Transactions, ＋, Reports, More.
  int get _selectedSlot => switch (current) {
    AppDestination.dashboard => 0,
    AppDestination.transactions => 1,
    AppDestination.analytics => 3,
    _ => _moreSlot,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    NavigationDestination dest(AppDestination d) => NavigationDestination(
      icon: Icon(d.icon),
      selectedIcon: Icon(d.icon, fill: 1),
      label: d.compactLabel,
    );
    final moreSelected = _selectedSlot == _moreSlot;

    return Scaffold(
      body: shell,
      // Content scrolls under the floating glass bar; the Scaffold passes
      // the bar's height to pages as bottom padding (PageBody adds it).
      extendBody: true,
      bottomNavigationBar: FloatingGlassBar(
        child: NavigationBar(
          selectedIndex: _selectedSlot,
          onDestinationSelected: (slot) => switch (slot) {
            0 => onSelect(AppDestination.dashboard),
            1 => onSelect(AppDestination.transactions),
            _addSlot => onAdd(),
            3 => onSelect(AppDestination.analytics),
            _ => _showMore(context),
          },
          destinations: [
            dest(AppDestination.dashboard),
            dest(AppDestination.transactions),
            NavigationDestination(
              icon: _AddButtonIcon(
                color: scheme.primary,
                onColor: scheme.onPrimary,
              ),
              label: 'Add',
              tooltip: 'New transaction',
            ),
            dest(AppDestination.analytics),
            NavigationDestination(
              icon: const Icon(Symbols.menu_rounded),
              selectedIcon: Icon(
                moreSelected ? current.icon : Symbols.menu_rounded,
                fill: 1,
              ),
              label: moreSelected ? current.compactLabel : 'More',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMore(BuildContext context) => showCentsySheet<void>(
    context: context,
    glass: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final d in AppDestination.compactMore)
            ListTile(
              leading: Icon(d.icon, fill: d == current ? 1 : 0),
              title: Text(d.label),
              selected: d == current,
              onTap: () {
                Navigator.of(sheetContext).pop();
                onSelect(d);
              },
            ),
        ],
      ),
    ),
  );
}

/// The centre "＋" is the most prominent control on phones.
class _AddButtonIcon extends StatelessWidget {
  const _AddButtonIcon({required this.color, required this.onColor});
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 32,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Icon(Symbols.add_rounded, color: onColor),
  );
}

class _RailLayout extends StatelessWidget {
  const _RailLayout({
    required this.shell,
    required this.current,
    required this.extended,
    required this.onSelect,
    required this.onAdd,
  });

  final StatefulNavigationShell shell;
  final AppDestination current;
  final bool extended;
  final ValueChanged<AppDestination> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final add = extended
        ? FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Symbols.add_rounded),
            label: const Text('New transaction'),
          )
        : FloatingActionButton(
            onPressed: onAdd,
            tooltip: 'New transaction',
            elevation: 0,
            child: const Icon(Symbols.add_rounded),
          );

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: extended,
            minExtendedWidth: 232,
            labelType: extended
                ? NavigationRailLabelType.none
                : NavigationRailLabelType.all,
            selectedIndex: current.index,
            onDestinationSelected: (i) => onSelect(AppDestination.values[i]),
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: add,
            ),
            destinations: [
              for (final d in AppDestination.values)
                NavigationRailDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.icon, fill: 1),
                  label: Text(d.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(child: shell),
        ],
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../destinations.dart';
import '../layout/window_size.dart';
import 'more_summaries.dart';

/// Chooses navigation by window width (docs/DESIGN_SYSTEM.md §4–6):
///
/// * compact: bottom bar Home · Activity · ＋ · Reports · More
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

  /// Bar slots: Home, Activity, ＋, Reports, More.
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
      // The bar always blurs, so headers in the pages leave theirs out
      // (one blur on screen at a time, redesign v2 §5).
      body: BlurBudget(spent: true, child: shell),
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
            // Always "More" (redesign v2 D2): the slot is selected while a
            // More place is open, but never takes that place's label or
            // icon, which wrapped ("Savings Goals") and clipped the icon.
            NavigationDestination(
              icon: const Icon(Symbols.menu_rounded),
              selectedIcon: const Icon(Symbols.menu_rounded, fill: 1),
              label: 'More',
              tooltip: moreSelected ? 'More, ${current.label} open' : 'More',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMore(BuildContext context) => showCentsySheet<void>(
    context: context,
    glass: true,
    builder: (sheetContext) => _MoreSheet(
      current: current,
      onSelect: (d) {
        Navigator.of(sheetContext).pop();
        onSelect(d);
      },
    ),
  );
}

/// The phone's More sheet (redesign v2 D2): every other place with a
/// one-line summary of what it holds, the open one marked. Settings sits
/// apart, below a divider.
class _MoreSheet extends StatelessWidget {
  const _MoreSheet({required this.current, required this.onSelect});

  final AppDestination current;
  final ValueChanged<AppDestination> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final places = AppDestination.compactMore;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.sm, Space.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final d in places) ...[
              if (d == AppDestination.settings)
                Divider(
                  height: Space.md,
                  indent: Space.md,
                  endIndent: Space.md,
                  color: c.onGlassSecondary.withValues(alpha: 0.25),
                ),
              _MorePlace(
                destination: d,
                selected: d == current,
                onTap: () => onSelect(d),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MorePlace extends ConsumerWidget {
  const _MorePlace({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    // Shown while loading as a blank line, so rows never change height.
    final summary = ref.watch(moreSummaryProvider(destination)).value ?? '';
    return ListTile(
      selected: selected,
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: Radii.mdAll),
      selectedTileColor: c.primaryContainer.withValues(alpha: 0.55),
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.md),
      minVerticalPadding: Space.sm,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: selected
              ? c.primaryContainer
              : c.onGlass.withValues(alpha: 0.06),
          borderRadius: Radii.mdAll,
        ),
        child: Icon(
          destination.icon,
          fill: selected ? 1 : 0,
          color: selected ? c.onPrimaryContainer : c.onGlass,
        ),
      ),
      title: Text(
        destination.label,
        style: t.titleSmall?.copyWith(
          color: c.onGlass,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        summary,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: t.bodySmall?.copyWith(color: c.onGlassSecondary),
      ),
      trailing: selected
          ? Text(
              'Open',
              style: t.labelMedium?.copyWith(
                color: c.onGlass,
                fontWeight: FontWeight.w600,
              ),
            )
          : Icon(Symbols.chevron_right_rounded, color: c.onGlassSecondary),
    );
  }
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
          // Scrolls when the window is too short for every destination
          // (D10: the labelled rail needs ~640 px; Windows allows 530, and
          // large text needs more), instead of overflowing.
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                // A bounded width, so the height is measured with "New
                // transaction" wrapped as it will be at large text sizes.
                constraints: BoxConstraints(
                  minHeight: box.maxHeight,
                  maxWidth: extended ? 232 : double.infinity,
                ),
                child: IntrinsicHeight(child: _rail(add)),
              ),
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(child: shell),
        ],
      ),
    );
  }

  Widget _rail(Widget add) => NavigationRail(
    extended: extended,
    minExtendedWidth: 232,
    labelType: extended
        ? NavigationRailLabelType.none
        : NavigationRailLabelType.all,
    selectedIndex: current.index,
    onDestinationSelected: (i) => onSelect(AppDestination.values[i]),
    // The wide sidebar carries the brand (redesign v2 D2); the
    // dashboard's app bar then shows its title instead.
    leading: extended
        ? SizedBox(
            width: 200,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.sm,
                Space.lg,
                0,
                Space.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Space.lg,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: Space.xs),
                    child: CentsyLogo(height: 20),
                  ),
                  add,
                ],
              ),
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.md),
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
  );
}

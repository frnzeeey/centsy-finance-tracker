import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import 'providers.dart';
import 'view_models.dart';

/// "Sample data" pill for app bars while screens show prototype data.
class SampleDataTag extends ConsumerWidget {
  const SampleDataTag({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(usingSampleDataProvider)) return const SizedBox.shrink();
    final c = context.centsy;
    return Padding(
      padding: const EdgeInsets.only(right: Space.md),
      child: Semantics(
        label: 'Showing sample data',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.sm,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: c.surfaceMuted,
            borderRadius: Radii.smAll,
          ),
          child: Text(
            'Sample data',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: c.textSecondary),
          ),
        ),
      ),
    );
  }
}

DateTime _dt(CalendarDate d) => DateTime(d.year, d.month, d.day);

/// "Today", "Yesterday", else "Wed, Nov 19" (adds the year when different).
String dayLabel(CalendarDate date, CalendarDate today) {
  final diff = _dt(today).difference(_dt(date)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff == -1) return 'Tomorrow';
  return date.year == today.year
      ? DateFormat('EEE, MMM d').format(_dt(date))
      : DateFormat('MMM d, y').format(_dt(date));
}

/// "Nov 25" style short date.
String shortDate(CalendarDate date) => DateFormat('MMM d').format(_dt(date));

/// "November 2026".
String monthLabel(int year, int month) =>
    DateFormat('MMMM y').format(DateTime(year, month));

/// "in 4 days" / "today" / "3 days ago".
String relativeDays(CalendarDate date, CalendarDate today) {
  final diff = _dt(date).difference(_dt(today)).inDays;
  return switch (diff) {
    0 => 'today',
    1 => 'tomorrow',
    > 1 => 'in $diff days',
    -1 => 'yesterday',
    _ => '${-diff} days ago',
  };
}

TileAmountKind tileKind(TxKind k) => switch (k) {
  TxKind.expense => TileAmountKind.expense,
  TxKind.income => TileAmountKind.income,
  TxKind.transfer || TxKind.balance => TileAmountKind.transfer,
  TxKind.refund => TileAmountKind.refund,
};

/// A [TransactionTile] for a [TransactionListItem].
class TransactionRow extends StatelessWidget {
  const TransactionRow({
    required this.item,
    this.onTap,
    this.selected = false,
    this.trailingCaption,
    this.showAccount = true,
    super.key,
  });

  final TransactionListItem item;

  /// False inside an account's own register, where it is implied.
  final bool showAccount;
  final VoidCallback? onTap;
  final bool selected;
  final Widget? trailingCaption;

  @override
  Widget build(BuildContext context) => TransactionTile(
    icon: categoryIcon(item.categoryIcon),
    title: item.title,
    subtitle: showAccount
        ? '${item.category} · ${item.account}'
        : item.category,
    amount: item.amount,
    kind: tileKind(item.kind),
    selected: selected,
    onTap: onTap,
    trailingCaption: trailingCaption,
  );
}

/// Scrollable page body: comfortable padding, and content capped at
/// [maxWidth] and centred on very wide windows.
class PageBody extends StatelessWidget {
  const PageBody({required this.child, this.maxWidth = 1200, super.key});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final compact = WindowSizeClassX.isCompactWidth(context);
    // Clears the floating glass bar (and system insets) at the end.
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        compact ? Space.lg : Space.xl,
        Space.sm,
        compact ? Space.lg : Space.xl,
        Space.xxl + bottomInset,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}

abstract final class WindowSizeClassX {
  static bool isCompactWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 600;
}

/// Prototype action feedback: nothing is saved yet.
void showPrototypeNotice(BuildContext context, String what) =>
    showToast(context, '$what is not available in the prototype yet.');

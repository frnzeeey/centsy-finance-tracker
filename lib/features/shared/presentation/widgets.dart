import 'package:centsy_engine/centsy_engine.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import 'date_style.dart';
import 'view_models.dart';

DateTime _dt(CalendarDate d) => DateTime(d.year, d.month, d.day);

// Dates follow the user's date format (DateStyle.current); the examples
// below are in the default style.

/// "Today", "Yesterday", else "Wed, Nov 19" (adds the year when different).
String dayLabel(CalendarDate date, CalendarDate today) {
  final diff = _dt(today).difference(_dt(date)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff == -1) return 'Tomorrow';
  return date.year == today.year
      ? DateFormat(DateStyle.current.weekday).format(_dt(date))
      : longDate(date);
}

/// "Nov 25" style short date.
String shortDate(CalendarDate date) =>
    DateFormat(DateStyle.current.short).format(_dt(date));

/// "Mar 31, 2027".
String longDate(CalendarDate date) =>
    DateFormat(DateStyle.current.long).format(_dt(date));

/// "Nov 25": a day of the year, without the year.
String monthDayLabel(int month, int day) =>
    DateFormat(DateStyle.current.monthDay).format(DateTime(2000, month, day));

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
    this.hasFiles = false,
    super.key,
  });

  final TransactionListItem item;

  /// Files are attached (a paperclip after the title).
  final bool hasFiles;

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
    hasFiles: hasFiles,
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

  /// The horizontal padding at each side of the page. Content that bleeds
  /// to the window's edges (the dashboard's accounts strip) undoes it.
  static double sidePadding(BuildContext context) =>
      WindowSizeClassX.isCompactWidth(context) ? Space.lg : Space.xl;

  @override
  Widget build(BuildContext context) {
    final side = sidePadding(context);
    // Clears the floating glass bar (and system insets) at the end.
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        side,
        Space.sm,
        side,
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

/// "‹ November 2026 ›": steps through months (Budgets, Analytics).
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({
    required this.year,
    required this.month,
    required this.onShift,
    super.key,
  });

  final int year;
  final int month;

  /// Called with -1 (previous month) or 1 (next month).
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        onPressed: () => onShift(-1),
        icon: const Icon(Symbols.chevron_left_rounded),
        tooltip: 'Previous month',
      ),
      Flexible(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 180),
          child: Text(
            monthLabel(year, month),
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
      ),
      IconButton(
        onPressed: () => onShift(1),
        icon: const Icon(Symbols.chevron_right_rounded),
        tooltip: 'Next month',
      ),
    ],
  );
}

/// Moves (year, month) by [delta] months, across year boundaries.
(int, int) shiftMonth(int year, int month, int delta) {
  final total = year * 12 + (month - 1) + delta;
  return (total ~/ 12, total % 12 + 1);
}

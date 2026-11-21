import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// What an amount means, which decides its sign and colour
/// (docs/BRAND_IDENTITY.md §4, "Money semantics").
enum MoneyRole {
  /// A balance or total: shown as is (negative with −), primary text colour.
  balance,

  /// Money earned/received: always "+", success colour. Pass the positive
  /// amount.
  income,

  /// Money spent: "−" in the primary text colour. **Expenses are not red.**
  /// Pass the positive amount spent.
  expense,

  /// A problem (overspent, overdue): error colour, sign as is.
  problem,

  /// De-emphasised secondary amount.
  muted,
}

enum MoneySize { small, body, title, display, hero }

/// Displays [amount] with tabular figures, the right sign and colour for
/// its [role], and a spoken label for screen readers ("minus 1,234.50
/// Philippine Peso") instead of symbol soup.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    this.role = MoneyRole.balance,
    this.size = MoneySize.body,
    this.showSymbol = true,
    this.style,
    this.animate = false,
    super.key,
  });

  final Money amount;
  final MoneyRole role;
  final MoneySize size;
  final bool showSymbol;

  /// Optional overrides merged onto the size's style.
  final TextStyle? style;

  /// Crossfades to a new value instead of jumping (headline figures that
  /// change while visible). Instant under reduced motion.
  final bool animate;

  /// The value displayed for [role]: expenses are shown negated.
  Money get displayed => role == MoneyRole.expense ? -amount : amount;

  /// The visible text.
  String get text => MoneyFormatter(
    showSymbol: showSymbol,
    signDisplay: role == MoneyRole.income || role == MoneyRole.expense
        ? SignDisplay.always
        : SignDisplay.auto,
  ).format(displayed);

  /// The spoken label.
  String get semanticsLabel {
    final plain = const MoneyFormatter(
      showSymbol: false,
      signDisplay: SignDisplay.never,
    ).format(displayed);
    final sign = displayed.isNegative
        ? 'minus '
        : (role == MoneyRole.income && displayed.isPositive ? 'plus ' : '');
    return '$sign$plain ${amount.currency.name}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = context.centsyText;
    final base = switch (size) {
      MoneySize.small => t.moneySmall,
      MoneySize.body => t.moneyBody,
      MoneySize.title => t.moneyTitle,
      MoneySize.display => t.moneyDisplay,
      MoneySize.hero => t.moneyHero,
    };
    final color = switch (role) {
      MoneyRole.income => c.success,
      MoneyRole.problem => c.error,
      MoneyRole.muted => c.textSecondary,
      MoneyRole.balance || MoneyRole.expense => c.textPrimary,
    };
    final Widget label = Text(
      text,
      style: base.copyWith(color: color).merge(style),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.fade,
    );
    // Large figures (hero, display) shrink to fit instead of fading out:
    // a balance must never be cut off, even at 200 % text.
    final fitted = size == MoneySize.hero || size == MoneySize.display
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: label,
          )
        : label;
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: !animate
          ? fitted
          : AnimatedSwitcher(
              duration: Motion.of(context, Motion.enter),
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.exitCurve,
              layoutBuilder: (current, previous) => Stack(
                alignment: AlignmentDirectional.centerStart,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.15),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(key: ValueKey(text), child: fitted),
            ),
    );
  }
}

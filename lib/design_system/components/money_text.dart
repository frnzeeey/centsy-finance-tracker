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

  /// Size of the symbol and decimals relative to the whole units, for the
  /// large sizes.
  static const minorScale = 0.58;

  /// Splits formatted [text] into (part, isMinor) runs: the currency
  /// [symbol] (when shown) and the last [decimals] digits with their
  /// separator are minor; the sign and whole units are not. Joined, the
  /// parts are always [text] itself.
  static List<(String, bool)> splitParts(
    String text, {
    required String? symbol,
    required int decimals,
  }) {
    final parts = <(String, bool)>[];
    var rest = text;
    if (rest.startsWith('−') || rest.startsWith('+') || rest.startsWith('-')) {
      parts.add((rest.substring(0, 1), false));
      rest = rest.substring(1);
    }
    if (symbol != null && rest.startsWith(symbol)) {
      var end = symbol.length;
      if (rest.length > end && rest[end] == ' ') end++;
      parts.add((rest.substring(0, end), true));
      rest = rest.substring(end);
    }
    final cut = decimals > 0 && rest.length > decimals
        ? rest.length - decimals - 1
        : rest.length;
    if (cut > 0) parts.add((rest.substring(0, cut), false));
    if (cut < rest.length) parts.add((rest.substring(cut), true));
    return parts;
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
    final large = size == MoneySize.hero || size == MoneySize.display;
    final full = base.copyWith(color: color).merge(style);
    final Widget label = large
        // Centsy's money signature (redesign v2): the whole units carry the
        // weight; the symbol and the decimals are smaller and lighter.
        ? Text.rich(
            TextSpan(
              children: [
                for (final (part, minor) in splitParts(
                  text,
                  symbol: showSymbol ? amount.currency.symbol : null,
                  decimals: amount.currency.exponent,
                ))
                  TextSpan(
                    text: part,
                    style: minor
                        ? TextStyle(
                            fontSize: full.fontSize! * minorScale,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0,
                            color: switch (role) {
                              MoneyRole.balance ||
                              MoneyRole.expense => c.textSecondary,
                              _ => color,
                            },
                          )
                        : null,
                  ),
              ],
            ),
            style: full,
            maxLines: 1,
            softWrap: false,
          )
        : Text(
            text,
            style: full,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
          );
    // Large figures (hero, display) shrink to fit instead of fading out:
    // a balance must never be cut off, even at 200 % text.
    final fitted = large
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

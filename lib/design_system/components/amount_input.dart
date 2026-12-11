import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// Restricts typing to a valid partial amount for a currency: digits, at
/// most one decimal point, at most [Currency.exponent] decimals, and at
/// most [maxIntegerDigits] integer digits (keeps values far from int64
/// limits). Rejected keystrokes leave the field unchanged.
class AmountInputFormatter extends TextInputFormatter {
  AmountInputFormatter(this.currency, {this.maxIntegerDigits = 13});

  final Currency currency;
  final int maxIntegerDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Accept a comma typed as decimal separator on keyboards that offer it.
    final text = newValue.text.replaceAll(',', '.');
    if (text.isEmpty) return newValue;
    final exp = currency.exponent;
    final pattern = exp == 0
        ? RegExp('^\\d{0,$maxIntegerDigits}\$')
        : RegExp('^\\d{0,$maxIntegerDigits}(\\.\\d{0,$exp})?\$');
    if (!pattern.hasMatch(text)) return oldValue;
    // No leading zeros except "0" or "0.x".
    if (text.length > 1 && text.startsWith('0') && text[1] != '.') {
      return oldValue;
    }
    return newValue.copyWith(text: text);
  }

  /// Parses field text into money, or null when empty / incomplete.
  /// "12." and ".5" are accepted while typing.
  Money? parse(String text) {
    var t = text.trim();
    if (t.isEmpty || t == '.') return null;
    if (t.endsWith('.')) t = t.substring(0, t.length - 1);
    if (t.startsWith('.')) t = '0$t';
    return Money.tryParse(t, currency, groupSeparator: '');
  }
}

/// Large, integer-safe amount field. Reports [Money] (never a double) via
/// [onChanged]; null while empty or incomplete.
class AmountInput extends StatefulWidget {
  const AmountInput({
    required this.currency,
    required this.onChanged,
    this.initialValue,
    this.label,
    this.autofocus = false,
    this.controller,
    this.compact = false,
    this.plain = false,
    this.color,
    super.key,
  });

  final Currency currency;

  /// Body-size figures for amounts inside rows (split lines); the default
  /// is the large display size of a screen's main amount.
  final bool compact;

  /// The screen's centrepiece (redesign v2, Add): the figure at hero size
  /// on the canvas, with no box around it, its label always above it and a
  /// hairline under it that thickens in the primary colour while focused.
  final bool plain;

  /// The figure's colour (Add: income green); defaults to the text colour.
  final Color? color;
  final ValueChanged<Money?> onChanged;
  final Money? initialValue;
  final String? label;
  final bool autofocus;
  final TextEditingController? controller;

  @override
  State<AmountInput> createState() => _AmountInputState();
}

class _AmountInputState extends State<AmountInput> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  late AmountInputFormatter _formatter = AmountInputFormatter(widget.currency);

  @override
  void initState() {
    super.initState();
    final v = widget.initialValue;
    if (v != null && _controller.text.isEmpty) {
      _controller.text = v.isZero ? '' : v.abs.toDecimalString();
    }
  }

  @override
  void didUpdateWidget(AmountInput old) {
    super.didUpdateWidget(old);
    if (old.currency != widget.currency) {
      _formatter = AmountInputFormatter(widget.currency);
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.centsyText;
    final c = context.centsy;
    final hint = widget.currency.exponent == 0
        ? '0'
        : '0.${'0' * widget.currency.exponent}';
    // The symbol is drawn, not read: a screen reader stopped on it alone
    // (M7.5). The field says the currency's name after its label instead.
    final symbol = ExcludeSemantics(child: Text('${widget.currency.symbol} '));
    final name = widget.label;
    // As InputDecorator draws a labelText, with the currency for screen
    // readers.
    final label = name == null
        ? null
        : Text(
            name,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            semanticsLabel: '$name, ${widget.currency.name}',
          );
    Widget named(Widget field) => name != null
        ? field
        : Semantics(label: widget.currency.name, child: field);
    if (widget.plain) {
      final style = t.moneyHero.copyWith(color: widget.color);
      final labelStyle = Theme.of(context).textTheme.labelLarge!;
      UnderlineInputBorder line(Color color, [double width = 1]) =>
          UnderlineInputBorder(
            borderSide: BorderSide(color: color, width: width),
          );
      return named(
        TextField(
          controller: _controller,
          autofocus: widget.autofocus,
          keyboardType: TextInputType.numberWithOptions(
            decimal: widget.currency.exponent > 0,
          ),
          inputFormatters: [_formatter],
          style: style,
          textAlign: TextAlign.end,
          decoration: InputDecoration(
            label: label,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            // A floating label is drawn at 75 %; this cancels that, so the
            // label reads at label size like the other section labels.
            floatingLabelStyle: labelStyle.copyWith(
              color: c.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: labelStyle.fontSize! / 0.75,
            ),
            filled: false,
            isDense: true,
            contentPadding: const EdgeInsets.only(
              top: Space.md,
              bottom: Space.sm,
            ),
            hintText: hint,
            // Lighter than typed figures, so "0.00" never reads as an amount
            // (borderStrong is 3:1 or more on the canvas: large text).
            hintStyle: style.copyWith(color: c.borderStrong),
            prefix: symbol,
            prefixStyle: t.moneyDisplay.copyWith(color: c.textSecondary),
            border: line(c.borderStrong),
            enabledBorder: line(c.borderStrong),
            focusedBorder: line(c.primary, 2),
            errorBorder: line(c.error),
            focusedErrorBorder: line(c.error, 2),
          ),
          onChanged: (text) => widget.onChanged(_formatter.parse(text)),
        ),
      );
    }
    final style = widget.compact ? t.moneyTitle : t.moneyDisplay;
    return named(
      TextField(
        controller: _controller,
        autofocus: widget.autofocus,
        keyboardType: TextInputType.numberWithOptions(
          decimal: widget.currency.exponent > 0,
        ),
        inputFormatters: [_formatter],
        style: style,
        textAlign: TextAlign.end,
        decoration: InputDecoration(
          label: label,
          hintText: hint,
          hintStyle: style.copyWith(color: c.textSecondary),
          prefix: symbol,
          prefixStyle: (widget.compact ? t.moneyBody : t.moneyTitle).copyWith(
            color: c.textSecondary,
          ),
        ),
        onChanged: (text) => widget.onChanged(_formatter.parse(text)),
      ),
    );
  }
}

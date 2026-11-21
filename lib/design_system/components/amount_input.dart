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
    super.key,
  });

  final Currency currency;

  /// Body-size figures for amounts inside rows (split lines); the default
  /// is the large display size of a screen's main amount.
  final bool compact;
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
    final style = widget.compact ? t.moneyTitle : t.moneyDisplay;
    return TextField(
      controller: _controller,
      autofocus: widget.autofocus,
      keyboardType: TextInputType.numberWithOptions(
        decimal: widget.currency.exponent > 0,
      ),
      inputFormatters: [_formatter],
      style: style,
      textAlign: TextAlign.end,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.currency.exponent == 0
            ? '0'
            : '0.${'0' * widget.currency.exponent}',
        hintStyle: style.copyWith(color: c.textSecondary),
        prefixText: '${widget.currency.symbol} ',
        prefixStyle: (widget.compact ? t.moneyBody : t.moneyTitle).copyWith(
          color: c.textSecondary,
        ),
      ),
      onChanged: (text) => widget.onChanged(_formatter.parse(text)),
    );
  }
}

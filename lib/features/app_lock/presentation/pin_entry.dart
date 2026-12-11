import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../application/pin_hash.dart';

/// Entering a PIN: a prompt, dots for the digits typed, a message line and
/// a number pad. Digits, Backspace and Enter also work from a keyboard.
/// The digits are never shown.
class PinEntry extends StatefulWidget {
  const PinEntry({
    required this.prompt,
    required this.onSubmit,
    this.message,
    this.isError = false,
    this.enabled = true,
    this.autofocus = true,
    super.key,
  });

  final String prompt;

  /// Below the dots: what went wrong, or a hint.
  final String? message;
  final bool isError;

  /// False while a PIN is checked or during a wait.
  final bool enabled;
  final bool autofocus;

  /// Called with 4 to 8 digits. The entry is cleared first.
  final ValueChanged<String> onSubmit;

  @override
  State<PinEntry> createState() => _PinEntryState();
}

class _PinEntryState extends State<PinEntry> {
  var _pin = '';

  void _digit(String d) {
    if (!widget.enabled || _pin.length >= PinHash.maxLength) return;
    setState(() => _pin += d);
  }

  void _backspace() {
    if (!widget.enabled || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _submit() {
    if (!widget.enabled || _pin.length < PinHash.minLength) return;
    final pin = _pin;
    setState(() => _pin = '');
    widget.onSubmit(pin);
  }

  static final _keyDigits = {
    for (var i = 0; i <= 9; i++) ...{
      LogicalKeyboardKey(LogicalKeyboardKey.digit0.keyId + i): '$i',
      LogicalKeyboardKey(LogicalKeyboardKey.numpad0.keyId + i): '$i',
    },
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final digit = _keyDigits[key];
    if (digit != null) {
      _digit(digit);
    } else if (key == LogicalKeyboardKey.backspace) {
      _backspace();
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _submit();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Focus(
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              widget.prompt,
              style: t.titleLarge,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: Space.xl),
          _Dots(count: _pin.length),
          const SizedBox(height: Space.md),
          SizedBox(
            height: 44,
            child: widget.message == null
                ? null
                : Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.message!,
                      textAlign: TextAlign.center,
                      style: t.bodyMedium?.copyWith(
                        color: widget.isError ? c.error : c.textSecondary,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: Space.md),
          _Pad(
            enabled: widget.enabled,
            canDelete: _pin.isNotEmpty,
            canSubmit: _pin.length >= PinHash.minLength,
            onDigit: _digit,
            onBackspace: _backspace,
            onSubmit: _submit,
          ),
        ],
      ),
    );
  }
}

/// One dot per digit typed, at least four.
class _Dots extends StatelessWidget {
  const _Dots({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final shown = count < PinHash.minLength ? PinHash.minLength : count;
    return Semantics(
      container: true,
      label: count == 1 ? '1 digit entered' : '$count digits entered',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < shown; i++)
              AnimatedContainer(
                duration: Motion.state,
                width: 14,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: Space.sm),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < count ? c.primary : Colors.transparent,
                  border: Border.all(
                    color: i < count ? c.primary : c.borderStrong,
                    width: 1.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pad extends StatelessWidget {
  const _Pad({
    required this.enabled,
    required this.canDelete,
    required this.canSubmit,
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
  });

  final bool enabled;
  final bool canDelete;
  final bool canSubmit;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    Widget digit(String d) => _PadKey(
      label: d,
      onPressed: enabled ? () => onDigit(d) : null,
      child: Text(d, style: Theme.of(context).textTheme.headlineSmall),
    );
    Widget row(List<Widget> keys) =>
        Row(mainAxisSize: MainAxisSize.min, children: keys);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([digit('1'), digit('2'), digit('3')]),
        row([digit('4'), digit('5'), digit('6')]),
        row([digit('7'), digit('8'), digit('9')]),
        row([
          _PadKey(
            label: 'Delete',
            onPressed: enabled && canDelete ? onBackspace : null,
            child: const Icon(Symbols.backspace_rounded),
          ),
          digit('0'),
          _PadKey(
            label: 'Done',
            filled: true,
            onPressed: enabled && canSubmit ? onSubmit : null,
            child: const Icon(Symbols.arrow_forward_rounded),
          ),
        ]),
      ],
    );
  }
}

class _PadKey extends StatelessWidget {
  const _PadKey({
    required this.label,
    required this.onPressed,
    required this.child,
    this.filled = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget child;
  final bool filled;

  static const size = 72.0;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final enabled = onPressed != null;
    final background = filled
        ? (enabled ? c.primary : c.surfaceMuted)
        : c.surfaceMuted;
    final foreground = filled
        ? (enabled ? c.onPrimary : c.textSecondary)
        : (enabled ? c.textPrimary : c.textSecondary);
    return Padding(
      padding: const EdgeInsets.all(Space.sm),
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        // The tap goes here too: excludeSemantics drops the InkWell's.
        onTap: onPressed,
        child: Material(
          color: background,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            canRequestFocus: false,
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(color: foreground),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: foreground),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Choosing a new PIN: typed twice. [submit] returns the PIN once both
/// match; otherwise null, with [prompt] and [message] for the next step.
final class NewPinSteps {
  String? _first;
  String? message;

  bool get confirming => _first != null;

  String get prompt =>
      _first == null ? 'Choose a PIN' : 'Enter the same PIN again';

  String? get hint => _first == null ? '4 to 8 digits' : null;

  String? submit(String pin) {
    final first = _first;
    if (first == null) {
      _first = pin;
      message = null;
      return null;
    }
    if (pin == first) return pin;
    _first = null;
    message = "The PINs didn't match. Choose a PIN again.";
    return null;
  }
}

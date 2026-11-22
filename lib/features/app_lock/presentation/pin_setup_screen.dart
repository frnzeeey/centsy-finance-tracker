import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../application/app_lock.dart';
import 'pin_entry.dart';
import 'pin_wait.dart';

/// What the PIN is asked for in Settings.
enum PinPurpose {
  /// A new PIN, typed twice.
  turnOn('Turn on app lock'),

  /// The current PIN, then a new one typed twice.
  change('Change PIN'),

  /// The current PIN.
  turnOff('Turn off app lock');

  const PinPurpose(this.title);

  final String title;
}

/// Asks for a PIN for [purpose]. Returns the new PIN ([PinPurpose.turnOn],
/// [PinPurpose.change]) or the confirmed current one
/// ([PinPurpose.turnOff]); null if the user backed out.
Future<String?> askPin(BuildContext context, PinPurpose purpose) =>
    Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PinSetupScreen(purpose: purpose),
      ),
    );

class PinSetupScreen extends ConsumerStatefulWidget {
  const PinSetupScreen({required this.purpose, super.key});

  final PinPurpose purpose;

  @override
  ConsumerState<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends ConsumerState<PinSetupScreen>
    with PinWaitCountdown {
  late var _confirmed = widget.purpose == PinPurpose.turnOn;
  final _steps = NewPinSteps();
  String? _message;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    syncWait();
  }

  @override
  void onWaitOver() => setState(() => _message = null);

  Future<void> _current(String pin) async {
    setState(() => _busy = true);
    final check = await ref.read(appLockProvider.notifier).checkPin(pin);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = pinCheckMessage(check);
    });
    if (check is! PinAccepted) {
      syncWait();
      return;
    }
    if (widget.purpose == PinPurpose.turnOff) {
      Navigator.of(context).pop(pin);
    } else {
      setState(() {
        _confirmed = true;
        _message = null;
      });
    }
  }

  void _new(String pin) {
    final chosen = _steps.submit(pin);
    if (chosen != null) {
      Navigator.of(context).pop(chosen);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.purpose.title)),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.lg),
          child: _confirmed
              ? PinEntry(
                  key: ValueKey('new-${_steps.confirming}'),
                  prompt: widget.purpose == PinPurpose.change
                      ? (_steps.confirming ? _steps.prompt : 'Choose a new PIN')
                      : _steps.prompt,
                  message: _steps.message ?? _steps.hint,
                  isError: _steps.message != null,
                  onSubmit: _new,
                )
              : PinEntry(
                  key: const ValueKey('current'),
                  prompt: 'Enter your current PIN',
                  message: waitText ?? _message,
                  isError: true,
                  enabled: !_busy && !waiting,
                  onSubmit: _current,
                ),
        ),
      ),
    ),
  );
}

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../core/database/database_exceptions.dart';
import '../design_system/design_system.dart';

/// Shown for the moment the encrypted database takes to open.
class StartupSplash extends StatelessWidget {
  const StartupSplash({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Semantics(
        label: 'Opening Centsy',
        child: const CentsyLogo(height: 40),
      ),
    ),
  );
}

/// The database could not be opened. Says what happened in plain words and
/// that nothing was deleted: open failures never remove or recreate the
/// data file (DatabaseOpenException).
class StartupErrorScreen extends StatelessWidget {
  const StartupErrorScreen({
    required this.error,
    required this.onRetry,
    super.key,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final (icon, title, message) = describe(error);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ErrorState(
              icon: icon,
              title: title,
              message: message,
              onRetry: onRetry,
            ),
          ),
        ),
      ),
    );
  }

  /// Icon, title and explanation for an open failure.
  static (IconData, String, String) describe(Object error) => switch (error) {
    DatabaseKeyMissingException() => (
      Symbols.lock_rounded,
      'Your data is locked',
      "Centsy can't find the key that protects your data on this device. "
          'This can happen after a system reset. Your data has not been '
          'deleted. Restoring from a backup will be possible in an update.',
    ),
    DatabaseKeyMismatchException() => (
      Symbols.lock_rounded,
      "Your data can't be unlocked",
      'The key on this device does not match your data. Nothing has been '
          'deleted or changed.',
    ),
    DatabaseNewerThanAppException() => (
      Symbols.system_update_rounded,
      'Update Centsy',
      'Your data was saved by a newer version of Centsy. Install the '
          'latest version to open it. Nothing has been changed.',
    ),
    DatabaseCorruptException() => (
      Symbols.build_rounded,
      'Your data needs repair',
      'Centsy found a problem in its data file and stopped before '
          'changing anything. Nothing has been deleted.',
    ),
    _ => (
      Symbols.error_rounded,
      "Centsy couldn't open your data",
      'Nothing has been deleted. Try again; if it keeps happening, '
          'restart your device.',
    ),
  };
}

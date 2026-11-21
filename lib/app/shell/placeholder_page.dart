import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../destinations.dart';

/// Temporary content for a section until its milestone lands.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({
    required this.destination,
    required this.milestone,
    this.action,
    super.key,
  });

  final AppDestination destination;
  final String milestone;

  /// Optional button under the message (e.g. debug tools).
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(destination.label)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                destination.icon,
                size: 48,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(destination.label, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Coming in $milestone',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (action != null) ...[const SizedBox(height: 24), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Temporary add-transaction screen (the real form is M3.2).
class AddTransactionPlaceholder extends StatelessWidget {
  const AddTransactionPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('New transaction'),
      leading: IconButton(
        icon: const Icon(Symbols.close_rounded),
        tooltip: 'Close',
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    ),
    body: const Center(child: Text('Coming in M3.2')),
  );
}

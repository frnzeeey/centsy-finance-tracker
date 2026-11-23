import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';

/// Asks before changing or deleting a reconciled transaction (M4.3b,
/// ADR-039). Going ahead puts its reconciliation back in progress, so it
/// has to be finished again. True when the user confirms.
Future<bool> confirmReconciledChange(
  BuildContext context, {
  required bool deleting,
}) async {
  final confirmed = await showGlassDialog<bool>(
    context: context,
    builder: (d) => GlassDialog(
      title: 'This transaction is reconciled',
      message: deleting
          ? 'It was checked against a statement. Deleting it reopens that '
                'reconciliation, so you will need to finish it again.'
          : 'It was checked against a statement. Changing it reopens that '
                'reconciliation, so you will need to finish it again.',
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: Text(deleting ? 'Delete anyway' : 'Save anyway'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

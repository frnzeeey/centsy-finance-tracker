import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/purchase_providers.dart';

/// Keeps [PurchaseController] alive while the app is open (M6.3), so store
/// updates are heard wherever the user is and unfinished purchases are
/// confirmed at start. Does nothing without a store (Windows) or signed
/// out; never rebuilds its child.
class PurchaseRunner extends ConsumerStatefulWidget {
  const PurchaseRunner({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<PurchaseRunner> createState() => _PurchaseRunnerState();
}

class _PurchaseRunnerState extends ConsumerState<PurchaseRunner> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(purchaseControllerProvider, (_, _) {});
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

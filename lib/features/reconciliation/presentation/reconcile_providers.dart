import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/database/centsy_database.dart';
import '../../shared/presentation/providers.dart';
import '../data/reconciliation_repository.dart';
import 'reconcile_view_model.dart';

/// Reconciliation screen data (M4.3b). Live: they follow changes to the
/// account's reconciliations and, through the account balances, to its
/// postings (ticking one off writes its clear status).

final _reconciliationRowsProvider =
    StreamProvider.family<List<ReconciliationRow>, String>(
      (ref, accountId) =>
          ref.watch(reconciliationRepositoryProvider).watchAccount(accountId),
    );

/// The account's reconciliation in progress and its latest finished one;
/// neither when the account no longer exists.
final accountReconciliationProvider =
    FutureProvider.family<AccountReconciliation, String>((
      ref,
      accountId,
    ) async {
      await ref.watch(_reconciliationRowsProvider(accountId).future);
      final service = ref.watch(reconciliationServiceProvider);
      final profile = ref.watch(profileIdProvider);
      try {
        return AccountReconciliation(
          open: await service.openFor(profile, accountId),
          last: await service.lastCompleted(profile, accountId),
        );
      } on ReconciliationException catch (e) {
        if (e.violation == ReconciliationViolation.accountNotFound) {
          return const AccountReconciliation();
        }
        rethrow;
      }
    });

/// The reconcile screen of account [accountId]; null when the account no
/// longer exists.
final reconcileViewProvider =
    FutureProvider.family<ReconcileViewModel?, String>((ref, accountId) async {
      // Balances change with every posting write, ticks included.
      final accounts = await ref.watch(accountStatesProvider.future);
      final account = accounts.where((a) => a.id == accountId).firstOrNull;
      if (account == null) return null;
      final state = await ref.watch(
        accountReconciliationProvider(accountId).future,
      );
      final open = state.open;
      if (open == null) {
        return ReconcileViewModel(account: account, state: state);
      }
      final service = ref.read(reconciliationServiceProvider);
      final profile = ref.read(profileIdProvider);
      return ReconcileViewModel(
        account: account,
        state: state,
        items: await service.items(profile, open.id),
        progress: await service.progress(profile, open.id),
      );
    });

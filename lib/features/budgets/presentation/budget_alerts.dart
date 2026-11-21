import 'package:centsy_engine/centsy_engine.dart';

/// One plain sentence per limit a save just crossed (see
/// [worsenedBudgetLines]); null when there is nothing to say.
String? budgetAlertText(
  List<BudgetLineProgress> crossed,
  String Function(String categoryId) nameOf,
) {
  if (crossed.isEmpty) return null;
  final format = MoneyFormatter().format;
  return [
    for (final l in crossed)
      switch (l.status) {
        BudgetStatus.over =>
          '${nameOf(l.line.categoryId)} is now '
              '${format(-l.remaining)} over budget.',
        BudgetStatus.nearLimit =>
          '${nameOf(l.line.categoryId)} has used '
              '${l.usedBasisPoints ~/ 100}% of its budget.',
        BudgetStatus.onTrack => null,
      },
  ].nonNulls.join(' ');
}

/// Whether any of [crossed] is over its limit (a problem, not a warning).
bool anyOver(List<BudgetLineProgress> crossed) =>
    crossed.any((l) => l.status == BudgetStatus.over);

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/goals/data/goal_repository.dart';

import 'app_harness.dart';

Money php(int minor) => Money(minor, Currencies.php);

/// Sample goals on a [SeededApp] (today: Nov 21, 2026):
/// - Emergency fund: set aside 15,000 + 5,000 − 2,000 = 18,000 of 50,000,
///   by Jun 30, 2027 → 8 months → ₱4,000.00 a month.
/// - New laptop: follows BPI Savings (₱43,629.50) for 40,000 → reached.
/// - Japan trip: 10,000 of 80,000, target Oct 31, 2026 → overdue.
/// - Phone: 12,000 of 12,000, marked done.
/// Each write a second apart, in this order (the screen lists goals by
/// creation and history newest first).
/// Returns goal ids by name.
Future<Map<String, String>> seedSampleGoals(SeededApp app) async {
  final clock = FixedClock(1763800000000);
  final repo = GoalRepository(
    app.db,
    clock: clock,
    ids: UuidV7Generator(clock: clock),
  );
  final p = app.profileId;
  final today = sampleToday;
  final ids = <String, String>{};
  clock.advance(const Duration(seconds: 1));
  ids['Emergency fund'] = await repo.create(
    profileId: p,
    name: 'Emergency fund',
    target: php(5000000),
    mode: GoalMode.allocations,
    targetOn: CalendarDate(2027, 6, 30),
  );
  for (final (amount, note) in [
    (1500000, 'Bonus'),
    (500000, null),
    (-200000, 'Dentist'),
  ]) {
    clock.advance(const Duration(seconds: 1));
    await repo.allocate(
      profileId: p,
      goalId: ids['Emergency fund']!,
      amount: php(amount),
      on: today,
      note: note,
    );
  }
  clock.advance(const Duration(seconds: 1));
  ids['New laptop'] = await repo.create(
    profileId: p,
    name: 'New laptop',
    target: php(4000000),
    mode: GoalMode.linkedAccount,
    linkedAccountId: app.accountIds['bpi'],
  );
  clock.advance(const Duration(seconds: 1));
  ids['Japan trip'] = await repo.create(
    profileId: p,
    name: 'Japan trip',
    target: php(8000000),
    mode: GoalMode.allocations,
    targetOn: CalendarDate(2026, 10, 31),
  );
  clock.advance(const Duration(seconds: 1));
  await repo.allocate(
    profileId: p,
    goalId: ids['Japan trip']!,
    amount: php(1000000),
    on: today,
  );
  clock.advance(const Duration(seconds: 1));
  ids['Phone'] = await repo.create(
    profileId: p,
    name: 'Phone',
    target: php(1200000),
    mode: GoalMode.allocations,
  );
  clock.advance(const Duration(seconds: 1));
  await repo.allocate(
    profileId: p,
    goalId: ids['Phone']!,
    amount: php(1200000),
    on: today,
  );
  await repo.setStatus(
    profileId: p,
    id: ids['Phone']!,
    status: GoalStatus.achieved,
  );
  return ids;
}

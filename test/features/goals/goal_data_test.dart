import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/goals/data/goal_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

void main() {
  late LedgerHarness h;
  setUp(() async => h = await LedgerHarness.create());
  tearDown(() => h.db.close());

  Matcher violation(GoalViolation v) => throwsA(
    isA<GoalValidationException>().having((e) => e.violation, 'violation', v),
  );
  Future<List<GoalState>> goals() => h.goals.watch(h.profile).first;
  Future<GoalState> goal(String id) async =>
      (await goals()).singleWhere((g) => g.id == id);

  Future<String> jar({
    String name = 'Trip',
    int target = 5000000,
    GoalRepository? repo,
  }) => (repo ?? h.goals).create(
    profileId: h.profile,
    name: name,
    target: php(target),
    mode: GoalMode.allocations,
    targetOn: CalendarDate(2027, 6, 30),
  );

  // A second apart: history is newest first, and same-millisecond ids
  // have no order.
  Future<String> put(String goalId, int amount) {
    h.clock.advance(const Duration(seconds: 1));
    return h.goals.allocate(
      profileId: h.profile,
      goalId: goalId,
      amount: php(amount),
      on: day,
      note: '  payday  ',
    );
  }

  group('set-aside goals', () {
    test('created active, nothing saved; set aside and take back', () async {
      final id = await jar();
      var g = await goal(id);
      expect(g.status, GoalStatus.active);
      expect(g.saved, php(0));
      expect(g.target, php(5000000));
      expect(g.targetOn, CalendarDate(2027, 6, 30));
      expect(g.mode, GoalMode.allocations);

      await put(id, 500000);
      await put(id, -200000);
      g = await goal(id);
      expect(g.saved, php(300000));
      final history = await h.goals.watchAllocations(id).first;
      expect(history.map((x) => x.amount), [php(-200000), php(500000)]);
      expect(history.first.note, 'payday');
    });

    test('never below zero; zero and foreign amounts refused', () async {
      final id = await jar();
      await expectLater(
        put(id, -1),
        violation(GoalViolation.invalidAllocation),
      );
      await put(id, 1000);
      await expectLater(
        put(id, -1001),
        violation(GoalViolation.invalidAllocation),
      );
      await expectLater(put(id, 0), violation(GoalViolation.invalidAllocation));
      await expectLater(
        h.goals.allocate(
          profileId: h.profile,
          goalId: id,
          amount: usd(5),
          on: day,
        ),
        violation(GoalViolation.invalidAllocation),
      );
    });

    test('undo a set-aside, unless a later take-back depends on it', () async {
      final id = await jar();
      final deposit = await put(id, 1000);
      final takeBack = await put(id, -600);
      await expectLater(
        h.goals.removeAllocation(h.profile, deposit),
        violation(GoalViolation.invalidAllocation),
      );
      await h.goals.removeAllocation(h.profile, takeBack);
      expect((await goal(id)).saved, php(1000));
      await h.goals.removeAllocation(h.profile, deposit);
      expect((await goal(id)).saved, php(0));
      await expectLater(
        h.goals.removeAllocation(h.profile, deposit),
        violation(GoalViolation.notFound),
      );
    });

    test(
      'delete with set-asides and take-backs; restore brings all back',
      () async {
        final id = await jar();
        await put(id, 5000);
        await put(id, -3000);
        final kept = await jar(name: 'Kept');
        await put(kept, 100);
        await h.goals.delete(h.profile, id);
        expect((await goals()).map((g) => g.name), ['Kept']);
        await h.goals.restore(h.profile, id);
        expect((await goal(id)).saved, php(2000));
        expect(await h.goals.watchAllocations(id).first, hasLength(2));
        await expectLater(
          h.goals.restore(h.profile, id),
          violation(GoalViolation.notFound),
          reason: 'not deleted',
        );
      },
    );

    test('a set-aside undone in the same moment the goal is deleted stays '
        'undone when the goal is restored', () async {
      final id = await jar();
      await put(id, 5000);
      final undone = await put(id, 700);
      await h.goals.removeAllocation(h.profile, undone);
      await h.goals.delete(h.profile, id); // the clock has not moved
      await h.goals.restore(h.profile, id);
      expect((await goal(id)).saved, php(5000));
      expect(await h.goals.watchAllocations(id).first, hasLength(1));
    });

    test('a goal from a device whose clock runs ahead can be changed, '
        'deleted and restored here (sync)', () async {
      final id = await jar();
      final deposit = await put(id, 5000);
      // As pulled from another device: stamped two days from now.
      final ahead = h.clock.millis + 2 * Duration.millisecondsPerDay;
      await h.db.customStatement(
        'UPDATE savings_goals SET created_at = ?, updated_at = ?',
        [ahead, ahead],
      );
      await h.db.customStatement(
        'UPDATE goal_allocations SET created_at = ?, updated_at = ?',
        [ahead, ahead],
      );
      await h.goals.update(
        profileId: h.profile,
        id: id,
        name: 'Japan',
        target: php(9000000),
      );
      await h.goals.removeAllocation(h.profile, deposit);
      await h.goals.delete(h.profile, id);
      await h.goals.restore(h.profile, id);
      expect((await goal(id)).name, 'Japan');
      expect((await goal(id)).saved, php(0));
    });
  });

  group('linked goals', () {
    test('follow the account balance live; no set-asides', () async {
      final bpi = h.acct['bpi']!;
      final id = await h.goals.create(
        profileId: h.profile,
        name: 'Emergency fund',
        target: php(10000000),
        mode: GoalMode.linkedAccount,
        linkedAccountId: bpi,
      );
      final seen = <Money>[];
      final sub = h.goals
          .watch(h.profile)
          .listen((gs) => seen.add(gs.single.saved));
      addTearDown(sub.cancel);
      await pumpEventQueue();
      await h.service.record(
        h.profile,
        IncomeDraft(
          accountId: bpi,
          lines: [CategoryLine(h.cat['salary']!, php(3000000))],
          occurredOn: day,
        ),
      );
      await pumpEventQueue();
      expect(seen, [php(0), php(3000000)]);
      final g = await goal(id);
      expect(g.linkedAccountName, 'bpi');
      expect(g.mode, GoalMode.linkedAccount);
      await expectLater(
        put(id, 100),
        violation(GoalViolation.invalidAllocation),
      );
    });

    test('refused: liabilities, other currencies, missing account, an '
        'account on an allocations goal', () async {
      Future<String> link(String? account, {Money? target}) => h.goals.create(
        profileId: h.profile,
        name: 'x',
        target: target ?? php(100),
        mode: GoalMode.linkedAccount,
        linkedAccountId: account,
      );
      await expectLater(
        link(h.acct['card']),
        violation(GoalViolation.invalidAccount),
      );
      await expectLater(
        link(h.acct['usd']),
        violation(GoalViolation.invalidAccount),
      );
      await expectLater(link(null), violation(GoalViolation.invalidAccount));
      await expectLater(
        h.goals.create(
          profileId: h.profile,
          name: 'x',
          target: php(100),
          mode: GoalMode.allocations,
          linkedAccountId: h.acct['cash'],
        ),
        violation(GoalViolation.invalidAccount),
      );
      await link(h.acct['usd'], target: usd(100)); // its own currency: fine
    });
  });

  group('edit and status', () {
    test('rename, retarget, change the date; validation', () async {
      final id = await jar();
      await h.goals.update(
        profileId: h.profile,
        id: id,
        name: ' Japan trip ',
        target: php(6000000),
      );
      final g = await goal(id);
      expect(
        (g.name, g.target, g.targetOn),
        ('Japan trip', php(6000000), null),
      );
      await expectLater(
        h.goals.update(profileId: h.profile, id: id, name: ' ', target: php(1)),
        violation(GoalViolation.invalidName),
      );
      await expectLater(
        h.goals.update(profileId: h.profile, id: id, name: 'a', target: usd(1)),
        violation(GoalViolation.invalidTarget),
      );
      await expectLater(jar(target: 0), violation(GoalViolation.invalidTarget));
      await expectLater(jar(name: ''), violation(GoalViolation.invalidName));
      await expectLater(
        h.goals.update(
          profileId: h.profile,
          id: 'nope',
          name: 'a',
          target: php(1),
        ),
        violation(GoalViolation.notFound),
      );
    });

    test('mark done and archive free a slot; status change returns the '
        'previous one', () async {
      final a = await jar(name: 'a');
      await jar(name: 'b');
      expect(await h.goals.activeCount(h.profile), 2);
      expect(
        await h.goals.setStatus(
          profileId: h.profile,
          id: a,
          status: GoalStatus.achieved,
        ),
        GoalStatus.active,
      );
      expect(await h.goals.activeCount(h.profile), 1);
      expect((await goal(a)).status, GoalStatus.achieved);
    });
  });

  group('free limit (EntitlementService)', () {
    test(
      'the stub reports 3 but does not block until billing exists',
      () async {
        const stub = EntitlementService();
        expect(stub.limit(Feature.activeGoals), 3);
        expect(stub.canCreate(Feature.activeGoals, 10), isTrue);
        for (var i = 0; i < 4; i++) {
          await jar(name: 'g$i');
        }
        expect(await h.goals.activeCount(h.profile), 4);
        const pro = EntitlementService(tier: Tier.pro, enforcesLimits: true);
        expect(pro.limit(Feature.activeGoals), isNull);
        expect(pro.canCreate(Feature.activeGoals, 99), isTrue);
      },
    );

    test('enforced: a 4th active goal, reactivating or restoring past the '
        'limit is refused', () async {
      final strict = GoalRepository(
        h.db,
        clock: h.clock,
        ids: h.ids,
        entitlements: const EntitlementService(enforcesLimits: true),
      );
      final first = await jar(repo: strict, name: '1');
      await jar(repo: strict, name: '2');
      final third = await jar(repo: strict, name: '3');
      await expectLater(
        jar(repo: strict, name: '4'),
        violation(GoalViolation.limitReached),
      );
      await strict.setStatus(
        profileId: h.profile,
        id: first,
        status: GoalStatus.achieved,
      );
      final fourth = await jar(repo: strict, name: '4');
      await expectLater(
        strict.setStatus(
          profileId: h.profile,
          id: first,
          status: GoalStatus.active,
        ),
        violation(GoalViolation.limitReached),
      );
      await strict.delete(h.profile, third);
      await jar(repo: strict, name: '5');
      await expectLater(
        strict.restore(h.profile, third),
        violation(GoalViolation.limitReached),
      );
      await strict.delete(h.profile, fourth);
      await strict.restore(h.profile, third);
    });
  });
}

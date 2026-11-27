import 'package:centsy_finance_tracker/features/sync/data/field_merge.dart';
import 'package:flutter_test/flutter_test.dart';

/// The three-way field merge (M5.4c, ADR-049) on plain records.
void main() {
  const base = {
    'id': 'x',
    'name': 'Food',
    'color': 1,
    'icon': null,
    'updated_at': 100,
  };

  Map<String, Object?> merge(
    Map<String, Object?> local,
    Map<String, Object?> remote, {
    bool localLater = false,
    Map<String, Object?> from = base,
  }) => mergeFields(
    base: from,
    local: local,
    remote: remote,
    localLater: localLater,
  );

  test('a field changed on one side only keeps that change, whichever side '
      'is later', () {
    for (final later in [true, false]) {
      final m = merge(
        {...base, 'name': 'Meals', 'updated_at': 200},
        {...base, 'color': 9, 'updated_at': 300},
        localLater: later,
      );
      expect(m, {
        'id': 'x',
        'name': 'Meals',
        'color': 9,
        'icon': null,
        'updated_at': 300,
      });
    }
  });

  test('a field changed on both takes the later edit', () {
    final local = {...base, 'name': 'Meals'};
    final remote = {...base, 'name': 'Dining'};
    expect(merge(local, remote, localLater: true)['name'], 'Meals');
    expect(merge(local, remote)['name'], 'Dining');
    // The same new value on both is no disagreement.
    expect(
      merge(
        {...base, 'name': 'Same'},
        {...base, 'name': 'Same'},
        localLater: true,
      )['name'],
      'Same',
    );
  });

  test('a change to null is a change', () {
    expect(merge({...base, 'color': null}, base)['color'], isNull);
    expect(merge(base, {...base, 'icon': 'cart'})['icon'], 'cart');
  });

  test('updated_at takes the later of the two', () {
    expect(
      merge({...base, 'updated_at': 500}, {...base, 'updated_at': 300}),
      containsPair('updated_at', 500),
    );
  });

  test("a field one side lacks (a newer app's column) takes the other "
      "side's value", () {
    expect(merge(base, {...base, 'extra': 'new'})['extra'], 'new');
    expect(merge({...base, 'extra': 'mine'}, base)['extra'], 'mine');
    // Not in the agreed version: both set it, so the later wins.
    expect(
      merge(
        {...base, 'extra': 'mine'},
        {...base, 'extra': 'theirs'},
        localLater: true,
      )['extra'],
      'mine',
    );
  });

  group('lines by id', () {
    Map<String, Object?> line(String id, int limit, {int? deleted}) => {
      'id': id,
      'limit_minor': limit,
      'deleted_at': deleted,
      'updated_at': 1,
    };
    final agreed = {
      ...base,
      'lines': [line('a', 10), line('b', 20)],
    };
    List<Object?> linesOf(
      List<Map<String, Object?>> local,
      List<Map<String, Object?>> remote, {
      bool localLater = false,
    }) =>
        merge(
              {...agreed, 'lines': local},
              {...agreed, 'lines': remote},
              from: agreed,
              localLater: localLater,
            )['lines']!
            as List<Object?>;

    test('each line merges field by field', () {
      expect(
        sameRecord(
          linesOf(
            [line('a', 11), line('b', 20)],
            [line('a', 10), line('b', 22)],
          ),
          [line('a', 11), line('b', 22)],
        ),
        isTrue,
      );
    });

    test('a line added on either side is kept', () {
      final lines = linesOf(
        [line('a', 10), line('b', 20), line('c', 30)],
        [line('a', 10), line('b', 20), line('d', 40)],
      );
      expect([for (final l in lines) (l! as Map)['id']], ['a', 'b', 'd', 'c']);
    });

    test('a line gone on one side is gone unless the other changed it '
        'later', () {
      expect(linesOf([line('a', 10)], [line('a', 10), line('b', 20)]), [
        line('a', 10),
      ]);
      expect(
        linesOf(
          [line('a', 10)],
          [line('a', 10), line('b', 25)],
        ).map((l) => (l! as Map)['id']),
        ['a', 'b'],
        reason: 'changed on the other device, later',
      );
      expect(
        linesOf(
          [line('a', 10)],
          [line('a', 10), line('b', 25)],
          localLater: true,
        ).map((l) => (l! as Map)['id']),
        ['a'],
      );
      expect(
        linesOf(
          [line('a', 10), line('b', 25)],
          [line('a', 10)],
          localLater: true,
        ).map((l) => (l! as Map)['id']),
        ['a', 'b'],
        reason: 'changed here, later',
      );
    });

    test('a removal kept as deleted_at merges like any field', () {
      final lines = linesOf(
        [line('a', 10, deleted: 5), line('b', 20)],
        [line('a', 10), line('b', 21)],
      );
      expect(
        sameRecord(lines, [line('a', 10, deleted: 5), line('b', 21)]),
        isTrue,
      );
    });
  });

  group('sameRecord', () {
    test('ignores key order and every updated_at', () {
      expect(
        sameRecord(
          {'a': 1, 'b': 2, 'updated_at': 1},
          {'b': 2, 'a': 1, 'updated_at': 9},
        ),
        isTrue,
      );
      expect(
        sameRecord(
          {
            'lines': [
              {'id': 'a', 'updated_at': 1},
            ],
          },
          {
            'lines': [
              {'id': 'a', 'updated_at': 2},
            ],
          },
        ),
        isTrue,
      );
    });

    test('compares lines by id in any order, and values exactly', () {
      final x = {'id': 'x', 'v': 1};
      final y = {'id': 'y', 'v': 2};
      expect(sameRecord([x, y], [y, x]), isTrue);
      expect(sameRecord([x], [x, y]), isFalse);
      expect(sameRecord({'v': 1}, {'v': 2}), isFalse);
      expect(sameRecord({'v': 1}, {'v': 1, 'w': null}), isFalse);
      expect(sameRecord([1, 2], [2, 1]), isFalse, reason: 'plain lists');
    });
  });
}

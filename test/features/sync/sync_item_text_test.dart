import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:centsy_finance_tracker/features/sync/presentation/sync_item_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Held sync items in words (M5.4b): what the review page shows of each
/// version.
void main() {
  const names = SyncNames(
    accounts: {'acc-cash': ('Cash', 'PHP'), 'acc-usd': ('Dollars', 'USD')},
    categories: {'cat-food': ('Food', null)},
    goals: {'goal-trip': ('Trip', 'PHP')},
  );

  Map<String, Object?> expense({String memo = 'lunch'}) => {
    'id': 'tx-1',
    'profile_id': 'p',
    'type': 'expense',
    'occurred_on': '2026-11-25',
    'payee': 'Market',
    'memo': memo,
    'status': 'posted',
    'created_at': 1,
    'updated_at': 2,
    'deleted_at': null,
    'entries': [
      {
        'id': 'e1',
        'line_no': 0,
        'account_id': 'acc-cash',
        'amount_minor': -25000,
        'currency_code': 'PHP',
        'clear_status': 'uncleared',
      },
      {
        'id': 'e2',
        'line_no': 1,
        'category_id': 'cat-food',
        'amount_minor': 25000,
        'currency_code': 'PHP',
        'clear_status': 'uncleared',
      },
    ],
  };

  test('a transaction: its payee as title, money in its currency, names '
      'for its accounts and categories, no ids or stamps', () {
    final text = describeSyncRecord(SyncEntity.transaction, expense(), names);
    expect(text.title, 'Market');
    expect(text.deleted, isFalse);
    expect(text.fields, contains(const SyncField('Type', 'Expense')));
    expect(text.fields, contains(const SyncField('Payee', 'Market')));
    expect(text.fields, contains(const SyncField('Memo', 'lunch')));
    expect(text.fields, contains(const SyncField('Status', 'Posted')));
    expect(text.fields, contains(const SyncField('Cash', '−₱250.00')));
    expect(text.fields, contains(const SyncField('Food', '₱250.00')));
    final date = text.fields.singleWhere((f) => f.label == 'Date').value;
    expect(date, contains('2026'));
    final shown = text.fields.map((f) => '$f').join('\n');
    for (final hidden in ['tx-1', 'e1', 'profile', 'Created', 'Updated']) {
      expect(shown, isNot(contains(hidden)), reason: hidden);
    }
  });

  test('a deleted or absent record says so', () {
    final deleted = describeSyncRecord(SyncEntity.transaction, {
      ...expense(),
      'deleted_at': 5,
    }, names);
    expect(deleted.deleted, isTrue);
    expect(deleted.title, 'Market');
    expect(deleted.fields, isEmpty);
    final absent = describeSyncRecord(SyncEntity.account, null, names);
    expect(absent.deleted, isTrue);
    expect(absent.title, isNull);
  });

  test('records pointing at something not on this device say so', () {
    final text = describeSyncRecord(SyncEntity.goalAllocation, {
      'id': 'g1',
      'goal_id': 'goal-elsewhere',
      'amount_minor': 1000,
      'occurred_on': '2026-11-01',
    }, names);
    expect(text.title, 'A goal');
    expect(
      text.fields,
      contains(const SyncField('Goal', 'A goal not on this device')),
    );
    // No currency known: the amount in minor units rather than a guess.
    expect(text.fields, contains(const SyncField('Amount', '1000')));
  });

  test("a goal allocation's amount is in its goal's currency", () {
    final text = describeSyncRecord(SyncEntity.goalAllocation, {
      'id': 'g1',
      'goal_id': 'goal-trip',
      'amount_minor': 150050,
      'note': 'bonus',
    }, names);
    expect(text.title, 'Trip');
    expect(text.fields, contains(const SyncField('Amount', '₱1,500.50')));
    expect(text.fields, contains(const SyncField('Note', 'bonus')));
  });

  test('an account, a debt, a reconciliation and settings in words', () {
    final account = describeSyncRecord(SyncEntity.account, {
      'id': 'a',
      'name': 'Visa',
      'kind': 'credit_card',
      'account_class': 'liability',
      'currency_code': 'USD',
      'credit_limit_minor': 500000,
      'is_archived': 0,
      'include_in_net_worth': 1,
    }, names);
    expect(account.title, 'Visa');
    expect(
      account.fields,
      containsAll(const [
        SyncField('Type', 'Credit card'),
        SyncField('Asset or liability', 'Liability'),
        SyncField('Currency', 'USD'),
        SyncField('Credit limit', r'$5,000.00'),
        SyncField('Archived', 'No'),
        SyncField('In net worth', 'Yes'),
      ]),
    );

    final debt = describeSyncRecord(SyncEntity.debt, {
      'id': 'd',
      'account_id': 'acc-cash',
      'counterparty': 'Ben',
      'direction': 'i_owe',
      'interest_rate_bps': 1250,
    }, names);
    expect(debt.title, 'Ben');
    expect(
      debt.fields,
      containsAll(const [
        SyncField('Direction', 'You owe'),
        SyncField('Interest rate', '12.50%'),
        SyncField('Account', 'Cash'),
      ]),
    );

    final rec = describeSyncRecord(SyncEntity.reconciliation, {
      'id': 'r',
      'account_id': 'acc-usd',
      'statement_balance_minor': 12345,
      'status': 'in_progress',
    }, names);
    expect(rec.title, 'Dollars');
    expect(
      rec.fields,
      containsAll(const [
        SyncField('Statement balance', r'$123.45'),
        SyncField('Status', 'In progress'),
      ]),
    );

    final settings = describeSyncRecord(SyncEntity.settings, {
      'id': 'p',
      'values': {
        'date_style': {'value': 'iso', 'updated_at': 1},
      },
    }, names);
    expect(settings.title, isNull);
    expect(settings.fields, [const SyncField('Date style', 'iso')]);
  });

  test('two entries on one account keep apart', () {
    final p = expense();
    final entries = p['entries']! as List<Object?>;
    p['entries'] = [
      ...entries,
      {...entries[0]! as Map<String, Object?>, 'amount_minor': -100},
    ];
    final labels = describeSyncRecord(
      SyncEntity.transaction,
      p,
      names,
    ).fields.map((f) => f.label);
    expect(labels, containsAll(['Cash', 'Cash (2)']));
  });

  test('the lines that differ are marked; all of them when one side is '
      'deleted', () {
    final mine = describeSyncRecord(
      SyncEntity.transaction,
      expense(memo: 'from A'),
      names,
    );
    final theirs = describeSyncRecord(
      SyncEntity.transaction,
      expense(memo: 'from B'),
      names,
    );
    expect(changedLabels(mine, theirs), {'Memo'});
    expect(changedLabels(mine, mine), isEmpty);
    final gone = describeSyncRecord(SyncEntity.transaction, null, names);
    expect(changedLabels(mine, gone), mine.fields.map((f) => f.label).toSet());
  });

  test('refusals in words', () {
    expect(rejectionText('payload_too_large'), contains('too large'));
    expect(rejectionText('entries_too_few'), contains('amounts'));
    expect(rejectionText('hlc_invalid'), contains('hlc_invalid'));
    expect(rejectionText(null), contains('no reason given'));
  });

  test('every kind of record has a name', () {
    for (final e in SyncEntity.values) {
      expect(syncEntityLabel(e), isNotEmpty);
    }
  });
}

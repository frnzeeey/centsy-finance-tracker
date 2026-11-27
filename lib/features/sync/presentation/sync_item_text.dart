import 'package:centsy_engine/centsy_engine.dart';

import '../../reconciliation/presentation/reconcile_view_model.dart'
    show transactionTypeLabel;
import '../../shared/presentation/account_style.dart' show accountKindLabel;
import '../../shared/presentation/widgets.dart' show longDate;
import '../data/sync_store.dart';

/// Held sync items in words (M5.4b): a record as a title and labelled
/// lines, so the two versions of a conflict can be read side by side.
/// Pure: names of accounts, categories and goals come from [SyncNames].

/// One line of a record: "Payee: Market".
final class SyncField {
  const SyncField(this.label, this.value);

  final String label;
  final String value;

  @override
  bool operator ==(Object other) =>
      other is SyncField && other.label == label && other.value == value;

  @override
  int get hashCode => Object.hash(label, value);

  @override
  String toString() => '$label: $value';
}

/// A record in words. [deleted]: the record is deleted (or not there),
/// and [fields] is empty.
final class SyncRecordText {
  const SyncRecordText({
    required this.title,
    required this.fields,
    this.deleted = false,
  });

  final String? title;
  final List<SyncField> fields;
  final bool deleted;
}

/// What kind of record [e] is, in words.
String syncEntityLabel(SyncEntity e) => switch (e) {
  SyncEntity.profile => 'Profile',
  SyncEntity.settings => 'Settings',
  SyncEntity.account => 'Account',
  SyncEntity.category => 'Category',
  SyncEntity.debt => 'Debt',
  SyncEntity.exchangeRate => 'Exchange rate',
  SyncEntity.budget => 'Budget',
  SyncEntity.savingsGoal => 'Goal',
  SyncEntity.goalAllocation => 'Money set aside for a goal',
  SyncEntity.recurringTemplate => 'Recurring item',
  SyncEntity.reconciliation => 'Reconciliation',
  SyncEntity.transaction => 'Transaction',
};

/// Columns that say nothing a person would compare.
const _hidden = {
  'id',
  'profile_id',
  'created_at',
  'updated_at',
  'deleted_at',
  'version',
  'server_version',
  'sort_order',
  'icon',
  'color',
  'system_key',
  'recurring_template_id',
  'recurring_occurrence_key',
  'refund_of_id',
  'completed_at',
  'next_due_on',
  'transaction_id',
  'line_no',
  'is_live',
  'clear_status',
  'reconciliation_id',
  'budget_id',
};

const _labels = {
  'name': 'Name',
  'payee': 'Payee',
  'memo': 'Memo',
  'note': 'Note',
  'notes': 'Notes',
  'counterparty': 'Person',
  'institution': 'Institution',
  'occurred_on': 'Date',
  'occurred_time': 'Time',
  'due_on': 'Due',
  'statement_on': 'Statement date',
  'starts_on': 'Starts',
  'ends_on': 'Ends',
  'target_on': 'Target date',
  'as_of': 'As of',
  'type': 'Type',
  'kind': 'Type',
  'account_class': 'Asset or liability',
  'currency_code': 'Currency',
  'base_code': 'From',
  'quote_code': 'To',
  'rate': 'Rate',
  'amount_minor': 'Amount',
  'credit_limit_minor': 'Credit limit',
  'statement_balance_minor': 'Statement balance',
  'target_minor': 'Target',
  'limit_minor': 'Limit',
  'account_id': 'Account',
  'to_account_id': 'To account',
  'linked_account_id': 'Linked account',
  'category_id': 'Category',
  'parent_id': 'Parent category',
  'goal_id': 'Goal',
  'status': 'Status',
  'direction': 'Direction',
  'interest_rate_bps': 'Interest rate',
  'is_archived': 'Archived',
  'include_in_net_worth': 'In net worth',
  'is_spendable': 'Spendable',
  'auto_post': 'Records itself',
  'rollover': 'Rolls over',
  'statement_day': 'Statement day',
  'due_day': 'Due day',
  'due_reminder_days': 'Reminder',
  'period_type': 'Period',
  'mode': 'Tracks',
  'rule': 'Repeats',
  'source': 'Source',
};

/// [payload] (a record as sync sends it; null when deleted or not there)
/// of kind [e], in words.
SyncRecordText describeSyncRecord(
  SyncEntity e,
  Map<String, Object?>? payload,
  SyncNames names,
) {
  if (payload == null) {
    return const SyncRecordText(title: null, fields: [], deleted: true);
  }
  final title = _title(e, payload, names);
  if (payload['deleted_at'] != null) {
    return SyncRecordText(title: title, fields: const [], deleted: true);
  }
  final fields = <SyncField>[];
  void add(String label, String value) {
    // Labels stay unique, so the two versions line up by label.
    var unique = label;
    for (var n = 2; fields.any((f) => f.label == unique); n++) {
      unique = '$label ($n)';
    }
    fields.add(SyncField(unique, value));
  }

  if (e == SyncEntity.settings) {
    final values = payload['values'];
    if (values is Map) {
      for (final key in values.keys.toList()..sort()) {
        final v = values[key];
        add(_humanize('$key'), v is Map ? '${v['value']}' : '$v');
      }
    }
    return SyncRecordText(title: title, fields: fields);
  }

  final currency = _currencyOf(payload, names);
  for (final MapEntry(:key, :value) in payload.entries) {
    if (_hidden.contains(key) || value == null) continue;
    if (key == 'entries' || key == 'lines') continue;
    if (value is Map || value is List) continue;
    final text = _value(e, key, value, payload, currency, names);
    if (text == null) continue;
    add(_labels[key] ?? _humanize(key), text);
  }
  if (payload['entries'] case final List<Object?> entries) {
    for (final entry in entries.whereType<Map<String, Object?>>()) {
      final account = entry['account_id'] as String?;
      final category = entry['category_id'] as String?;
      final where = account != null
          ? _name(names.accounts, account, 'An account not on this device')
          : category != null
          ? _name(names.categories, category, 'A category not on this device')
          : 'Entry';
      add(
        where,
        _money(entry['amount_minor'], entry['currency_code'] as String?) ?? '',
      );
    }
  }
  if (payload['lines'] case final List<Object?> lines) {
    for (final line in lines.whereType<Map<String, Object?>>()) {
      if (line['deleted_at'] != null) continue;
      add(
        _name(
          names.categories,
          line['category_id'] as String? ?? '',
          'A category not on this device',
        ),
        _money(line['limit_minor'], currency) ?? '',
      );
    }
  }
  return SyncRecordText(title: title, fields: fields);
}

/// The fields of [mine] and [theirs] that differ (by label), for marking
/// them.
Set<String> changedLabels(SyncRecordText mine, SyncRecordText theirs) {
  if (mine.deleted != theirs.deleted) {
    return {
      ...mine.fields.map((f) => f.label),
      ...theirs.fields.map((f) => f.label),
    };
  }
  final a = {for (final f in mine.fields) f.label: f.value};
  final b = {for (final f in theirs.fields) f.label: f.value};
  return {
    for (final label in {...a.keys, ...b.keys})
      if (a[label] != b[label]) label,
  };
}

/// Why the server refused a change, in words (its reason codes:
/// supabase sync_push).
String rejectionText(String? reason) => switch (reason) {
  'payload_too_large' => "It's too large to upload.",
  'entries_missing' ||
  'entries_too_few' ||
  'entry_invalid' => 'The server found its amounts incomplete.',
  _ => "The server couldn't accept it (${reason ?? 'no reason given'}).",
};

String? _title(SyncEntity e, Map<String, Object?> p, SyncNames names) {
  String? text(String key) {
    final v = p[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  return switch (e) {
    SyncEntity.transaction =>
      text('payee') ??
          text('memo') ??
          _enumLabel(p['type'], TransactionType.values, transactionTypeLabel),
    SyncEntity.debt => text('counterparty'),
    SyncEntity.goalAllocation =>
      p['goal_id'] is String
          ? _name(names.goals, p['goal_id']! as String, 'A goal')
          : null,
    SyncEntity.reconciliation =>
      p['account_id'] is String
          ? _name(names.accounts, p['account_id']! as String, 'An account')
          : null,
    SyncEntity.exchangeRate =>
      p['base_code'] is String && p['quote_code'] is String
          ? '${p['base_code']} to ${p['quote_code']}'
          : null,
    SyncEntity.settings => null,
    _ => text('name'),
  };
}

/// The currency the record's amounts are in: its own, or its account's
/// or goal's.
String? _currencyOf(Map<String, Object?> p, SyncNames names) {
  if (p['currency_code'] case final String code) return code;
  if (p['account_id'] case final String id) return names.accounts[id]?.$2;
  if (p['goal_id'] case final String id) return names.goals[id]?.$2;
  return null;
}

String? _value(
  SyncEntity e,
  String key,
  Object value,
  Map<String, Object?> p,
  String? currency,
  SyncNames names,
) {
  if (key.endsWith('_minor')) return _money(value, currency);
  if (key.endsWith('_on') && value is String) return _date(value);
  if (key.startsWith('is_') ||
      const {'include_in_net_worth', 'auto_post', 'rollover'}.contains(key)) {
    return value == true || value == 1 ? 'Yes' : 'No';
  }
  return switch (key) {
    'account_id' || 'to_account_id' || 'linked_account_id' => _name(
      names.accounts,
      '$value',
      'An account not on this device',
    ),
    'category_id' || 'parent_id' => _name(
      names.categories,
      '$value',
      'A category not on this device',
    ),
    'goal_id' => _name(names.goals, '$value', 'A goal not on this device'),
    'type'
        when e == SyncEntity.transaction || e == SyncEntity.recurringTemplate =>
      _enumLabel(value, TransactionType.values, transactionTypeLabel),
    'kind' when e == SyncEntity.account => _enumLabel(
      value,
      AccountKind.values,
      accountKindLabel,
    ),
    'direction' => switch (value) {
      'owed_to_me' => 'Owed to you',
      'i_owe' => 'You owe',
      _ => '$value',
    },
    'interest_rate_bps' when value is int =>
      '${value ~/ 100}.${(value % 100).toString().padLeft(2, '0')}%',
    'due_reminder_days' when value is int =>
      value == 0 ? 'On the day' : '$value days before',
    'mode' => switch (value) {
      'linked_account' => "An account's balance",
      _ => 'Amounts set aside',
    },
    _ => value is String ? _humanizeCode(value, key) : '$value',
  };
}

String _name(Map<String, (String, String?)> names, String id, String missing) =>
    names[id]?.$1 ?? missing;

String? _money(Object? minor, String? code) {
  if (minor is! int) return minor?.toString();
  final currency = code == null ? null : Currencies.tryByCode(code);
  if (currency == null) return '$minor';
  return const MoneyFormatter().format(Money(minor, currency));
}

String _date(String text) {
  try {
    return longDate(CalendarDate.parse(text));
  } on FormatException {
    return text;
  }
}

String? _enumLabel<T extends CodedEnum>(
  Object? code,
  List<T> values,
  String Function(T) label,
) {
  if (code is! String) return null;
  for (final v in values) {
    if (v.code == code) return label(v);
  }
  return _humanize(code);
}

/// Stored codes ("in_progress") in words; free text as is.
String _humanizeCode(String value, String key) =>
    const {
      'status',
      'kind',
      'account_class',
      'period_type',
      'source',
    }.contains(key)
    ? _humanize(value)
    : value;

/// "date_style" → "Date style".
String _humanize(String code) {
  final words = code.replaceAll('_', ' ').trim();
  if (words.isEmpty) return code;
  return words[0].toUpperCase() + words.substring(1);
}

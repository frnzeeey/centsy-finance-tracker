import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

void main() {
  final all = <String, List<CodedEnum>>{
    'AccountClass': AccountClass.values,
    'AccountKind': AccountKind.values,
    'CategoryKind': CategoryKind.values,
    'SystemCategoryKey': SystemCategoryKey.values,
    'TransactionType': TransactionType.values,
    'TransactionStatus': TransactionStatus.values,
    'ClearStatus': ClearStatus.values,
  };

  test('codes are unique, snake_case, and round-trip', () {
    final pattern = RegExp(r'^[a-z][a-z0-9_]*$');
    all.forEach((name, values) {
      final codes = values.map((v) => v.code).toList();
      expect(codes.toSet().length, codes.length, reason: '$name duplicate');
      for (final v in values) {
        expect(pattern.hasMatch(v.code), isTrue, reason: '$name ${v.code}');
        expect(enumFromCode(values, v.code), v);
      }
    });
  });

  test('unknown code throws', () {
    expect(() => enumFromCode(AccountKind.values, 'nope'), throwsArgumentError);
  });

  // Persisted codes are a storage contract. Changing this list requires a
  // schema migration; this test makes that change deliberate.
  test('persisted codes are frozen', () {
    expect(AccountKind.values.map((v) => v.code), [
      'cash',
      'bank',
      'ewallet',
      'savings',
      'investment',
      'receivable',
      'other_asset',
      'credit_card',
      'loan',
      'other_liability',
    ]);
    expect(TransactionType.values.map((v) => v.code), [
      'income',
      'expense',
      'transfer',
      'refund',
      'adjustment',
      'opening_balance',
      'card_payment',
      'debt_lend',
      'debt_collect',
      'debt_borrow',
      'debt_repay',
      'fx',
    ]);
    expect(CategoryKind.values.map((v) => v.code), [
      'income',
      'expense',
      'equity',
    ]);
    expect(SystemCategoryKey.values.map((v) => v.code), [
      'opening_balance',
      'adjustment',
      'fx_clearing',
    ]);
    expect(ClearStatus.values.map((v) => v.code), [
      'uncleared',
      'cleared',
      'reconciled',
    ]);
    expect(TransactionStatus.values.map((v) => v.code), ['posted', 'pending']);
    expect(DebtDirection.values.map((v) => v.code), ['owed_to_me', 'i_owe']);
  });

  test('a debt is held by a receivable or a loan', () {
    expect(DebtDirection.owedToMe.accountKind, AccountKind.receivable);
    expect(DebtDirection.iOwe.accountKind, AccountKind.loan);
  });

  test('account classes', () {
    expect(AccountKind.creditCard.accountClass, AccountClass.liability);
    expect(AccountKind.loan.accountClass, AccountClass.liability);
    expect(AccountKind.receivable.accountClass, AccountClass.asset);
    expect(AccountKind.values.where((k) => k.spendableByDefault), [
      AccountKind.cash,
      AccountKind.bank,
      AccountKind.ewallet,
    ]);
  });
}

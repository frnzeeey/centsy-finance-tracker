import '../money/currency.dart';
import '../money/money.dart';
import 'ledger_enums.dart';

/// What the engine needs to know about an account to build postings.
final class AccountRef {
  const AccountRef({
    required this.id,
    required this.profileId,
    required this.kind,
    required this.currency,
  });

  final String id;
  final String profileId;
  final AccountKind kind;
  final Currency currency;

  AccountClass get accountClass => kind.accountClass;
  bool get isLiability => accountClass == AccountClass.liability;

  /// Converts a user-facing amount to a ledger amount for this account.
  ///
  /// Users think "balance" for assets and "amount owed" for liabilities, so
  /// a liability's display value is the negated ledger value (owing ₱4,000
  /// is a ledger balance of −₱4,000).
  Money toLedger(Money display) => isLiability ? -display : display;

  /// Inverse of [toLedger].
  Money toDisplay(Money ledger) => isLiability ? -ledger : ledger;
}

/// What the engine needs to know about a category.
final class CategoryRef {
  const CategoryRef({
    required this.id,
    required this.profileId,
    required this.kind,
    this.systemKey,
  });

  final String id;
  final String profileId;
  final CategoryKind kind;
  final SystemCategoryKey? systemKey;

  bool get isSystem => systemKey != null;
}

/// Lookup of references for a draft. Returns null for unknown or deleted
/// records.
abstract interface class LedgerRefs {
  AccountRef? account(String id);
  CategoryRef? category(String id);
  CategoryRef? system(SystemCategoryKey key);
}

/// Simple in-memory [LedgerRefs].
final class MapLedgerRefs implements LedgerRefs {
  MapLedgerRefs({
    Iterable<AccountRef> accounts = const [],
    Iterable<CategoryRef> categories = const [],
  }) : _accounts = {for (final a in accounts) a.id: a},
       _categories = {for (final c in categories) c.id: c},
       _system = {
         for (final c in categories)
           if (c.systemKey != null) c.systemKey!: c,
       };

  final Map<String, AccountRef> _accounts;
  final Map<String, CategoryRef> _categories;
  final Map<SystemCategoryKey, CategoryRef> _system;

  @override
  AccountRef? account(String id) => _accounts[id];

  @override
  CategoryRef? category(String id) => _categories[id];

  @override
  CategoryRef? system(SystemCategoryKey key) => _system[key];
}

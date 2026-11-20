import 'package:centsy_engine/centsy_engine.dart';

const profile = 'profile-1';
const otherProfile = 'profile-2';

Money php(int minor) => Money(minor, Currencies.php);
Money usd(int minor) => Money(minor, Currencies.usd);

final day = CalendarDate(2026, 11, 21);

AccountRef acct(
  String id,
  AccountKind kind, {
  Currency? currency,
  String p = profile,
}) => AccountRef(
  id: id,
  profileId: p,
  kind: kind,
  currency: currency ?? Currencies.php,
);

CategoryRef cat(
  String id,
  CategoryKind kind, {
  SystemCategoryKey? system,
  String p = profile,
}) => CategoryRef(id: id, profileId: p, kind: kind, systemKey: system);

final accounts = [
  acct('cash', AccountKind.cash),
  acct('gcash', AccountKind.ewallet),
  acct('bpi', AccountKind.bank),
  acct('card', AccountKind.creditCard),
  acct('card2', AccountKind.creditCard),
  acct('loan', AccountKind.loan),
  acct('juan', AccountKind.receivable),
  acct('usd', AccountKind.bank, currency: Currencies.usd),
  acct('foreign', AccountKind.cash, p: otherProfile),
];

final categories = [
  cat('food', CategoryKind.expense),
  cat('shopping', CategoryKind.expense),
  cat('groceries', CategoryKind.expense),
  cat('household', CategoryKind.expense),
  cat('interest', CategoryKind.expense),
  cat('fees', CategoryKind.expense),
  cat('salary', CategoryKind.income),
  cat('rewards', CategoryKind.income),
  cat('opening', CategoryKind.equity, system: SystemCategoryKey.openingBalance),
  cat('adjust', CategoryKind.equity, system: SystemCategoryKey.adjustment),
  cat('fx', CategoryKind.equity, system: SystemCategoryKey.fxClearing),
  cat('foreignFood', CategoryKind.expense, p: otherProfile),
];

final refs = MapLedgerRefs(accounts: accounts, categories: categories);

JournalEntry build(TransactionDraft d, {LedgerRefs? using}) =>
    const JournalBuilder().build(d, using ?? refs, profileId: profile);

Posting a(String id, Money m) => Posting.account(id, m);
Posting c(String id, Money m) => Posting.category(id, m);

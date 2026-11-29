import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import 'institution_brands.dart';
import 'view_models.dart';

/// How each account type is named, drawn and tinted across screens.

String accountKindLabel(AccountKind k) => switch (k) {
  AccountKind.cash => 'Cash',
  AccountKind.bank => 'Bank',
  AccountKind.ewallet => 'E-wallet',
  AccountKind.savings => 'Savings',
  AccountKind.investment => 'Investment',
  AccountKind.receivable => 'Owed to you',
  AccountKind.otherAsset => 'Other asset',
  AccountKind.creditCard => 'Credit card',
  AccountKind.loan => 'Loan',
  AccountKind.otherLiability => 'Other liability',
};

IconData accountKindIcon(AccountKind k) => switch (k) {
  AccountKind.cash => Symbols.payments_rounded,
  AccountKind.bank || AccountKind.savings => Symbols.account_balance_rounded,
  AccountKind.ewallet => Symbols.phone_android_rounded,
  AccountKind.creditCard => Symbols.credit_card_rounded,
  AccountKind.loan => Symbols.request_quote_rounded,
  AccountKind.receivable => Symbols.handshake_rounded,
  _ => Symbols.account_balance_wallet_rounded,
};

/// Identity tint of a wallet card. Every value is a chart, status or text
/// token, so text and icons on its tint container are contrast-tested
/// (contrast_test.dart). The type is also always written on the card.
Color accountKindTint(CentsyColors c, AccountKind k) => switch (k) {
  AccountKind.cash => c.chart[5],
  AccountKind.bank => c.primary,
  AccountKind.savings => c.savings,
  AccountKind.ewallet => c.chart[3],
  AccountKind.investment => c.chart[7],
  AccountKind.receivable => c.chart[1],
  AccountKind.otherAsset => c.textSecondary,
  AccountKind.creditCard => c.chart[6],
  AccountKind.loan => c.chart[2],
  AccountKind.otherLiability => c.chart[4],
};

/// The card fill of an account of type [k] with no institution colour or
/// chosen colour (redesign N3): a [CardPalette] colour, the same in both
/// themes like the rest of the card, so [CardInk] always reaches 4.5:1
/// (tested). The type is also always written on the card.
Color accountKindCardColor(AccountKind k) => CardPalette.named(switch (k) {
  AccountKind.cash => 'Green',
  AccountKind.bank => 'Navy',
  AccountKind.savings => 'Teal',
  AccountKind.ewallet => 'Blue',
  AccountKind.investment => 'Purple',
  AccountKind.receivable => 'Olive',
  AccountKind.otherAsset => 'Stone',
  AccountKind.creditCard => 'Ink',
  AccountKind.loan => 'Berry',
  AccountKind.otherLiability => 'Red',
});

/// An account card's fill (redesign N2): the colour the person chose,
/// else the institution's ([InstitutionBrands]), else its type's
/// ([accountKindCardColor]). Ink on it is [CardInk.on].
Color accountCardColor({
  required AccountKind kind,
  String? institution,
  int? chosen,
}) => chosen != null
    ? Color(chosen)
    : InstitutionBrands.match(institution)?.color ?? accountKindCardColor(kind);

/// The [WalletCard] for [a] in its card colour (redesign N3): the
/// institution's monogram when it has one, else the type's icon;
/// liabilities read "Owed · Credit card", and cards with a limit show how
/// much of it is used.
WalletCard walletCardFor(
  BuildContext context,
  AccountSummary a, {
  VoidCallback? onTap,
}) {
  final institution = a.institution?.trim() ?? '';
  final monogram = institution.isEmpty ? '' : monogramFor(institution);
  return WalletCard(
    icon: accountKindIcon(a.kind),
    monogram: monogram.isEmpty ? null : monogram,
    name: a.name,
    balance: a.balance,
    caption: a.isLiability
        ? 'Owed · ${accountKindLabel(a.kind)}'
        : accountKindLabel(a.kind),
    color: accountCardColor(
      kind: a.kind,
      institution: a.institution,
      chosen: a.cardColor,
    ),
    creditUsedPercent: a.creditLimit == null
        ? null
        : budgetPercent(a.balance, a.creditLimit!),
    onTap: onTap,
  );
}

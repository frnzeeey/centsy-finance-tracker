# Store listings: Google Play and Microsoft Store

*Draft for the product owner (M7.7). Every feature named here is built in 1.0. Nothing from Phase 8 (insights, forecasts, receipt scanning) is mentioned until it ships. Prices are not in the text: the stores show them, and D-3 is not final.*

## Google Play

**App name** (30 max): `Centsy: Budget & Expenses` (25)

**Short description** (80 max):
`Private budget and expense tracker. Works offline, no account or ads needed.` (77)

**Full description** (4,000 max):

```
Centsy is a personal finance app that keeps your money private. Track spending, plan budgets and see where your money goes, all on your phone, with no account, no internet and no ads.

YOUR DATA STAYS YOURS
• Everything you enter stays on your device, encrypted.
• No ads, no analytics, no tracking. Your data is never sold.
• No account needed. Sign in only if you want sync or cloud backup.

TRACK EVERY PESO
• Income, expenses, transfers and refunds in seconds
• Cash, bank accounts, e-wallets, credit cards and loans
• Split one payment across several categories
• Attach receipt photos and PDFs
• Search and filter your whole history
• Multiple currencies, with your own exchange rates

PLAN AHEAD
• Monthly budgets by category, with clear progress
• Savings goals
• Recurring bills with reminders on the due date
• Credit card statements and due-date reminders
• Debts and money lent to friends and family
• Reconcile an account against your bank statement

UNDERSTAND YOUR MONEY
• A dashboard with your balances and this month at a glance
• Monthly reports: spending by category, income against expenses, trends

SAFE AND IN YOUR CONTROL
• App lock with PIN or fingerprint
• Back up to a file, protected with a passphrase, and restore anytime
• Export to CSV
• Light and dark themes

CENTSY PRO
Free covers everyday use: unlimited transactions and up to 5 accounts, 3 savings goals and 3 recurring items. Pro adds:
• Sync across your Android phone and Windows PC
• Daily cloud backup, encrypted with a passphrase only you know
• Unlimited accounts, goals and recurring items
• Yearly and custom-period reports
If Pro ends, nothing is locked or deleted: your data always stays yours.

Built in the Philippines. Questions or ideas: [contact email]
```

**Category:** Finance · **Tags:** Budget, Expense tracker, Personal finance · **Contact email:** [contact email] · **Website:** [optional] · **Privacy policy:** [published URL]

**Graphics** (to make):
- App icon 512 × 512 (from the brand assets, `docs/brand/`).
- Feature graphic 1024 × 500.
- Phone screenshots, 2–8, at least 1080 px on the short side: dashboard with the account deck, adding an expense, budgets, a monthly report, recurring with reminders, the app lock or "your data stays yours". Use the sample data (`test/support/sample_data.dart`), never real data.
- Optional: 7- and 10-inch tablet screenshots (the wide layout).

**Release notes for 1.0:** `First release: private, offline budgeting and expense tracking, with optional sync and encrypted cloud backup in Centsy Pro.`

## Microsoft Store (Partner Center)

**Product name:** Centsy (reserved; identity `FRNZ.Centsy`, ADR-067)

**Short description:** same as Play's short description.

**Description:** Play's full description with these changes:
- "on your phone" → "on your PC".
- "App lock with PIN or fingerprint" → "App lock with PIN or Windows Hello".
- In the Pro section, until Pro is sold in the Microsoft Store (D-8, R-08), add: "On Windows, Pro comes from your Centsy account: buy it in Centsy for Android and sign in with the same account."

**Category:** Personal finance · **Privacy policy URL:** required (the app connects to the internet when signed in) · **Age rating:** IARC questionnaire, same answers as Play.

**Screenshots:** 1366 × 768 or larger, the wide layout with the sidebar: dashboard, transactions, budgets, reports.

**System requirements:** Windows 10 version 1809 or later, x64. [Confirm against the MSIX's minimum version.]

## Open decisions for the product owner

1. Contact email shown publicly on both stores (a dedicated address is better than a personal one).
2. Where the privacy policy and account deletion page are published (see the release checklist): both need stable public URLs.
3. App name on Play: "Centsy: Budget & Expenses" or just "Centsy".
4. "Built in the Philippines": keep or drop.
5. Final prices (D-3) in Play Console and, later, Partner Center.

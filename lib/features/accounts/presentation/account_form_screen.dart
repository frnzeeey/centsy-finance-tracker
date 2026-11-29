import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../app_lock/application/app_lock.dart';
import '../../debts/presentation/debt_form_screen.dart' show newDebtPath;
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/presentation/upgrade_sheet.dart';
import '../../ledger/data/activity_query_repository.dart';
import '../../recurring/application/reminders.dart';
import '../../settings/application/preferences.dart';
import '../../shared/presentation/account_style.dart';
import '../../shared/presentation/institution_brands.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart' show PageBody;
import '../data/account_repository.dart';
import 'account_limit.dart';
import 'institution_picker.dart';

/// Create an account (with its opening balance) or edit one. Type,
/// currency and opening balance are set only at creation: they decide how
/// the account's history is read.
class AccountFormScreen extends ConsumerWidget {
  const AccountFormScreen({this.accountId, super.key});

  /// Null to create a new account.
  final String? accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = accountId;
    if (id == null) return const _AccountForm();
    return ref
        .watch(accountStateProvider(id))
        .when(
          data: (a) => a == null
              ? Scaffold(
                  appBar: AppBar(title: const Text('Edit account')),
                  body: const Center(
                    child: EmptyState(
                      icon: Symbols.help_rounded,
                      title: 'Account not found',
                      message: 'It may have been deleted.',
                    ),
                  ),
                )
              : _AccountForm(existing: a),
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Edit account')),
            body: const PageBody(child: SkeletonRows(count: 3)),
          ),
          error: (_, _) => Scaffold(
            appBar: AppBar(title: const Text('Edit account')),
            body: Center(
              child: ErrorState(
                title: "Couldn't load this account",
                message: 'Your data is safe. Try again.',
                onRetry: () => ref.invalidate(accountStatesProvider),
              ),
            ),
          ),
        );
  }
}

class _AccountForm extends ConsumerStatefulWidget {
  const _AccountForm({this.existing});

  final AccountState? existing;

  @override
  ConsumerState<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends ConsumerState<_AccountForm> {
  static const kinds = [
    AccountKind.cash,
    AccountKind.ewallet,
    AccountKind.bank,
    AccountKind.savings,
    AccountKind.creditCard,
    AccountKind.loan,
    AccountKind.receivable,
    AccountKind.otherAsset,
  ];

  /// Height the floating save bar takes at the bottom of the form.
  static const _saveBarClearance = Heights.button + Space.sm * 2 + Space.lg;

  late final _existing = widget.existing;
  late AccountKind _kind = _existing?.kind ?? AccountKind.cash;
  late final _name = TextEditingController(
    text: _existing?.row.name ?? accountKindLabel(_kind),
  );
  late var _nameEdited = _existing != null;
  late final _institution = TextEditingController(
    text: _existing?.row.institution ?? '',
  );

  /// The card colour (ARGB); null: automatic.
  late int? _color = _existing?.row.color;
  Money? _opening;
  late Money? _creditLimit = _existing?.creditLimit;
  late int? _statementDay = _existing?.row.statementDay;
  late int? _dueDay = _existing?.row.dueDay;

  /// Days before the due date to remind; null: off.
  late int? _reminder = _existing?.row.dueReminderDays;
  String? _nameError;
  var _saving = false;

  bool get _isEdit => _existing != null;

  /// Chosen for a new account; null: the profile's base currency.
  Currency? _chosenCurrency;

  /// An account's own currency: fixed once created. A new account starts
  /// in the profile's base currency (chosen in onboarding) and can be
  /// given any other (M4.4b); totals convert it at the stored rates.
  Currency get _currency =>
      _existing?.currency ??
      _chosenCurrency ??
      ref.read(baseCurrencyProvider).value ??
      Currencies.defaultBase;

  void _chooseCurrency(Currency? currency) {
    if (currency == null || currency == _currency) return;
    setState(() {
      _chosenCurrency = currency;
      // Typed in the old currency: start again rather than reinterpret.
      _opening = null;
      _creditLimit = null;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _institution.dispose();
    super.dispose();
  }

  void _chooseKind(AccountKind k) => setState(() {
    _kind = k;
    if (!_nameEdited) _name.text = accountKindLabel(k);
    if (k != AccountKind.creditCard) {
      _creditLimit = null;
      _statementDay = null;
      _dueDay = null;
      _reminder = null;
    }
  });

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Give the account a name');
      return;
    }
    setState(() {
      _nameError = null;
      _saving = true;
    });
    final profile = ref.read(profileIdProvider);
    final isCard = _kind == AccountKind.creditCard;
    // A reminder needs a due day.
    final reminder = isCard && _dueDay != null ? _reminder : null;
    // Asked when a reminder is set, where it makes sense to the user.
    final blocked =
        reminder != null &&
        _reminder != _existing?.row.dueReminderDays &&
        (ref.read(preferencesProvider).value?.remindersOn ?? true) &&
        !await ref
            .read(appLockProvider.notifier)
            .whileOwnDialog(
              ref.read(reminderSchedulerProvider).requestPermission,
            );
    if (!mounted) return;
    try {
      if (_isEdit) {
        await ref
            .read(accountRepositoryProvider)
            .update(
              profileId: profile,
              id: _existing!.id,
              name: name,
              institution: _institution.text,
              color: Value(_color),
              isSpendable: _existing.row.isSpendable,
              includeInNetWorth: _existing.row.includeInNetWorth,
              creditLimit: isCard ? _creditLimit : null,
              statementDay: isCard ? _statementDay : null,
              dueDay: isCard ? _dueDay : null,
              dueReminderDays: reminder,
            );
      } else {
        await ref
            .read(accountServiceProvider)
            .create(
              profileId: profile,
              name: name,
              kind: _kind,
              currency: _currency,
              openedOn: ref.read(todayProvider),
              openingBalance: _opening,
              institution: _institution.text,
              color: _color,
              creditLimit: isCard ? _creditLimit : null,
              statementDay: isCard ? _statementDay : null,
              dueDay: isCard ? _dueDay : null,
              dueReminderDays: reminder,
            );
      }
      if (!mounted) return;
      showToast(
        context,
        [
          _isEdit ? '$name saved' : '$name added',
          if (blocked)
            "Reminders won't show until you allow notifications for "
                'Centsy in system settings',
        ].join('. '),
        tone: ToastTone.success,
      );
      context.pop();
    } on AccountValidationException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      final message = switch (e.violation) {
        AccountViolation.invalidName => 'Names can be up to 100 characters.',
        AccountViolation.invalidCardDetails =>
          'Check the credit limit, statement day and due day.',
        AccountViolation.notFound => 'This account no longer exists.',
        AccountViolation.inUse => 'This account is in use.',
        AccountViolation.limitReached => null,
      };
      if (message != null) {
        showToast(context, message, tone: ToastTone.problem);
        return;
      }
      // The free limit: what Pro adds, with the form kept as typed (M6.5).
      await showUpgradeSheet(
        context,
        reason: accountLimitText(
          ref.read(entitlementServiceProvider).limit(Feature.activeAccounts),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(
        context,
        "Couldn't save. Nothing was changed; try again.",
        tone: ToastTone.problem,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild once the base currency is known ([_currency] reads it).
    ref.watch(baseCurrencyProvider);
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final isCard = _kind == AccountKind.creditCard;
    final openingLabel = switch (_kind) {
      AccountKind.creditCard || AccountKind.loan => 'Amount you owe now',
      AccountKind.receivable => 'Amount owed to you now',
      _ => 'Balance now',
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit account' : 'New account'),
        leading: IconButton(
          icon: const Icon(Symbols.close_rounded),
          tooltip: 'Close',
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: MediaQuery.paddingOf(
                  context,
                ).copyWith(bottom: _saveBarClearance),
              ),
              child: PageBody(
                maxWidth: 560,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_isEdit) ...[
                      Text('Type', style: t.labelMedium),
                      const SizedBox(height: Space.sm),
                      CategoryGrid(
                        children: [
                          for (final k in kinds)
                            CategoryTile(
                              icon: accountKindIcon(k),
                              label: accountKindLabel(k),
                              tint: accountKindTint(c, k),
                              selected: k == _kind,
                              onTap: () => _chooseKind(k),
                            ),
                        ],
                      ),
                      if (_kind == AccountKind.loan ||
                          _kind == AccountKind.receivable) ...[
                        const SizedBox(height: Space.md),
                        _DebtHint(kind: _kind),
                      ],
                      const SizedBox(height: Space.lg),
                    ] else ...[
                      Row(
                        children: [
                          CategoryIcon(
                            accountKindIcon(_kind),
                            tint: accountKindTint(c, _kind),
                          ),
                          const SizedBox(width: Space.md),
                          Expanded(
                            child: Text(
                              '${accountKindLabel(_kind)} · ${_currency.code}'
                              ' (fixed once created)',
                              style: t.bodyMedium?.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.lg),
                    ],
                    TextField(
                      controller: _name,
                      decoration: InputDecoration(
                        labelText: 'Name',
                        errorText: _nameError,
                      ),
                      maxLength: 100,
                      onChanged: (_) => _nameEdited = true,
                    ),
                    if (_kind != AccountKind.cash) ...[
                      const SizedBox(height: Space.sm),
                      InstitutionField(controller: _institution, kind: _kind),
                    ],
                    const SizedBox(height: Space.sm),
                    ListenableBuilder(
                      // Automatic follows the institution as it is typed.
                      listenable: _institution,
                      builder: (context, _) {
                        final brand = _kind == AccountKind.cash
                            ? null
                            : InstitutionBrands.match(_institution.text);
                        return CardColorPicker(
                          value: _color,
                          automatic: accountCardColor(
                            kind: _kind,
                            institution: brand?.name,
                          ),
                          automaticSource: brand != null
                              ? "${brand.name}'s colour"
                              : 'the ${accountKindLabel(_kind)} colour',
                          onChanged: (v) => setState(() => _color = v),
                        );
                      },
                    ),
                    if (!_isEdit) ...[
                      const SizedBox(height: Space.sm),
                      DropdownMenu<Currency>(
                        // Rebuilt once the base currency loads (the menu
                        // reads initialSelection only when created).
                        key: ValueKey((
                          'accountCurrency',
                          ref.watch(baseCurrencyProvider).hasValue,
                        )),
                        expandedInsets: EdgeInsets.zero,
                        label: const Text('Currency'),
                        initialSelection: _currency,
                        menuHeight: 360,
                        onSelected: _chooseCurrency,
                        dropdownMenuEntries: [
                          for (final c in Currencies.all)
                            DropdownMenuEntry(
                              value: c,
                              label: '${c.code} · ${c.name}',
                            ),
                        ],
                      ),
                      const SizedBox(height: Space.xs),
                      Text(
                        _currency == ref.watch(baseCurrencyProvider).value
                            ? 'Fixed once the account is created.'
                            : 'Fixed once the account is created. Totals '
                                  'count it at the exchange rates you keep '
                                  'in Settings; without one it is listed '
                                  'separately.',
                        style: t.bodySmall,
                      ),
                      const SizedBox(height: Space.lg),
                      AmountInput(
                        key: ValueKey(('opening', _currency)),
                        currency: _currency,
                        label: openingLabel,
                        onChanged: (m) => _opening = m,
                      ),
                      const SizedBox(height: Space.xs),
                      Text(
                        'Leave it empty to start from zero. It is never '
                        'counted as income or spending.',
                        style: t.bodySmall,
                      ),
                    ],
                    if (isCard) ...[
                      const SizedBox(height: Space.lg),
                      AmountInput(
                        key: ValueKey(('creditLimit', _currency)),
                        currency: _currency,
                        label: 'Credit limit (optional)',
                        initialValue: _creditLimit,
                        onChanged: (m) => _creditLimit = m,
                      ),
                      const SizedBox(height: Space.lg),
                      _DayMenu(
                        key: const ValueKey('statementDay'),
                        label: 'Statement day (optional)',
                        value: _statementDay,
                        onSelected: (d) => setState(() => _statementDay = d),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(
                        'The day your bank closes each statement. Centsy '
                        'then shows the statement balance and what is left '
                        'to pay of it.',
                        style: t.bodySmall,
                      ),
                      const SizedBox(height: Space.lg),
                      _DayMenu(
                        key: const ValueKey('dueDay'),
                        label: 'Payment due day (optional)',
                        value: _dueDay,
                        onSelected: (d) => setState(() => _dueDay = d),
                      ),
                      const SizedBox(height: Space.lg),
                      DropdownMenu<int>(
                        key: const ValueKey('cardReminder'),
                        enabled: _dueDay != null,
                        expandedInsets: EdgeInsets.zero,
                        label: const Text('Payment reminder'),
                        // -1 stands for "Off" (no label is shown for null).
                        initialSelection: _dueDay == null
                            ? -1
                            : _reminder ?? -1,
                        onSelected: (d) => setState(
                          () => _reminder = d == null || d < 0 ? null : d,
                        ),
                        dropdownMenuEntries: [
                          for (final d in [
                            -1,
                            ...reminderChoices,
                            // A stored value the menu doesn't offer stays.
                            if (_existing?.row.dueReminderDays
                                case final stored?
                                when !reminderChoices.contains(stored))
                              stored,
                          ])
                            DropdownMenuEntry(
                              value: d,
                              label: reminderLabel(d < 0 ? null : d),
                            ),
                        ],
                      ),
                      const SizedBox(height: Space.xs),
                      Text(
                        _dueDay == null
                            ? 'Set a due day to get a reminder.'
                            : _reminder == null
                            ? 'No reminder.'
                            : (ref
                                      .watch(preferencesProvider)
                                      .value
                                      ?.remindersOn ??
                                  true)
                            ? 'A notification at 9:00 AM that day, while '
                                  'something is still due.'
                            : 'Reminders are turned off in Settings, so '
                                  'none will show until you turn them on.',
                        style: t.bodySmall?.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 560 + Space.lg * 2,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.lg,
                      0,
                      Space.lg,
                      Space.lg,
                    ),
                    child: GlassToolbar(
                      expand: true,
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: _saving ? null : _save,
                            child: Text(_isEdit ? 'Save' : 'Add account'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A day of the month (1–31), or none.
class _DayMenu extends StatelessWidget {
  const _DayMenu({
    required this.label,
    required this.value,
    required this.onSelected,
    super.key,
  });

  final String label;
  final int? value;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) => DropdownMenu<int>(
    expandedInsets: EdgeInsets.zero,
    label: Text(label),
    // 0 stands for "None" (no label is shown for null).
    initialSelection: value ?? 0,
    onSelected: (d) => onSelected(d == null || d == 0 ? null : d),
    dropdownMenuEntries: [
      const DropdownMenuEntry(value: 0, label: 'None'),
      for (var d = 1; d <= 31; d++)
        DropdownMenuEntry(
          value: d,
          label: d >= 29 ? 'Day $d (or the last day)' : 'Day $d',
        ),
    ],
  );
}

/// Points loans and money owed to you to debts, which track the person,
/// payments with interest and a due date.
class _DebtHint extends StatelessWidget {
  const _DebtHint({required this.kind});
  final AccountKind kind;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final iOwe = kind == AccountKind.loan;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Symbols.info_rounded, size: IconSizes.md, color: c.textSecondary),
        const SizedBox(width: Space.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'To follow payments, interest and a due date with a person '
                'or lender, add it as a debt.',
                style: t.bodySmall?.copyWith(color: c.textSecondary),
              ),
              TextButton(
                onPressed: () => context.pushReplacement(
                  iOwe ? '$newDebtPath?direction=i_owe' : newDebtPath,
                ),
                child: const Text('Add a debt instead'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

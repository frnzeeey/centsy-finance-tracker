import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../categories/domain/default_categories.dart';
import '../../shared/presentation/account_style.dart';
import '../../shared/presentation/widgets.dart' show PageBody;
import '../application/onboarding_service.dart';

/// Where onboarding sends the user once finished.
enum OnboardingExit { dashboard, addTransaction }

/// First-run setup (DESIGN_SYSTEM §6): currency → first account → starter
/// categories → done. At most four screens, every one skippable, no
/// sign-up. Nothing is written until the end (OnboardingService), so
/// leaving half-way leaves no trace.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({this.onFinished, super.key});

  /// Called after the choices are saved (e.g. to open Add).
  final ValueChanged<OnboardingExit>? onFinished;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _accountKinds = [
    AccountKind.cash,
    AccountKind.ewallet,
    AccountKind.bank,
    AccountKind.creditCard,
  ];

  var _step = 0;
  var _saving = false;
  Currency _currency = Currencies.defaultBase;
  AccountKind _kind = AccountKind.cash;
  final _name = TextEditingController(text: 'Cash');
  var _nameEdited = false;
  String? _nameError;
  Money? _opening;
  FirstAccount? _account;
  final Set<String> _keys = {
    for (final c in DefaultCategories.expense) c.key,
    for (final c in DefaultCategories.income) c.key,
  };

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _next() => setState(() => _step++);

  void _back() => setState(() => _step--);

  void _chooseKind(AccountKind kind) => setState(() {
    _kind = kind;
    // Suggest a name until the user types their own.
    if (!_nameEdited) _name.text = accountKindLabel(kind);
  });

  void _saveAccountStep() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Give the account a name');
      return;
    }
    _account = FirstAccount(name: name, kind: _kind, openingBalance: _opening);
    _nameError = null;
    _next();
  }

  Future<void> _finish(OnboardingExit exit, {bool skipAll = false}) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(sessionProvider.notifier)
          .completeOnboarding(
            skipAll
                ? const OnboardingChoices()
                : OnboardingChoices(
                    currency: _currency,
                    firstAccount: _account,
                    categoryKeys: {..._keys},
                  ),
          );
      widget.onFinished?.call(exit);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(
        context,
        "Couldn't save your setup. Nothing was changed; try again.",
        tone: ToastTone.problem,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = [_currencyStep, _accountStep, _categoriesStep, _doneStep];
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _step == 0 || _step == 3
              ? null
              : IconButton(
                  onPressed: _back,
                  tooltip: 'Back',
                  icon: const Icon(Symbols.arrow_back_rounded),
                ),
          automaticallyImplyLeading: false,
          title: _step < 3
              ? Text(
                  'Step ${_step + 1} of 3',
                  style: Theme.of(context).textTheme.labelLarge,
                )
              : null,
        ),
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: _saving,
            child: AnimatedSwitcher(
              duration: Motion.of(context, Motion.enter),
              child: KeyedSubtree(
                key: ValueKey(_step),
                child: steps[_step](context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Title, explanation, content, then the step's buttons at the bottom.
  Widget _layout(
    BuildContext context, {
    required String title,
    required String message,
    required Widget content,
    required List<Widget> actions,
    Widget? header,
  }) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    return PageBody(
      maxWidth: 560,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          Semantics(header: true, child: Text(title, style: t.headlineSmall)),
          const SizedBox(height: Space.sm),
          Text(message, style: t.bodyMedium?.copyWith(color: c.textSecondary)),
          const SizedBox(height: Space.xl),
          content,
          const SizedBox(height: Space.xl),
          ...actions,
        ],
      ),
    );
  }

  Widget _currencyStep(BuildContext context) => _layout(
    context,
    header: const Padding(
      padding: EdgeInsets.only(bottom: Space.xl),
      child: Align(
        alignment: Alignment.centerLeft,
        child: CentsyLogo(height: 32),
      ),
    ),
    title: 'Know your money. Own your future.',
    message:
        'Centsy works offline and keeps your data on this device. '
        'No sign-up needed.',
    content: DropdownMenu<Currency>(
      expandedInsets: EdgeInsets.zero,
      label: const Text('Your currency'),
      initialSelection: _currency,
      enableFilter: true,
      requestFocusOnTap: true,
      onSelected: (c) => setState(() => _currency = c ?? _currency),
      dropdownMenuEntries: [
        for (final c in Currencies.all)
          DropdownMenuEntry(value: c, label: '${c.code} · ${c.name}'),
      ],
    ),
    actions: [
      FilledButton(onPressed: _next, child: const Text('Continue')),
      const SizedBox(height: Space.sm),
      TextButton(
        onPressed: _saving
            ? null
            : () => _finish(OnboardingExit.dashboard, skipAll: true),
        child: const Text('Skip setup'),
      ),
    ],
  );

  Widget _accountStep(BuildContext context) {
    final c = context.centsy;
    final isCard = _kind == AccountKind.creditCard;
    return _layout(
      context,
      title: 'Your first account',
      message:
          'Where do you keep the money you spend? You can add more '
          'accounts later.',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CategoryGrid(
            children: [
              for (final k in _accountKinds)
                CategoryTile(
                  icon: accountKindIcon(k),
                  label: accountKindLabel(k),
                  tint: accountKindTint(c, k),
                  selected: k == _kind,
                  onTap: () => _chooseKind(k),
                ),
            ],
          ),
          const SizedBox(height: Space.lg),
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: 'Name',
              errorText: _nameError,
            ),
            maxLength: 100,
            onChanged: (_) => _nameEdited = true,
          ),
          const SizedBox(height: Space.sm),
          AmountInput(
            key: ValueKey(_currency),
            currency: _currency,
            label: isCard ? 'Amount you owe now' : 'Balance now',
            initialValue: _opening,
            onChanged: (m) => _opening = m,
          ),
          const SizedBox(height: Space.xs),
          Text(
            isCard
                ? 'Leave it empty if you owe nothing.'
                : 'Leave it empty to start from zero.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: _saveAccountStep,
          child: const Text('Continue'),
        ),
        const SizedBox(height: Space.sm),
        TextButton(
          onPressed: () {
            _account = null;
            _next();
          },
          child: const Text('Skip (start with a Cash wallet)'),
        ),
      ],
    );
  }

  Widget _categoriesStep(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    Widget group(String title, List<DefaultCategory> cats) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: t.labelLarge),
        const SizedBox(height: Space.sm),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final cat in cats)
              // Selected: filled with a check. Unselected: plain with an
              // outline and the category icon (found on the emulator:
              // the two fills alone were almost the same).
              FilterChip(
                // The check replaces the icon (drawn over it, it looked muddy).
                avatar: _keys.contains(cat.key)
                    ? null
                    : Icon(categoryIcon(cat.icon), size: IconSizes.sm),
                label: Text(cat.name),
                selected: _keys.contains(cat.key),
                showCheckmark: true,
                checkmarkColor: c.onPrimaryContainer,
                backgroundColor: c.surface,
                side: _keys.contains(cat.key)
                    ? BorderSide.none
                    : BorderSide(color: c.borderStrong),
                onSelected: (on) => setState(
                  () => on ? _keys.add(cat.key) : _keys.remove(cat.key),
                ),
              ),
          ],
        ),
      ],
    );
    return _layout(
      context,
      title: 'Starter categories',
      message: 'Keep the ones you use. You can change them any time.',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          group('Spending', DefaultCategories.expense),
          const SizedBox(height: Space.lg),
          group('Money in', DefaultCategories.income),
        ],
      ),
      actions: [
        FilledButton(onPressed: _next, child: const Text('Continue')),
        const SizedBox(height: Space.sm),
        TextButton(
          onPressed: () {
            _keys
              ..clear()
              ..addAll({
                for (final c in DefaultCategories.expense) c.key,
                for (final c in DefaultCategories.income) c.key,
              });
            _next();
          },
          child: const Text('Skip (keep them all)'),
        ),
      ],
    );
  }

  Widget _doneStep(BuildContext context) {
    final account = _account ?? OnboardingChoices.skippedAccount;
    return _layout(
      context,
      header: Padding(
        padding: const EdgeInsets.only(bottom: Space.lg),
        child: Align(
          alignment: Alignment.centerLeft,
          child: CategoryIcon(
            Symbols.check_rounded,
            tint: context.centsy.success,
            size: 56,
          ),
        ),
      ),
      title: "You're all set",
      message:
          '${account.name} is ready in ${_currency.code}, with '
          '${_keys.length} categories. Record your first transaction now, '
          'or look around first.',
      content: const SizedBox.shrink(),
      actions: [
        FilledButton.icon(
          onPressed: _saving
              ? null
              : () => _finish(OnboardingExit.addTransaction),
          icon: const Icon(Symbols.add_rounded),
          label: const Text('Add your first transaction'),
        ),
        const SizedBox(height: Space.sm),
        OutlinedButton(
          onPressed: _saving ? null : () => _finish(OnboardingExit.dashboard),
          child: const Text('Go to the dashboard'),
        ),
      ],
    );
  }
}

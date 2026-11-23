import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart' show AccountSummary;
import '../../shared/presentation/widgets.dart' show PageBody, longDate;
import '../data/exchange_rate_repository.dart';
import 'rate_label.dart';

/// The exchange rates page, under Settings (M4.4b).
const exchangeRatesPath = '/settings/rates';

/// The rates between two currencies, either direction, newest first: the
/// first is the one totals use today.
final class RateGroup {
  const RateGroup(this.title, this.rates);

  /// "USD and PHP", in the direction of the newest rate.
  final String title;
  final List<StoredRate> rates;
}

/// [rates] by pair of currencies (a rate and its inverse are one pair),
/// newest first within a pair; pairs by title.
List<RateGroup> rateGroupsOf(List<StoredRate> rates) {
  final byPair = <String, List<StoredRate>>{};
  for (final r in rates) {
    final codes = [r.rate.base.code, r.rate.quote.code]..sort();
    byPair.putIfAbsent(codes.join('/'), () => []).add(r);
  }
  return [
    for (final group in byPair.values)
      () {
        group.sort((a, b) => b.asOf.compareTo(a.asOf));
        final newest = group.first.rate;
        return RateGroup(
          '${newest.base.code} and ${newest.quote.code}',
          List.unmodifiable(group),
        );
      }(),
  ]..sort((a, b) => a.title.compareTo(b.title));
}

/// Stored exchange rates (ADR-040): totals in the main currency count
/// other currencies at the latest rate on or before each day. Rates are
/// typed here or kept from a currency exchange; never fetched.
class ExchangeRatesScreen extends ConsumerWidget {
  const ExchangeRatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rates = ref.watch(exchangeRatesProvider);
    final base = ref.watch(baseCurrencyProvider).value;
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exchange rates'),
        actions: [
          IconButton(
            icon: const Icon(Symbols.add_rounded),
            tooltip: 'Add a rate',
            onPressed: () => showRateSheet(context),
          ),
        ],
      ),
      body: rates.when(
        loading: () => const PageBody(child: SkeletonRows(count: 3)),
        error: (_, _) => Center(
          child: ErrorState(
            title: "Couldn't load your rates",
            message: 'Your data is safe. Try again.',
            onRetry: () => ref.invalidate(exchangeRatesProvider),
          ),
        ),
        data: (list) => PageBody(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Totals${base == null ? '' : ' in ${base.code}'} count other '
                'currencies at the latest rate on or before each day. '
                'Without one, amounts are listed separately, never added '
                'one to one. Centsy never fetches rates: type them here, or '
                'keep the rate of an exchange you record.',
                style: t.bodyMedium?.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: Space.lg),
              if (list.isEmpty)
                EmptyState(
                  icon: Symbols.currency_exchange_rounded,
                  title: 'No rates yet',
                  message:
                      'Add one to count accounts in other currencies in your '
                      'totals.',
                  action: FilledButton.icon(
                    onPressed: () => showRateSheet(context),
                    icon: const Icon(Symbols.add_rounded),
                    label: const Text('Add a rate'),
                  ),
                )
              else
                for (final group in rateGroupsOf(list)) ...[
                  SectionCard(
                    title: group.title,
                    child: Column(
                      children: [
                        for (final (i, r) in group.rates.indexed)
                          _RateTile(rate: r, inUse: i == 0),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RateTile extends ConsumerWidget {
  const _RateTile({required this.rate, required this.inUse});

  final StoredRate rate;
  final bool inUse;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(exchangeRateRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    // Read now: undo runs after this row is gone.
    final today = ref.read(todayProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repo.delete(profile, rate.id);
      showToastWith(
        messenger,
        'Rate of ${longDate(rate.asOf)} deleted',
        actionLabel: 'Undo',
        onAction: () => unawaited(
          repo.save(profile, rate.rate, asOf: rate.asOf, today: today),
        ),
      );
    } on Object {
      showToastWith(
        messenger,
        "Couldn't delete the rate. Nothing was changed.",
        tone: ToastTone.problem,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(rateLabel(rate.rate)),
    subtitle: Text(
      inUse
          ? 'In use since ${longDate(rate.asOf)}'
          : 'From ${longDate(rate.asOf)}',
    ),
    trailing: IconButton(
      icon: const Icon(Symbols.delete_rounded),
      tooltip: 'Delete the rate of ${longDate(rate.asOf)}',
      onPressed: () => _delete(context, ref),
    ),
  );
}

/// A sheet to type a rate: 1 unit of one currency in another, from a day
/// (today or earlier). Saving replaces a rate between the same two
/// currencies that day.
Future<void> showRateSheet(BuildContext context) => showCentsySheet<void>(
  context: context,
  glass: true,
  isScrollControlled: true,
  builder: (_) => _RateSheet(messenger: ScaffoldMessenger.of(context)),
);

class _RateSheet extends ConsumerStatefulWidget {
  const _RateSheet({required this.messenger});

  /// The page's messenger: toasts outlive the sheet.
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_RateSheet> createState() => _RateSheetState();
}

class _RateSheetState extends ConsumerState<_RateSheet> {
  Currency? _from;
  Currency? _to;
  final _text = TextEditingController();
  late CalendarDate _asOf = ref.read(todayProvider);
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// The main currency, and the first other currency an account holds
  /// (else USD, or EUR when USD is the main one).
  (Currency, Currency) _defaults() {
    final base =
        ref.watch(baseCurrencyProvider).value ?? Currencies.defaultBase;
    final held = [
      for (final a
          in ref.watch(accountListProvider).value ?? const <AccountSummary>[])
        if (!a.isArchived) a.balance.currency,
    ];
    final other =
        held.where((c) => c != base).firstOrNull ??
        (base == Currencies.usd ? Currencies.eur : Currencies.usd);
    return (other, base);
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_asOf.year, _asOf.month, _asOf.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (picked != null) {
      setState(
        () => _asOf = CalendarDate(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _save(Currency from, Currency to) async {
    if (from == to) {
      setState(() => _error = 'Choose two different currencies');
      return;
    }
    final ExchangeRate rate;
    try {
      rate = ExchangeRate.parse(from, to, _text.text.trim());
    } on ArgumentError {
      setState(() => _error = 'Enter a rate above zero, like 58.125');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref
          .read(exchangeRateRepositoryProvider)
          .save(
            ref.read(profileIdProvider),
            rate,
            asOf: _asOf,
            today: ref.read(todayProvider),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      showToastWith(
        widget.messenger,
        'Rate saved: ${rateLabel(rate)}',
        tone: ToastTone.success,
      );
    } on Object {
      if (!mounted) return;
      setState(() => _busy = false);
      showToastWith(
        widget.messenger,
        "Couldn't save the rate. Nothing was changed; try again.",
        tone: ToastTone.problem,
      );
    }
  }

  DropdownMenu<Currency> _menu(
    String label,
    Currency value,
    ValueChanged<Currency> onSelected,
  ) => DropdownMenu<Currency>(
    // Rebuilt when the default changes (accounts and the main currency
    // load after the sheet opens).
    key: ValueKey((label, value)),
    expandedInsets: EdgeInsets.zero,
    label: Text(label),
    initialSelection: value,
    menuHeight: 300,
    onSelected: (c) {
      if (c != null) setState(() => onSelected(c));
    },
    dropdownMenuEntries: [
      for (final c in Currencies.all)
        DropdownMenuEntry(value: c, label: '${c.code} · ${c.name}'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final (defaultFrom, defaultTo) = _defaults();
    final from = _from ?? defaultFrom;
    final to = _to ?? defaultTo;
    final today = ref.watch(todayProvider);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Space.lg,
          0,
          Space.lg,
          Space.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('New rate', style: t.titleMedium),
            ),
            const SizedBox(height: Space.md),
            _menu('1 unit of', from, (v) => _from = v),
            const SizedBox(height: Space.md),
            _menu('In', to, (v) => _to = v),
            const SizedBox(height: Space.md),
            TextField(
              controller: _text,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Rate',
                helperText: '1 ${from.code} = this many ${to.code}',
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: Space.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionChip(
                avatar: Icon(
                  Symbols.event_rounded,
                  size: 18,
                  color: c.textSecondary,
                ),
                label: Text(
                  _asOf == today ? 'From today' : 'From ${longDate(_asOf)}',
                ),
                onPressed: _pickDate,
              ),
            ),
            const SizedBox(height: Space.xs),
            Text(
              'Totals use it from that day until a newer rate. A rate '
              'between the same two currencies that day is replaced.',
              style: t.bodySmall?.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: _busy ? null : () => _save(from, to),
              child: const Text('Save rate'),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_info.dart';
import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../backup/presentation/your_data_screen.dart' show yourDataPath;
import '../../shared/presentation/date_style.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart' show PageBody;
import '../application/preferences.dart';

/// Debug-only reference of tokens and components (M1.2).
const designGalleryPath = '/settings/design-system';

/// Settings (PRD §5, M3.9a): appearance, currency and dates, reminders,
/// your data, privacy. Every change is saved at once; there is no Save
/// button. Only settings that work are shown (REDESIGN_AUDIT §6): the app
/// lock arrives in M3.9b.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs =
        ref.watch(preferencesProvider).value ?? const AppPreferences();
    final notifier = ref.read(preferencesProvider.notifier);
    final currency = ref.watch(baseCurrencyProvider).value;
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final secondary = t.bodyMedium?.copyWith(color: c.textSecondary);
    const gap = SizedBox(height: Space.lg);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageBody(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              title: 'Appearance',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Theme', style: t.titleSmall),
                  const SizedBox(height: Space.sm),
                  SegmentedButton<ThemeChoice>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeChoice.system,
                        label: Text('Device'),
                        tooltip: 'Follow the device',
                      ),
                      ButtonSegment(
                        value: ThemeChoice.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeChoice.dark,
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {prefs.theme},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => notifier.setTheme(s.single),
                  ),
                  const SizedBox(height: Space.md),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: prefs.reduceTransparency,
                    onChanged: notifier.setReduceTransparency,
                    title: const Text('Reduce transparency'),
                    subtitle: const Text(
                      'Menus, dialogs and the navigation bar get solid '
                      'backgrounds instead of frosted glass.',
                    ),
                  ),
                ],
              ),
            ),
            gap,
            SectionCard(
              title: 'Money and dates',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _NavTile(
                    icon: Symbols.payments_rounded,
                    title: 'Main currency',
                    value: currency == null
                        ? ''
                        : '${currency.code} · ${currency.name}',
                    onTap: currency == null
                        ? null
                        : () => _changeCurrency(context, ref, currency),
                  ),
                  _NavTile(
                    icon: Symbols.calendar_month_rounded,
                    title: 'Date format',
                    value: prefs.dateStyle.format(_example(ref)),
                    onTap: () =>
                        _changeDateStyle(context, ref, prefs.dateStyle),
                  ),
                ],
              ),
            ),
            gap,
            SectionCard(
              title: 'Notifications',
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: prefs.remindersOn,
                onChanged: (on) => _setReminders(context, ref, on),
                title: const Text('Reminders for recurring items'),
                subtitle: Text(
                  prefs.remindersOn
                      ? 'At 9:00 AM, for each item with a reminder set.'
                      : 'Off. Items keep their reminder settings for when '
                            'you turn this on.',
                ),
              ),
            ),
            gap,
            SectionCard(
              title: 'Your data',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _NavTile(
                    icon: Symbols.database_rounded,
                    title: 'Back up, restore and export',
                    onTap: () => context.go(yourDataPath),
                  ),
                  _NavTile(
                    icon: Symbols.fact_check_rounded,
                    title: 'Check your data',
                    value: 'Make sure every balance adds up',
                    onTap: () => context.push<void>('/data-check'),
                  ),
                ],
              ),
            ),
            gap,
            SectionCard(
              title: 'Privacy',
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Symbols.lock_rounded,
                    size: IconSizes.md,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Text(
                      'Centsy has no account, no ads and no analytics. Your '
                      'data is encrypted on this device and only leaves it '
                      'when you save a backup or an export.',
                      style: secondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.xl),
            Text(
              'Centsy $appVersion',
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: c.textSecondary),
            ),
            if (kDebugMode) ...[
              const SizedBox(height: Space.sm),
              Center(
                child: TextButton.icon(
                  onPressed: () => context.go(designGalleryPath),
                  icon: const Icon(Symbols.palette_rounded),
                  label: const Text('Design system (debug)'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Today, to show what each date format looks like.
  static DateTime _example(WidgetRef ref) {
    final today = ref.read(todayProvider);
    return DateTime(today.year, today.month, today.day);
  }

  static Future<void> _setReminders(
    BuildContext context,
    WidgetRef ref,
    bool on,
  ) async {
    await ref.read(preferencesProvider.notifier).setRemindersOn(on);
    if (!on) return;
    // Asked here too: turning reminders on is a clear moment to ask.
    final allowed = await ref
        .read(reminderSchedulerProvider)
        .requestPermission();
    if (!allowed && context.mounted) {
      showToast(
        context,
        "Reminders won't show until you allow notifications for Centsy in "
        'system settings',
        tone: ToastTone.problem,
      );
    }
  }

  static Future<void> _changeDateStyle(
    BuildContext context,
    WidgetRef ref,
    DateStyle current,
  ) async {
    final example = _example(ref);
    final chosen = await _pick<DateStyle>(
      context,
      title: 'Date format',
      options: [
        for (final s in DateStyle.values)
          (value: s, title: s.format(example), subtitle: _styleName(s)),
      ],
      selected: current,
    );
    if (chosen == null || chosen == current) return;
    await ref.read(preferencesProvider.notifier).setDateStyle(chosen);
  }

  static String _styleName(DateStyle s) => switch (s) {
    DateStyle.monthFirst => 'Month first',
    DateStyle.dayFirst => 'Day first',
    DateStyle.iso => 'Year first (ISO 8601)',
  };

  static Future<void> _changeCurrency(
    BuildContext context,
    WidgetRef ref,
    Currency current,
  ) async {
    final chosen = await _pick<Currency>(
      context,
      title: 'Main currency',
      options: [
        for (final c in Currencies.all)
          (value: c, title: '${c.code} · ${c.name}', subtitle: null),
      ],
      selected: current,
    );
    if (chosen == null || chosen == current || !context.mounted) return;
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: 'Make ${chosen.code} your main currency?',
        message:
            'Totals on the dashboard and in reports will be in '
            '${chosen.code}. Nothing is converted: accounts, budgets and '
            'goals keep their own currency, and amounts in ${current.code} '
            'are listed separately.',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Use ${chosen.code}'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(profileRepositoryProvider)
          .setBaseCurrency(ref.read(profileIdProvider), chosen);
      ref.invalidate(baseCurrencyProvider);
      if (context.mounted) {
        showToast(
          context,
          'Main currency is now ${chosen.code}',
          tone: ToastTone.success,
        );
      }
    } on Object {
      if (context.mounted) {
        showToast(
          context,
          "Couldn't change the currency. Nothing was changed.",
          tone: ToastTone.problem,
        );
      }
    }
  }

  /// A sheet listing [options], [selected] ticked. Null if dismissed.
  static Future<T?> _pick<T>(
    BuildContext context, {
    required String title,
    required List<({T value, String title, String? subtitle})> options,
    required T selected,
  }) => showCentsySheet<T>(
    context: context,
    glass: true,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                0,
                Space.lg,
                Space.sm,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final o in options)
                    ListTile(
                      title: Text(o.title),
                      subtitle: o.subtitle == null ? null : Text(o.subtitle!),
                      selected: o.value == selected,
                      trailing: o.value == selected
                          ? const Icon(Symbols.check_rounded)
                          : null,
                      onTap: () => Navigator.of(sheetContext).pop(o.value),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A row that opens something: icon, title, current value, chevron.
class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.value,
  });

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(title),
    subtitle: value == null || value!.isEmpty ? null : Text(value!),
    trailing: const Icon(Symbols.chevron_right_rounded),
    onTap: onTap,
  );
}

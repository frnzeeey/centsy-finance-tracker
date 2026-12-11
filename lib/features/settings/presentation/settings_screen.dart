import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_info.dart';
import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../app_lock/application/app_lock.dart';
import '../../app_lock/data/device_auth.dart';
import '../../app_lock/presentation/app_lock_screen.dart' show quickUnlockName;
import '../../app_lock/presentation/pin_setup_screen.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/presentation/account_screen.dart' show accountPath;
import '../../backup/presentation/your_data_screen.dart' show yourDataPath;
import '../../exchange_rates/presentation/exchange_rates_screen.dart'
    show exchangeRatesPath;
import '../../shared/presentation/date_style.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart' show PageBody;
import '../application/preferences.dart';

/// Debug-only reference of tokens and components (M1.2).
const designGalleryPath = '/settings/design-system';

/// Settings (PRD §5, M3.9a): appearance, currency and dates, reminders,
/// your data, privacy and the app lock (M3.9b). Every change is saved at
/// once; there is no Save button. Only settings that work are shown
/// (REDESIGN_AUDIT §6).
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
    final hasAccounts = ref.watch(authServiceProvider) != null;
    final email = ref.watch(signedInAccountProvider).value?.email;
    const gap = SizedBox(height: Space.xl);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageBody(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasAccounts) ...[
              ListGroup(
                title: 'Account',
                dividerIndent: settingsRowIndent,
                children: [
                  _NavTile(
                    icon: Symbols.account_circle_rounded,
                    title: email ?? 'Sign in',
                    value: email == null
                        ? 'Optional. Your data stays on this device.'
                        : 'Signed in',
                    onTap: () => context.go(accountPath),
                  ),
                ],
              ),
              gap,
            ],
            ListGroup(
              title: 'Appearance',
              dividerIndent: settingsRowIndent,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.sm,
                    0,
                    Space.sm,
                    Space.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Symbols.contrast_rounded),
                        title: Text('Theme'),
                      ),
                      CentsySegmented<ThemeChoice>(
                        segments: const [
                          CentsySegment(
                            value: ThemeChoice.system,
                            label: Text('Device'),
                            tooltip: 'Follow the device',
                          ),
                          CentsySegment(
                            value: ThemeChoice.light,
                            label: Text('Light'),
                          ),
                          CentsySegment(
                            value: ThemeChoice.dark,
                            label: Text('Dark'),
                          ),
                        ],
                        selected: {prefs.theme},
                        onSelectionChanged: (s) => notifier.setTheme(s.single),
                      ),
                    ],
                  ),
                ),
                _SwitchTile(
                  icon: Symbols.blur_off_rounded,
                  value: prefs.reduceTransparency,
                  onChanged: notifier.setReduceTransparency,
                  title: 'Reduce transparency',
                  subtitle:
                      'Menus, dialogs and the navigation bar get solid '
                      'backgrounds instead of frosted glass.',
                ),
              ],
            ),
            gap,
            ListGroup(
              title: 'Money and dates',
              dividerIndent: settingsRowIndent,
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
                  icon: Symbols.currency_exchange_rounded,
                  title: 'Exchange rates',
                  value: switch (ref.watch(exchangeRatesProvider).value) {
                    null => '',
                    [] => 'None yet',
                    [_] => '1 rate',
                    final rates => '${rates.length} rates',
                  },
                  onTap: () => context.go(exchangeRatesPath),
                ),
                _NavTile(
                  icon: Symbols.calendar_month_rounded,
                  title: 'Date format',
                  value: prefs.dateStyle.format(_example(ref)),
                  onTap: () => _changeDateStyle(context, ref, prefs.dateStyle),
                ),
              ],
            ),
            gap,
            ListGroup(
              title: 'Notifications',
              dividerIndent: settingsRowIndent,
              children: [
                _SwitchTile(
                  icon: Symbols.notifications_rounded,
                  value: prefs.remindersOn,
                  onChanged: (on) => _setReminders(context, ref, on),
                  title: 'Reminders for recurring items and card payments',
                  subtitle: prefs.remindersOn
                      ? 'At 9:00 AM, for each item or card with a reminder set.'
                      : 'Off. Items and cards keep their reminder settings for '
                            'when you turn this on.',
                ),
              ],
            ),
            gap,
            ListGroup(
              title: 'Your data',
              dividerIndent: settingsRowIndent,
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
            gap,
            _PrivacyGroup(hasAccounts: hasAccounts),
            const SizedBox(height: Space.xxl),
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
        .read(appLockProvider.notifier)
        .whileOwnDialog(ref.read(reminderSchedulerProvider).requestPermission);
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
            '${chosen.code}. Accounts, budgets and goals keep their own '
            'currency. Other currencies count in the dashboard totals at '
            'the exchange rates you keep; without a rate they are listed '
            'separately, never added one to one.',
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
                      title: WholeWordsText(o.title),
                      subtitle: o.subtitle == null
                          ? null
                          : WholeWordsText(o.subtitle!),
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
    contentPadding: _rowPadding,
    leading: Icon(icon),
    title: WholeWordsText(title),
    subtitle: value == null || value!.isEmpty ? null : WholeWordsText(value!),
    trailing: const Icon(Symbols.chevron_right_rounded),
    onTap: onTap,
  );
}

/// Where a settings row's text starts, measured from its list group's
/// edge: the group's padding, the row's, the 24 px icon and the list
/// tile's gap. Dividers start here, under the text, not the icon.
const settingsRowIndent = Space.sm + Space.sm + IconSizes.lg + Space.lg;

const _rowPadding = EdgeInsets.symmetric(horizontal: Space.sm);

/// A row that turns something on or off: icon, title, explanation, switch.
/// Every row in a group starts with an icon, so the dividers line up.
class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: _rowPadding,
    secondary: Icon(icon),
    value: value,
    onChanged: onChanged,
    title: WholeWordsText(title),
    subtitle: subtitle == null ? null : WholeWordsText(subtitle!),
  );
}

/// The Privacy group: the app lock rows, hiding Centsy in recent apps,
/// and under the group what Centsy does with your data.
class _PrivacyGroup extends ConsumerWidget {
  const _PrivacyGroup({required this.hasAccounts});

  final bool hasAccounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs =
        ref.watch(preferencesProvider).value ?? const AppPreferences();
    final c = context.centsy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListGroup(
          title: 'Privacy',
          dividerIndent: settingsRowIndent,
          children: [
            ..._AppLockSettings.rows(context, ref),
            if (ref.watch(windowPrivacyProvider).supported)
              _SwitchTile(
                icon: Symbols.visibility_off_rounded,
                value: prefs.hideInRecents,
                onChanged: ref
                    .read(preferencesProvider.notifier)
                    .setHideInRecents,
                title: 'Hide in recent apps',
                subtitle:
                    'Recent apps show a blank screen, and screenshots '
                    'of Centsy are blocked.',
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Symbols.shield_rounded,
                size: IconSizes.md,
                color: c.textSecondary,
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Text(
                  hasAccounts
                      ? 'Centsy has no ads and no analytics. Your data '
                            'is encrypted on this device and only leaves '
                            'it when you save a backup or an export. '
                            'Signing in uploads none of it.'
                      : 'Centsy has no account, no ads and no '
                            'analytics. Your data is encrypted on this '
                            'device and only leaves it when you save a '
                            'backup or an export.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// App lock (M3.9b, ADR-036): on or off, fingerprint or face, when it
/// locks, and changing the PIN. Changing or turning it off asks for the
/// current PIN first.
abstract final class _AppLockSettings {
  static String autoLockLabel(AutoLock a) => switch (a) {
    AutoLock.immediately => 'Immediately',
    AutoLock.after1Minute => 'After 1 minute',
    AutoLock.after5Minutes => 'After 5 minutes',
    AutoLock.after15Minutes => 'After 15 minutes',
  };

  /// The rows, for the Privacy group to separate with its dividers. Built
  /// with the group's [ref], so they rebuild when the lock changes.
  static List<Widget> rows(BuildContext context, WidgetRef ref) {
    final lock = ref.watch(appLockProvider).value ?? const AppLockState();
    final support = ref.watch(deviceAuthSupportProvider).value;
    final notifier = ref.read(appLockProvider.notifier);

    void toast(String message, {ToastTone tone = ToastTone.success}) {
      if (context.mounted) showToast(context, message, tone: tone);
    }

    Future<void> setOn(bool on) async {
      final pin = await askPin(
        context,
        on ? PinPurpose.turnOn : PinPurpose.turnOff,
      );
      if (pin == null) return;
      try {
        if (on) {
          await notifier.turnOn(pin);
          toast('App lock is on');
        } else {
          await notifier.turnOff();
          toast('App lock is off');
        }
      } on Object {
        toast(
          "Couldn't change the app lock. Nothing was changed.",
          tone: ToastTone.problem,
        );
      }
    }

    Future<void> changePin() async {
      final pin = await askPin(context, PinPurpose.change);
      if (pin == null) return;
      try {
        await notifier.changePin(pin);
        toast('PIN changed');
      } on Object {
        toast(
          "Couldn't change the PIN. Your old PIN still works.",
          tone: ToastTone.problem,
        );
      }
    }

    Future<void> setBiometrics(bool on) async {
      final result = await notifier.setBiometrics(on);
      switch (result) {
        case DeviceAuthResult.success || DeviceAuthResult.cancelled:
          break;
        case DeviceAuthResult.lockedOut || DeviceAuthResult.unavailable:
          toast(
            "Couldn't confirm your ${quickUnlockName()}. Try again later.",
            tone: ToastTone.problem,
          );
      }
    }

    Future<void> chooseAutoLock() async {
      final chosen = await SettingsScreen._pick<AutoLock>(
        context,
        title: 'Lock when away',
        options: [
          for (final a in AutoLock.values)
            (value: a, title: autoLockLabel(a), subtitle: null),
        ],
        selected: lock.autoLock,
      );
      if (chosen != null && chosen != lock.autoLock) {
        await notifier.setAutoLock(chosen);
      }
    }

    return [
      _SwitchTile(
        icon: Symbols.lock_rounded,
        value: lock.enabled,
        onChanged: setOn,
        title: 'App lock',
        subtitle: lock.enabled
            ? 'Centsy asks for your PIN when you open it.'
            : 'Ask for a PIN when Centsy opens.',
      ),
      if (lock.enabled) ...[
        if (support?.biometrics ?? false)
          _SwitchTile(
            icon: Symbols.fingerprint_rounded,
            value: lock.biometrics,
            onChanged: setBiometrics,
            title: 'Unlock with ${quickUnlockName()}',
          ),
        _NavTile(
          icon: Symbols.timer_rounded,
          title: 'Lock when away',
          value: autoLockLabel(lock.autoLock),
          onTap: chooseAutoLock,
        ),
        _NavTile(
          icon: Symbols.password_rounded,
          title: 'Change PIN',
          onTap: changePin,
        ),
      ],
    ];
  }
}

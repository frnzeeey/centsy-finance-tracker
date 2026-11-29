import 'package:centsy_finance_tracker/app/app_info.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/router.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/settings/presentation/settings_screen.dart'
    show settingsRowIndent;
import 'package:centsy_finance_tracker/features/shared/presentation/date_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_reminder_scheduler.dart';
import '../../support/sample_recurring.dart';

const phone = Size(390, 1800);

/// Settings (M3.9a) in the running app on the sample data (today: Nov 21,
/// 2026). Every change is saved at once and applies across the app.
void main() {
  late SeededApp app;
  late Map<String, String> templates;
  late ProviderContainer container;
  late FakeReminderScheduler reminders;

  tearDown(() => DateStyle.current = DateStyle.monthFirst);

  SettingsRepository settings() =>
      SettingsRepository(app.db, clock: sampleClock);

  Future<void> pump(
    WidgetTester tester, {
    String location = '/settings',
    bool recurring = false,
    bool allowNotifications = true,
    Map<String, String> saved = const {},
    Size size = phone,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    templates = recurring ? await seedSampleRecurring(app) : {};
    for (final MapEntry(:key, :value) in saved.entries) {
      await settings().write(key, value);
    }
    reminders = FakeReminderScheduler(allowPermission: allowNotifications);
    container = ProviderContainer(
      overrides: appOverrides(
        app.db,
        location: location.replaceAllMapped(
          RegExp(r'\{([^}]+)\}'),
          (m) => templates[m[1]]!,
        ),
        reminders: reminders,
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await app.db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  BuildContext screen(WidgetTester tester) =>
      tester.element(find.widgetWithText(AppBar, 'Settings'));

  testWidgets('shows each section with what is set now', (tester) async {
    await pump(tester);
    for (final heading in [
      'Appearance',
      'Money and dates',
      'Notifications',
      'Your data',
      'Privacy',
    ]) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    expect(find.text('PHP · Philippine Peso'), findsOneWidget);
    expect(find.text('Nov 21, 2026'), findsOneWidget);
    expect(find.text('Centsy $appVersion'), findsOneWidget);
    expect(
      find.textContaining('no account, no ads and no analytics'),
      findsOneWidget,
    );
    expect(find.text('App lock'), findsOneWidget);
    expect(find.text('Hide in recent apps'), findsOneWidget);
    // Only settings that work: the lock's options appear once it is on.
    expect(find.text('Change PIN'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('theme: dark applies at once, is saved, and Device follows '
      'the device again', (tester) async {
    await pump(tester);
    expect(Theme.of(screen(tester)).brightness, Brightness.light);

    await tap(tester, find.text('Dark'));
    expect(Theme.of(screen(tester)).brightness, Brightness.dark);
    expect(await settings().read(SettingKeys.theme), 'dark');

    await tap(tester, find.text('Device'));
    expect(Theme.of(screen(tester)).brightness, Brightness.light);
    expect(await settings().read(SettingKeys.theme), 'system');
  });

  testWidgets('a saved theme is used from the start', (tester) async {
    await pump(tester, location: '/', saved: {SettingKeys.theme: 'dark'});
    expect(
      Theme.of(tester.element(find.text('Home').first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('reduce transparency makes glass opaque everywhere', (
    tester,
  ) async {
    await pump(tester);
    expect(GlassScope.reduceTransparencyOf(screen(tester)), isFalse);
    await tap(tester, find.text('Reduce transparency'));
    expect(GlassScope.reduceTransparencyOf(screen(tester)), isTrue);
    expect(await settings().read(SettingKeys.reduceTransparency), 'true');
  });

  testWidgets('date format: day first rewrites dates across the app', (
    tester,
  ) async {
    // Screens already built (kept alive by the shell) must follow too:
    // open Transactions and the dashboard first.
    await pump(tester, location: '/transactions', recurring: true);
    expect(find.textContaining('Thu, Nov 19'), findsWidgets);
    final router = container.read(routerProvider);
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.textContaining('Nov 25'), findsWidgets);
    router.go('/settings');
    await tester.pumpAndSettle();

    await tap(tester, find.text('Date format'));
    expect(find.text('Month first'), findsOneWidget);
    expect(find.text('2026-11-21'), findsOneWidget);
    await tap(tester, find.text('21 Nov 2026'));

    expect(find.text('21 Nov 2026'), findsOneWidget);
    expect(await settings().read(SettingKeys.dateFormat), 'dayFirst');

    // The dashboard's Coming up (a cached view model) follows…
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.textContaining('25 Nov'), findsWidgets);
    expect(find.textContaining('Nov 25'), findsNothing);
    // …and so do Transactions' day headers (plain widgets, no provider
    // depends on the format: rebuilt by CentsyApp).
    router.go('/transactions');
    await tester.pumpAndSettle();
    expect(find.textContaining('Thu 19 Nov'), findsWidgets);
    expect(find.textContaining('Thu, Nov 19'), findsNothing);
  });

  testWidgets('a saved date format is used from the start', (tester) async {
    await pump(
      tester,
      location: '/',
      recurring: true,
      saved: {SettingKeys.dateFormat: 'iso'},
    );
    expect(find.textContaining('2026-11-25'), findsWidgets);
    expect(find.textContaining('Nov 25'), findsNothing);
  });

  testWidgets('main currency changes after confirming; nothing converted', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text('Main currency'));
    await tap(tester, find.text('USD · US Dollar'));
    expect(find.text('Make USD your main currency?'), findsOneWidget);
    expect(find.textContaining('never added one to one'), findsOneWidget);
    await tap(tester, find.text('Use USD'));

    expect(find.text('Main currency is now USD'), findsOneWidget);
    expect(find.text('USD · US Dollar'), findsOneWidget);
    final profile = await app.db.select(app.db.profileTable).getSingle();
    expect(profile.baseCurrency, 'USD');
    final accounts = await app.db.select(app.db.accountTable).get();
    expect(accounts.map((a) => a.currencyCode).toSet(), {'PHP'});
  });

  testWidgets('main currency: cancel changes nothing', (tester) async {
    await pump(tester);
    await tap(tester, find.text('Main currency'));
    await tap(tester, find.text('EUR · Euro'));
    await tap(tester, find.text('Cancel'));
    expect(find.text('PHP · Philippine Peso'), findsOneWidget);
    final profile = await app.db.select(app.db.profileTable).getSingle();
    expect(profile.baseCurrency, 'PHP');
  });

  testWidgets('reminders off cancels what is scheduled; on brings it back', (
    tester,
  ) async {
    await pump(tester, recurring: true);
    expect(reminders.current, isNotEmpty);
    final scheduled = reminders.current;

    await tap(
      tester,
      find.text('Reminders for recurring items and card payments'),
    );
    expect(reminders.current, isEmpty);
    expect(await settings().read(SettingKeys.reminders), 'false');
    expect(find.textContaining('keep their reminder settings'), findsOneWidget);

    await tap(
      tester,
      find.text('Reminders for recurring items and card payments'),
    );
    expect(reminders.current, scheduled);
    expect(reminders.permissionRequests, 1);
    expect(await settings().read(SettingKeys.reminders), 'true');
  });

  testWidgets('reminders saved as off schedule nothing from the start', (
    tester,
  ) async {
    await pump(
      tester,
      recurring: true,
      saved: {SettingKeys.reminders: 'false'},
    );
    expect(reminders.plans, isNotEmpty);
    expect(reminders.current, isEmpty);
  });

  testWidgets('turning reminders on with notifications blocked says how to '
      'allow them', (tester) async {
    await pump(
      tester,
      allowNotifications: false,
      saved: {SettingKeys.reminders: 'false'},
    );
    await tap(
      tester,
      find.text('Reminders for recurring items and card payments'),
    );
    expect(
      find.textContaining('allow notifications for Centsy'),
      findsOneWidget,
    );
  });

  testWidgets('the recurring form says when reminders are off', (tester) async {
    await pump(
      tester,
      location: '/recurring/{PLDT Fibr}/edit',
      recurring: true,
      saved: {SettingKeys.reminders: 'false'},
    );
    expect(
      find.textContaining('Reminders are turned off in Settings'),
      findsOneWidget,
    );
    expect(find.text('A notification at 9:00 AM that day.'), findsNothing);
  });

  testWidgets('opens Your data and the data check', (tester) async {
    await pump(tester);
    await tap(tester, find.text('Back up, restore and export'));
    expect(find.widgetWithText(AppBar, 'Your data'), findsOneWidget);

    container.read(routerProvider).go('/settings');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Check your data'));
    expect(find.widgetWithText(AppBar, 'Data check'), findsOneWidget);
  });

  group('redesign v2 (D9)', () {
    testWidgets('each section is a list group; dividers start under text', (
      tester,
    ) async {
      await pump(tester);
      for (final heading in [
        'Appearance',
        'Money and dates',
        'Notifications',
        'Your data',
        'Privacy',
      ]) {
        expect(
          find.widgetWithText(ListGroup, heading),
          findsOneWidget,
          reason: heading,
        );
      }
      expect(find.byType(SectionCard), findsNothing);
      // Every row starts with an icon, so every divider can start at the
      // same place: where the rows' text starts.
      final group = find.widgetWithText(ListGroup, 'Money and dates');
      final left = tester.getTopLeft(group).dx;
      final textStart = tester.getTopLeft(find.text('Main currency')).dx;
      expect(textStart - left, settingsRowIndent);
      for (final divider in tester.widgetList<Divider>(
        find.descendant(of: group, matching: find.byType(Divider)),
      )) {
        expect(divider.indent, settingsRowIndent - Space.sm);
      }
      // The note on what Centsy does with your data sits under the group.
      expect(
        tester.getTopLeft(find.textContaining('no ads and no analytics')).dy,
        greaterThan(
          tester.getBottomLeft(find.widgetWithText(ListGroup, 'Privacy')).dy,
        ),
      );
    });

    testWidgets('360 px at 200 % text: nothing overflows', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, size: const Size(360, 3600));
      expect(tester.takeException(), isNull);
      expect(find.text('Reduce transparency'), findsOneWidget);
    });

    testWidgets('the recurring amount is the form\'s hero figure', (
      tester,
    ) async {
      await pump(
        tester,
        location: '/recurring/{PLDT Fibr}/edit',
        recurring: true,
      );
      final amount = tester.widget<AmountInput>(find.byType(AmountInput));
      expect(amount.plain, isTrue);
      expect(amount.label, 'Amount');
    });
  });
}

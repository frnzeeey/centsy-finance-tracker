import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/profile/data/profile_repository.dart';
import 'package:centsy_finance_tracker/features/settings/application/preferences.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/date_style.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/widgets.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  tearDown(() => DateStyle.current = DateStyle.monthFirst);

  group('date formats', () {
    final today = CalendarDate(2026, 11, 22);

    test('each style writes the same dates in its own order', () {
      final cases = {
        DateStyle.monthFirst: (
          'Nov 5, 2026',
          'Nov 5',
          'Thu, Nov 5',
          'Mar 31, 2025',
          'Mar 5',
        ),
        DateStyle.dayFirst: (
          '5 Nov 2026',
          '5 Nov',
          'Thu 5 Nov',
          '31 Mar 2025',
          '5 Mar',
        ),
        DateStyle.iso: (
          '2026-11-05',
          '2026-11-05',
          'Thu 2026-11-05',
          '2025-03-31',
          '03-05',
        ),
      };
      for (final MapEntry(key: style, value: want) in cases.entries) {
        DateStyle.current = style;
        final day = CalendarDate(2026, 11, 5);
        expect(longDate(day), want.$1, reason: '$style long');
        expect(shortDate(day), want.$2, reason: '$style short');
        expect(dayLabel(day, today), want.$3, reason: '$style this year');
        expect(
          dayLabel(CalendarDate(2025, 3, 31), today),
          want.$4,
          reason: '$style another year',
        );
        expect(monthDayLabel(3, 5), want.$5, reason: '$style month and day');
        // Words stay words in every style.
        expect(dayLabel(today, today), 'Today');
        expect(dayLabel(CalendarDate(2026, 11, 21), today), 'Yesterday');
      }
    });

    test('an unknown saved value means the default', () {
      expect(DateStyle.parse('dayFirst'), DateStyle.dayFirst);
      expect(DateStyle.parse(null), DateStyle.monthFirst);
      expect(DateStyle.parse('yearMonthDay'), DateStyle.monthFirst);
      expect(ThemeChoice.parse('dark'), ThemeChoice.dark);
      expect(ThemeChoice.parse('sepia'), ThemeChoice.system);
      expect(ThemeChoice.parse(null), ThemeChoice.system);
    });
  });

  group('preferences', () {
    late CentsyDatabase db;

    setUp(() => db = emptyDatabase());
    tearDown(() => db.close());

    ProviderContainer container() {
      final c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          clockProvider.overrideWithValue(sampleClock),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    SettingsRepository settings() => SettingsRepository(db, clock: sampleClock);

    test('defaults before anything is saved', () async {
      final prefs = await container().read(preferencesProvider.future);
      expect(prefs, const AppPreferences());
      expect(prefs.theme, ThemeChoice.system);
      expect(prefs.reduceTransparency, isFalse);
      expect(prefs.dateStyle, DateStyle.monthFirst);
      expect(prefs.remindersOn, isTrue);
    });

    test('every change is saved and read back on the next start', () async {
      final first = container();
      await first.read(preferencesProvider.future);
      final notifier = first.read(preferencesProvider.notifier);
      await notifier.setTheme(ThemeChoice.dark);
      await notifier.setReduceTransparency(true);
      await notifier.setDateStyle(DateStyle.iso);
      await notifier.setRemindersOn(false);
      const want = AppPreferences(
        theme: ThemeChoice.dark,
        reduceTransparency: true,
        dateStyle: DateStyle.iso,
        remindersOn: false,
      );
      expect(first.read(preferencesProvider).value, want);
      expect(DateStyle.current, DateStyle.iso);

      DateStyle.current = DateStyle.monthFirst;
      expect(await container().read(preferencesProvider.future), want);
      // Loading applies the saved date format.
      expect(DateStyle.current, DateStyle.iso);
    });

    test(
      'the date format belongs to the profile, the rest to the device',
      () async {
        final c = container();
        await c.read(preferencesProvider.future);
        final notifier = c.read(preferencesProvider.notifier);
        await notifier.setTheme(ThemeChoice.light);
        await notifier.setDateStyle(DateStyle.dayFirst);
        await notifier.setRemindersOn(false);
        await notifier.setReduceTransparency(true);
        final scopes = {
          for (final r in await db.select(db.appSettingTable).get())
            r.key: (r.scope, r.value),
        };
        expect(scopes, {
          SettingKeys.theme: ('device', 'light'),
          SettingKeys.dateFormat: ('profile', 'dayFirst'),
          SettingKeys.reminders: ('device', 'false'),
          SettingKeys.reduceTransparency: ('device', 'true'),
        });
      },
    );

    test('damaged or unknown values fall back to the defaults', () async {
      await settings().write(SettingKeys.theme, 'sepia');
      await settings().write(SettingKeys.reduceTransparency, 'yes');
      await settings().write(SettingKeys.dateFormat, '');
      await settings().write(SettingKeys.reminders, 'maybe');
      expect(
        await container().read(preferencesProvider.future),
        const AppPreferences(),
      );
    });

    test('copyWith changes only what is given', () {
      const base = AppPreferences();
      expect(base.copyWith(), base);
      expect(base.copyWith().hashCode, base.hashCode);
      expect(
        base.copyWith(remindersOn: false),
        const AppPreferences(remindersOn: false),
      );
      expect(base.copyWith(theme: ThemeChoice.dark) == base, isFalse);
    });
  });

  group('main currency', () {
    late CentsyDatabase db;

    setUp(() => db = emptyDatabase());
    tearDown(() => db.close());

    test('changes only the profile, converting nothing', () async {
      final ids = UuidV7Generator(clock: sampleClock);
      final profiles = ProfileRepository(db, clock: sampleClock, ids: ids);
      final id = await profiles.createProfile();
      final later = FixedClock(sampleClock.nowMillis() + 60000);
      await ProfileRepository(
        db,
        clock: later,
        ids: ids,
      ).setBaseCurrency(id, Currencies.usd);
      expect(await profiles.baseCurrencyOf(id), Currencies.usd);
      final row = await db.select(db.profileTable).getSingle();
      expect(row.updatedAt, later.nowMillis());
    });

    test('an unknown profile is an error, not a silent no-op', () async {
      final profiles = ProfileRepository(
        db,
        clock: sampleClock,
        ids: UuidV7Generator(clock: sampleClock),
      );
      await expectLater(
        profiles.setBaseCurrency('nobody', Currencies.usd),
        throwsStateError,
      );
    });
  });
}

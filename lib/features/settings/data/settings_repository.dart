import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';

import '../../../core/database/centsy_database.dart';

/// Where a setting lives: on this device only, or with the profile (synced
/// once cloud sync exists).
enum SettingScope { device, profile }

/// Keys of stored settings.
abstract final class SettingKeys {
  /// "true" once onboarding was finished or skipped on this device.
  static const onboardingComplete = 'onboarding.complete';

  /// `system`, `light` or `dark` (ThemeChoice).
  static const theme = 'appearance.theme';

  /// "true" to draw glass surfaces opaque.
  static const reduceTransparency = 'appearance.reduce_transparency';

  /// `monthFirst`, `dayFirst` or `iso` (DateStyle). Profile scope.
  static const dateFormat = 'format.date';

  /// "false" when reminders for recurring items are turned off.
  static const reminders = 'notifications.reminders';

  /// "true" to hide Centsy in recent apps and block screenshots (Android).
  static const hideInRecents = 'privacy.hide_in_recents';

  /// `<user id>:<Unix ms>`: the account this device last backed up to the
  /// cloud, and when (CloudBackupController). Device scope.
  static const cloudBackupLast = 'cloud_backup.last';
}

/// Key/value settings in `app_settings`.
class SettingsRepository {
  SettingsRepository(this._db, {required this._clock});

  final CentsyDatabase _db;
  final Clock _clock;

  Future<String?> read(String key) async => (await (_db.select(
    _db.appSettingTable,
  )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> write(
    String key,
    String value, {
    SettingScope scope = SettingScope.device,
  }) async {
    final existing = await (_db.select(
      _db.appSettingTable,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    await _db
        .into(_db.appSettingTable)
        .insertOnConflictUpdate(
          AppSettingTableCompanion.insert(
            key: key,
            scope: scope.name,
            value: value,
            updatedAt: max(_clock.nowMillis(), existing?.updatedAt ?? 0),
          ),
        );
  }
}

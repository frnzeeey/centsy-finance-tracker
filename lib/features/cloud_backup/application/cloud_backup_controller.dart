import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/logging/problem_log.dart';
import '../../auth/application/auth_providers.dart';
import '../../settings/data/settings_repository.dart';
import '../data/cloud_backup_api.dart';
import 'cloud_backup_providers.dart';
import 'cloud_backup_service.dart';

/// Whether a cloud backup is being made, and why the last one failed.
@immutable
final class CloudBackupActivity {
  const CloudBackupActivity({this.running = false, this.error, this.failedAt});

  final bool running;

  /// Why the last backup (daily or Back up now) did not finish: a
  /// CloudBackupFailure, a BackupException (BackupLedgerIssuesException
  /// when the data check found problems) or anything else. Null once one
  /// finishes.
  final Object? error;

  /// When it failed (Unix ms).
  final int? failedAt;
}

/// The account this device last backed up to, and when (Unix ms).
typedef CloudBackupLast = ({String userId, int at});

/// Reads [SettingKeys.cloudBackupLast]; null if never or unreadable.
CloudBackupLast? parseCloudBackupLast(String? value) {
  if (value == null) return null;
  final split = value.lastIndexOf(':');
  if (split <= 0) return null;
  final at = int.tryParse(value.substring(split + 1));
  if (at == null) return null;
  return (userId: value.substring(0, split), at: at);
}

/// Cloud backup in the running app (M5.6b): Back up now, the daily
/// backup (CloudBackupRunner), turning on and off. Each change refreshes
/// [cloudBackupStatusProvider] and [cloudBackupListProvider].
class CloudBackupController extends Notifier<CloudBackupActivity> {
  /// After a failed backup, the daily one waits this long before trying
  /// again (it is checked on every start, resume and hour).
  static const retryAfter = Duration(minutes: 30);

  var _checking = false;

  @override
  CloudBackupActivity build() => const CloudBackupActivity();

  CloudBackupService get _service {
    final service = ref.read(cloudBackupServiceProvider);
    if (service == null) {
      throw const CloudBackupFailure(CloudBackupProblem.notSetUp);
    }
    return service;
  }

  SettingsRepository get _settings =>
      SettingsRepository(ref.read(dbProvider), clock: ref.read(clockProvider));

  void _refresh() {
    ref
      ..invalidate(cloudBackupStatusProvider)
      ..invalidate(cloudBackupListProvider);
  }

  /// Turns cloud backup on with [passphrase] (CloudBackupService.turnOn).
  /// Makes no backup by itself.
  Future<void> turnOn(String passphrase) async {
    await _service.turnOn(passphrase);
    state = const CloudBackupActivity();
    _refresh();
  }

  /// Turns it off: the passphrase is forgotten, the backups stay.
  Future<void> turnOff() async {
    await _service.turnOff();
    state = const CloudBackupActivity();
    _refresh();
  }

  /// Backs up now (CloudBackupService.backUp) and records when. Throws
  /// what it throws, also kept in [CloudBackupActivity.error]; a
  /// [StateError] if a backup is already running.
  Future<CloudBackupResult> backUpNow({bool allowLedgerIssues = false}) async {
    if (state.running) throw StateError('A cloud backup is running');
    final service = _service;
    state = CloudBackupActivity(
      running: true,
      error: state.error,
      failedAt: state.failedAt,
    );
    try {
      final result = await service.backUp(
        ref.read(dbProvider),
        allowLedgerIssues: allowLedgerIssues,
      );
      final user = ref.read(authServiceProvider)?.account?.userId;
      if (user != null) {
        await _settings.write(
          SettingKeys.cloudBackupLast,
          '$user:${result.entry.createdAt.millisecondsSinceEpoch}',
        );
      }
      state = const CloudBackupActivity();
      _refresh();
      return result;
    } on Object catch (e) {
      state = CloudBackupActivity(
        error: e,
        failedAt: ref.read(clockProvider).nowMillis(),
      );
      rethrow;
    }
  }

  /// The daily backup: backs up when signed in, cloud backup is on, and
  /// this device has not backed up to this account today (local date) —
  /// nor failed in the last [retryAfter]. Never throws: a failure, or
  /// problems found by the data check (no backup is made then), is kept in
  /// [CloudBackupActivity.error] and shown in Settings → Account. Returns
  /// whether a backup was made.
  Future<bool> runDaily() async {
    if (_checking || state.running) return false;
    final service = ref.read(cloudBackupServiceProvider);
    if (service == null || ref.read(databaseReopeningProvider)) return false;
    final user = ref.read(authServiceProvider)?.account?.userId;
    if (user == null) return false;
    _checking = true;
    try {
      if (!await service.isOn()) return false;
      final now = ref.read(clockProvider).nowMillis();
      final failed = state.failedAt;
      if (failed != null &&
          now >= failed &&
          now - failed < retryAfter.inMilliseconds) {
        return false;
      }
      final last = parseCloudBackupLast(
        await _settings.read(SettingKeys.cloudBackupLast),
      );
      if (last != null && last.userId == user && !_due(last.at, now)) {
        return false;
      }
      await backUpNow();
      return true;
    } on Object catch (e) {
      logProblem('Cloud backup: daily backup not made', e);
      return false;
    } finally {
      _checking = false;
    }
  }

  /// Whether a backup made at [last] is from an earlier local day than
  /// [now] (or from the future: the clock was changed).
  static bool _due(int last, int now) {
    if (last > now) return true;
    final a = DateTime.fromMillisecondsSinceEpoch(last);
    final b = DateTime.fromMillisecondsSinceEpoch(now);
    return a.year != b.year || a.month != b.month || a.day != b.day;
  }
}

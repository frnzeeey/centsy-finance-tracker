import 'cloud_backup_api.dart';

/// Which cloud backups to keep (CLOUD_SYNC_ARCHITECTURE §9, D-FI-8,
/// ADR-069): the newest backup of each of the [daily] most recent days
/// that have one, then the newest of each of the [weekly] most recent weeks
/// (Monday to Sunday) before those. Days and weeks are UTC, like the names.
/// Then, oldest first, kept backups go while the kept ones add up to more
/// than [CloudBackupApi.maxAccountBytes].
///
/// So the newest backup is always kept, and two backups on the same day
/// keep only the later one. The server's free Storage is shared by every
/// account, so few backups are kept.
abstract final class CloudBackupRetention {
  static const daily = 2;
  static const weekly = 1;

  /// The names of [entries] to delete once a new backup is safely in.
  static List<String> toDelete(List<CloudBackupEntry> entries) {
    final sorted = _newestFirst(entries);
    final days = <DateTime>{};
    final weeks = <DateTime>{};
    final kept = <CloudBackupEntry>[];
    final remove = <String>[];
    for (final e in sorted) {
      final at = e.createdAt.toUtc();
      final day = DateTime.utc(at.year, at.month, at.day);
      if (days.contains(day)) {
        remove.add(e.name); // an earlier one the same day
      } else if (days.length < daily) {
        days.add(day);
        kept.add(e);
      } else {
        final week = day.subtract(Duration(days: day.weekday - 1));
        if (!weeks.contains(week) && weeks.length < weekly) {
          weeks.add(week);
          kept.add(e);
        } else {
          remove.add(e.name);
        }
      }
    }
    return remove..addAll(_overBytes(kept, 0));
  }

  /// The names of [entries] to delete before uploading a new backup of
  /// [incomingBytes], so the account stays within the server's limits with
  /// it: fewer than [CloudBackupApi.maxCount] backups, and the bytes kept
  /// plus the new ones within [CloudBackupApi.maxAccountBytes]. Oldest
  /// first, and never the newest: if the new backup is not accepted, the
  /// last good one is still there.
  static List<String> toMakeRoom(
    List<CloudBackupEntry> entries,
    int incomingBytes,
  ) {
    final kept = _newestFirst(entries);
    final remove = <String>[];
    while (kept.length > 1 && kept.length >= CloudBackupApi.maxCount) {
      remove.add(kept.removeLast().name);
    }
    return remove..addAll(_overBytes(kept, incomingBytes));
  }

  /// Oldest first from [kept] (newest first), leaving the newest, while
  /// they add up to more than the account's bytes with [extra] more.
  static List<String> _overBytes(List<CloudBackupEntry> kept, int extra) {
    var total = extra;
    for (final e in kept) {
      total += e.bytes;
    }
    final remove = <String>[];
    for (
      var i = kept.length - 1;
      i > 0 && total > CloudBackupApi.maxAccountBytes;
      i--
    ) {
      total -= kept[i].bytes;
      remove.add(kept[i].name);
    }
    return remove;
  }

  static List<CloudBackupEntry> _newestFirst(List<CloudBackupEntry> entries) =>
      [...entries]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

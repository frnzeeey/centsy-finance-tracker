import 'cloud_backup_api.dart';

/// Which cloud backups to keep (CLOUD_SYNC_ARCHITECTURE §9): the newest
/// backup of each of the [daily] most recent days that have one, then the
/// newest of each of the [weekly] most recent weeks (Monday to Sunday)
/// before those. Days and weeks are UTC, like the names.
///
/// So the newest backup is always kept, and two backups on the same day
/// keep only the later one.
abstract final class CloudBackupRetention {
  static const daily = 7;
  static const weekly = 4;

  /// The names of [entries] to delete.
  static List<String> toDelete(List<CloudBackupEntry> entries) {
    final sorted = [...entries]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final days = <DateTime>{};
    final weeks = <DateTime>{};
    final remove = <String>[];
    for (final e in sorted) {
      final at = e.createdAt.toUtc();
      final day = DateTime.utc(at.year, at.month, at.day);
      if (days.contains(day)) {
        remove.add(e.name); // an earlier one the same day
      } else if (days.length < daily) {
        days.add(day);
      } else {
        final week = day.subtract(Duration(days: day.weekday - 1));
        if (!weeks.contains(week) && weeks.length < weekly) {
          weeks.add(week);
        } else {
          remove.add(e.name);
        }
      }
    }
    return remove;
  }
}

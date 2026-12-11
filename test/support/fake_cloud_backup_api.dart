import 'dart:io';
import 'dart:typed_data';

import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_api.dart';

/// The account's cloud backups in memory, with the server's rules
/// (supabase/migrations/20261128000000_cloud_backups.sql and
/// 20261212000000_backup_quota.sql): names in the backup format, no
/// overwriting, [CloudBackupApi.maxBytes] a file, and an upload refused
/// once the account holds [CloudBackupApi.maxCount] files or
/// [CloudBackupApi.maxAccountBytes]. Switches make it fail like the real
/// one.
final class FakeCloudBackupApi implements CloudBackupApi {
  /// Name → bytes.
  final files = <String, Uint8List>{};

  /// Every call fails as offline.
  bool offline = false;

  /// Deleting fails (the backup itself still works).
  bool failDelete = false;

  /// Lists an upload with one byte less than was sent (a cut upload).
  bool truncateListing = false;

  /// The server's storage as a whole is full: uploads are refused.
  bool serverFull = false;

  /// The account's backups that count against its limits.
  Iterable<Uint8List> get _backups => [
    for (final MapEntry(:key, :value) in files.entries)
      if (CloudBackupNames.parse(key) != null) value,
  ];

  /// Another device's file: kept but not a backup name, never listed.
  void addStray(String name) => files[name] = Uint8List(1);

  var uploads = 0;
  var deletes = 0;

  void _check() {
    if (offline) {
      throw const CloudBackupFailure(CloudBackupProblem.offline, 'fake');
    }
  }

  @override
  Future<List<CloudBackupEntry>> list() async {
    _check();
    final entries = <CloudBackupEntry>[];
    for (final MapEntry(:key, :value) in files.entries) {
      final at = CloudBackupNames.parse(key);
      if (at == null) continue;
      final size = truncateListing ? value.length - 1 : value.length;
      entries.add(CloudBackupEntry(name: key, createdAt: at, bytes: size));
    }
    return entries..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<void> upload(String name, File file) async {
    _check();
    if (CloudBackupNames.parse(name) == null) {
      throw const CloudBackupFailure(CloudBackupProblem.server, 'bad name');
    }
    if (files.containsKey(name)) {
      throw const CloudBackupFailure(CloudBackupProblem.server, 'duplicate');
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > CloudBackupApi.maxBytes) {
      throw const CloudBackupFailure(CloudBackupProblem.tooLarge);
    }
    final held = _backups;
    if (held.length >= CloudBackupApi.maxCount ||
        held.fold(0, (sum, b) => sum + b.length) >=
            CloudBackupApi.maxAccountBytes) {
      throw const CloudBackupFailure(CloudBackupProblem.full);
    }
    if (serverFull) {
      throw const CloudBackupFailure(CloudBackupProblem.serverFull);
    }
    files[name] = bytes;
    uploads++;
  }

  @override
  Future<void> download(
    String name,
    File destination, {
    required int maxBytes,
  }) async {
    _check();
    final bytes = files[name];
    if (bytes == null) {
      throw const CloudBackupFailure(CloudBackupProblem.notFound);
    }
    if (bytes.length > maxBytes) {
      throw const CloudBackupFailure(CloudBackupProblem.tooLarge);
    }
    await destination.writeAsBytes(bytes);
  }

  @override
  Future<void> delete(List<String> names) async {
    _check();
    if (failDelete) {
      throw const CloudBackupFailure(CloudBackupProblem.server, 'fake');
    }
    names.forEach(files.remove);
    deletes++;
  }
}

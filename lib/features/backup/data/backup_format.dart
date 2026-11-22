import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'backup_exceptions.dart';

/// Centsy backup file format, version 1 (SECURITY_REQUIREMENTS §4, ADR-033).
///
/// A `.centsy` file is a ZIP holding:
/// * `manifest.json`: [BackupManifest];
/// * `centsy.db`: a `VACUUM INTO` snapshot of the database, either plain
///   SQLite or encrypted with a passphrase by SQLite3MultipleCiphers
///   ([BackupEncryption]). Never with the device key, which stays on the
///   device.
///
/// Other entries are ignored and never extracted.
abstract final class BackupFormat {
  static const id = 'centsy-backup';
  static const version = 1;
  static const manifestEntry = 'manifest.json';
  static const databaseEntry = 'centsy.db';
  static const extension = 'centsy';

  /// Size limits for a file being restored (a crafted ZIP can claim
  /// anything).
  static const maxBackupBytes = 1 << 30; // 1 GiB
  static const maxDatabaseBytes = 2 << 30; // 2 GiB
  static const maxManifestBytes = 64 << 10; // 64 KiB

  /// `centsy-backup-20261122-0930.centsy` for a backup made at [local].
  static String fileName(DateTime local) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'centsy-backup-${local.year}${two(local.month)}${two(local.day)}'
        '-${two(local.hour)}${two(local.minute)}.$extension';
  }
}

/// How the database inside a backup is encrypted: SQLite3MultipleCiphers'
/// ChaCha20-Poly1305 with a key derived from the passphrase by
/// PBKDF2-HMAC-SHA256 and a random per-file salt (ADR-033).
@immutable
final class BackupEncryption {
  const BackupEncryption({required this.kdfIterations});

  static const cipher = 'chacha20';
  static const kdf = 'pbkdf2-sha256';

  /// Iterations for new backups (OWASP's figure for PBKDF2-HMAC-SHA256).
  static const defaultKdfIterations = 600000;

  /// Accepted when reading, so a crafted manifest cannot make restore spin
  /// for hours or derive a key with almost no work.
  static const minKdfIterations = 10000;
  static const maxKdfIterations = 10000000;

  final int kdfIterations;

  Map<String, Object?> toJson() => {
    'cipher': cipher,
    'kdf': kdf,
    'kdfIterations': kdfIterations,
  };

  static BackupEncryption fromJson(Object? json) {
    if (json is! Map<String, Object?> ||
        json['cipher'] != cipher ||
        json['kdf'] != kdf) {
      throw const BackupNotRecognizedException('unknown encryption');
    }
    final iterations = json['kdfIterations'];
    if (iterations is! int ||
        iterations < minKdfIterations ||
        iterations > maxKdfIterations) {
      throw const BackupNotRecognizedException('bad kdfIterations');
    }
    return BackupEncryption(kdfIterations: iterations);
  }

  @override
  bool operator ==(Object other) =>
      other is BackupEncryption && other.kdfIterations == kdfIterations;

  @override
  int get hashCode => kdfIterations.hashCode;
}

/// What a backup holds, checked before anything in it is used.
@immutable
final class BackupManifest {
  const BackupManifest({
    required this.appVersion,
    required this.schemaVersion,
    required this.createdAt,
    required this.counts,
    required this.databaseBytes,
    required this.databaseSha256,
    this.encryption,
    this.formatVersion = BackupFormat.version,
  });

  final int formatVersion;

  /// The Centsy version that wrote it (informational).
  final String appVersion;

  /// The database's `user_version`.
  final int schemaVersion;

  /// UTC.
  final DateTime createdAt;

  /// Rows per table, including soft-deleted ones. Checked on restore.
  final Map<String, int> counts;

  final int databaseBytes;

  /// SHA-256 of the `centsy.db` entry, lower-case hex.
  final String databaseSha256;

  /// Null for a backup without a passphrase.
  final BackupEncryption? encryption;

  bool get isEncrypted => encryption != null;

  static final _tableName = RegExp(r'^[a-z][a-z0-9_]{0,63}$');
  static final _sha256 = RegExp(r'^[0-9a-f]{64}$');

  String toJsonString() => const JsonEncoder.withIndent('  ').convert({
    'format': BackupFormat.id,
    'formatVersion': formatVersion,
    'appVersion': appVersion,
    'schemaVersion': schemaVersion,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'counts': counts,
    'database': {
      'file': BackupFormat.databaseEntry,
      'bytes': databaseBytes,
      'sha256': databaseSha256,
    },
    'encryption': encryption?.toJson(),
  });

  /// Parses and validates a manifest. Throws [BackupNotRecognizedException]
  /// for anything malformed and [BackupNewerThanAppException] for a format
  /// or schema this app cannot read.
  static BackupManifest parse(String text, {required int appSchemaVersion}) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const BackupNotRecognizedException('manifest is not JSON');
    }
    if (json is! Map<String, Object?> || json['format'] != BackupFormat.id) {
      throw const BackupNotRecognizedException('not a Centsy backup');
    }
    final format = json['formatVersion'];
    if (format is! int || format < 1) {
      throw const BackupNotRecognizedException('bad formatVersion');
    }
    final schema = json['schemaVersion'];
    if (schema is! int || schema < 1) {
      throw const BackupNotRecognizedException('bad schemaVersion');
    }
    if (format > BackupFormat.version || schema > appSchemaVersion) {
      throw BackupNewerThanAppException(
        schemaVersion: schema,
        formatVersion: format,
      );
    }
    final app = json['appVersion'];
    final created = json['createdAt'];
    final createdAt = created is String ? DateTime.tryParse(created) : null;
    final counts = json['counts'];
    final db = json['database'];
    if (app is! String ||
        app.length > 64 ||
        createdAt == null ||
        counts is! Map<String, Object?> ||
        db is! Map<String, Object?> ||
        db['file'] != BackupFormat.databaseEntry) {
      throw const BackupNotRecognizedException('incomplete manifest');
    }
    final parsedCounts = <String, int>{};
    for (final MapEntry(:key, :value) in counts.entries) {
      // Table names are later put into SQL: only plain identifiers.
      if (!_tableName.hasMatch(key) || value is! int || value < 0) {
        throw const BackupNotRecognizedException('bad counts');
      }
      parsedCounts[key] = value;
    }
    final bytes = db['bytes'];
    final hash = db['sha256'];
    if (bytes is! int ||
        bytes <= 0 ||
        bytes > BackupFormat.maxDatabaseBytes ||
        hash is! String ||
        !_sha256.hasMatch(hash)) {
      throw const BackupNotRecognizedException('bad database entry');
    }
    final enc = json['encryption'];
    return BackupManifest(
      formatVersion: format,
      appVersion: app,
      schemaVersion: schema,
      createdAt: createdAt.toUtc(),
      counts: Map.unmodifiable(parsedCounts),
      databaseBytes: bytes,
      databaseSha256: hash,
      encryption: enc == null ? null : BackupEncryption.fromJson(enc),
    );
  }
}

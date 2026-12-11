import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../auth/data/backend_config.dart';
import '../../backup/data/backup_format.dart';

/// Why a cloud backup step did not complete.
enum CloudBackupProblem {
  /// No connection to the server (or it did not answer in time).
  offline,

  /// Not signed in, or the sign-in is no longer valid.
  signedOut,

  /// Cloud backup is not turned on on this device for the signed-in
  /// account (no passphrase is kept for it).
  notSetUp,

  /// The backup is larger than the server accepts
  /// ([CloudBackupApi.maxBytes]).
  tooLarge,

  /// The account holds as many backups, or as many bytes of them, as the
  /// server allows ([CloudBackupApi.maxCount], [CloudBackupApi.maxAccountBytes]).
  full,

  /// The server's backup storage as a whole is full (D-FI-8, ADR-069): no
  /// account can add a backup until there is room again. Existing backups
  /// can still be listed, restored and deleted.
  serverFull,

  /// The backup is not in the account (any more).
  notFound,

  /// The plan does not include making cloud backups (EntitlementService,
  /// Feature.cloudBackup), on the device or, from M6.2, on the server.
  /// Listing and restoring existing ones still work.
  notIncluded,

  /// The server failed or answered something unexpected.
  server,
}

final class CloudBackupFailure implements Exception {
  const CloudBackupFailure(this.problem, [this.detail]);
  final CloudBackupProblem problem;

  /// For logs and tests only; never shown and never holds financial data.
  final String? detail;

  @override
  String toString() =>
      'CloudBackupFailure(${problem.name}${detail == null ? '' : ': $detail'})';
}

/// One backup in the account.
@immutable
final class CloudBackupEntry {
  const CloudBackupEntry({
    required this.name,
    required this.createdAt,
    required this.bytes,
  });

  /// `centsy-backup-20261128-093015.centsy` ([CloudBackupNames]).
  final String name;

  /// UTC, from the name (the server's own times are not needed).
  final DateTime createdAt;
  final int bytes;

  @override
  bool operator ==(Object other) =>
      other is CloudBackupEntry &&
      other.name == name &&
      other.createdAt == createdAt &&
      other.bytes == bytes;

  @override
  int get hashCode => Object.hash(name, createdAt, bytes);

  @override
  String toString() => 'CloudBackupEntry($name, $bytes bytes)';
}

/// Names of cloud backups: `centsy-backup-YYYYMMDD-HHMMSS.centsy` in UTC,
/// so they sort by time and two devices in different time zones agree.
/// The server accepts only this format (supabase/migrations, ADR-051).
abstract final class CloudBackupNames {
  static final _pattern = RegExp(
    r'^centsy-backup-(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})\.centsy$',
  );

  static String forTime(DateTime at) {
    final u = at.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'centsy-backup-${u.year.toString().padLeft(4, '0')}'
        '${two(u.month)}${two(u.day)}-${two(u.hour)}${two(u.minute)}'
        '${two(u.second)}.${BackupFormat.extension}';
  }

  /// The UTC time in [name], or null when it is not a cloud backup name
  /// (or not a real date).
  static DateTime? parse(String name) {
    final m = _pattern.firstMatch(name);
    if (m == null) return null;
    final f = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
    final at = DateTime.utc(f[0], f[1], f[2], f[3], f[4], f[5]);
    // DateTime rolls 20261131 over to December: not a real name.
    if (forTime(at) != name) return null;
    return at;
  }
}

/// The account's backups on the server. Each call uses the signed-in
/// user's own token; the server keeps every user in their own folder.
abstract interface class CloudBackupApi {
  /// Largest backup the server accepts (its bucket limit).
  static const maxBytes = 50 << 20; // 50 MiB

  /// Most backups the server keeps for one account: the 3 kept
  /// ([CloudBackupRetention]), one being added and one spare for a failed
  /// delete (supabase/migrations/20261212000000_backup_quota.sql).
  static const maxCount = 5;

  /// An upload is refused once the account's backups add up to this much
  /// (the server's check, which cannot see the new file's size). The app
  /// keeps the account under it with the new backup counted
  /// ([CloudBackupRetention]).
  static const maxAccountBytes = 100 << 20; // 100 MiB

  /// The account's backups, newest first. Files that are not cloud
  /// backups are left out (and never deleted).
  Future<List<CloudBackupEntry>> list();

  /// Uploads [file] as [name]. Never replaces an existing backup.
  Future<void> upload(String name, File file);

  /// Downloads [name] into [destination] (replacing it), refusing more
  /// than [maxBytes].
  Future<void> download(String name, File destination, {required int maxBytes});

  /// Deletes [names] (ones that are already gone are ignored).
  Future<void> delete(List<String> names);
}

/// [CloudBackupApi] through Supabase Storage's REST API, bucket `backups`,
/// folder `<user id>/`. [_token] returns the access token and throws a
/// [CloudBackupFailure] when it cannot; [_userId] is the signed-in user.
/// Never sends the service key.
final class SupabaseCloudBackupApi implements CloudBackupApi {
  SupabaseCloudBackupApi(
    this._config,
    this._token,
    this._userId, {
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
    this.transferTimeout = const Duration(minutes: 10),
  }) : _client = client ?? http.Client();

  static const bucket = 'backups';

  final BackendConfig _config;
  final Future<String> Function() _token;
  final String? Function() _userId;
  final http.Client _client;

  /// For listing and deleting.
  final Duration timeout;

  /// For a whole upload or download.
  final Duration transferTimeout;

  String get _storage => '${_config.url}/storage/v1';

  String _folder() {
    final user = _userId();
    if (user == null) {
      throw const CloudBackupFailure(CloudBackupProblem.signedOut);
    }
    return user;
  }

  @override
  Future<List<CloudBackupEntry>> list() async {
    final folder = _folder();
    final entries = <CloudBackupEntry>[];
    // The server keeps at most maxCount, but stray files could add more.
    const page = 100;
    for (var offset = 0; ; offset += page) {
      final response = await _send(
        'POST',
        '$_storage/object/list/$bucket',
        body: jsonEncode({
          'prefix': folder,
          'limit': page,
          'offset': offset,
          'sortBy': {'column': 'name', 'order': 'desc'},
        }),
        json: true,
      );
      final List<Object?> rows;
      try {
        rows = jsonDecode(response.body) as List<Object?>;
      } on Object {
        throw const CloudBackupFailure(CloudBackupProblem.server, 'not JSON');
      }
      for (final row in rows) {
        if (row is! Map<String, Object?>) continue;
        final name = row['name'];
        if (name is! String) continue;
        final at = CloudBackupNames.parse(name);
        final size = (row['metadata'] as Map<String, Object?>?)?['size'];
        if (at == null || size is! int) continue;
        entries.add(CloudBackupEntry(name: name, createdAt: at, bytes: size));
      }
      if (rows.length < page) break;
    }
    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries;
  }

  @override
  Future<void> upload(String name, File file) async {
    final path = '${_folder()}/$name';
    final length = await file.length();
    if (length > CloudBackupApi.maxBytes) {
      throw const CloudBackupFailure(CloudBackupProblem.tooLarge);
    }
    try {
      await _send(
        'POST',
        '$_storage/object/$bucket/$path',
        bytes: await file.readAsBytes(),
        headers: {
          'Content-Type': 'application/octet-stream',
          'x-upsert': 'false',
        },
        transfer: true,
      );
    } on CloudBackupFailure catch (e) {
      if (e.problem != CloudBackupProblem.full) rethrow;
      // The insert policy refuses a full account, a full server (D-FI-8)
      // and an account without a cloud entitlement (ADR-056) with the same
      // answer; backup_quota says which.
      throw CloudBackupFailure(await _refusal(), e.detail);
    }
  }

  /// Why the server refuses an upload now, from `public.backup_quota()`.
  /// When it cannot say, the account is taken as full.
  Future<CloudBackupProblem> _refusal() async {
    final Object? quota;
    try {
      final response = await _send(
        'POST',
        '${_config.url}/rest/v1/rpc/backup_quota',
        body: '{}',
        json: true,
      );
      quota = jsonDecode(response.body);
    } on CloudBackupFailure catch (e) {
      if (e.problem == CloudBackupProblem.offline ||
          e.problem == CloudBackupProblem.signedOut) {
        rethrow;
      }
      return CloudBackupProblem.full;
    } on FormatException {
      return CloudBackupProblem.full;
    }
    final refusal = quota is Map<String, Object?> ? quota['refusal'] : null;
    return switch (refusal) {
      'not_included' => CloudBackupProblem.notIncluded,
      'server_full' => CloudBackupProblem.serverFull,
      _ => CloudBackupProblem.full,
    };
  }

  @override
  Future<void> download(
    String name,
    File destination, {
    required int maxBytes,
  }) async {
    final path = '${_folder()}/$name';
    final token = await _accessToken();
    final request = http.Request(
      'GET',
      Uri.parse('$_storage/object/authenticated/$bucket/$path'),
    )..headers.addAll(_auth(token));
    final partial = File('${destination.path}.partial');
    try {
      await _guard(() async {
        final response = await _client.send(request);
        if (response.statusCode != 200) {
          final body = await response.stream.bytesToString();
          throw _failure(response.statusCode, body);
        }
        final declared = response.contentLength;
        if (declared != null && declared > maxBytes) {
          throw const CloudBackupFailure(CloudBackupProblem.tooLarge);
        }
        final sink = partial.openWrite();
        var received = 0;
        try {
          await for (final chunk in response.stream) {
            received += chunk.length;
            if (received > maxBytes) {
              throw const CloudBackupFailure(CloudBackupProblem.tooLarge);
            }
            sink.add(chunk);
          }
        } finally {
          await sink.close();
        }
      }, transferTimeout);
      if (destination.existsSync()) destination.deleteSync();
      await partial.rename(destination.path);
    } finally {
      if (partial.existsSync()) partial.deleteSync();
    }
  }

  @override
  Future<void> delete(List<String> names) async {
    if (names.isEmpty) return;
    final folder = _folder();
    await _send(
      'DELETE',
      '$_storage/object/$bucket',
      body: jsonEncode({
        'prefixes': [for (final n in names) '$folder/$n'],
      }),
      json: true,
    );
  }

  Future<String> _accessToken() async {
    try {
      return await _token();
    } on CloudBackupFailure {
      rethrow;
    } on Object catch (e) {
      throw CloudBackupFailure(CloudBackupProblem.signedOut, '$e');
    }
  }

  Map<String, String> _auth(String token) => {
    'apikey': _config.anonKey,
    'Authorization': 'Bearer $token',
  };

  Future<http.Response> _send(
    String method,
    String url, {
    String? body,
    List<int>? bytes,
    bool json = false,
    bool transfer = false,
    Map<String, String> headers = const {},
  }) async {
    final token = await _accessToken();
    final request = http.Request(method, Uri.parse(url))
      ..headers.addAll(_auth(token))
      ..headers.addAll(headers);
    if (json) request.headers['Content-Type'] = 'application/json';
    if (body != null) request.body = body;
    if (bytes != null) request.bodyBytes = bytes;
    return _guard(() async {
      final response = await http.Response.fromStream(
        await _client.send(request),
      );
      if (response.statusCode != 200) {
        throw _failure(response.statusCode, response.body);
      }
      return response;
    }, transfer ? transferTimeout : timeout);
  }

  /// Runs [call] with [limit], connection failures as
  /// [CloudBackupProblem.offline].
  static Future<T> _guard<T>(Future<T> Function() call, Duration limit) async {
    try {
      return await call().timeout(limit);
    } on TimeoutException {
      throw const CloudBackupFailure(CloudBackupProblem.offline, 'timed out');
    } on SocketException catch (e) {
      throw CloudBackupFailure(CloudBackupProblem.offline, e.message);
    } on http.ClientException catch (e) {
      throw CloudBackupFailure(CloudBackupProblem.offline, e.message);
    }
  }

  /// Storage answers most errors with HTTP 400 and the real status in the
  /// body's `statusCode` (no file contents in either).
  static CloudBackupFailure _failure(int status, String body) {
    var code = '$status';
    var message = '';
    try {
      final map = jsonDecode(body) as Map<String, Object?>;
      code = '${map['statusCode'] ?? status}';
      message = '${map['message'] ?? map['error'] ?? ''}';
    } on Object {
      // Not JSON: the HTTP status says enough.
    }
    final detail = 'HTTP $status/$code $message'.trim();
    final lower = message.toLowerCase();
    if (status == 401 || code == '401' || lower.contains('jwt')) {
      return CloudBackupFailure(CloudBackupProblem.signedOut, detail);
    }
    if (status == 413 || code == '413' || lower.contains('too large')) {
      return CloudBackupFailure(CloudBackupProblem.tooLarge, detail);
    }
    if (status == 404 || code == '404' || lower.contains('not found')) {
      return CloudBackupFailure(CloudBackupProblem.notFound, detail);
    }
    if (code == '403' || lower.contains('row-level security')) {
      // The insert policy refuses a full account or server, the plan
      // (upload tells them apart), and a name or folder the app never
      // sends.
      return CloudBackupFailure(CloudBackupProblem.full, detail);
    }
    return CloudBackupFailure(CloudBackupProblem.server, detail);
  }

  void close() => _client.close();
}

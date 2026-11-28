import 'dart:convert';

import 'package:crypto/crypto.dart';

/// One kind of record in an integrity digest (CLOUD_SYNC_ARCHITECTURE §8,
/// ADR-054): how many live records there are, and an md5 of their ids and
/// server versions (`id:version`, sorted by id, joined by commas), the
/// same on the server (`public.sync_digest`) and here.
final class DigestPart {
  const DigestPart(this.count, this.hash);

  factory DigestPart.of(Iterable<(String, int)> records) {
    // Ids are all 36 characters, so sorting the lines sorts by id.
    final lines = [
      for (final (id, version) in records) '${id.toLowerCase()}:$version',
    ]..sort();
    return DigestPart(
      lines.length,
      md5.convert(utf8.encode(lines.join(','))).toString(),
    );
  }

  /// No records.
  static final empty = DigestPart.of(const []);

  final int count;
  final String hash;

  @override
  bool operator ==(Object other) =>
      other is DigestPart && other.count == count && other.hash == hash;

  @override
  int get hashCode => Object.hash(count, hash);

  @override
  String toString() => 'DigestPart($count, $hash)';
}

/// What a device or the server holds, in short (ADR-054): a [DigestPart]
/// per kind of record (by its wire name), and the balance of every account
/// in each currency from the live synced transactions.
final class SyncDigest {
  const SyncDigest({
    required this.entities,
    required this.balances,
    this.feedVersion = 0,
    this.prunedThrough = 0,
  });

  factory SyncDigest.fromJson(Map<String, Object?> json) => SyncDigest(
    feedVersion: (json['feed_version']! as num).toInt(),
    prunedThrough: (json['pruned_through']! as num).toInt(),
    entities: {
      for (final MapEntry(:key, :value)
          in (json['entities']! as Map<String, Object?>).entries)
        key: _part(value! as Map<String, Object?>),
    },
    balances: {
      for (final b
          in (json['balances']! as List<Object?>).cast<Map<String, Object?>>())
        balanceKey(b['account_id']! as String, b['currency_code']! as String):
            '${b['balance_minor']}',
    },
  );

  static DigestPart _part(Map<String, Object?> json) =>
      DigestPart((json['count']! as num).toInt(), json['hash']! as String);

  final Map<String, DigestPart> entities;

  /// By [balanceKey]: the sum of the postings in minor units, as text
  /// (whole numbers only, never floating point).
  final Map<String, String> balances;

  /// The server's: the newest server version among the records it holds
  /// (a device whose pull cursor is behind it has not pulled everything,
  /// so a comparison would not mean anything), and the newest tombstone
  /// it has dropped.
  final int feedVersion;
  final int prunedThrough;

  static String balanceKey(String accountId, String currency) =>
      '${accountId.toLowerCase()}:$currency';
}

/// Where two digests differ: the kinds of record whose count or hash
/// differ, and how many account balances differ (never the amounts).
final class DigestDifference {
  const DigestDifference({required this.entities, required this.balances});

  /// Wire names.
  final Set<String> entities;
  final int balances;

  bool get none => entities.isEmpty && balances == 0;
}

/// Compares [local] with [server] for the kinds of record in [kinds]
/// (kinds this app does not sync are not compared).
DigestDifference compareDigests(
  SyncDigest local,
  SyncDigest server, {
  required Iterable<String> kinds,
}) {
  final entities = <String>{
    for (final k in kinds)
      if ((local.entities[k] ?? DigestPart.empty) !=
          (server.entities[k] ?? DigestPart.empty))
        k,
  };
  final keys = {...local.balances.keys, ...server.balances.keys};
  final balances = keys
      .where((k) => local.balances[k] != server.balances[k])
      .length;
  return DigestDifference(entities: entities, balances: balances);
}

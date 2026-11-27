/// Field-by-field merge of a record whose conflicts settle by themselves
/// (M5.4c, ADR-049).
///
/// A three-way merge against [base], the last version both sides agreed
/// on. For each field:
/// - changed on one side only: that side's value;
/// - changed on both sides to different values: the later edit's
///   ([localLater] says whose);
/// - otherwise: the server's ([remote]).
///
/// A field one side does not have (a column of a newer app) takes the other
/// side's value. `updated_at` takes the later of the two. A list of records
/// with ids (a budget's `lines`) merges record by record: one added on
/// either side is kept, one removed on a side while unchanged on the other
/// is removed, one removed on a side and changed on the other follows the
/// later edit, and one on both sides merges field by field.
Map<String, Object?> mergeFields({
  required Map<String, Object?> base,
  required Map<String, Object?> local,
  required Map<String, Object?> remote,
  required bool localLater,
}) {
  final merged = <String, Object?>{};
  for (final key in {...remote.keys, ...local.keys}) {
    if (!local.containsKey(key)) {
      merged[key] = remote[key];
    } else if (!remote.containsKey(key)) {
      merged[key] = local[key];
    } else if (key == 'updated_at') {
      merged[key] = _later(local[key], remote[key]);
    } else if (_isRecordList(local[key]) &&
        _isRecordList(remote[key]) &&
        (base[key] == null || _isRecordList(base[key]))) {
      merged[key] = _mergeRecords(
        (base[key] as List<Object?>?) ?? const [],
        local[key]! as List<Object?>,
        remote[key]! as List<Object?>,
        localLater: localLater,
      );
    } else {
      merged[key] = _pick(
        base.containsKey(key),
        base[key],
        local[key],
        remote[key],
        localLater: localLater,
      );
    }
  }
  return merged;
}

/// Whether [a] and [b] hold the same values, ignoring key order (the
/// server's JSON does not keep it) and every `updated_at`.
bool sameRecord(Object? a, Object? b) => _equal(a, b, ignoreTimes: true);

Object? _pick(
  bool baseHas,
  Object? base,
  Object? local,
  Object? remote, {
  required bool localLater,
}) {
  final localChanged = !baseHas || !_equal(local, base);
  final remoteChanged = !baseHas || !_equal(remote, base);
  if (localChanged && !remoteChanged) return local;
  if (localChanged && remoteChanged && !_equal(local, remote) && localLater) {
    return local;
  }
  return remote;
}

Object? _later(Object? a, Object? b) {
  if (a is num && b is num) return a >= b ? a : b;
  return b ?? a;
}

bool _isRecordList(Object? v) =>
    v is List && v.every((e) => e is Map && e['id'] is String);

List<Object?> _mergeRecords(
  List<Object?> base,
  List<Object?> local,
  List<Object?> remote, {
  required bool localLater,
}) {
  Map<String, Map<String, Object?>> byId(List<Object?> list) => {
    for (final e in list)
      (e! as Map)['id']! as String: (e as Map).cast<String, Object?>(),
  };
  final b = byId(base);
  final l = byId(local);
  final r = byId(remote);
  final out = <Object?>[];
  for (final id in {...r.keys, ...l.keys}) {
    final inBase = b[id];
    final mine = l[id];
    final theirs = r[id];
    if (mine != null && theirs != null) {
      out.add(
        mergeFields(
          base: inBase ?? const {},
          local: mine,
          remote: theirs,
          localLater: localLater,
        ),
      );
    } else if (inBase == null) {
      out.add(mine ?? theirs); // added on one side
    } else if (mine != null) {
      // Removed on the other device: gone unless changed here, later.
      if (!sameRecord(mine, inBase) && localLater) out.add(mine);
    } else if (!sameRecord(theirs, inBase) && !localLater) {
      // Removed here, changed on the other device later.
      out.add(theirs);
    }
  }
  return out;
}

bool _equal(Object? a, Object? b, {bool ignoreTimes = false}) {
  if (a is Map && b is Map) {
    final keys = {...a.keys, ...b.keys}
      ..removeWhere((k) => ignoreTimes && k == 'updated_at');
    for (final k in keys) {
      if (a.containsKey(k) != b.containsKey(k)) return false;
      if (!_equal(a[k], b[k], ignoreTimes: ignoreTimes)) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    if (_isRecordList(a) && _isRecordList(b)) {
      // Records with ids: the same set, in any order.
      final byId = {for (final e in b) (e as Map)['id']: e};
      return a.every(
        (e) => _equal(e, byId[(e as Map)['id']], ignoreTimes: ignoreTimes),
      );
    }
    for (var i = 0; i < a.length; i++) {
      if (!_equal(a[i], b[i], ignoreTimes: ignoreTimes)) return false;
    }
    return true;
  }
  if (a is num && b is num) return a == b;
  return a == b;
}

import 'dart:convert';

/// Combines two edits of the same stored value, given what both started from.
///
/// Whatever only one side changed is kept. Lists of items with ids keep
/// additions from both sides and honour removals from either.
String mergeValues(String? base, String local, String remote) {
  if (local == remote) return local;
  try {
    return jsonEncode(_merge(
      base == null ? null : jsonDecode(base),
      jsonDecode(local),
      jsonDecode(remote),
    ));
  } catch (_) {
    return local;
  }
}

bool _same(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

bool _hasIds(Object? list) =>
    list is List && list.every((e) => e is Map && e['id'] != null);

Object? _merge(Object? base, Object? local, Object? remote) {
  if (_same(local, remote) || _same(remote, base)) return local;
  if (_same(local, base)) return remote;

  if (local is Map && remote is Map) {
    if (local.containsKey('lastReadDate')) return _progress(local, remote);
    final from = base is Map ? base : const {};
    return {
      for (final key in {...local.keys, ...remote.keys})
        key: _merge(from[key], local[key], remote[key]),
    };
  }

  if (_hasIds(local) && _hasIds(remote)) {
    Map<Object?, Object?> byId(Object? list) => _hasIds(list)
        ? {for (final e in list as List) (e as Map)['id']: e}
        : {};
    final was = byId(base), mine = byId(local), theirs = byId(remote);
    return [
      for (final id in {...mine.keys, ...theirs.keys})
        if (!was.containsKey(id) ||
            (mine.containsKey(id) && theirs.containsKey(id)))
          mine.containsKey(id) && theirs.containsKey(id)
              ? _merge(was[id], mine[id], theirs[id])
              : mine[id] ?? theirs[id],
    ];
  }

  // Both changed a single value: this device wins.
  return local ?? remote;
}

/// Reading position: the most recent reading wins, and no time is forgotten.
Map _progress(Map local, Map remote) {
  String read(Map m) => m['lastReadDate'] as String? ?? '';
  int seconds(Map m) => m['totalReadingSeconds'] as int? ?? 0;
  final latest = read(remote).compareTo(read(local)) > 0 ? remote : local;
  return {
    ...latest,
    'totalReadingSeconds':
        seconds(local) > seconds(remote) ? seconds(local) : seconds(remote),
  };
}

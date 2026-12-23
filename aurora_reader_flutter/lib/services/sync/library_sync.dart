import 'dart:convert';
import 'dart:typed_data';

import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

import '../logging/error_logger.dart';
import 'cloud_store.dart';
import 'merge.dart';

const syncStateKey = 'sync_state';

/// Stored lists that are synced one item at a time.
const _lists = {'session:': 'sessions', 'word:': 'vocabulary'};

/// Whether a change to this local key is something to send.
bool isSynced(String key) =>
    !key.contains('_unreadable_') &&
    (key.startsWith('book_') && key != 'book_order' ||
        key.startsWith('reading_goals_') ||
        key == 'reading_streak' ||
        key.startsWith('audiobook_progress_') ||
        key == 'daily_goal_minutes' ||
        _lists.containsValue(key));

class SyncResult {
  /// Whether anything on this device changed.
  bool changed = false;
  int failed = 0;
}

/// Brings one local library and one account's cloud data into agreement.
class LibrarySync {
  LibrarySync(this.box, this.cloud);

  final Box box;
  final CloudStore cloud;

  /// What each item looked like when last in agreement.
  late Map<String, dynamic> _state;

  /// Lists that could not be read, which must not be treated as emptied.
  final _unreadable = <String>{};

  /// Parsed lists, so each is decoded once however many items it has.
  final _parsed = <String, (Object, Map<String, String>)>{};

  /// List items to write together at the end: key to (before, after).
  final _pending = <String, (String?, String?)>{};

  Future<SyncResult> run(Map<String, CloudRecord> remote) async {
    final result = SyncResult();
    final saved = box.get(syncStateKey);
    _state = saved == null
        ? {}
        : jsonDecode(saved as String) as Map<String, dynamic>;
    _pending.clear();
    final local = _read();

    try {
      for (final key in {...local.keys, ...remote.keys, ..._state.keys}) {
        if (_unreadable.any(key.startsWith)) continue;
        try {
          await _syncOne(key, local[key], remote[key], result);
        } catch (e, stack) {
          result.failed++;
          ErrorLogger.instance.capture(e, stackTrace: stack, source: 'Sync');
          // Probably offline: leave the rest for the next attempt.
          if (result.failed >= 3) break;
        }
      }
    } finally {
      await _writeLists();
      final encoded = jsonEncode(_state);
      if (box.isOpen && box.get(syncStateKey) != encoded) {
        await box.put(syncStateKey, encoded);
      }
    }
    return result;
  }

  Future<void> _syncOne(
      String key, String? mine, CloudRecord? record, SyncResult result) async {
    final known = _state[key] as Map<String, dynamic>?;
    final base = known?['value'] as String?;
    final isBook = key.startsWith('book_');
    final id = isBook ? key.substring(5) : '';
    final size = isBook ? (box.get('content_$id') as String?)?.length : null;

    final localChanged =
        mine != base || (mine != null && size != null && known?['size'] != size);
    final remoteChanged = record != null && record.rev != known?['rev'];
    if (!localChanged && !remoteChanged) return;

    final theirs = remoteChanged ? record.value : base;
    final String? wanted;
    if (!remoteChanged) {
      wanted = mine;
    } else if (!localChanged) {
      wanted = theirs;
    } else if (mine == null || theirs == null) {
      // Deleted on one side but edited on the other: keep the edit.
      wanted = mine ?? theirs;
    } else {
      wanted = mergeValues(base, mine, theirs);
    }

    // Change this device first, so a failed download leaves no trace.
    if (wanted != null && isBook && record != null && remoteChanged) {
      await _fetchFiles(id, record);
    }
    // The reader may have changed it while we were busy; try again later.
    if (_current(key) != mine) return;
    if (wanted != mine) {
      if (_listOf(key) != null) {
        _pending[key] = (mine, wanted);
      } else {
        await _write(key, wanted);
      }
      result.changed = true;
    }

    var rev = record?.rev;
    var stored = isBook ? (box.get('content_$id') as String?)?.length : null;
    if (record == null ? wanted != null : wanted != record.value) {
      var hasOriginal = false;
      if (isBook && wanted != null) {
        // Files go up before the record, so no device sees half a book.
        final content = box.get('content_$id') as String?;
        if (content == null) return;
        if (record?.size != content.length || record?.value == null) {
          await cloud.upload('books/$id/content.json',
              Uint8List.fromList(utf8.encode(content)));
          final raw = box.get('raw_$id') as String?;
          if (raw != null) {
            await cloud.upload('books/$id/original', base64Decode(raw));
          }
        }
        hasOriginal = box.containsKey('raw_$id');
      }
      rev = const Uuid().v4();
      await cloud.write(CloudRecord(
        key: key,
        value: wanted,
        rev: rev,
        size: stored,
        hasOriginal: hasOriginal,
      ));
      if (isBook && wanted == null) {
        await cloud.remove('books/$id/content.json');
        await cloud.remove('books/$id/original');
      }
    }

    if (wanted == null) stored = null;
    _state[key] = {'value': wanted, 'rev': rev, 'size': stored};
  }

  Future<void> _fetchFiles(String id, CloudRecord record) async {
    final content = box.get('content_$id') as String?;
    if (content == null || content.length != record.size) {
      final bytes = await cloud.download('books/$id/content.json');
      await box.put('content_$id', utf8.decode(bytes));
    }
    if (record.hasOriginal && !box.containsKey('raw_$id')) {
      final bytes = await cloud.download('books/$id/original');
      await box.put('raw_$id', base64Encode(bytes));
    }
  }

  static MapEntry<String, String>? _listOf(String key) {
    for (final entry in _lists.entries) {
      if (key.startsWith(entry.key)) return entry;
    }
    return null;
  }

  /// The items of one stored list, or null if it cannot be read.
  Map<String, String>? _items(String prefix, String listKey) {
    final raw = box.get(listKey);
    if (raw == null) return const {};
    final cached = _parsed[listKey];
    if (cached != null && identical(cached.$1, raw)) return cached.$2;
    try {
      final items = {
        for (final entry in jsonDecode(raw as String) as List)
          '$prefix${(entry as Map)['id']}': jsonEncode(entry),
      };
      _parsed[listKey] = (raw as Object, items);
      return items;
    } catch (_) {
      return null;
    }
  }

  String? _local(String key) {
    final value = box.get(key);
    return value == null || value is String
        ? value as String?
        : jsonEncode(value);
  }

  /// The value of one item as it is on this device now.
  String? _current(String key) {
    final list = _listOf(key);
    return list == null ? _local(key) : _items(list.key, list.value)?[key];
  }

  /// Everything on this device that is synced, one entry per item.
  Map<String, String> _read() {
    _unreadable.clear();
    final items = <String, String>{};
    for (final key in box.keys.cast<String>()) {
      if (!isSynced(key) || _lists.containsValue(key)) continue;
      items[key] = _local(key)!;
    }
    _lists.forEach((prefix, listKey) {
      final list = _items(prefix, listKey);
      list == null ? _unreadable.add(prefix) : items.addAll(list);
    });
    return items;
  }

  Future<void> _writeLists() async {
    for (final MapEntry(key: prefix, value: listKey) in _lists.entries) {
      final changes = {
        for (final entry in _pending.entries)
          if (entry.key.startsWith(prefix)) entry.key: entry.value,
      };
      if (changes.isEmpty || !box.isOpen) continue;
      final current = _items(prefix, listKey);
      if (current == null) continue;
      final next = Map.of(current);
      for (final MapEntry(key: key, value: (before, after))
          in changes.entries) {
        if (current[key] != before) {
          // Changed here meanwhile; compare again next time.
          _state.remove(key);
        } else if (after == null) {
          next.remove(key);
        } else {
          next[key] = after;
        }
      }
      await box.put(
          listKey, jsonEncode([for (final v in next.values) jsonDecode(v)]));
    }
    _pending.clear();
  }

  Future<void> _write(String key, String? value) async {
    if (value == null) {
      await box.delete(key);
      if (key.startsWith('book_')) {
        final id = key.substring(5);
        await box.deleteAll(['content_$id', 'raw_$id']);
      }
    } else if (key == 'daily_goal_minutes') {
      await box.put(key, jsonDecode(value) as int);
    } else {
      await box.put(key, value);
    }
  }
}

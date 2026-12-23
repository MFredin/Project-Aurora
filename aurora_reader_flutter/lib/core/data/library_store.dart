import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../services/logging/error_logger.dart';
import 'local_library.dart';
import 'models.dart';

/// Set when something could not be read or saved, for the app to show.
final storageProblem = ValueNotifier<String?>(null);

void _report(String message, Object error) {
  ErrorLogger.instance.capture(error, source: 'Storage');
  // May be called while a provider is building.
  scheduleMicrotask(() => storageProblem.value = message);
}

/// How everything is kept in the local database.
///
/// Each book has its own records, so saving one does not rewrite the others:
/// `book_<id>` (details and progress), `content_<id>` (text and cover) and
/// `raw_<id>` (the original PDF). A record that cannot be read is left as it is.
class LibraryStore {
  static const boxName = LocalLibrary.deviceBox;
  static const _legacyKey = 'books';
  static const _orderKey = 'book_order';

  static Box get _box => LocalLibrary.box;

  static Future<void> put(String key, Object value) =>
      _box.put(key, value).catchError((Object e) {
        _report('Your last change could not be saved. The device may be out of '
            'storage space.', e);
      });

  /// Copies data that cannot be read, before anything can overwrite it.
  static void _keepUnreadable(String key, String raw, Object error) {
    final copy = '${key}_unreadable_${raw.hashCode}';
    if (!_box.containsKey(copy)) put(copy, raw);
    _report('Some saved data could not be read. A copy has been kept.', error);
  }

  /// Reads a stored JSON list, skipping (and keeping) entries that fail.
  static List<T> readList<T>(
      String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _box.get(key);
    if (raw == null) return [];
    final items = <T>[];
    Object? failure;
    try {
      for (final entry in jsonDecode(raw as String) as List) {
        try {
          items.add(fromJson(entry as Map<String, dynamic>));
        } catch (e) {
          failure = e;
        }
      }
    } catch (e) {
      failure = e;
    }
    if (failure != null) _keepUnreadable(key, raw.toString(), failure);
    return items;
  }

  static List<String> _order() {
    try {
      return (jsonDecode(_box.get(_orderKey) as String? ?? '[]') as List)
          .cast<String>();
    } catch (_) {
      return [];
    }
  }

  /// Moves the single list used before into one record per book.
  static void _migrate() {
    final raw = _box.get(_legacyKey);
    if (raw == null) return;
    final writes = <Future<void>>[];
    final order = _order();
    try {
      for (final entry in jsonDecode(raw as String) as List) {
        final json = Map<String, dynamic>.of(entry as Map<String, dynamic>);
        final id = json['id'] as String;
        if (_box.containsKey('book_$id')) continue;
        final content = {
          'chapters': json.remove('chapters'),
          'coverImageData': json.remove('coverImageData'),
        };
        writes
          ..add(put('content_$id', jsonEncode(content)))
          ..add(put('book_$id', jsonEncode(json)));
        order.add(id);
      }
    } catch (e) {
      _keepUnreadable(_legacyKey, raw.toString(), e);
    }
    writes.add(put(_orderKey, jsonEncode(order)));
    // Remove the old list only once the new records are written.
    Future.wait(writes).then((_) {
      if (storageProblem.value == null && _box.isOpen) {
        _box.delete(_legacyKey);
      }
    });
  }

  static List<BookModel> loadBooks() {
    _migrate();
    final ids = {
      ..._order(),
      for (final key in _box.keys.cast<String>())
        if (key.startsWith('book_') &&
            key != _orderKey &&
            !key.contains('_unreadable_'))
          key.substring(5),
    };
    final books = <BookModel>[];
    Object? failure;
    var failed = 0;
    for (final id in ids) {
      final meta = _box.get('book_$id');
      if (meta == null) continue;
      try {
        books.add(BookModel.fromJson({
          ...jsonDecode(meta as String) as Map<String, dynamic>,
          ...jsonDecode(_box.get('content_$id') as String)
              as Map<String, dynamic>,
        }));
      } catch (e) {
        failed++;
        failure = e;
      }
    }
    if (failure != null) {
      _report(
          '$failed ${failed == 1 ? 'book' : 'books'} could not be read. '
          'Nothing has been deleted.',
          failure);
    }
    return books;
  }

  /// Writes only what differs between two states of the library.
  static void saveBooks(List<BookModel> previous, List<BookModel> next) {
    final before = {for (final b in previous) b.id: b};
    for (final book in next) {
      final old = before.remove(book.id);
      if (identical(old, book)) continue;
      final json = book.toJson();
      final content = {
        'chapters': json.remove('chapters'),
        'coverImageData': json.remove('coverImageData'),
      };
      if (old == null ||
          !identical(old.chapters, book.chapters) ||
          !identical(old.coverImageData, book.coverImageData)) {
        put('content_${book.id}', jsonEncode(content));
      }
      put('book_${book.id}', jsonEncode(json));
    }

    // Whatever is left was removed by the reader.
    for (final id in before.keys) {
      _box.deleteAll(['book_$id', 'content_$id', 'raw_$id']);
    }

    final ids = [for (final b in next) b.id];
    final order = [
      ...ids,
      // Keep the place of books that could not be read.
      for (final id in _order())
        if (!ids.contains(id) && _box.containsKey('book_$id')) id,
    ];
    final encoded = jsonEncode(order);
    if (_box.get(_orderKey) != encoded) put(_orderKey, encoded);
  }

  // ── Backup ────────────────────────────────────────────────────────────────

  /// Sign-in details, API keys and logs stay on the device.
  static bool _private(String key) =>
      key.startsWith('auth_') ||
      key.startsWith('llm_') ||
      key == 'error_log' ||
      key == 'library_owner' ||
      key.startsWith('sync_') ||
      key == 'gdrive_connected';

  static String createBackup() => jsonEncode({
        'app': 'ravnory',
        'version': 1,
        'created': DateTime.now().toIso8601String(),
        'data': {
          for (final key in _box.keys.cast<String>())
            if (!_private(key)) key: _box.get(key),
        },
      });

  /// Adds what is missing from a backup. Nothing existing is replaced.
  /// Returns the number of books added. Throws [FormatException] for a file
  /// that is not a backup, before anything is written.
  static Future<int> restoreBackup(String text) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map ||
        decoded['app'] != 'ravnory' ||
        decoded['version'] != 1 ||
        decoded['data'] is! Map) {
      throw const FormatException('Not a Ravnory backup.');
    }
    final data = (decoded['data'] as Map).cast<String, dynamic>();

    final order = _order();
    var added = 0;
    for (final id in {
      if (data[_orderKey] case final String saved)
        ...(jsonDecode(saved) as List).cast<String>(),
      for (final key in data.keys)
        if (key.startsWith('book_') &&
            key != _orderKey &&
            !key.contains('_unreadable_'))
          key.substring(5),
    }) {
      if (data['book_$id'] == null || _box.containsKey('book_$id')) continue;
      for (final key in ['content_$id', 'raw_$id', 'book_$id']) {
        if (data[key] case final String value) await put(key, value);
      }
      order.add(id);
      added++;
    }
    await put(_orderKey, jsonEncode(order));

    for (final entry in data.entries) {
      final key = entry.key;
      if (_private(key) ||
          key == _orderKey ||
          RegExp(r'^(book|content|raw)_').hasMatch(key) ||
          entry.value == null) {
        continue;
      }
      if (key == 'sessions' || key == 'vocabulary') {
        await put(key, _union(_box.get(key) as String?, entry.value as String));
      } else if (!_box.containsKey(key)) {
        await put(key, entry.value as Object);
      }
    }
    return added;
  }

  /// Two stored lists, joined by id, keeping the current entry on a clash.
  static String _union(String? current, String saved) {
    final list = current == null ? [] : jsonDecode(current) as List;
    final ids = {for (final e in list) (e as Map)['id']};
    return jsonEncode([
      ...list,
      for (final e in jsonDecode(saved) as List)
        if (!ids.contains((e as Map)['id'])) e,
    ]);
  }
}

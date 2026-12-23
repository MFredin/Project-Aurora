import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aurora_reader/services/sync/cloud_store.dart';
import 'package:aurora_reader/services/sync/library_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

class FakeCloud implements CloudStore {
  final records = <String, CloudRecord>{};
  final files = <String, Uint8List>{};
  bool failDownloads = false;
  int writes = 0;

  @override
  Stream<Map<String, CloudRecord>> watch() => Stream.value(records);
  @override
  Future<void> write(CloudRecord record) async {
    writes++;
    records[record.key] = record;
  }

  @override
  Future<void> upload(String path, Uint8List bytes) async =>
      files[path] = bytes;
  @override
  Future<Uint8List> download(String path) async =>
      failDownloads ? throw StateError('offline') : files[path]!;
  @override
  Future<void> remove(String path) async => files.remove(path);

  bool refusingUploads = false;
  bool failWipe = false;
  @override
  Future<void> wipe() async {
    refusingUploads = true;
    files.clear();
    if (failWipe) throw StateError('offline');
    records.clear();
  }

  @override
  Future<void> allowUploads() async => refusingUploads = false;
}

void main() {
  late FakeCloud cloud;
  late Box phone, laptop;
  var boxes = 0;

  Future<Box> device() =>
      Hive.openBox('device${boxes++}', bytes: Uint8List(0));

  setUp(() async {
    cloud = FakeCloud();
    // Where errors are logged.
    await Hive.openBox('aurora_reader', bytes: Uint8List(0));
    phone = await device();
    laptop = await device();
  });

  Future<SyncResult> sync(Box box) =>
      LibrarySync(box, cloud).run(Map.of(cloud.records));

  Future<void> addBook(Box box, String id, {bool pdf = false}) async {
    await box.put('content_$id', '{"chapters":[{"title":"One"}]}');
    if (pdf) await box.put('raw_$id', base64Encode([1, 2, 3]));
    await box.put(
        'book_$id',
        jsonEncode({
          'id': id,
          'title': 'Book $id',
          'highlights': [],
          'progress': {
            'currentChapter': 0,
            'lastReadDate': '2026-01-01T00:00:00',
            'totalReadingSeconds': 0,
          },
        }));
  }

  Map<String, dynamic> book(Box box, String id) =>
      jsonDecode(box.get('book_$id') as String) as Map<String, dynamic>;

  Future<void> edit(
      Box box, String id, void Function(Map<String, dynamic>) change) async {
    final json = book(box, id);
    change(json);
    await box.put('book_$id', jsonEncode(json));
  }

  List<String> highlights(Box box, String id) => [
        for (final h in book(box, id)['highlights'] as List) h['id'] as String
      ];

  test('a book and its files reach a second device', () async {
    await addBook(phone, 'a', pdf: true);
    await sync(phone);
    expect((await sync(laptop)).changed, isTrue);
    expect(laptop.get('book_a'), phone.get('book_a'));
    expect(laptop.get('content_a'), phone.get('content_a'));
    expect(laptop.get('raw_a'), phone.get('raw_a'));
  });

  test('nothing is rewritten when nothing changed', () async {
    await addBook(phone, 'a');
    await sync(phone);
    await sync(laptop);
    final writes = cloud.writes;
    await sync(phone);
    await sync(laptop);
    expect(cloud.writes, writes);
  });

  test('libraries that existed before signing in are combined', () async {
    await addBook(phone, 'a');
    await addBook(laptop, 'b');
    await sync(phone);
    await sync(laptop);
    await sync(phone);
    for (final box in [phone, laptop]) {
      expect(box.containsKey('book_a'), isTrue);
      expect(box.containsKey('book_b'), isTrue);
    }
  });

  test('highlights made on two devices are both kept', () async {
    await addBook(phone, 'a');
    await sync(phone);
    await sync(laptop);
    await edit(phone, 'a', (j) => j['highlights'] = [
          {'id': 'p'}
        ]);
    await edit(laptop, 'a', (j) {
      j['highlights'] = [
        {'id': 'l'}
      ];
      j['progress'] = {
        'currentChapter': 4,
        'lastReadDate': '2026-02-01T00:00:00',
        'totalReadingSeconds': 60,
      };
    });
    await sync(phone);
    await sync(laptop);
    await sync(phone);
    for (final box in [phone, laptop]) {
      expect(highlights(box, 'a'), unorderedEquals(['p', 'l']));
      expect(book(box, 'a')['progress']['currentChapter'], 4);
    }

    // Removing one is not undone by the other device.
    await edit(phone, 'a',
        (j) => (j['highlights'] as List).removeWhere((h) => h['id'] == 'l'));
    await sync(phone);
    await sync(laptop);
    expect(highlights(laptop, 'a'), ['p']);
  });

  test('deleting a book removes it everywhere', () async {
    await addBook(phone, 'a', pdf: true);
    await sync(phone);
    await sync(laptop);
    await phone.deleteAll(['book_a', 'content_a', 'raw_a']);
    await sync(phone);
    await sync(laptop);
    expect(laptop.keys, isNot(contains('book_a')));
    expect(laptop.keys, isNot(contains('raw_a')));
    expect(cloud.files, isEmpty);
    expect(cloud.records['book_a']!.value, isNull);
  });

  test('an edit beats a deletion made elsewhere', () async {
    await addBook(phone, 'a');
    await sync(phone);
    await sync(laptop);
    await phone.deleteAll(['book_a', 'content_a']);
    await edit(laptop, 'a', (j) => j['title'] = 'Renamed');
    await sync(laptop);
    await sync(phone);
    expect(book(phone, 'a')['title'], 'Renamed');
    expect(laptop.containsKey('book_a'), isTrue);
  });

  test('a failed download leaves no half a book, and is retried', () async {
    await addBook(phone, 'a');
    await sync(phone);
    cloud.failDownloads = true;
    expect((await sync(laptop)).failed, 1);
    expect(laptop.containsKey('book_a'), isFalse);
    await sync(laptop); // Must not read that as a deletion.
    expect(cloud.records['book_a']!.value, isNotNull);
    cloud.failDownloads = false;
    await sync(laptop);
    expect(laptop.containsKey('book_a'), isTrue);
  });

  test('sessions, words and settings from both devices are kept', () async {
    await phone.put('sessions', '[{"id":"1"}]');
    await laptop.put('sessions', '[{"id":"2"}]');
    await phone.put('vocabulary', '[{"id":"w"}]');
    await phone.put('daily_goal_minutes', 45);
    await sync(phone);
    await sync(laptop);
    await sync(phone);
    for (final box in [phone, laptop]) {
      expect(jsonDecode(box.get('sessions') as String), hasLength(2));
      expect(jsonDecode(box.get('vocabulary') as String), hasLength(1));
      expect(box.get('daily_goal_minutes'), 45);
    }
  });

  test('an unreadable list is not treated as emptied', () async {
    await phone.put('sessions', '[{"id":"1"}]');
    await sync(phone);
    await phone.put('sessions', 'not json');
    await sync(phone);
    expect(cloud.records['session:1']!.value, isNotNull);
    expect(phone.get('sessions'), 'not json');
  });

  test('sign-in details and keys are never sent', () async {
    await phone.put('auth_session', 'x');
    await phone.put('llm_api_key_x', 'secret');
    await phone.put('error_log', '[]');
    await phone.put('library_owner', 'me');
    await sync(phone);
    expect(cloud.records, isEmpty);
  });
}

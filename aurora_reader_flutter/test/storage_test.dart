import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:aurora_reader/core/data/book_repository.dart';
import 'package:aurora_reader/core/data/library_store.dart';
import 'package:aurora_reader/core/data/models.dart';

BookModel _book(String id) => BookModel(
      id: id,
      title: id,
      author: 'A',
      format: 'txt',
      fileSize: 1,
      dateAdded: DateTime(2026),
      chapters: [ChapterModel(title: 'One', content: 'words', index: 0)],
    );

Box get _box => Hive.box('aurora_reader');

BookRepository _repo() {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  return container.read(bookRepositoryProvider.notifier);
}

List<String> _titles() => [for (final b in LibraryStore.loadBooks()) b.title];

void main() {
  setUp(() async {
    await Hive.openBox('aurora_reader', bytes: Uint8List(0));
    storageProblem.value = null;
  });

  tearDown(() async => Hive.close());

  test('the old single list is moved to one record per book', () async {
    await _box.put(
        'books', jsonEncode([_book('one').toJson(), _book('two').toJson()]));
    expect(_titles(), ['one', 'two']);
    await pumpEventQueue();
    expect(_box.containsKey('books'), isFalse);
    expect(_titles(), ['one', 'two']);
  });

  test('a damaged book is kept, and the others are not overwritten', () async {
    await _box.put(
        'books',
        jsonEncode([
          _book('one').toJson(),
          {..._book('bad').toJson(), 'dateAdded': 'garbled'},
        ]));
    final repo = _repo();
    repo.addImportedBook(_book('new'));
    await pumpEventQueue();

    expect(_titles(), ['one', 'new']);
    expect(_box.get('book_bad'), contains('garbled'));
    expect(storageProblem.value, contains('could not be read'));
  });

  test('a damaged list is copied aside before being written over', () async {
    await _box.put('sessions', 'not json');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(readingSessionsProvider), isEmpty);
    expect(
        _box.keys.where((k) => '$k'.startsWith('sessions_unreadable_')).map(
            _box.get),
        ['not json']);
  });

  test('saving a place leaves the text and other books alone', () async {
    final repo = _repo()
      ..addImportedBook(_book('one'))
      ..addImportedBook(_book('two'));
    final written = <dynamic>[];
    final watch = _box.watch().listen((e) => written.add(e.key));
    addTearDown(watch.cancel);

    repo.updateProgress('one', 0, 0.5);
    await pumpEventQueue();
    expect(written, ['book_one']);
  });

  test('a backup restores what is missing and replaces nothing', () async {
    final repo = _repo()
      ..addImportedBook(_book('one'))
      ..addImportedBook(_book('two'));
    await _box.put('llm_api_key_x', 'secret');
    await _box.put('vocabulary', jsonEncode([{'id': 'w1'}]));
    final backup = LibraryStore.createBackup();
    expect(backup, isNot(contains('secret')));

    repo
      ..deleteBook('two')
      ..updateProgress('one', 0, 0.75);
    await _box.put('vocabulary', jsonEncode([{'id': 'w2'}]));

    expect(await LibraryStore.restoreBackup(backup), 1);
    final books = LibraryStore.loadBooks();
    expect([for (final b in books) b.id], ['one', 'two']);
    expect(books.first.progress.scrollFraction, 0.75);
    expect(books.last.chapters.single.content, 'words');
    expect(jsonDecode(_box.get('vocabulary') as String), hasLength(2));
  });

  test('a file that is not a backup changes nothing', () async {
    await expectLater(
        LibraryStore.restoreBackup('{"books": []}'), throwsFormatException);
    expect(_box.keys, isEmpty);
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';

import 'package:aurora_reader/core/data/models.dart';
import 'package:aurora_reader/screens/library/library_screen.dart';

BookModel _book(String id, {DateTime? opened, bool readable = true}) =>
    BookModel(
      id: id,
      title: 'Title $id',
      author: 'A',
      format: 'epub',
      fileSize: 1,
      dateAdded: DateTime(2026),
      lastOpened: opened,
      chapters: [
        if (readable)
          ChapterModel(title: 'One', content: 'words', index: 0),
      ],
    );

Future<void> _show(WidgetTester t, List<BookModel> books) async {
  t.view.physicalSize = const Size(1200, 2400);
  addTearDown(t.view.reset);
  await Hive.box('aurora_reader')
      .put('books', jsonEncode([for (final b in books) b.toJson()]));
  final router = GoRouter(initialLocation: '/library', routes: [
    GoRoute(path: '/cloud', builder: (_, __) => const Text('services')),
    GoRoute(path: '/library', builder: (_, __) => const LibraryScreen()),
    GoRoute(
        path: '/reader/:id',
        builder: (_, s) => Text('reading ${s.pathParameters['id']}')),
    GoRoute(
        path: '/book/:id',
        builder: (_, s) => Text('details ${s.pathParameters['id']}')),
  ]);
  await t.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)));
  await t.pumpAndSettle();
}

void main() {
  setUp(() async {
    await Hive.openBox('aurora_reader', bytes: Uint8List(0));
  });

  tearDown(() async {
    await Hive.close();
  });

  testWidgets('resume opens the book read most recently', (t) async {
    await _show(t, [
      _book('old', opened: DateTime(2026, 1, 1)),
      _book('new', opened: DateTime(2026, 2, 1)),
    ]);
    await t.tap(find.text('Resume'));
    await t.pumpAndSettle();
    expect(find.text('reading new'), findsOneWidget);
  });

  testWidgets('no resume card before anything has been read', (t) async {
    await _show(t, [_book('a')]);
    expect(find.text('Resume'), findsNothing);
  });

  testWidgets('a cover opens the book, its menu opens the details', (t) async {
    await _show(t, [_book('a')]);
    await t.tap(find.byTooltip('Book details'));
    await t.pumpAndSettle();
    expect(find.text('details a'), findsOneWidget);

    await _show(t, [_book('a')]);
    await t.tap(find.text('Title a').first);
    await t.pumpAndSettle();
    expect(find.text('reading a'), findsOneWidget);
  });

  testWidgets('add offers this device or a connected service', (t) async {
    await _show(t, [_book('a')]);
    await t.tap(find.byIcon(Icons.add_rounded));
    await t.pumpAndSettle();
    expect(find.text('From this device'), findsOneWidget);
    await t.tap(find.text('From a connected service'));
    await t.pumpAndSettle();
    expect(find.text('services'), findsOneWidget);
  });

  testWidgets('a book with no text opens its details, not the reader',
      (t) async {
    await _show(t, [_book('a', opened: DateTime(2026), readable: false)]);
    expect(find.text('Resume'), findsNothing);
    await t.tap(find.text('Title a').first);
    await t.pumpAndSettle();
    expect(find.text('details a'), findsOneWidget);
  });
}

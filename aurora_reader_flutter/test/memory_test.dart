import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';

import 'package:aurora_reader/core/data/models.dart';
import 'package:aurora_reader/screens/knowledge/knowledge_screen.dart';

void main() {
  setUp(() async {
    await Hive.openBox('aurora_reader', bytes: Uint8List(0));
  });

  tearDown(() async {
    await Hive.close();
  });

  testWidgets('highlights can be searched and opened in place', (t) async {
    t.view.physicalSize = const Size(1200, 2400);
    addTearDown(t.view.reset);
    HighlightModel mark(String id, String text) => HighlightModel(
        id: id,
        bookId: 'b',
        highlightedText: text,
        chapterIndex: 0,
        startOffset: 0,
        dateCreated: DateTime(2026));
    await Hive.box('aurora_reader').put(
        'books',
        jsonEncode([
          BookModel(
            id: 'b',
            title: 'Book',
            author: 'A',
            format: 'epub',
            fileSize: 1,
            dateAdded: DateTime(2026),
            chapters: [
              ChapterModel(title: 'One', content: 'raven wolf', index: 0),
            ],
            highlights: [mark('1', 'raven'), mark('[#2a]', 'wolf')],
          ).toJson()
        ]));
    String? opened;
    final router = GoRouter(initialLocation: '/knowledge', routes: [
      GoRoute(
          path: '/knowledge', builder: (_, __) => const KnowledgeScreen()),
      GoRoute(
          path: '/reader/:id',
          builder: (_, s) {
            opened = s.uri.queryParameters['highlight'];
            return const SizedBox();
          }),
    ]);
    await t.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)));
    await t.pumpAndSettle();
    expect(find.text('Daily Review'), findsOneWidget);

    await t.enterText(find.byType(TextFormField), 'wol');
    await t.pumpAndSettle();
    expect(find.text('“raven”'), findsNothing);
    await t.tap(find.text('“wolf”'));
    await t.pumpAndSettle();
    expect(opened, '[#2a]');
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:aurora_reader/core/data/book_repository.dart';
import 'package:aurora_reader/core/data/models.dart';
import 'package:aurora_reader/core/router/app_router.dart';
import 'package:aurora_reader/screens/reader/reader_screen.dart';
import 'package:aurora_reader/services/dictionary/dictionary_service.dart';

class _Dictionary implements DictionaryService {
  @override
  Future<DictionaryEntry?> lookup(String word) async =>
      DictionaryEntry(word: word, definitions: const [
        WordDefinition(definition: 'the first letter', partOfSpeech: 'noun'),
      ]);
}

Box get _box => Hive.box('aurora_reader');

Map<String, dynamic> get _storedBook =>
    jsonDecode(_box.get('book_b') as String) as Map<String, dynamic>;

Future<void> _seed(
  WidgetTester t, {
  ReadingProgressModel progress = const ReadingProgressModel(),
  List<HighlightModel> highlights = const [],
}) async {
  await _box.put(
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
              for (var i = 0; i < 5; i++)
                ChapterModel(
                    title: 'Chapter $i',
                    content: 'alpha beta $i ${'word ' * 600}',
                    index: i),
            ],
            progress: progress,
            highlights: highlights,
          ).toJson()
        ]),
      );
}

/// Stands in for the library: watches the providers underneath the reader.
class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(bookRepositoryProvider);
    ref.watch(readingSessionsProvider);
    return Scaffold(
      body: TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const ReaderScreen(bookId: 'b'))),
        child: const Text('open'),
      ),
    );
  }
}

Future<void> _open(WidgetTester t) async {
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

Future<void> _close(WidgetTester t) async {
  Navigator.of(t.element(find.byType(ReaderScreen))).pop();
  await t.pumpAndSettle();
}

ScrollController _scroll(WidgetTester t) => t
    .widget<SingleChildScrollView>(find.byType(SingleChildScrollView).first)
    .controller!;

/// Real time, because reading time is measured with a Stopwatch.
Future<void> _readFor(WidgetTester t, int seconds) =>
    t.runAsync(() => Future<void>.delayed(Duration(seconds: seconds)));

void main() {
  setUp(() async {
    // In memory: disk writes never complete on the test's fake clock.
    await Hive.openBox('aurora_reader', bytes: Uint8List(0));
  });

  tearDown(() async {
    await Hive.close();
  });

  testWidgets('closing the reader saves time and one session', (t) async {
    await _seed(t);
    await t.pumpWidget(const ProviderScope(child: MaterialApp(home: _Home())));
    await _open(t);
    await _readFor(t, 6);

    // Hiding the tab saves too; closing afterwards must not count it twice.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await _close(t);

    expect(t.takeException(), isNull);
    final sessions = jsonDecode(_box.get('sessions') as String) as List;
    expect(sessions, hasLength(1));
    expect(sessions.first['durationSeconds'], inInclusiveRange(6, 8));
    expect(_storedBook['progress']['totalReadingSeconds'],
        sessions.first['durationSeconds']);
  });

  testWidgets('a book reopens where it was left', (t) async {
    await _seed(t);
    await t.pumpWidget(const ProviderScope(child: MaterialApp(home: _Home())));
    await _open(t);
    final left = _scroll(t).position.maxScrollExtent * 0.53;
    _scroll(t).jumpTo(left);
    await t.pumpAndSettle();
    await _close(t);
    expect(_storedBook['progress']['currentChapter'], 2);

    await _open(t);
    expect(_scroll(t).offset, closeTo(left, 1));
    await _close(t);
    expect(_storedBook['progress']['currentChapter'], 2);
  });

  testWidgets('position is saved while reading, without closing', (t) async {
    await _seed(t);
    await t.pumpWidget(const ProviderScope(child: MaterialApp(home: _Home())));
    await _open(t);
    _scroll(t).jumpTo(_scroll(t).position.maxScrollExtent);
    await t.pump(const Duration(seconds: 3));
    expect(_storedBook['progress']['currentChapter'], 4);
    expect(_storedBook['progress']['scrollFraction'], 1);
    await _close(t);
  });

  testWidgets('highlights are marked in the text where they were made',
      (t) async {
    final plain = 'Chapter 1\n\n\nalpha beta 1 ${'word ' * 600}'.trim();
    final second = plain.indexOf('word', plain.indexOf('word') + 1);
    await _seed(t, highlights: [
      HighlightModel(
          id: '1',
          bookId: 'b',
          highlightedText: 'word',
          colorName: 'auroraGreen',
          chapterIndex: 1,
          startOffset: second,
          dateCreated: DateTime(2026)),
    ]);
    await t.pumpWidget(const ProviderScope(child: MaterialApp(home: _Home())));
    await _open(t);

    final marked = <(int, String)>[];
    var chapter = 0;
    for (final w in t.widgetList<SelectableText>(find.byType(SelectableText))) {
      var offset = 0;
      for (final span in w.textSpan!.children!.cast<TextSpan>()) {
        if (span.style?.backgroundColor != null) {
          expect(chapter, 1);
          marked.add((offset, span.text!));
        }
        offset += span.text!.length;
      }
      chapter++;
    }
    expect(marked, [(second, 'word')]);
    await _close(t);
  });

  testWidgets('visiting a highlight keeps your place until you choose to move',
      (t) async {
    await _seed(
      t,
      progress: const ReadingProgressModel(
          currentChapter: 4, scrollFraction: 0.5),
      highlights: [
        HighlightModel(
            id: 'h',
            bookId: 'b',
            highlightedText: 'alpha',
            chapterIndex: 1,
            startOffset: 0,
            dateCreated: DateTime(2026)),
      ],
    );
    await t.pumpWidget(const ProviderScope(
        child: MaterialApp(
            home: ReaderScreen(bookId: 'b', highlightId: 'h'))));
    await t.pumpAndSettle();
    final start = _scroll(t).offset;
    expect(start, lessThan(_scroll(t).position.maxScrollExtent / 2));
    _scroll(t).jumpTo(start + 200);
    await t.pump(const Duration(seconds: 3));
    expect(_storedBook['progress']['currentChapter'], 4);

    await t.tap(find.text('Read from here'));
    await t.pump();
    expect(_storedBook['progress']['currentChapter'], 1);
    expect(find.text('Read from here'), findsNothing);
    await t.pumpWidget(
        const ProviderScope(child: MaterialApp(home: SizedBox())));
    await t.pumpAndSettle();
  });

  testWidgets('defining a selected word saves it to the vocabulary', (t) async {
    await _seed(t);
    await t.pumpWidget(ProviderScope(
      overrides: [
        dictionaryServiceProvider.overrideWithValue(_Dictionary()),
      ],
      child: const MaterialApp(home: ReaderScreen(bookId: 'b')),
    ));
    await t.pumpAndSettle();

    final text = t.widget<SelectableText>(find.byType(SelectableText).first);
    final plain = text.textSpan!.toPlainText();
    final at = plain.indexOf('alpha');
    text.onSelectionChanged!(
        TextSelection(baseOffset: at, extentOffset: at + 5),
        SelectionChangedCause.longPress);
    await t.pump();
    await t.tap(find.byTooltip('Define'));
    await t.pumpAndSettle();

    expect(find.text('noun · the first letter'), findsOneWidget);
    final words = jsonDecode(_box.get('vocabulary') as String) as List;
    expect(words.single['word'], 'alpha');
    expect(words.single['context'], contains('alpha beta 0'));
    await t.pumpWidget(ProviderScope(
      overrides: [
        dictionaryServiceProvider.overrideWithValue(_Dictionary()),
      ],
      child: const MaterialApp(home: SizedBox()),
    ));
    await t.pumpAndSettle();
  });

  testWidgets('text can be selected backwards', (t) async {
    await _seed(t);
    await t.pumpWidget(
        const ProviderScope(child: MaterialApp(home: _Home())));
    await _open(t);
    final text = t.widget<SelectableText>(find.byType(SelectableText).first);
    // Dragging leftwards starts the selection at its far end.
    text.onSelectionChanged!(
        const TextSelection(baseOffset: 588, extentOffset: 300),
        SelectionChangedCause.drag);
    await t.pump();
    expect(t.takeException(), isNull);
    await _close(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('onboarding shows on first visit only', (t) async {
    t.view.physicalSize = const Size(1200, 2400);
    addTearDown(t.view.reset);

    Future<String> startPath() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider);
      await t.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(key: UniqueKey(), routerConfig: router),
      ));
      await t.pump(const Duration(seconds: 1));
      return router.routerDelegate.currentConfiguration.uri.path;
    }

    expect(await startPath(), '/onboarding');
    await t.tap(find.text('Skip'));
    await t.pump(const Duration(seconds: 1));
    t.takeException();
    expect(_box.get('onboarding_seen'), isTrue);
    expect(await startPath(), '/login');
    // The test font is wider than real ones and overflows a login screen row.
    t.takeException();
  });
}

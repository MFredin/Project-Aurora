import 'package:aurora_reader/services/parser/book_parser_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ParsedChapter page(String title, String content, int index) =>
      ParsedChapter(title: title, content: content, index: index);
  const notice = 'Licence.\n*** START OF THE PROJECT GUTENBERG EBOOK ***';
  final story = 'story ' * 1000;

  List<String> titles(List<ParsedChapter> pages) =>
      [for (final c in BookParserService.noticeLast(pages)) c.title];

  test('a notice on its own page moves to the end', () {
    final pages = [
      page('Gutenberg', '$notice\nContents', 0),
      page('Chapter I', 'Alice was beginning', 1),
    ];
    expect(titles(pages), ['Chapter I', 'About this eBook']);
  });

  test('story on the same page as the notice stays at the front', () {
    final result = BookParserService.noticeLast([
      page('Gutenberg', '$notice\n\n$story', 0),
      page('Chapter XI', 'more', 1),
    ]);
    expect([for (final c in result) c.title],
        ['Beginning', 'Chapter XI', 'About this eBook']);
    expect(result.first.content, story.trim());
    expect(result.last.content, notice);
    expect([for (final c in result) c.index], [0, 1, 2]);
  });

  test('other books are left alone', () {
    final pages = [
      page('One', 'Call me Ishmael.', 0),
      page('Two', 'more', 1),
    ];
    expect(BookParserService.noticeLast(pages), same(pages));
  });
}

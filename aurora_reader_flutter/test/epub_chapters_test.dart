import 'package:aurora_reader/services/parser/epub_chapters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pages = <EpubPage>[
    (
      file: 'a.xhtml',
      html: '<body><p>Front words.</p>'
          '<h2 id="book">BOOK ONE</h2>'
          '<h3><a id="c1"></a>CHAPTER I.</h3><p>First begins.</p>'
          '<h3 id="c2">A caption here. CHAPTER II.</h3><p>Second begins.</p></body>'
    ),
    (file: 'b.xhtml', html: '<body><p>Second carries on.</p></body>'),
  ];
  const contents = [
    ContentsEntry('BOOK ONE', 'a.xhtml', 'book'),
    ContentsEntry('CHAPTER I.', 'a.xhtml', 'c1'),
    ContentsEntry('A caption here. CHAPTER II.', 'a.xhtml', 'c2'),
  ];

  test('cuts at each entry, within a page and across pages', () {
    final chapters = splitByContents(pages, contents)!;
    expect([for (final c in chapters) c.title],
        ['Beginning', 'BOOK ONE · CHAPTER I.', 'CHAPTER II.']);
    expect(chapters[0].content, 'Front words.');
    expect(chapters[1].content, 'First begins.');
    expect(chapters[2].content, 'Second begins.\n\nSecond carries on.');
  });

  test('a story title is kept when it starts with a bare number', () {
    final chapters = splitByContents(const [
      (
        file: 'a.xhtml',
        html: '<body><h2 id="s">A SCANDAL</h2><h3 id="1">I.</h3><p>One.</p>'
            '<h3 id="2">II.</h3><p>Two.</p></body>'
      ),
    ], const [
      ContentsEntry('A SCANDAL', 'a.xhtml', 's'),
      ContentsEntry('I.', 'a.xhtml', '1'),
      ContentsEntry('II.', 'a.xhtml', '2'),
    ])!;
    expect([for (final c in chapters) c.title], ['A SCANDAL · I.', 'II.']);
  });

  test('a thin contents list is not used', () {
    expect(splitByContents(pages, contents.sublist(0, 2)), isNull);
  });
}

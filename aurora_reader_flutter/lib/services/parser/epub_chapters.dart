import 'package:epubx/epubx.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import 'text_processor.dart';

/// Where the contents list says a chapter begins.
class ContentsEntry {
  const ContentsEntry(this.title, this.file, this.anchor);
  final String title;
  final String file;
  final String? anchor;
}

/// One page file of the book, by the name the contents list uses for it.
typedef EpubPage = ({String file, String html});

/// The book's own contents list, in order.
List<ContentsEntry> contentsOf(EpubBook book) {
  final entries = <ContentsEntry>[];
  void walk(List<EpubNavigationPoint>? points) {
    for (final point in points ?? const <EpubNavigationPoint>[]) {
      final title = (point.NavigationLabels?.firstOrNull?.Text ?? '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final source = point.Content?.Source ?? '';
      // Some editions list every printed page number too.
      if (title.isNotEmpty && source.isNotEmpty && !_pageNumber(title)) {
        final parts = source.split('#');
        entries.add(ContentsEntry(
            title, _fileName(parts.first), parts.length > 1 ? parts[1] : null));
      }
      walk(point.ChildNavigationPoints);
    }
  }

  walk(book.Schema?.Navigation?.NavMap?.Points);
  return entries;
}

bool _pageNumber(String title) =>
    title == 'Pages' ||
    RegExp(r'^[{\[]\s*[0-9ivxlc]+\s*[}\]]$', caseSensitive: false)
        .hasMatch(title);

String _fileName(String href) => Uri.decodeFull(href).split('/').last;

/// Cuts the pages where the contents list says chapters start, whether that is
/// part way down a page or across several. Returns null when the list is too
/// thin to go by.
List<({String title, String content})>? splitByContents(
    List<EpubPage> pages, List<ContentsEntry> contents) {
  const open = '\uE000', close = '\uE001';
  final text = StringBuffer();
  var found = 0;

  for (final page in pages) {
    final document = html_parser.parse(page.html);
    final body = document.body;
    if (body == null) continue;
    final file = _fileName(page.file);
    for (var i = 0; i < contents.length; i++) {
      final entry = contents[i];
      if (entry.file != file) continue;
      final target = entry.anchor == null
          ? null
          : body.querySelector('[id="${entry.anchor}"]');
      if (entry.anchor != null &&
          target == null &&
          body.id != entry.anchor) {
        continue;
      }
      final mark = dom.Text('$open$i$close');
      if (target == null) {
        body.nodes.insert(0, mark);
      } else {
        target.parentNode!.insertBefore(mark, target);
      }
      found++;
    }
    text
      ..write(TextProcessor.extractFromHtml(document.outerHtml))
      ..write('\n\n');
  }
  if (found < 3) return null;

  final all = text.toString();
  final marks = RegExp('$open(\\d+)$close').allMatches(all).toList();
  final chapters = <({String title, String content})>[];
  final before = all.substring(0, marks.first.start).trim();
  if (before.isNotEmpty) chapters.add((title: 'Beginning', content: before));

  // Headings with no text of their own, held for the chapter that follows.
  String? part;
  String? heading;
  for (var i = 0; i < marks.length; i++) {
    final entry = contents[int.parse(marks[i].group(1)!)];
    final end = i + 1 < marks.length ? marks[i + 1].start : all.length;
    final content =
        _withoutHeading(all.substring(marks[i].end, end), entry.title);
    var title = _tidy(entry.title);
    if (content.isEmpty) {
      // "Book One" and the like head the chapter that follows. Other bare
      // headings only matter if what follows is just a number.
      RegExp(r'^(book|part|volume|act)\b', caseSensitive: false).hasMatch(title)
          ? part = title
          : heading = title;
      continue;
    }
    if (RegExp(r'^([ivxlc]+|\d+)\.?$', caseSensitive: false).hasMatch(title)) {
      part ??= heading;
    }
    if (part != null) title = '$part · $title';
    part = heading = null;
    chapters.add((title: title, content: content));
  }
  return chapters;
}

String _letters(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

/// The reader shows the title itself, so drop the lines that repeat it.
String _withoutHeading(String text, String title) {
  final lines = text.trim().split('\n\n');
  final wanted = _letters(title);
  for (var i = 0; i < 3 && lines.isNotEmpty; i++) {
    final line = _letters(lines.first);
    if (line.isEmpty || !wanted.contains(line)) break;
    lines.removeAt(0);
  }
  return lines.join('\n\n').trim();
}

/// Drops a picture caption that ran into a chapter heading.
String _tidy(String title) =>
    RegExp(r'^.*[.!?”"]\s+(chapter\b.*)$', caseSensitive: false)
        .firstMatch(title)
        ?.group(1) ??
    title;

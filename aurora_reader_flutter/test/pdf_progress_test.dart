import 'package:aurora_reader/core/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a PDF page is kept through saving, with its place in the book', () {
    const progress = ReadingProgressModel(currentChapter: 4, pageCount: 9);
    final restored = ReadingProgressModel.fromJson(progress.toJson());
    expect((restored.currentChapter, restored.pageCount), (4, 9));
  });

  test('progress comes from pages, not the placeholder chapter', () {
    final book = BookModel.fromJson({
      ...BookModel(
        id: 'a',
        title: 'A',
        author: 'B',
        format: 'pdf',
        fileSize: 1,
        dateAdded: DateTime(2026),
        chapters: const [ChapterModel(title: 'A', content: '', index: 0)],
        progress: const ReadingProgressModel(currentChapter: 2, pageCount: 5),
      ).toJson(),
    });
    expect(book.progressPercent, 0.5);
  });
}

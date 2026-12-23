import 'package:aurora_reader/services/free_books/free_books_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalogue = FreeBookCatalogue.parse('''[
    [5000,"Emma: a sequel","Someone Else","en"],
    [158,"Emma","Jane Austen","en"],
    [70,"Les Misérables","Victor Hugo","fr"],
    [900,"A Life of Emma Hart","A Writer","en"]
  ]''');

  List<int> find(String query) =>
      [for (final b in catalogue.search(query)) b.number];

  test('every word must appear, in title or author', () {
    expect(find('austen emma'), [158]);
    expect(find('austen hugo'), isEmpty);
  });

  test('titles starting with the query come first, older first', () {
    expect(find('emma'), [158, 5000, 900]);
  });

  test('accents and case do not matter', () {
    expect(find('MISERABLES'), [70]);
    expect(find('e'), isEmpty);
  });
}

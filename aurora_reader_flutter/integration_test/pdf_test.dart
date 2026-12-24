import 'dart:convert';
import 'dart:typed_data';

import 'package:aurora_reader/screens/reader/pdf_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The smallest useful PDF: blank A4 pages, with a correct index.
Uint8List blankPdf(int pages) {
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${[for (var i = 0; i < pages; i++) '${i + 3} 0 R'].join(' ')}] /Count $pages >>',
    for (var i = 0; i < pages; i++)
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] >>',
  ];
  var pdf = '%PDF-1.4\n';
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(pdf.length);
    pdf += '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
  }
  final xref = pdf.length;
  pdf += 'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n';
  for (final offset in offsets) {
    pdf += '${'$offset'.padLeft(10, '0')} 00000 n \n';
  }
  pdf +=
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF';
  return Uint8List.fromList(ascii.encode(pdf));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<bool> appears(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return finder.evaluate().isNotEmpty;
  }

  Future<void> show(WidgetTester tester, Uint8List data, String id,
          {int initialPage = 0, void Function(int, int)? onPageChanged}) =>
      tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: PdfPages(
        key: ValueKey(id),
        data: data,
        initialPage: initialPage,
        onPageChanged: onPageChanged,
      ))));

  testWidgets('opens at the saved page and reports page turns', (tester) async {
    final seen = <(int, int)>[];
    await show(tester, blankPdf(3), 'good',
        initialPage: 1, onPageChanged: (page, count) => seen.add((page, count)));
    expect(await appears(tester, find.text('Page 2 of 3')), isTrue);
    await tester.tap(find.byTooltip('Next page'));
    expect(await appears(tester, find.text('Page 3 of 3')), isTrue);
    expect(seen.first, (1, 3));
    expect(seen.last, (2, 3));
    expect(find.text('This PDF could not be opened.'), findsNothing);
  });

  testWidgets('a broken file says so', (tester) async {
    await show(tester, Uint8List.fromList(ascii.encode('not a pdf')), 'bad');
    expect(
        await appears(tester, find.text('This PDF could not be opened.')),
        isTrue);
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:aurora_reader/screens/reader/pdf_view_native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The smallest useful PDF: one blank A4 page, with a correct index.
Uint8List onePagePdf() {
  const objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] >>',
  ];
  var pdf = '%PDF-1.4\n';
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(pdf.length);
    pdf += '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
  }
  final xref = pdf.length;
  pdf += 'xref\n0 4\n0000000000 65535 f \n';
  for (final offset in offsets) {
    pdf += '${'$offset'.padLeft(10, '0')} 00000 n \n';
  }
  pdf += 'trailer\n<< /Size 4 /Root 1 0 R >>\nstartxref\n$xref\n%%EOF';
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

  Future<void> show(WidgetTester tester, Uint8List data, String id) =>
      tester.pumpWidget(
          MaterialApp(home: Scaffold(body: buildPdfView(data, id))));

  testWidgets('a PDF page is drawn', (tester) async {
    await show(tester, onePagePdf(), 'good');
    expect(await appears(tester, find.byType(Texture)), isTrue);
    expect(find.text('This PDF could not be opened.'), findsNothing);
  });

  testWidgets('a broken file says so', (tester) async {
    await show(tester, Uint8List.fromList(ascii.encode('not a pdf')), 'bad');
    expect(
        await appears(tester, find.text('This PDF could not be opened.')),
        isTrue);
  });
}

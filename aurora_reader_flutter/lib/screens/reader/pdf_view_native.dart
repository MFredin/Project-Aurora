import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

/// Phones have no browser viewer to lean on, so the pages are drawn here.
Widget buildPdfView(Uint8List data, String viewId) =>
    _PdfPages(data, key: ValueKey(viewId));

class _PdfPages extends StatefulWidget {
  const _PdfPages(this.data, {super.key});

  final Uint8List data;

  @override
  State<_PdfPages> createState() => _PdfPagesState();
}

class _PdfPagesState extends State<_PdfPages> {
  // Kept for the life of the view: the reader rebuilds with a fresh copy of the
  // bytes each time, and reopening would jump back to the first page.
  late final _controller = PdfControllerPinch(
    document: PdfDocument.openData(widget.data),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PdfViewPinch(
        controller: _controller,
        builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
          options: const DefaultBuilderOptions(),
          errorBuilder: (_, __) => const Center(
            child: Text('This PDF could not be opened.',
                style: TextStyle(color: Colors.white70, fontSize: 14)),
          ),
        ),
      );
}

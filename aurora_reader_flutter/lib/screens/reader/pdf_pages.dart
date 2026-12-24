import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

/// A PDF, one page at a time. Pages are numbered from 0 here.
///
/// The browser's own viewer cannot say which page it is on, so every platform
/// draws the pages itself.
class PdfPages extends StatefulWidget {
  const PdfPages({
    super.key,
    required this.data,
    this.initialPage = 0,
    this.onPageChanged,
  });

  /// Read once, when the view is first built.
  final Uint8List data;
  final int initialPage;

  /// Also called when the document opens, to report how long it is.
  final void Function(int page, int pageCount)? onPageChanged;

  @override
  State<PdfPages> createState() => _PdfPagesState();
}

class _PdfPagesState extends State<PdfPages> {
  late int _page = widget.initialPage;
  int _count = 0;
  late final _controller = PdfController(
    // A copy, because the web renderer takes the buffer it is given.
    document: PdfDocument.openData(Uint8List.fromList(widget.data)),
    initialPage: widget.initialPage + 1,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _report(int page) {
    if (!mounted) return;
    setState(() => _page = page);
    widget.onPageChanged?.call(page, _count);
  }

  void _turn(int by) {
    final target = _page + by;
    if (target < 0 || target >= _count) return;
    _controller.animateToPage(target + 1,
        duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    final label = TextStyle(color: color, fontSize: 14);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _turn(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _turn(1),
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
            Expanded(
              child: PdfView(
                controller: _controller,
                onDocumentLoaded: (document) {
                  _count = document.pagesCount;
                  _report(_page.clamp(0, _count - 1));
                },
                onPageChanged: (page) => _report(page - 1),
                builders: PdfViewBuilders<DefaultBuilderOptions>(
                  options: const DefaultBuilderOptions(),
                  errorBuilder: (_, __) => Center(
                    child:
                        Text('This PDF could not be opened.', style: label),
                  ),
                ),
              ),
            ),
            if (_count > 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous page',
                    color: color,
                    onPressed: _page > 0 ? () => _turn(-1) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Text('Page ${_page + 1} of $_count', style: label),
                  IconButton(
                    tooltip: 'Next page',
                    color: color,
                    onPressed: _page < _count - 1 ? () => _turn(1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

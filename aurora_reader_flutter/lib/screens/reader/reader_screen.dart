import 'dart:typed_data';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/models.dart';
import '../../core/data/book_repository.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/aurora_theme.dart';
import '../../core/theme/aurora_widgets.dart';
import '../../providers/service_providers.dart';
import '../../services/ai/vocabulary_service.dart';
import '../../services/dictionary/dictionary_service.dart';
import 'pdf_pages.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  final String bookId;

  /// Opens at this highlight, leaving the saved reading position alone.
  final String? highlightId;

  const ReaderScreen({super.key, required this.bookId, this.highlightId});

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  int _currentChapter = 0;
  double _fontSize = 18.0;
  double _brightness = 1.0;
  bool _isScrollMode = true;
  bool _showToolbar = true;
  bool _showSettings = false;
  final ScrollController _scrollController = ScrollController();
  double _readingProgress = 0.0;
  final Map<int, GlobalKey> _chapterKeys = {};

  // Derived reader colors from app dark mode
  _ReadingTheme get _theme {
    ref.watch(darkModeProvider);
    return _ReadingTheme(AuroraColors.deepSpace, AuroraColors.textPrimary,
        AuroraColors.surface);
  }

  // Reading time tracking
  final Stopwatch _stopwatch = Stopwatch();
  final DateTime _openedAt = DateTime.now();
  int _creditedSeconds = 0;
  Timer? _saveTimer;
  late final AppLifecycleListener _lifecycle;

  // Held so they stay usable after dispose, when `ref` is not.
  late final BookRepository _repo;
  late final ReadingSessionStore _sessions;

  // Selection / highlight state
  String? _selectedText;
  Color _highlightColor = RavnoryTokens.highlightOchre;
  int _selectionStart = 0;
  int _selectionChapter = 0;
  String _selectionSentence = '';

  /// Set while visiting a highlight, so the saved position does not move.
  HighlightModel? _visiting;

  // Inks offered when highlighting. Older stored names map to these.
  static const _highlightColors = <String, Color>{
    'ochre': RavnoryTokens.highlightOchre,
    'moss': RavnoryTokens.highlightMoss,
    'woad': RavnoryTokens.highlightWoad,
    'plum': RavnoryTokens.highlightPlum,
    'madder': RavnoryTokens.highlightMadder,
  };


  /// The PDF being read, decoded once rather than on every page turn.
  Uint8List? _pdfData;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(bookRepositoryProvider.notifier);
    _sessions = ref.read(readingSessionsProvider.notifier);
    final saved = _repo.getBook(widget.bookId);
    if (saved != null && saved.format == 'pdf') {
      // The page. Left at 0, saving on exit would lose the reader's place.
      _currentChapter = saved.progress.currentChapter;
      _pdfData = _repo.getRawFileData(widget.bookId);
    } else if (saved != null && saved.chapters.isNotEmpty) {
      _currentChapter =
          saved.progress.currentChapter.clamp(0, saved.chapters.length - 1);
      _readingProgress = saved.progress.scrollFraction.clamp(0.0, 1.0);
      _visiting = saved.highlights
          .where((h) => h.id == widget.highlightId)
          .firstOrNull;
      if (_visiting case final h?) {
        _currentChapter = h.chapterIndex.clamp(0, saved.chapters.length - 1);
        final length = saved.chapters[_currentChapter].content.length;
        _readingProgress =
            length == 0 ? 0 : ((h.startOffset ?? 0) / length).clamp(0.0, 1.0);
      }
    }
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    _stopwatch.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _restorePosition();
      _scrollController.addListener(_updateProgress);
      final book = _repo.getBook(widget.bookId);
      if (book != null &&
          book.readingStatus == ReadingStatus.wantToRead) {
        _repo.setReadingStatus(widget.bookId, ReadingStatus.reading);
      }
      _repo.recordReadingDay();
    });
  }

  @override
  void dispose() {
    _stopwatch.stop();
    _saveTimer?.cancel();
    _lifecycle.dispose();
    _scrollController.dispose();
    // Providers cannot be modified while the widget tree is being torn down.
    Future.microtask(_flush);
    super.dispose();
  }

  void _onLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _stopwatch.start();
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _stopwatch.stop();
      _flush();
    }
  }

  /// Saves position and reading time. Safe to call repeatedly.
  void _flush() {
    _saveTimer?.cancel();
    final book = _repo.getBook(widget.bookId);
    if (book == null) return;
    final elapsed = _stopwatch.elapsed.inSeconds;
    _repo.addReadingTime(widget.bookId, elapsed - _creditedSeconds);
    _creditedSeconds = elapsed;
    _saveProgress();
    if (elapsed > 5) {
      _sessions.saveSession(
        ReadingSessionModel(
          id: _openedAt.microsecondsSinceEpoch.toString(),
          bookId: widget.bookId,
          bookTitle: book.title,
          startTime: _openedAt,
          durationSeconds: elapsed,
          pagesRead: (_readingProgress * 10).round().clamp(1, 50),
        ),
      );
    }
  }

  void _saveProgress() {
    if (_visiting != null) return;
    _repo.updateProgress(widget.bookId, _currentChapter, _readingProgress);
  }

  /// Scroll offset at which a chapter's top edge meets the viewport, and its height.
  (double, double)? _chapterExtent(int index) {
    final box = _chapterKeys[index]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final top = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    return (top, box.size.height);
  }

  void _restorePosition() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    var target = _readingProgress * maxScroll;
    if (_isScrollMode) {
      if (_currentChapter == 0 && _readingProgress == 0) return;
      final extent = _chapterExtent(_currentChapter);
      if (extent == null) return;
      target = extent.$1 + _readingProgress * extent.$2;
      // Leave some of the passage before a visited highlight in view.
      if (_visiting != null) {
        target -= _scrollController.position.viewportDimension * 0.3;
      }
    }
    _scrollController.jumpTo(target.clamp(0.0, maxScroll));
  }

  void _updateProgress() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    if (maxScroll <= 0) return;
    final offset = _scrollController.offset;
    var chapter = _currentChapter;
    var fraction = (offset / maxScroll).clamp(0.0, 1.0);
    if (_isScrollMode) {
      // Saved position is (chapter, fraction within it), as progressPercent expects.
      final last = _chapterKeys.length - 1;
      if (offset >= maxScroll - 1) {
        chapter = last;
        fraction = 1;
      } else {
        chapter = 0;
        fraction = 0;
        for (var i = last; i >= 0; i--) {
          final extent = _chapterExtent(i);
          if (extent != null && extent.$1 <= offset + 1) {
            chapter = i;
            fraction = ((offset - extent.$1) / extent.$2).clamp(0.0, 1.0);
            break;
          }
        }
      }
    }
    setState(() {
      _currentChapter = chapter;
      _readingProgress = fraction;
    });
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), _saveProgress);
  }

  void _nextChapter(BookModel book) {
    if (_currentChapter < book.chapters.length - 1) {
      _saveProgress();
      setState(() {
        _currentChapter++;
        _readingProgress = 0;
      });
      if (_isScrollMode) {
        _scrollToChapter(_currentChapter);
      } else {
        _scrollController.jumpTo(0);
      }
    }
  }

  void _previousChapter() {
    if (_currentChapter > 0) {
      _saveProgress();
      setState(() {
        _currentChapter--;
        _readingProgress = 0;
      });
      if (_isScrollMode) {
        _scrollToChapter(_currentChapter);
      } else {
        _scrollController.jumpTo(0);
      }
    }
  }

  void _scrollToChapter(int index) {
    final key = _chapterKeys[index];
    if (key?.currentContext != null) {
      Scrollable.ensureVisible(
        key!.currentContext!,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  KeyEventResult _handleKeyEvent(
      FocusNode node, KeyEvent event, BookModel book) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.pageUp) {
      _previousChapter();
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown) {
      _nextChapter(book);
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final book = ref.watch(bookByIdProvider(widget.bookId));

    // Handle null book (invalid bookId)
    if (book == null) {
      return Scaffold(
        backgroundColor: AuroraColors.deepSpace,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: AuroraColors.textTertiary,
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(
                'Book not found',
                style: TextStyle(
                  color: AuroraColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'The requested book could not be loaded.',
                style: TextStyle(
                  color: AuroraColors.textTertiary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Go Back'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AuroraColors.auroraTeal,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isPdf = book.format == 'pdf';
    final currentTitle = book.chapters[_currentChapter].title;
    final isMobile = ResponsiveHelper.isMobile(context);

    if (isPdf) {
      return _buildPdfReader(book);
    }

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) => _handleKeyEvent(node, event, book),
      child: Scaffold(
        backgroundColor: _theme.bg,
        body: SafeArea(
          child: Stack(
            children: [
              // Reading content area
              GestureDetector(
                onTap: () => setState(() => _showToolbar = !_showToolbar),
                child: Column(
                  children: [
                    // Top progress bar
                    _buildProgressBar(book),

                    // Content
                    Expanded(
                      child: Opacity(
                        opacity: _brightness,
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          padding: EdgeInsets.fromLTRB(
                              24, _showToolbar ? 64 : 16, 24, 100),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: isMobile ? double.infinity : 720,
                              ),
                              child: _isScrollMode
                                  ? _buildContinuousContent(book)
                                  : _buildChapterContent(
                                      book, _currentChapter),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Navigation tap zones (left/right thirds)
              if (!_isScrollMode) ...[
                // Left tap zone - previous page
                Positioned(
                  left: 0,
                  top: 60,
                  bottom: 80,
                  width: MediaQuery.of(context).size.width * 0.3,
                  child: GestureDetector(
                    onTap: _previousChapter,
                    behavior: HitTestBehavior.translucent,
                    child: Container(color: Colors.transparent),
                  ),
                ),
                // Right tap zone - next page
                Positioned(
                  right: 0,
                  top: 60,
                  bottom: 80,
                  width: MediaQuery.of(context).size.width * 0.3,
                  child: GestureDetector(
                    onTap: () => _nextChapter(book),
                    behavior: HitTestBehavior.translucent,
                    child: Container(color: Colors.transparent),
                  ),
                ),
              ],

              // Top app bar
              if (_showToolbar) _buildTopBar(book, currentTitle),

              // Bottom toolbar
              if (_showToolbar) _buildBottomToolbar(book),

              if (_visiting != null && (_selectedText ?? '').isEmpty)
                _buildVisitingBanner(),

              // Settings panel
              if (_showSettings) _buildSettingsPanel(),

              // Highlight toolbar (appears when text is selected)
              if (_selectedText != null && _selectedText!.isNotEmpty)
                _buildHighlightToolbar(book),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChapterContent(BookModel book, int chapterIndex) {
    final title = book.chapters[chapterIndex].title;
    final content = book.chapters[chapterIndex].content;
    final textColor = _theme.fg;
    final paragraphs = content.split('\n\n');

    final plainBuffer = StringBuffer();

    final isStructuralTitle = RegExp(
      r'^(prologue|epilogue|chapter\s|part\s|act\s|book\s|acknowledgements|afterword|foreword|preface|introduction|contents|dear reader)',
      caseSensitive: false,
    ).hasMatch(title);

    if (isStructuralTitle) plainBuffer.write('$title\n');
    final titleLength = plainBuffer.length;

    var first = true;
    for (final para in paragraphs) {
      final trimmed = para.trim();
      if (trimmed.isEmpty) continue;

      if (!first || isStructuralTitle) plainBuffer.write('\n\n');
      plainBuffer.write(trimmed);
      first = false;
    }

    final plainText = plainBuffer.toString();
    final spans = _buildSpans(plainText, titleLength,
        book.highlights.where((h) => h.chapterIndex == chapterIndex));

    return SelectableText.rich(
      TextSpan(
        style: TextStyle(
          color: textColor,
          fontSize: _fontSize,
          height: 1.75,
          fontFamily: RavnoryTokens.fontReading,
        ),
        children: spans,
      ),
      onSelectionChanged: (selection, cause) {
        if (selection.baseOffset != selection.extentOffset) {
          final start = selection.start.clamp(0, plainText.length);
          final end = selection.end.clamp(0, plainText.length);
          setState(() {
            _selectedText = plainText.substring(start, end);
            _selectionStart = start;
            _selectionChapter = chapterIndex;
            _selectionSentence = _sentenceAround(plainText, start, end);
          });
        } else {
          setState(() => _selectedText = null);
        }
      },
    );
  }

  static String _sentenceAround(String text, int start, int end) {
    final stops = RegExp(r'[.!?\n]');
    final from = start == 0 ? -1 : text.lastIndexOf(stops, start - 1);
    final to = text.indexOf(stops, end);
    return text.substring(from + 1, to < 0 ? text.length : to + 1).trim();
  }

  /// The selection as a single dictionary word, or null if it is not one.
  String? get _selectedWord {
    final word = (_selectedText ?? '')
        .trim()
        .replaceAll(RegExp(r'^[^\p{L}]+|[^\p{L}]+$', unicode: true), '');
    return RegExp(r"^\p{L}[\p{L}'’-]*$", unicode: true).hasMatch(word)
        ? word
        : null;
  }

  void _define(BookModel book, String word) {
    final sentence = _selectionSentence;
    final vocabulary = ref.read(vocabularyRepositoryProvider.notifier);
    final lookup =
        ref.read(dictionaryServiceProvider).lookup(word).then((entry) {
      if (entry != null && entry.definitions.isNotEmpty) {
        vocabulary.addWord(
          word: entry.word,
          definition: entry.definitions.first.definition,
          context: sentence,
          bookId: book.id,
          bookTitle: book.title,
        );
      }
      return entry;
    });
    setState(() => _selectedText = null);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AuroraColors.surfaceElevated,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _DefinitionSheet(word: word, lookup: lookup),
    );
  }

  Widget _buildVisitingBanner() {
    return Positioned(
      left: 16,
      right: 16,
      bottom: _showToolbar ? 76 : 12,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: AuroraCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Visiting a highlight. Your place is kept.',
                    style: TextStyle(
                        color: AuroraColors.textSecondary, fontSize: 13),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => _visiting = null);
                    _updateProgress();
                    _saveProgress();
                  },
                  child: const Text('Read from here'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<InlineSpan> _buildSpans(
      String text, int titleLength, Iterable<HighlightModel> highlights) {
    final ranges = <(int, int, Color)>[];
    for (final h in highlights) {
      final quote = h.highlightedText;
      var start = h.startOffset ?? -1;
      // Older highlights have no offset, so fall back to the first match.
      if (start < 0 || !text.startsWith(quote, math.min(start, text.length))) {
        start = text.indexOf(quote);
      }
      if (start < 0 || quote.isEmpty) continue;
      final color = RavnoryTokens.highlights[h.colorName] ??
          RavnoryTokens.highlightOchre;
      ranges.add((start, start + quote.length, color));
    }

    final cuts = <int>{
      0,
      titleLength,
      text.length,
      for (final r in ranges) ...[r.$1, r.$2],
    }.toList()
      ..sort();

    return [
      for (var i = 0; i < cuts.length - 1; i++)
        TextSpan(
          text: text.substring(cuts[i], cuts[i + 1]),
          style: TextStyle(
            color: cuts[i] < titleLength ? AuroraColors.auroraTeal : null,
            fontSize: cuts[i] < titleLength ? _fontSize + 6 : null,
            fontWeight: cuts[i] < titleLength ? FontWeight.w700 : null,
            height: cuts[i] < titleLength ? 1.8 : null,
            backgroundColor: ranges
                .where((r) => r.$1 <= cuts[i] && r.$2 >= cuts[i + 1])
                .lastOrNull
                ?.$3
                .withOpacity(0.35),
          ),
        ),
    ];
  }

  Widget _buildContinuousContent(BookModel book) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < book.chapters.length; i++) ...[
          KeyedSubtree(
            key: _chapterKeys.putIfAbsent(i, () => GlobalKey()),
            child: _buildChapterContent(book, i),
          ),
          if (i < book.chapters.length - 1)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  '* * *',
                  style: TextStyle(
                    color: _theme.fg.withOpacity(0.3),
                    fontSize: 18,
                    letterSpacing: 8,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildPdfReader(BookModel book) {
    final pdfData = _pdfData;

    if (pdfData == null) {
      return Scaffold(
        backgroundColor: AuroraColors.deepSpace,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.picture_as_pdf_rounded,
                  color: AuroraColors.textTertiary, size: 64),
              const SizedBox(height: 16),
              Text(
                'PDF data not available',
                style: TextStyle(
                  color: AuroraColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Try re-importing this PDF file.',
                style: TextStyle(
                  color: AuroraColors.textTertiary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Go Back'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AuroraColors.auroraTeal,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AuroraColors.deepSpace,
      body: SafeArea(
        child: Stack(
          children: [
            GestureDetector(
              onTap: () => setState(() => _showToolbar = !_showToolbar),
              child: Column(
                children: [
                  _buildProgressBar(book),
                  Expanded(
                    child: PdfPages(
                      key: ValueKey(widget.bookId),
                      data: pdfData,
                      initialPage: _currentChapter,
                      onPageChanged: (page, pageCount) {
                        setState(() => _currentChapter = page);
                        _repo.updatePdfPage(widget.bookId, page, pageCount);
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (_showToolbar)
              _buildPdfTopBar(book),
          ],
        ),
      ),
    );
  }

  Widget _buildPdfTopBar(BookModel book) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          color: AuroraColors.cosmos.withOpacity(0.95),
          border: Border(
            bottom: BorderSide(
              color: AuroraColors.border.withOpacity(0.6),
              width: 0.5,
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Row(
          children: [
            IconButton(
              icon: Icon(Icons.arrow_back_rounded,
                  color: AuroraColors.textPrimary, size: 22),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                book.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AuroraColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AuroraColors.auroraTeal.withOpacity(0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'PDF',
                style: TextStyle(
                  color: AuroraColors.auroraTeal,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar(BookModel book) {
    final totalProgress = book.format == 'pdf'
        ? book.progressPercent
        : (_currentChapter + _readingProgress) / book.chapters.length;
    return Container(
      height: 3,
      width: double.infinity,
      color: AuroraColors.surface,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: totalProgress.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            gradient: AuroraColors.accentGradient,
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BookModel book, String currentTitle) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          color: _theme.chrome,
          border: Border(
            bottom: BorderSide(
              color: _theme.fg.withOpacity(0.1),
              width: 0.5,
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Row(
          children: [
            IconButton(
              icon: Icon(Icons.arrow_back_rounded,
                  color: _theme.fg, size: 22),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _theme.fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Chapter ${_currentChapter + 1} of ${book.chapters.length}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _theme.fg.withOpacity(0.5),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.bookmark_border_rounded,
                  color: AuroraColors.auroraTeal, size: 22),
              onPressed: () {
                final content = book.chapters[_currentChapter].content;
                ref.read(bookRepositoryProvider.notifier).addBookmark(
                      widget.bookId,
                      BookmarkModel(
                        id: UniqueKey().toString(),
                        bookId: widget.bookId,
                        title: 'Chapter ${_currentChapter + 1}',
                        chapter: _currentChapter,
                        textSnippet: content.length > 100
                            ? content.substring(0, 100)
                            : content,
                        dateCreated: DateTime.now(),
                      ),
                    );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Bookmark added')),
                );
              },
            ),
            IconButton(
              icon: Icon(Icons.format_list_bulleted_rounded,
                  color: _theme.fg.withOpacity(0.6), size: 22),
              onPressed: () => _showChapterList(book),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomToolbar(BookModel book) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          color: _theme.chrome,
          border: Border(
            top: BorderSide(
              color: _theme.fg.withOpacity(0.1),
              width: 0.5,
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _ToolbarButton(
              icon: Icons.chevron_left_rounded,
              label: 'Prev',
              color: _theme.fg,
              onTap: _currentChapter > 0 ? _previousChapter : null,
            ),
            _ToolbarButton(
              icon: ref.watch(darkModeProvider)
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
              label: ref.watch(darkModeProvider) ? 'Light' : 'Dark',
              color: _theme.fg,
              onTap: () => ref.read(darkModeProvider.notifier).toggle(),
            ),
            _ToolbarButton(
              icon: Icons.tune_rounded,
              label: 'Settings',
              color: _theme.fg,
              onTap: () => setState(() => _showSettings = !_showSettings),
            ),
            _ToolbarButton(
              icon: Icons.chevron_right_rounded,
              label: 'Next',
              color: _theme.fg,
              onTap: _currentChapter < book.chapters.length - 1
                  ? () => _nextChapter(book)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsPanel() {
    return Positioned(
      bottom: 70,
      left: 0,
      right: 0,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AuroraCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Font size
                  Row(
                    children: [
                      Icon(Icons.text_fields_rounded,
                          color: AuroraColors.auroraTeal, size: 20),
                      const SizedBox(width: 12),
                      Text('Font Size',
                          style: TextStyle(color: AuroraColors.textPrimary)),
                      const Spacer(),
                      Text(
                        '${_fontSize.toInt()}',
                        style: TextStyle(
                          color: AuroraColors.auroraTeal,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _fontSize,
                    min: 12,
                    max: 32,
                    divisions: 20,
                    onChanged: (v) => setState(() => _fontSize = v),
                  ),
                  const SizedBox(height: 12),

                  // Brightness
                  Row(
                    children: [
                      Icon(Icons.brightness_6_rounded,
                          color: AuroraColors.auroraTeal, size: 20),
                      const SizedBox(width: 12),
                      Text('Brightness',
                          style: TextStyle(color: AuroraColors.textPrimary)),
                      const Spacer(),
                      Text(
                        '${(_brightness * 100).toInt()}%',
                        style: TextStyle(
                          color: AuroraColors.auroraTeal,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _brightness,
                    min: 0.3,
                    max: 1.0,
                    divisions: 14,
                    onChanged: (v) => setState(() => _brightness = v),
                  ),
                  const SizedBox(height: 12),

                  // Continuous scrolling
                  Row(
                    children: [
                      Icon(Icons.swap_vert_rounded,
                          color: AuroraColors.auroraTeal, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('Continuous Scroll',
                            style: TextStyle(color: AuroraColors.textPrimary)),
                      ),
                      Switch(
                        value: _isScrollMode,
                        onChanged: (v) {
                          setState(() => _isScrollMode = v);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) _restorePosition();
                          });
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHighlightToolbar(BookModel book) {
    return Positioned(
      bottom: 70,
      left: 24,
      right: 24,
      child: AuroraCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Color options
            ..._highlightColors.values.map((color) {
              final isSelected = _highlightColor == color;
              return GestureDetector(
                onTap: () => setState(() => _highlightColor = color),
                child: Container(
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: isSelected
                        ? Border.all(color: AuroraColors.textPrimary, width: 2)
                        : null,
                  ),
                ),
              );
            }),
            const SizedBox(width: 12),
            Container(
              width: 1,
              height: 28,
              color: AuroraColors.border,
            ),
            const SizedBox(width: 8),
            // Highlight action
            IconButton(
              icon: Icon(Icons.highlight_rounded,
                  color: AuroraColors.auroraTeal),
              onPressed: () {
                if (_selectedText != null) {
                  ref.read(bookRepositoryProvider.notifier).addHighlight(
                        widget.bookId,
                        HighlightModel(
                          id: UniqueKey().toString(),
                          bookId: widget.bookId,
                          highlightedText: _selectedText!,
                          colorName: _highlightColors.entries
                              .firstWhere((e) => e.value == _highlightColor)
                              .key,
                          chapterIndex: _selectionChapter,
                          startOffset: _selectionStart,
                          dateCreated: DateTime.now(),
                        ),
                      );
                }
                setState(() => _selectedText = null);
              },
              tooltip: 'Highlight',
            ),
            if (_selectedWord case final word?)
              IconButton(
                icon: Icon(Icons.menu_book_rounded,
                    color: AuroraColors.textSecondary),
                onPressed: () => _define(book, word),
                tooltip: 'Define',
              ),
            // Copy action
            IconButton(
              icon: Icon(Icons.copy_rounded,
                  color: AuroraColors.textSecondary),
              onPressed: () {
                if (_selectedText != null) {
                  Clipboard.setData(ClipboardData(text: _selectedText!));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Copied to clipboard')),
                  );
                }
                setState(() => _selectedText = null);
              },
              tooltip: 'Copy',
            ),
          ],
        ),
      ),
    );
  }

  void _showChapterList(BookModel book) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AuroraColors.surfaceElevated,
      constraints: BoxConstraints(
        maxWidth: ResponsiveHelper.isMobile(context)
            ? double.infinity
            : 500,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AuroraColors.textTertiary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Chapters',
                style: TextStyle(
                  color: AuroraColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              ...List.generate(book.chapters.length, (index) {
                final isActive = index == _currentChapter;
                return ListTile(
                  leading: Icon(
                    isActive
                        ? Icons.play_circle_fill_rounded
                        : Icons.circle_outlined,
                    color: isActive
                        ? AuroraColors.auroraTeal
                        : AuroraColors.textTertiary,
                    size: 20,
                  ),
                  title: Text(
                    book.chapters[index].title,
                    style: TextStyle(
                      color: isActive
                          ? AuroraColors.auroraTeal
                          : AuroraColors.textPrimary,
                      fontWeight:
                          isActive ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  onTap: () {
                    _saveProgress();
                    setState(() {
                      _currentChapter = index;
                      _readingProgress = 0;
                    });
                    if (_isScrollMode) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _scrollToChapter(index);
                      });
                    } else {
                      _scrollController.jumpTo(0);
                    }
                    Navigator.of(context).pop();
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback? onTap;

  _ToolbarButton({
    required this.icon,
    required this.label,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = this.color ?? AuroraColors.textPrimary;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              color: enabled ? color : color.withOpacity(0.3),
              size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: enabled ? color.withOpacity(0.7) : color.withOpacity(0.3),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadingTheme {
  final Color bg;
  final Color fg;
  final Color chrome;

  const _ReadingTheme(this.bg, this.fg, this.chrome);
}

class _DefinitionSheet extends StatelessWidget {
  final String word;
  final Future<DictionaryEntry?> lookup;
  const _DefinitionSheet({required this.word, required this.lookup});

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AuroraColors.textSecondary, fontSize: 14);
    return FutureBuilder<DictionaryEntry?>(
      future: lookup,
      builder: (context, snapshot) {
        final entry = snapshot.data;
        final waiting = snapshot.connectionState != ConnectionState.done;
        final found = entry != null && entry.definitions.isNotEmpty;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  found ? entry.word : word,
                  style: TextStyle(
                    fontFamily: RavnoryTokens.fontDisplay,
                    color: AuroraColors.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (found && entry.phonetic != null)
                  Text(entry.phonetic!, style: muted),
                const SizedBox(height: 12),
                if (waiting)
                  const LinearProgressIndicator()
                else if (!found)
                  Text('No definition found. Check your connection and try again.',
                      style: muted)
                else ...[
                  for (final d in entry.definitions.take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        '${d.partOfSpeech} · ${d.definition}',
                        style: TextStyle(
                            color: AuroraColors.textPrimary,
                            fontSize: 16,
                            height: 1.4),
                      ),
                    ),
                  Text('Saved to Memory › Vocabulary', style: muted),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

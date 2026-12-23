import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/book_repository.dart';
import '../../core/theme/aurora_theme.dart';
import '../../services/free_books/free_books_service.dart';
import '../../services/logging/error_logger.dart';
import '../../services/parser/book_parser_service.dart';

final freeBooksServiceProvider =
    Provider<FreeBooksService>((ref) => FreeBooksService());

/// Loaded once, when first needed.
final freeCatalogueProvider = FutureProvider<FreeBookCatalogue>(
    (ref) => ref.watch(freeBooksServiceProvider).catalogue());

/// Search the free catalogue and add one book at a time to the library.
class FreeBooksScreen extends ConsumerStatefulWidget {
  const FreeBooksScreen({super.key});

  @override
  ConsumerState<FreeBooksScreen> createState() => _FreeBooksScreenState();
}

class _FreeBooksScreenState extends ConsumerState<FreeBooksScreen> {
  String _query = '';
  Timer? _pause;
  final _adding = <int>{};

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  Future<void> _add(FreeBook book) async {
    setState(() => _adding.add(book.number));
    final messenger = ScaffoldMessenger.of(context);
    // Held so the book is still added if the reader leaves this screen.
    final service = ref.read(freeBooksServiceProvider);
    final parser = ref.read(bookParserServiceProvider);
    final library = ref.read(bookRepositoryProvider.notifier);
    try {
      final bytes = await service.download(book);
      final parsed =
          await parser.parseBookFromBytes(bytes, '${book.libraryId}.epub');
      if (library.getBook(book.libraryId) == null) {
        library.addParsedBook(parsed, id: book.libraryId);
      }
      messenger.showSnackBar(
          SnackBar(content: Text('Added "${book.title}" to your library.')));
    } catch (e, stack) {
      ErrorLogger.instance.capture(e, stackTrace: stack, source: 'FreeBooks');
      messenger.showSnackBar(SnackBar(
          content: Text('"${book.title}" could not be downloaded. Try again.')));
    } finally {
      if (mounted) setState(() => _adding.remove(book.number));
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = ref.watch(freeCatalogueProvider);
    return Scaffold(
      backgroundColor: AuroraColors.deepSpace,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Free books'),
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/library'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: catalogue.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => _message(
                'The list of books could not be loaded.',
                action: TextButton(
                  onPressed: () => ref.invalidate(freeCatalogueProvider),
                  child: const Text('Try again'),
                ),
              ),
              data: _search,
            ),
          ),
        ),
      ),
    );
  }

  Widget _message(String text, {Widget? action}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AuroraColors.textSecondary)),
              if (action != null) action,
            ],
          ),
        ),
      );

  Widget _search(FreeBookCatalogue catalogue) {
    final results = catalogue.search(_query);
    final canDownload = ref.watch(freeBooksServiceProvider).canDownload;
    final owned = {for (final b in ref.watch(bookRepositoryProvider)) b.id};

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            autofocus: true,
            style: TextStyle(color: AuroraColors.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Title or author',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (value) {
              _pause?.cancel();
              _pause = Timer(const Duration(milliseconds: 250),
                  () => setState(() => _query = value));
            },
          ),
        ),
        if (!canDownload)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Sign in to add books.',
                style: TextStyle(color: AuroraColors.auroraWarm)),
          ),
        Expanded(
          child: results.isEmpty
              ? _message(_query.trim().length < 2
                  ? '${catalogue.books.length} books that are free to read, '
                      'from Project Gutenberg. Search to find one.'
                  : 'Nothing found. Newer books are still in copyright, so '
                      'they are not here.')
              : ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final book = results[index];
                    return ListTile(
                      title: Text(book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AuroraColors.textPrimary)),
                      subtitle: Text(
                        book.language == 'en'
                            ? book.author
                            : '${book.author} · ${book.language.toUpperCase()}',
                        style: TextStyle(color: AuroraColors.textSecondary),
                      ),
                      trailing: owned.contains(book.libraryId)
                          ? TextButton(
                              onPressed: () =>
                                  context.push('/reader/${book.libraryId}'),
                              child: const Text('Read'),
                            )
                          : _adding.contains(book.number)
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : IconButton(
                                  tooltip: 'Add to library',
                                  icon: const Icon(Icons.add_rounded),
                                  onPressed:
                                      canDownload ? () => _add(book) : null,
                                ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

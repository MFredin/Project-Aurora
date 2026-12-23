import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/book_repository.dart';
import '../../core/data/models.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/aurora_theme.dart';
import '../../core/theme/aurora_widgets.dart';
import '../../services/ai/vocabulary_service.dart';

class KnowledgeScreen extends ConsumerStatefulWidget {
  const KnowledgeScreen({super.key});

  @override
  ConsumerState<KnowledgeScreen> createState() => _KnowledgeScreenState();
}

class _KnowledgeScreenState extends ConsumerState<KnowledgeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(bookRepositoryProvider);
    final vocabulary = ref.watch(vocabularyRepositoryProvider);

    // Collect all highlights across books, newest first
    final allHighlights = <({BookModel book, HighlightModel highlight})>[];
    for (final book in books) {
      for (final h in book.highlights) {
        allHighlights.add((book: book, highlight: h));
      }
    }
    allHighlights.sort(
        (a, b) => b.highlight.dateCreated.compareTo(a.highlight.dateCreated));

    if (books.isEmpty) {
      return AuroraBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _buildEmptyState()),
        ),
      );
    }

    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxWidth: ResponsiveHelper.contentMaxWidth(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Text(
                      'Memory',
                      style: TextStyle(fontFamily: RavnoryTokens.fontDisplay, 
                        color: AuroraColors.textPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (allHighlights.isNotEmpty)
                    _buildDailyReviewCard(allHighlights.length),
                  TabBar(
                    controller: _tabController,
                    indicatorColor: AuroraColors.auroraTeal,
                    labelColor: AuroraColors.auroraTeal,
                    unselectedLabelColor: AuroraColors.textTertiary,
                    indicatorSize: TabBarIndicatorSize.label,
                    tabs: const [
                      Tab(text: 'Highlights'),
                      Tab(text: 'Vocabulary'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildHighlightsTab(allHighlights),
                        _buildVocabularyTab(vocabulary),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AuroraColors.auroraTeal.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.hub_outlined,
                  color: AuroraColors.auroraTeal, size: 40),
            ),
            const SizedBox(height: 24),
            Text(
              'Nothing to remember yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AuroraColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Highlight a passage or look up a word while you read, and it returns to you here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AuroraColors.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 32),
            AuroraButton(
              label: 'Import Books',
              icon: Icons.add_rounded,
              onPressed: () => context.go('/library'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyReviewCard(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: AuroraCard(
        onTap: () => context.push('/daily-review'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Daily Review',
                    style: TextStyle(
                      fontFamily: RavnoryTokens.fontDisplay,
                      color: AuroraColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    count == 1
                        ? 'Revisit your highlight'
                        : 'Revisit your $count highlights',
                    style: TextStyle(
                        color: AuroraColors.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: AuroraColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildVocabularyTab(List<VocabularyWord> words) {
    if (words.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.spellcheck_rounded,
                  color: AuroraColors.auroraTeal, size: 48),
              const SizedBox(height: 16),
              Text(
                'No vocabulary yet',
                style: TextStyle(
                  color: AuroraColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select a word while reading and tap Define. It is saved here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AuroraColors.textSecondary,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: words.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Align(
            alignment: Alignment.centerLeft,
            child: AuroraButton(
              label: 'Practise words',
              compact: true,
              onPressed: () => context.push('/vocabulary'),
            ),
          );
        }
        final word = words[index - 1];
        return AuroraCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    word.word,
                    style: TextStyle(
                      color: AuroraColors.auroraTeal,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      word.bookTitle,
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AuroraColors.textTertiary, fontSize: 13),
                    ),
                  ),
                  if (word.mastered) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.check_circle_rounded,
                        color: AuroraColors.auroraGreen, size: 16),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                word.definition,
                style: TextStyle(
                  color: AuroraColors.textSecondary,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              if (word.context != null && word.context!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '"${word.context}"',
                  style: TextStyle(
                    color: AuroraColors.textTertiary,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    height: 1.3,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildHighlightsTab(
      List<({BookModel book, HighlightModel highlight})> highlights) {
    if (highlights.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.highlight_rounded,
                  color: AuroraColors.manuscriptGold, size: 48),
              const SizedBox(height: 16),
              Text(
                'No highlights yet',
                style: TextStyle(
                  color: AuroraColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Passages you highlight while reading will appear here — a living anthology of your best finds.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AuroraColors.textSecondary,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final query = _query.trim().toLowerCase();
    final shown = [
      for (final e in highlights)
        if (query.isEmpty ||
            '${e.highlight.highlightedText}\n${e.highlight.note}\n${e.book.title}'
                .toLowerCase()
                .contains(query))
          e,
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: shown.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            children: [
              TextFormField(
                initialValue: _query,
                onChanged: (v) => setState(() => _query = v),
                style: TextStyle(color: AuroraColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Search highlights...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text('No highlights match.',
                      style: TextStyle(color: AuroraColors.textSecondary)),
                ),
            ],
          );
        }
        final entry = shown[index - 1];
        final h = entry.highlight;
        final color = RavnoryTokens.highlights[h.colorName] ??
            RavnoryTokens.highlightOchre;
        return AuroraCard(
          onTap: () => context.push(entry.book.chapters.isEmpty
              ? '/book/${entry.book.id}'
              : Uri(
                  path: '/reader/${entry.book.id}',
                  queryParameters: {'highlight': h.id}).toString()),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.only(left: 12),
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: color, width: 3)),
                ),
                child: Text(
                  '“${h.highlightedText}”',
                  style: TextStyle(
                    fontFamily: RavnoryTokens.fontReading,
                    color: AuroraColors.textPrimary,
                    fontSize: 17,
                    height: 1.5,
                  ),
                ),
              ),
              if (h.note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 15),
                  child: Text(
                    h.note,
                    style: TextStyle(
                      color: AuroraColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.menu_book_rounded,
                      color: AuroraColors.textTertiary, size: 14),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      entry.book.title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AuroraColors.textTertiary, fontSize: 12),
                    ),
                  ),
                  Text(
                    _formatDate(h.dateCreated),
                    style: TextStyle(
                        color: AuroraColors.textTertiary, fontSize: 13),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7) return '$diff days ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}

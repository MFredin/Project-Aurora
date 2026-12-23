import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/aurora_theme.dart';
import '../../core/theme/aurora_widgets.dart';

/// Three manuscript pages: the World Tree, then Huginn (thought) and
/// Muninn (memory). Uses the reader's theme, so it leads straight into the app.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = [
    (art: 'world-tree', title: 'Ravnory', text: 'Thought travels. Memory returns.'),
    (art: 'huginn', title: 'Thought goes out', text: 'Open a book and Huginn flies with you.'),
    (art: 'muninn', title: 'Memory returns', text: 'The lines you mark, Muninn brings home.'),
  ];

  final _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == _pages.length - 1;

  void _finish() {
    Hive.box('aurora_reader').put(AppConstants.onboardingSeenKey, true);
    context.go('/library');
  }

  void _next() {
    if (_isLast) return _finish();
    _controller.nextPage(
        duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = AuroraColors.isDark ? 'dark' : 'light';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextButton(
                      onPressed: _finish,
                      child: Text('Skip',
                          style: TextStyle(color: AuroraColors.textSecondary)),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, i) => _buildPage(_pages[i], mode),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _pages.length; i++)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _page
                              ? AuroraColors.auroraTeal
                              : AuroraColors.border,
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                  child: AuroraButton(
                    label: _isLast
                        ? 'Open your library'
                        : _page == 0
                            ? 'Begin'
                            : 'Next',
                    onPressed: _next,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPage(({String art, String title, String text}) page, String mode) {
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/brand/${page.art}-$mode.png',
                height: (box.maxHeight * 0.62).clamp(160.0, 340.0),
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: page.title[0],
                        style: TextStyle(color: AuroraColors.auroraTeal)),
                    TextSpan(text: page.title.substring(1)),
                  ]),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: RavnoryTokens.fontDisplay,
                    fontWeight: FontWeight.w600,
                    fontSize: 30,
                    color: AuroraColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  page.text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 17, color: AuroraColors.textSecondary),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

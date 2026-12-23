import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/data/library_store.dart';
import 'providers/auth_provider.dart';
import 'providers/sync_provider.dart';
import 'core/theme/aurora_theme.dart';
import 'core/router/app_router.dart';
import 'providers/service_providers.dart';

class AuroraReaderApp extends ConsumerWidget {
  const AuroraReaderApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final isDark = ref.watch(darkModeProvider);
    final uid = ref.watch(currentUserProvider)?.uid;
    // Watched even when signed out, so that signing out stops the sync.
    final libraryUid = ref.watch(syncProvider.select((sync) => sync.uid));
    final opening = uid != null && libraryUid != uid;

    AuroraColors.use(dark: isDark);
    // Screens read AuroraColors directly, so a theme change has to rebuild them.
    // Marking them dirty keeps their state (scroll position, open book).
    ref.listen(darkModeProvider, (_, __) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        void rebuild(Element e) {
          e.markNeedsBuild();
          e.visitChildren(rebuild);
        }

        WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
      });
    });

    return MaterialApp.router(
      title: 'Ravnory',
      debugShowCheckedModeBanner: false,
      themeAnimationDuration: Duration.zero,
      theme: AuroraTheme.lightTheme,
      darkTheme: AuroraTheme.darkTheme,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: router,
      builder: (context, child) => ValueListenableBuilder<String?>(
        valueListenable: storageProblem,
        child: child,
        builder: (context, problem, child) => Stack(
          children: [
            child!,
            if (opening)
              Positioned.fill(
                child: ColoredBox(
                  color: AuroraColors.deepSpace,
                  child: const Center(child: CircularProgressIndicator()),
                ),
              ),
            if (problem != null)
              Positioned(
                left: 12,
                right: 12,
                top: MediaQuery.paddingOf(context).top + 12,
                child: Card(
                  color: AuroraColors.surfaceElevated,
                  child: ListTile(
                    title: Text(problem),
                    trailing: TextButton(
                      onPressed: () => storageProblem.value = null,
                      child: const Text('OK'),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

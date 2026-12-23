import 'package:flutter/material.dart';

import '../core/theme/aurora_theme.dart';

/// Shown in a tab that another tab has taken over from.
class OpenElsewhereApp extends StatelessWidget {
  final VoidCallback onUseHere;
  const OpenElsewhereApp({super.key, required this.onUseHere});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Ravnory',
        debugShowCheckedModeBanner: false,
        theme: AuroraTheme.lightTheme,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Ravnory is open in another tab',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Only one tab can use your library at a time, so that '
                    'nothing is overwritten.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                      onPressed: onUseHere, child: const Text('Use it here')),
                ],
              ),
            ),
          ),
        ),
      );
}

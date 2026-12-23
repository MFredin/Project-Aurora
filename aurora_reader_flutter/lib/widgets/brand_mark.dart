import 'package:flutter/material.dart';
import '../core/theme/aurora_theme.dart';

/// Huginn and Muninn over an open book. Artwork comes from brand/.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/brand/pair-${AuroraColors.isDark ? 'dark' : 'light'}.png',
        width: size,
        height: size,
        semanticLabel: 'Ravnory',
      );
}

/// The wordmark, set in the display face.
class BrandName extends StatelessWidget {
  final double size;
  const BrandName({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) => Text(
        'Ravnory',
        style: TextStyle(
          fontFamily: RavnoryTokens.fontDisplay,
          fontWeight: FontWeight.w600,
          fontSize: size,
          color: AuroraColors.textPrimary,
        ),
      );
}

import 'package:flutter/material.dart';
import 'ravnory_tokens.dart';

export 'ravnory_tokens.dart';

/// The active Ravnory colours. Values come from brand/tokens/tokens.json.
///
/// The names predate the rebrand and are kept so screens need not change:
/// `auroraTeal` is the accent, `auroraWarm` is danger, and so on. These are
/// getters because they follow the light or dark theme, so they cannot be used
/// in `const` expressions. See [use].
class AuroraColors {
  AuroraColors._();

  static RavnoryPalette _p = RavnoryPalette.light;
  static bool get isDark => identical(_p, RavnoryPalette.dark);

  /// Switches the palette. The app rebuilds its widgets after calling this.
  static void use({required bool dark}) =>
      _p = dark ? RavnoryPalette.dark : RavnoryPalette.light;

  static Color get deepSpace => _p.background;
  static Color get cosmos => _p.background;
  static Color get surface => _p.surface;
  static Color get surfaceElevated => Color.lerp(_p.surface, _p.border, 0.35)!;
  static Color get border => _p.border;

  static Color get auroraTeal => _p.accent;
  static Color get onAccent => _p.onAccent;
  static Color get auroraGreen => _p.success;
  static Color get auroraBlue => _p.success;
  static Color get auroraPurple => _p.textMuted;
  static Color get auroraPink => _p.accent;
  static Color get auroraWarm => _p.danger;
  static Color get manuscriptGold => _p.gold;
  static Color get ornament => _p.ornament;

  static Color get textPrimary => _p.text;
  static Color get textSecondary => _p.textMuted;
  // One muted tone only: a fainter third tone failed contrast.
  static Color get textTertiary => _p.textMuted;

  static Color get tabActive => _p.accent;
  static Color get tabInactive => _p.textMuted;

  // The brand is flat. These remain for widgets that ask for a gradient.
  static LinearGradient _flat(Color c) => LinearGradient(colors: [c, c]);
  static LinearGradient get auroraGradient => _flat(_p.accent);
  static LinearGradient get accentGradient => _flat(_p.accent);
  static LinearGradient get secondaryGradient => _flat(_p.success);
  static LinearGradient get warmGradient => _flat(_p.danger);

  /// Cover colours for books without artwork. All take light lettering.
  static const coverPalettes = <Color>[
    Color(0xFF9E3B22), // rubric
    Color(0xFF2C3A45), // iron-gall blue
    Color(0xFF4C5238), // moss
    Color(0xFF5A3D4E), // plum
    Color(0xFF6E5526), // ochre
    Color(0xFF3A2E24), // leather
  ];

  static LinearGradient coverGradient(String title) =>
      _flat(coverPalettes[title.hashCode.abs() % coverPalettes.length]);
}

class AuroraTheme {
  AuroraTheme._();

  static ThemeData get lightTheme => _build(Brightness.light, RavnoryPalette.light);
  static ThemeData get darkTheme => _build(Brightness.dark, RavnoryPalette.dark);

  static ThemeData _build(Brightness brightness, RavnoryPalette p) {
    final card = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(RavnoryTokens.radiusCard),
      side: BorderSide(color: p.border),
    );
    final base = ThemeData(brightness: brightness, fontFamily: RavnoryTokens.fontInterface);
    TextStyle ink(Color c) => TextStyle(color: c, fontFamily: RavnoryTokens.fontInterface);
    TextStyle head() => TextStyle(
        color: p.text, fontFamily: RavnoryTokens.fontDisplay, fontWeight: FontWeight.w600);

    return base.copyWith(
      scaffoldBackgroundColor: p.background,
      colorScheme: (brightness == Brightness.dark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
        primary: p.accent,
        onPrimary: p.onAccent,
        secondary: p.success,
        onSecondary: p.onAccent,
        surface: p.surface,
        onSurface: p.text,
        onSurfaceVariant: p.textMuted,
        error: p.danger,
        outline: p.border,
        outlineVariant: p.border,
        surfaceTint: Colors.transparent,
        surfaceContainerLowest: p.surface,
        surfaceContainerLow: p.surface,
        surfaceContainer: p.surface,
        surfaceContainerHigh: p.surface,
        surfaceContainerHighest: p.surface,
      ),
      textTheme: base.textTheme.copyWith(
        headlineLarge: head(),
        headlineMedium: head(),
        headlineSmall: head(),
        titleLarge: head(),
        titleMedium: ink(p.text),
        titleSmall: ink(p.textMuted),
        bodyLarge: ink(p.text),
        bodyMedium: ink(p.text),
        bodySmall: ink(p.textMuted),
        labelLarge: ink(p.text).copyWith(fontWeight: FontWeight.w700),
        labelMedium: ink(p.textMuted),
        labelSmall: ink(p.textMuted),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: head().copyWith(fontSize: 20),
      ),
      cardTheme: CardThemeData(color: p.surface, shape: card, elevation: 0),
      listTileTheme: ListTileThemeData(textColor: p.text, iconColor: p.accent),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.accent,
        thumbColor: p.accent,
        inactiveTrackColor: p.border,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.onAccent : p.textMuted),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.accent : p.surface),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        hintStyle: ink(p.textMuted),
      ),
      dividerTheme: DividerThemeData(color: p.border),
      dialogTheme: DialogThemeData(backgroundColor: p.surface, shape: card),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.text,
        contentTextStyle: ink(p.background),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

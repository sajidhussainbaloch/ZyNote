import 'package:flutter/material.dart';

/// "Fieldnotes" visual identity tokens.
///
/// Palette + typography reference: docs/REDESIGN_PLAN.md.
abstract final class AppFonts {
  static const String display = 'SpaceGrotesk';
  static const String body = 'Inter';
  static const String mono = 'JetBrainsMono';
}

@immutable
class FieldnotesColors extends ThemeExtension<FieldnotesColors> {
  final Color background;
  final Color surface;
  final Color border;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentSecondary;
  final Color danger;

  const FieldnotesColors({
    required this.background,
    required this.surface,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSecondary,
    required this.danger,
  });

  /// Light "cool paper" palette.
  static const light = FieldnotesColors(
    background: Color(0xFFF4F5F1),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFDDE0D8),
    text: Color(0xFF232B33),
    muted: Color(0xFF6B7280),
    accent: Color(0xFFE8734A),
    accentSecondary: Color(0xFF4F8A82),
    danger: Color(0xFFC7503B),
  );

  /// Dark "deep navy-charcoal" palette.
  static const dark = FieldnotesColors(
    background: Color(0xFF121826),
    surface: Color(0xFF1C2434),
    border: Color(0xFF2D3A4E),
    text: Color(0xFFF1EEE7),
    muted: Color(0xFF9AA5B5),
    accent: Color(0xFFFF8A5C),
    accentSecondary: Color(0xFF6DB5AA),
    danger: Color(0xFFF0806E),
  );

  /// Small curated palette for folder tabs. Shared across modes.
  static const folderPalette = <Color>[
    Color(0xFF4F8A82), // dusty teal
    Color(0xFFE8734A), // coral ember
    Color(0xFFB78B4A), // ochre
    Color(0xFF7A6FA0), // mauve
    Color(0xFF5B8A72), // sage
    Color(0xFFB45F7E), // berry
  ];

  static FieldnotesColors of(BuildContext context) =>
      Theme.of(context).extension<FieldnotesColors>()!;

  @override
  FieldnotesColors copyWith({
    Color? background,
    Color? surface,
    Color? border,
    Color? text,
    Color? muted,
    Color? accent,
    Color? accentSecondary,
    Color? danger,
  }) {
    return FieldnotesColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      border: border ?? this.border,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      danger: danger ?? this.danger,
    );
  }

  @override
  FieldnotesColors lerp(FieldnotesColors? other, double t) {
    if (other == null) return this;
    return FieldnotesColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

class AppTheme {
  static ThemeData get light =>
      _build(FieldnotesColors.light, Brightness.light);

  static ThemeData get dark => _build(FieldnotesColors.dark, Brightness.dark);

  static ThemeData _build(FieldnotesColors c, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: Colors.white,
      primaryContainer: c.accent.withValues(alpha: 0.18),
      onPrimaryContainer: c.text,
      secondary: c.accentSecondary,
      onSecondary: Colors.white,
      secondaryContainer: c.accentSecondary.withValues(alpha: 0.18),
      onSecondaryContainer: c.text,
      tertiary: c.accent,
      onTertiary: Colors.white,
      error: c.danger,
      onError: Colors.white,
      errorContainer: c.danger.withValues(alpha: 0.15),
      onErrorContainer: c.text,
      surface: c.surface,
      onSurface: c.text,
      surfaceContainerHighest: c.surface,
      outline: c.border,
      outlineVariant: c.border,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      fontFamily: AppFonts.body,
      extensions: [c],
    );

    final display = AppFonts.display;

    final textTheme = base.textTheme.copyWith(
      displayLarge: base.textTheme.displayLarge?.copyWith(
        fontFamily: display,
        fontWeight: FontWeight.w700,
        color: c.text,
      ),
      displayMedium: base.textTheme.displayMedium?.copyWith(
        fontFamily: display,
        fontWeight: FontWeight.w700,
        color: c.text,
      ),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontFamily: display,
        fontWeight: FontWeight.w600,
        color: c.text,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontFamily: display,
        fontWeight: FontWeight.w600,
        color: c.text,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontFamily: display,
        fontWeight: FontWeight.w600,
        color: c.text,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: c.text,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(color: c.text, height: 1.5),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        color: c.text,
        height: 1.4,
      ),
      bodySmall: base.textTheme.bodySmall?.copyWith(
        color: c.muted,
        height: 1.4,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: c.text,
      ),
      labelSmall: base.textTheme.labelSmall?.copyWith(
        fontFamily: AppFonts.mono,
        fontSize: 11,
        letterSpacing: 0.4,
        color: c.muted,
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontFamily: display,
          fontWeight: FontWeight.w600,
          color: c.text,
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.border),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        hintStyle: TextStyle(color: c.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: c.text),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.accent,
        foregroundColor: Colors.white,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.text,
        contentTextStyle: TextStyle(color: c.background),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      listTileTheme: ListTileThemeData(
        textColor: c.text,
        iconColor: c.muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: c.surface,
        shape: const RoundedRectangleBorder(),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.background,
        indicatorColor: c.accent.withValues(alpha: 0.18),
      ),
    );
  }
}

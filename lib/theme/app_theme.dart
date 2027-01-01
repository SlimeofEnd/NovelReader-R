import 'package:flutter/material.dart';

import '../models/settings.dart';

class ReaderThemePalette {
  const ReaderThemePalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.text,
    required this.mutedText,
    required this.border,
    required this.accent,
    required this.isDark,
    this.isEink = false,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color text;
  final Color mutedText;
  final Color border;
  final Color accent;
  final bool isDark;
  final bool isEink;

  static ReaderThemePalette resolve(
    ReaderSettings settings, {
    Brightness systemBrightness = Brightness.dark,
  }) {
    final accent = Color(settings.accentColorValue);
    if (settings.einkHighContrast) {
      return const ReaderThemePalette(
        background: Color(0xFFFFFFFF),
        surface: Color(0xFFFFFFFF),
        surfaceElevated: Color(0xFFEEEEEE),
        text: Color(0xFF000000),
        mutedText: Color(0xFF333333),
        border: Color(0xFF000000),
        accent: Color(0xFF000000),
        isDark: false,
        isEink: true,
      );
    }

    final preset = settings.themePreset == ReaderThemePreset.system
        ? (systemBrightness == Brightness.dark
            ? ReaderThemePreset.dark
            : ReaderThemePreset.light)
        : settings.themePreset;

    if (settings.amoledBlack &&
        (preset == ReaderThemePreset.dark ||
            preset == ReaderThemePreset.amoled)) {
      return ReaderThemePalette(
        background: const Color(0xFF000000),
        surface: const Color(0xFF0B0B0B),
        surfaceElevated: const Color(0xFF161616),
        text: const Color(0xFFECEAE6),
        mutedText: const Color(0xFF9A958E),
        border: const Color(0xFF262626),
        accent: accent,
        isDark: true,
      );
    }

    switch (preset) {
      case ReaderThemePreset.light:
        return ReaderThemePalette(
          background: const Color(0xFFFAF9F6),
          surface: const Color(0xFFFFFFFF),
          surfaceElevated: const Color(0xFFF2EFE9),
          text: const Color(0xFF1F1D1A),
          mutedText: const Color(0xFF6A645C),
          border: const Color(0xFFE5DFD5),
          accent: accent,
          isDark: false,
        );
      case ReaderThemePreset.sage:
        return ReaderThemePalette(
          background: const Color(0xFFE6ECE2),
          surface: const Color(0xFFEDF2E9),
          surfaceElevated: const Color(0xFFDCE5D6),
          text: const Color(0xFF202B22),
          mutedText: const Color(0xFF566659),
          border: const Color(0xFFC9D5C2),
          accent: accent,
          isDark: false,
        );
      case ReaderThemePreset.sepia:
        return const ReaderThemePalette(
          background: Color(0xFFF3EBD8),
          surface: Color(0xFFF9F5EC),
          surfaceElevated: Color(0xFFEBE4D4),
          text: Color(0xFF2F2418),
          mutedText: Color(0xFF6F5D4A),
          border: Color(0xFFDDD2BC),
          accent: Color(0xFF8C5626),
          isDark: false,
        );
      case ReaderThemePreset.voidDark:
        return ReaderThemePalette(
          background: const Color(0xFF23252A),
          surface: const Color(0xFF2B2E34),
          surfaceElevated: const Color(0xFF343840),
          text: const Color(0xFFEAE8E3),
          mutedText: const Color(0xFFA0A4AD),
          border: const Color(0xFF3D414A),
          accent: accent,
          isDark: true,
        );
      case ReaderThemePreset.amoled:
        return ReaderThemePalette(
          background: const Color(0xFF000000),
          surface: const Color(0xFF0B0B0B),
          surfaceElevated: const Color(0xFF161616),
          text: const Color(0xFFECEAE6),
          mutedText: const Color(0xFF9A958E),
          border: const Color(0xFF262626),
          accent: accent,
          isDark: true,
        );
      case ReaderThemePreset.eink:
        return const ReaderThemePalette(
          background: Color(0xFFFFFFFF),
          surface: Color(0xFFFFFFFF),
          surfaceElevated: Color(0xFFEEEEEE),
          text: Color(0xFF000000),
          mutedText: Color(0xFF333333),
          border: Color(0xFF000000),
          accent: Color(0xFF000000),
          isDark: false,
          isEink: true,
        );
      case ReaderThemePreset.custom:
        final bg = Color(settings.customBackground);
        final fg = Color(settings.customText);
        final dark = bg.computeLuminance() < 0.4;
        return ReaderThemePalette(
          background: bg,
          surface: Color.lerp(bg, dark ? Colors.white : Colors.black, 0.05)!,
          surfaceElevated:
              Color.lerp(bg, dark ? Colors.white : Colors.black, 0.11)!,
          text: fg,
          mutedText: Color.lerp(fg, bg, 0.35)!,
          border: Color.lerp(bg, fg, 0.16)!,
          accent: accent,
          isDark: dark,
        );
      case ReaderThemePreset.dark:
      case ReaderThemePreset.system:
        return ReaderThemePalette(
          background: const Color(0xFF121211),
          surface: const Color(0xFF1A1917),
          surfaceElevated: const Color(0xFF24221F),
          text: const Color(0xFFEBE7E0),
          mutedText: const Color(0xFF9E978D),
          border: const Color(0xFF2E2B27),
          accent: accent,
          isDark: true,
        );
    }
  }

  ThemeData toThemeData() {
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary:
          accent.computeLuminance() > 0.35 ? const Color(0xFF1A1510) : Colors.white,
      secondary: accent,
      onSecondary:
          accent.computeLuminance() > 0.35 ? const Color(0xFF1A1510) : Colors.white,
      secondaryContainer: accent.withValues(alpha: isDark ? 0.28 : 0.22),
      onSecondaryContainer: text,
      error: isEink ? Colors.black : const Color(0xFFCF6679),
      onError: Colors.white,
      surface: surface,
      onSurface: text,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      canvasColor: surface,
      dividerColor: border,
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border, width: isEink ? 1.5 : 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: accent.withValues(alpha: isDark ? 0.28 : 0.24),
        checkmarkColor: text,
        side: BorderSide(color: border),
        labelStyle: TextStyle(color: text, fontSize: 13),
        secondaryLabelStyle: TextStyle(
          color: text,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accent,
        inactiveTrackColor: isDark
            ? Colors.white.withValues(alpha: 0.22)
            : Colors.black.withValues(alpha: 0.16),
        thumbColor: accent,
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: isDark
            ? Colors.white.withValues(alpha: 0.35)
            : Colors.black.withValues(alpha: 0.28),
      ),
    );
  }
}

class AccentSwatches {
  const AccentSwatches._();

  static const List<({String label, int value})> options = [
    (label: 'Gold', value: 0xFFD4A36A),
    (label: 'Terracotta', value: 0xFFC97B63),
    (label: 'Rose', value: 0xFFC97B9A),
    (label: 'Lavender', value: 0xFF9C89C9),
    (label: 'Sky', value: 0xFF6B9EC9),
    (label: 'Teal', value: 0xFF5FA8A5),
    (label: 'Sage', value: 0xFF83A86B),
  ];
}

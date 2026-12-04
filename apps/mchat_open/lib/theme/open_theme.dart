import 'package:flutter/material.dart';

/// Editorial Slate + Indigo palette for MChat Open.
class OpenPalette {
  const OpenPalette({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.card,
    required this.field,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.border,
    required this.userBubble,
  });

  final bool isDark;
  final Color bg;
  final Color surface;
  final Color card;
  final Color field;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Color border;
  final Color userBubble;
}

class OpenTheme {
  OpenTheme._();

  static const OpenPalette lightPalette = OpenPalette(
    isDark: false,
    bg: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    field: Color(0xFFF1F5F9),
    text: Color(0xFF0F172A),
    muted: Color(0xFF64748B),
    accent: Color(0xFF4F46E5),
    accentSoft: Color(0xFFEEF2FF),
    border: Color(0xFFE2E8F0),
    userBubble: Color(0xFFEEF2FF),
  );

  static const OpenPalette darkPalette = OpenPalette(
    isDark: true,
    bg: Color(0xFF0F172A),
    surface: Color(0xFF1E293B),
    card: Color(0xFF1E293B),
    field: Color(0xFF0B1120),
    text: Color(0xFFF8FAFC),
    muted: Color(0xFF94A3B8),
    accent: Color(0xFF6366F1),
    accentSoft: Color(0x2E6366F1),
    border: Color(0xFF334155),
    userBubble: Color(0xFF1E293B),
  );

  static OpenPalette palette(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkPalette
      : lightPalette;

  static ThemeData light() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: lightPalette.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: lightPalette.accent,
      brightness: Brightness.light,
    ),
  );

  static ThemeData dark() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: darkPalette.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: darkPalette.accent,
      brightness: Brightness.dark,
    ),
  );
}

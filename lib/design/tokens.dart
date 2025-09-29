import 'package:flutter/material.dart';

/// TODO: Я подменю эти значения на точные из веб-версии (palette Tailwind/SCSS).
/// Сейчас стоят аккуратные заглушки.
class AppTokens {
  // Цвета бренда (placeholder)
  static const Color primary = Color(0xFF6C5CE7); // фиолетовый (пример)
  static const Color primaryDark = Color(0xFF5848D6);
  static const Color secondary = Color(0xFF00D1B2); // акцент (пример)
  static const Color bg = Color(0xFFF7F8FA);
  static const Color text = Color(0xFF0F172A); // slate-900
  static const Color textMuted = Color(0xFF64748B); // slate-500
  static const Color surface = Colors.white;

  // Радиусы/тени/отступы по веб-гайду
  static const BorderRadius radiusLg = BorderRadius.all(Radius.circular(16));
  static const BorderRadius radiusXl = BorderRadius.all(Radius.circular(20));
  static const double padding = 16.0;

  // Тени карточек (мягкая)
  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x1A000000),
      blurRadius: 16,
      offset: Offset(0, 8),
    ),
  ];

  // Цветовая схема по Material 3
  static ColorScheme scheme(Brightness b) {
    final isDark = b == Brightness.dark;
    return ColorScheme(
      brightness: b,
      primary: isDark ? primary : primary,
      onPrimary: Colors.white,
      secondary: secondary,
      onSecondary: Colors.white,
      error: Colors.red.shade600,
      onError: Colors.white,
      background: isDark ? const Color(0xFF0B0F19) : bg,
      onBackground: isDark ? Colors.white : text,
      surface: isDark ? const Color(0xFF111827) : surface,
      onSurface: isDark ? Colors.white : text,
    );
  }
}

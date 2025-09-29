import 'package:flutter/material.dart';
import '../design/tokens.dart';

ThemeData buildAppTheme({Brightness brightness = Brightness.light}) {
  final scheme = AppTokens.scheme(brightness);

  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: scheme.background,
    // TODO: если на вебе свой шрифт (например, Inter), добавим позже через google_fonts
    textTheme: const TextTheme().apply(
      bodyColor: AppTokens.text,
      displayColor: AppTokens.text,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.background,
      foregroundColor: scheme.onBackground,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: AppTokens.radiusLg,
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppTokens.radiusLg,
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppTokens.radiusLg,
        borderSide: BorderSide(color: scheme.primary, width: 1.2),
      ),
      hintStyle: const TextStyle(color: AppTokens.textMuted),
      labelStyle: const TextStyle(color: AppTokens.textMuted),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: AppTokens.radiusLg),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: AppTokens.radiusLg),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: AppTokens.radiusLg),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: AppTokens.radiusLg),
      backgroundColor: scheme.surface,
      labelStyle: TextStyle(color: scheme.onSurface),
      side: BorderSide(color: Colors.grey.shade300),
    ),
    // ВАЖНО: здесь именно CardThemeData (а не CardTheme)
    cardTheme: CardThemeData(
      color: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: AppTokens.radiusXl),
      elevation: 0,
      shadowColor: Colors.black12,
      margin: const EdgeInsets.all(0),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primary.withOpacity(0.12),
      labelTextStyle: MaterialStateProperty.resolveWith((states) {
        final selected = states.contains(MaterialState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: AppTokens.radiusLg),
    ),
    dividerTheme: DividerThemeData(color: Colors.grey.shade200, thickness: 1),
  );

  return base;
}

import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class TeenTheme {
  /// Local unicode and mathematical symbol fallback fonts
  static const List<String> fallbackFonts = [
    'Noto Sans',
    'Noto Sans Math',
    'Noto Color Emoji',
    'sans-serif',
  ];

  static ThemeData get theme {
    final textTheme = ThemeData.dark().textTheme.apply(
      fontFamily: 'Noto Sans',
      bodyColor: AppColors.teenWhiteText,
      displayColor: AppColors.teenWhiteText,
      fontFamilyFallback: fallbackFonts,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Noto Sans',
      fontFamilyFallback: fallbackFonts,
      scaffoldBackgroundColor: AppColors.teenBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.teenPrimaryLime,
        secondary: AppColors.teenAccentPurple,
        surface: AppColors.teenSurface,
        error: Colors.redAccent,
      ),
      textTheme: textTheme.copyWith(
        displayLarge: const TextStyle(
          fontFamily: 'Noto Sans',
          fontFamilyFallback: fallbackFonts,
          fontSize: 30,
          fontWeight: FontWeight.w800,
          color: AppColors.teenWhiteText,
        ),
        titleLarge: const TextStyle(
          fontFamily: 'Noto Sans',
          fontFamilyFallback: fallbackFonts,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.teenWhiteText,
        ),
        titleMedium: const TextStyle(
          fontFamily: 'Noto Sans',
          fontFamilyFallback: fallbackFonts,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.teenWhiteText,
        ),
        bodyLarge: const TextStyle(
          fontFamily: 'Noto Sans',
          fontFamilyFallback: fallbackFonts,
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: AppColors.teenWhiteText,
        ),
        bodyMedium: const TextStyle(
          fontFamily: 'Noto Sans',
          fontFamilyFallback: fallbackFonts,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: AppColors.teenMutedText,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.teenSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.teenBorder, width: 1.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.teenPrimaryLime,
          foregroundColor: AppColors.teenLimeTextDark,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Noto Sans',
            fontFamilyFallback: fallbackFonts,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

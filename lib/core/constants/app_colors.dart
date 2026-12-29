import 'package:flutter/material.dart';

class AppColors {
  // KIDS MODE — Warm Atelier (Emerald Forest + Mint Alabaster + Copper Gold)
  static const Color kidsPrimary = Color(0xFF047857); // Emerald Teal
  static const Color kidsPrimaryLight = Color(0xFF059669);
  static const Color kidsBackground = Color(0xFFF5FAF7); // Mint Alabaster
  static const Color kidsDarkText = Color(0xFF0D261C); // Forest Ink
  static const Color kidsSecondaryText = Color(0xFF47685A); // Forest Muted
  static const Color kidsSoftLavender = Color(0xFFD1FAE5); // Soft Emerald Mint
  static const Color kidsGoldCoin = Color(0xFFB45309); // Warm Copper Gold
  static const Color kidsWarmYellow = Color(0xFFFEF3C7); // Copper Soft
  static const Color kidsGreen = Color(0xFF047857); // Emerald Teal
  static const Color kidsSoftMint = Color(0xFFEBF5EF); // Soft Mint Tint
  static const Color kidsSkyBlue = Color(0xFF10B981); // Bright Emerald
  static const Color kidsSoftPink = Color(0xFFFEF3C7); // Warm Amber Soft
  static const Color kidsSurface = Color(0xFFFFFFFF); // Pure White
  static const Color kidsBorder = Color(0xFFD3E7DC); // Crisp Mint Border
  static const Color kidsError = Color(0xFFDC2626);
  static const Color kidsErrorLight = Color(0xFFFEE2E2);
  static const Color kidsOrange = Color(0xFFB45309);
  static const Color resultSuccess = Color(0xFF059669);
  static const Color resultDanger = Color(0xFFDC2626);
  static const Color resultOrange = Color(0xFFD97706);
  static const Color resultExplanation = Color(0xFFFEF3C7);
  static const Color resultExplanationDark = Color(0xFF2B2110);

  // TEEN MODE (Deep Forest Dark)
  static const Color teenBackground = Color(0xFF081410);
  static const Color teenSurface = Color(0xFF0F211A);
  static const Color teenDeepSurface = Color(0xFF142A22);
  static const Color teenSurfaceElevated = Color(0xFF183329);
  static const Color teenPrimaryLime = Color(0xFF10B981);
  static const Color teenLimeTextDark = Color(0xFF062118);
  static const Color teenLightText = Color(0xFFEFF8F3);
  static const Color teenWhiteText = Color(0xFFFFFFFF);
  static const Color teenMutedText = Color(0xFF96B8A8);
  static const Color teenBorder = Color(0xFF214235);
  static const Color teenAccentPurple = Color(0xFF059669);
  static const Color teenAccentCyan = Color(0xFF10B981);
  static const Color teenSuccess = Color(0xFF34D399);

  // WARM COPPER-GOLD COIN CURRENCY
  static const Color coinGold = Color(0xFFB45309);
  static const Color coinGoldLight = Color(0xFFFEF3C7);
  static const Color coinGoldDark = Color(0xFF92400E);

  static const LinearGradient coinGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFB45309)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient kidsPrimaryGradient = LinearGradient(
    colors: [Color(0xFF059669), Color(0xFF047857)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient teenLimeGradient = LinearGradient(
    colors: [Color(0xFF34D399), Color(0xFF10B981)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

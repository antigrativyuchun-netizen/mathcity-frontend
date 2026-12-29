import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app_theme.dart' show animationsEnabledProvider;

/// Exact color palette tokens for MathCity AI Warm Atelier Liquid Glass design.
abstract final class LiquidGlassPalette {
  static const Color primaryPurple = Color(0xFF047857); // Emerald Teal
  static const Color royalPurple = Color(0xFF064E3B); // Deep Forest
  static const Color lavender = Color(0xFFD1FAE5); // Mint Soft
  static const Color iceBlue = Color(0xFFEBF5EF); // Warm Mint Tint
  static const Color snowWhite = Color(0xFFF5FAF7); // Mint Alabaster
  static const Color gold = Color(0xFFB45309); // Warm Copper
  static const Color goldWarm = Color(0xFFF59E0B);
  static const Color darkText = Color(0xFF0D261C); // Forest Ink
  static const Color emerald = Color(0xFF10B981);

  // Deep Forest Dark palette
  static const Color midnightNavy = Color(0xFF0F211A);
  static const Color winterPurple = Color(0xFF0B3528);
  static const Color deepNight = Color(0xFF081410);
  static const Color darkLavender = Color(0xFF152D24);
}

/// Global seasonal theme controller & environment motion helpers.
///
/// Toggling [_newYearDecorEnabled] (or [overrideEnabledForTest]) cleanly switches
/// all seasonal Winter / New Year 2027 decorations (Santa illustration, snowfall,
/// snowflakes, pine ornaments) across the entire app from one place.
abstract final class SeasonalTheme {
  static const bool _newYearDecorEnabled = true;

  /// Optional programmatic override (primarily for tests & QA previews).
  @visibleForTesting
  static bool? overrideEnabledForTest;

  static bool get isEnabled => overrideEnabledForTest ?? _newYearDecorEnabled;

  static bool get isNewYear =>
      isEnabled && isWithinNewYearSeason(DateTime.now());

  static bool resolve(BuildContext? context, {bool? override}) {
    if (override != null) return override;
    return isNewYear;
  }

  @visibleForTesting
  static bool isWithinNewYearSeason(DateTime date) =>
      (date.month == 12 && date.day >= 1) ||
      (date.month == 1 && date.day <= 15);
}

/// Shared accessibility, test-harness, and low-power motion/blur helpers.
abstract final class LiquidGlassMotion {
  static final bool limitedDevice = !kIsWeb &&
      Platform.isAndroid && Platform.numberOfProcessors <= 4;
  static bool get isFlutterTest {
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  /// True when continuous animations should stay paused to respect accessibility,
  /// user animation settings, or headless widget tests.
  static bool shouldPauseAnimations(
    BuildContext context, {
    WidgetRef? ref,
    bool allowInTest = false,
  }) {
    if (limitedDevice || (!allowInTest && isFlutterTest)) return true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return true;
    if (ref != null && !ref.watch(animationsEnabledProvider)) return true;
    return false;
  }

  /// Returns a lightweight Gaussian blur sigma clamped between 8 and 12 when
  /// blur is enabled (reducing Skia/Impeller raster cost on mobile), or 0 when
  /// disabled / low-power mode is active.
  static double effectiveBlurSigma({
    required bool enableBlur,
    bool lowPowerFallback = false,
    double preferredSigma = 12.0,
  }) {
    if (!enableBlur || lowPowerFallback || limitedDevice) return 0.0;
    return preferredSigma.clamp(8.0, 12.0);
  }
}

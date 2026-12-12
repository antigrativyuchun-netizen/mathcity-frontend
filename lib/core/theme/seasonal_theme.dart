import 'package:flutter/foundation.dart';

/// Calendar-gated seasonal presentation flags.
abstract final class SeasonalTheme {
  // Set this single line to false to disable seasonal decorations and Flutter logos.
  static const bool _newYearDecorEnabled = true;

  static bool get isNewYear =>
      _newYearDecorEnabled && isWithinNewYearSeason(DateTime.now());

  @visibleForTesting
  static bool isWithinNewYearSeason(DateTime date) =>
      (date.month == 12 && date.day >= 1) ||
      (date.month == 1 && date.day <= 15);
}

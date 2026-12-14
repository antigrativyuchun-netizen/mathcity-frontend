import '../theme/seasonal_theme.dart';

/// Central asset paths for MathCity AI brand marks.
abstract final class AppBranding {
  static const String legacyLogo = 'assets/branding/legacy/mathcity_logo.png';
  static const String newYearLogo = 'assets/branding/mathcity_logo_newyear.png';
  static const String legacyMark =
      'assets/branding/legacy/mathcity_launcher_icon.png';
  static const String newYearMark =
      'assets/branding/mathcity_launcher_newyear.png';

  static String get logo => logoFor(isNewYear: SeasonalTheme.isNewYear);
  static String get mark => markFor(isNewYear: SeasonalTheme.isNewYear);

  static String logoFor({required bool isNewYear}) =>
      isNewYear ? newYearLogo : legacyLogo;

  static String markFor({required bool isNewYear}) =>
      isNewYear ? newYearMark : legacyMark;
}

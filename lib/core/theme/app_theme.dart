import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Exact Warm Atelier (Stitch MathCity AI Elite UI) color palette tokens.
abstract final class AtelierColors {
  static const Color bgLight = Color(0xFFF5FAF7);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color tintLight = Color(0xFFEBF5EF);
  static const Color borderLight = Color(0xFFD3E7DC);
  static const Color inkLight = Color(0xFF0D261C);
  static const Color mutedLight = Color(0xFF47685A);

  static const Color bgDark = Color(0xFF081410);
  static const Color cardDark = Color(0xFF0F211A);
  static const Color tintDark = Color(0xFF152D24);
  static const Color borderDark = Color(0xFF214235);
  static const Color inkDark = Color(0xFFEFF8F3);
  static const Color mutedDark = Color(0xFF96B8A8);

  static const Color teal = Color(0xFF047857);
  static const Color tealMid = Color(0xFF059669);
  static const Color tealDeep = Color(0xFF064E3B);
  static const Color tealLight = Color(0xFF10B981);
  static const Color tealSoft = Color(0xFFD1FAE5);
  static const Color tealSoftDark = Color(0xFF0B3528);

  static const Color copper = Color(0xFFB45309);
  static const Color copperBright = Color(0xFFF59E0B);
  static const Color copperSoft = Color(0xFFFEF3C7);
  static const Color copperSoftDark = Color(0xFF3B280D);

  static Color bg(bool isDark) => isDark ? bgDark : bgLight;
  static Color card(bool isDark) => isDark ? cardDark : cardLight;
  static Color tint(bool isDark) => isDark ? tintDark : tintLight;
  static Color border(bool isDark) => isDark ? borderDark : borderLight;
  static Color ink(bool isDark) => isDark ? inkDark : inkLight;
  static Color muted(bool isDark) => isDark ? mutedDark : mutedLight;
  static Color tealSoftFor(bool isDark) => isDark ? tealSoftDark : tealSoft;
  static Color tealAccent(bool isDark) => isDark ? tealLight : teal;
  static Color copperFor(bool isDark) => isDark ? copperBright : copper;
  static Color copperSoftFor(bool isDark) =>
      isDark ? copperSoftDark : copperSoft;

  static const LinearGradient emeraldHeroGradient = LinearGradient(
    colors: [tealDeep, teal, tealDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient emeraldBadgeGradient = LinearGradient(
    colors: [teal, tealDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient emeraldProgressGradient = LinearGradient(
    colors: [tealLight, teal],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static List<BoxShadow> cardShadow(bool isDark) => isDark
      ? const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x18047857),
            blurRadius: 20,
            spreadRadius: -8,
            offset: Offset(0, 10),
          ),
        ];

  static List<BoxShadow> heroShadow(bool isDark) => isDark
      ? const [
          BoxShadow(
            color: Color(0x4D000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x52047857),
            blurRadius: 26,
            spreadRadius: -10,
            offset: Offset(0, 12),
          ),
        ];
}

/// Semantic Design Extension for MathCity AI (Warm Atelier Light & Dark Mode)
class AppThemeColors extends ThemeExtension<AppThemeColors> {
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color ink;
  final Color muted;
  final Color inactive;
  final Color bg;
  final Color card;
  final Color cardGlass;
  final Color field;
  final Color border;
  final Color gold;
  final Color proDark;
  final Color flame;
  final Color podiumGold;
  final Color podiumSilver;
  final Color podiumBronze;
  final LinearGradient goldGradient;
  final LinearGradient proGradient;
  final LinearGradient cosmicGradient;
  final bool isDark;

  const AppThemeColors({
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.ink,
    required this.muted,
    required this.inactive,
    required this.bg,
    required this.card,
    required this.cardGlass,
    required this.field,
    required this.border,
    required this.gold,
    required this.proDark,
    required this.flame,
    required this.podiumGold,
    required this.podiumSilver,
    required this.podiumBronze,
    required this.goldGradient,
    required this.proGradient,
    required this.cosmicGradient,
    required this.isDark,
  });

  static const light = AppThemeColors(
    primary: Color(0xFF047857), // Warm Atelier Emerald Teal
    primaryDark: Color(0xFF064E3B),
    primaryLight: Color(0xFFD1FAE5),
    ink: Color(0xFF0D261C), // Forest Ink
    muted: Color(0xFF47685A), // Forest Muted
    inactive: Color(0xFF739285),
    bg: Color(0xFFF5FAF7), // Warm Mint Alabaster
    card: Color(0xFFFFFFFF),
    cardGlass: Color(0xEBFFFFFF),
    field: Color(0xFFFFFFFF),
    border: Color(0xFFD3E7DC),
    gold: Color(0xFFB45309),
    proDark: Color(0xFF064E3B),
    flame: Color(0xFFB45309),
    podiumGold: Color(0xFFB45309),
    podiumSilver: Color(0xFF64748B),
    podiumBronze: Color(0xFFD97706),
    goldGradient: LinearGradient(
      colors: [Color(0xFFF59E0B), Color(0xFFB45309)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    proGradient: LinearGradient(
      colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF059669)],
      begin: Alignment(-0.7, -0.7),
      end: Alignment(0.7, 0.7),
    ),
    cosmicGradient: LinearGradient(
      colors: [Color(0xFFF5FAF7), Color(0xFFEBF5EF)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ),
    isDark: false,
  );

  static const dark = AppThemeColors(
    primary: Color(0xFF10B981), // Bright Emerald in Dark Mode
    primaryDark: Color(0xFF059669),
    primaryLight: Color(0xFF0B3528),
    ink: Color(0xFFEFF8F3),
    muted: Color(0xFF96B8A8),
    inactive: Color(0xFF608072),
    bg: Color(0xFF081410),
    card: Color(0xFF0F211A),
    cardGlass: Color(0xD90F211A),
    field: Color(0xFF152D24),
    border: Color(0xFF214235),
    gold: Color(0xFFF59E0B),
    proDark: Color(0xFF064E3B),
    flame: Color(0xFFF59E0B),
    podiumGold: Color(0xFFF59E0B),
    podiumSilver: Color(0xFF94A3B8),
    podiumBronze: Color(0xFFF97316),
    goldGradient: LinearGradient(
      colors: [Color(0xFFFBBF24), Color(0xFFD97706)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    proGradient: LinearGradient(
      colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF059669)],
      begin: Alignment(-0.7, -0.7),
      end: Alignment(0.7, 0.7),
    ),
    cosmicGradient: LinearGradient(
      colors: [Color(0xFF081410), Color(0xFF0F211A)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ),
    isDark: true,
  );

  static AppThemeColors of(BuildContext context) {
    return Theme.of(context).extension<AppThemeColors>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  @override
  AppThemeColors copyWith({
    Color? primary,
    Color? primaryDark,
    Color? primaryLight,
    Color? ink,
    Color? muted,
    Color? inactive,
    Color? bg,
    Color? card,
    Color? cardGlass,
    Color? field,
    Color? border,
    Color? gold,
    Color? proDark,
    Color? flame,
    Color? podiumGold,
    Color? podiumSilver,
    Color? podiumBronze,
    LinearGradient? goldGradient,
    LinearGradient? proGradient,
    LinearGradient? cosmicGradient,
    bool? isDark,
  }) {
    return AppThemeColors(
      primary: primary ?? this.primary,
      primaryDark: primaryDark ?? this.primaryDark,
      primaryLight: primaryLight ?? this.primaryLight,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      inactive: inactive ?? this.inactive,
      bg: bg ?? this.bg,
      card: card ?? this.card,
      cardGlass: cardGlass ?? this.cardGlass,
      field: field ?? this.field,
      border: border ?? this.border,
      gold: gold ?? this.gold,
      proDark: proDark ?? this.proDark,
      flame: flame ?? this.flame,
      podiumGold: podiumGold ?? this.podiumGold,
      podiumSilver: podiumSilver ?? this.podiumSilver,
      podiumBronze: podiumBronze ?? this.podiumBronze,
      goldGradient: goldGradient ?? this.goldGradient,
      proGradient: proGradient ?? this.proGradient,
      cosmicGradient: cosmicGradient ?? this.cosmicGradient,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  AppThemeColors lerp(ThemeExtension<AppThemeColors>? other, double t) {
    if (other is! AppThemeColors) return this;
    return AppThemeColors(
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t) ?? primaryDark,
      primaryLight:
          Color.lerp(primaryLight, other.primaryLight, t) ?? primaryLight,
      ink: Color.lerp(ink, other.ink, t) ?? ink,
      muted: Color.lerp(muted, other.muted, t) ?? muted,
      inactive: Color.lerp(inactive, other.inactive, t) ?? inactive,
      bg: Color.lerp(bg, other.bg, t) ?? bg,
      card: Color.lerp(card, other.card, t) ?? card,
      cardGlass: Color.lerp(cardGlass, other.cardGlass, t) ?? cardGlass,
      field: Color.lerp(field, other.field, t) ?? field,
      border: Color.lerp(border, other.border, t) ?? border,
      gold: Color.lerp(gold, other.gold, t) ?? gold,
      proDark: Color.lerp(proDark, other.proDark, t) ?? proDark,
      flame: Color.lerp(flame, other.flame, t) ?? flame,
      podiumGold: Color.lerp(podiumGold, other.podiumGold, t) ?? podiumGold,
      podiumSilver:
          Color.lerp(podiumSilver, other.podiumSilver, t) ?? podiumSilver,
      podiumBronze:
          Color.lerp(podiumBronze, other.podiumBronze, t) ?? podiumBronze,
      goldGradient: LinearGradient.lerp(goldGradient, other.goldGradient, t) ??
          goldGradient,
      proGradient:
          LinearGradient.lerp(proGradient, other.proGradient, t) ?? proGradient,
      cosmicGradient:
          LinearGradient.lerp(cosmicGradient, other.cosmicGradient, t) ??
              cosmicGradient,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

class AppTextStyles {
  static const TextStyle resultHeadline = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w900,
    height: 1.15,
  );
  static const TextStyle resultBody = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
  static const TextStyle resultScore = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w900,
    letterSpacing: -1,
  );
  static const TextStyle resultStatValue = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w900,
  );
  static const TextStyle resultStatLabel = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle resultSectionTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w900,
  );
  static const TextStyle resultQuestion = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w800,
    height: 1.35,
  );
  static const TextStyle resultOption = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.35,
  );
  static const TextStyle resultCaption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle resultAction = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w900,
    height: 1.2,
  );
  static const TextStyle resultActionCompact = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w900,
    height: 1.2,
  );
  static const TextStyle resultXpValue = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w900,
  );
}

class AppThemeMetrics {
  static const double resultTightGap = 6;
  static const double resultInlineGap = 8;
  static const double resultCardInset = 12;
  static const double resultFieldInset = 10;
  static const double resultWideGap = 18;
  static const double resultLargeGap = 20;
  static const double resultPagePadding = 16;
  static const double resultSectionGap = 14;
  static const double resultCardPadding = 16;
  static const double resultCardRadius = 20;
  static const double resultControlRadius = 14;
  static const double resultChipRadius = 12;
  static const double resultButtonHeight = 52;
  static const double resultRingSize = 168;
  static const double resultRingStroke = 12;
  static const double resultRingInset = 9;
  static const double resultRingMarkerExtent = 7;
  static const double resultStatMinHeight = 92;
  static const double resultProgressHeight = 40;
  static const double resultProgressChipSize = 36;
  static const double resultIconSmall = 18;
  static const double resultIconMedium = 23;
  static const double resultIconLarge = 30;
}

/// ThemeData Factory for MathCity AI
class AppTheme {
  static const List<String> fallbackFonts = [
    'Nunito',
    'Noto Sans',
    'Noto Sans Math',
    'Noto Color Emoji',
    'sans-serif',
  ];

  static ThemeData get lightTheme {
    const colors = AppThemeColors.light;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: 'Nunito',
      fontFamilyFallback: fallbackFonts,
      scaffoldBackgroundColor: colors.bg,
      cardColor: colors.card,
      dividerColor: colors.border,
      colorScheme: ColorScheme.light(
        primary: colors.primary,
        onPrimary: Colors.white,
        primaryContainer: colors.primaryLight,
        onPrimaryContainer: colors.primaryDark,
        secondary: colors.primaryDark,
        onSecondary: Colors.white,
        surface: colors.card,
        onSurface: colors.ink,
        error: const Color(0xFFEF4444),
        onError: Colors.white,
      ),
      cardTheme: CardThemeData(
        color: colors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border, width: 1.2),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.card,
        foregroundColor: colors.ink,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.field,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.primary, width: 1.8),
        ),
        hintStyle: TextStyle(color: colors.muted, fontSize: 13),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.card,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          color: colors.ink,
          fontWeight: FontWeight.w800,
          fontSize: 18,
          fontFamily: 'Nunito',
        ),
        contentTextStyle: TextStyle(
          color: colors.muted,
          fontSize: 14,
          fontFamily: 'Nunito',
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return colors.muted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.primary;
          return colors.border;
        }),
      ),
      extensions: const [colors],
    );
  }

  static ThemeData get darkTheme {
    const colors = AppThemeColors.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Nunito',
      fontFamilyFallback: fallbackFonts,
      scaffoldBackgroundColor: colors.bg,
      cardColor: colors.card,
      dividerColor: colors.border,
      colorScheme: ColorScheme.dark(
        primary: colors.primary,
        onPrimary: const Color(0xFF0A061E),
        primaryContainer: colors.primaryLight,
        onPrimaryContainer: Colors.white,
        secondary: colors.primaryDark,
        onSecondary: Colors.white,
        surface: colors.card,
        onSurface: colors.ink,
        error: const Color(0xFFEF4444),
        onError: Colors.white,
      ),
      cardTheme: CardThemeData(
        color: colors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border, width: 1.2),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.card,
        foregroundColor: colors.ink,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.field,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.primary, width: 1.8),
        ),
        hintStyle: TextStyle(color: colors.muted, fontSize: 13),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.card,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          color: colors.ink,
          fontWeight: FontWeight.w800,
          fontSize: 18,
          fontFamily: 'Nunito',
        ),
        contentTextStyle: TextStyle(
          color: colors.muted,
          fontSize: 14,
          fontFamily: 'Nunito',
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return colors.muted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.primary;
          return colors.border;
        }),
      ),
      extensions: const [colors],
    );
  }
}

/// Theme Mode Notifier with persistent shared_preferences storage
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const _prefKey = 'app_theme_mode';
  static const _legacyPrefKey = 'mc_theme_mode';

  ThemeModeNotifier() : super(ThemeMode.light) {
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved =
          prefs.getString(_prefKey) ?? prefs.getString(_legacyPrefKey);
      if (saved == 'dark') {
        state = ThemeMode.dark;
      } else if (saved == 'system') {
        state = ThemeMode.system;
      } else {
        // Default is Light Mode strictly
        state = ThemeMode.light;
      }
    } catch (_) {
      state = ThemeMode.light;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = mode == ThemeMode.light
          ? 'light'
          : mode == ThemeMode.dark
              ? 'dark'
              : 'system';
      await prefs.setString(_prefKey, val);
      await prefs.setString(_legacyPrefKey, val);
    } catch (_) {}
  }

  void toggleTheme() {
    if (state == ThemeMode.light) {
      setThemeMode(ThemeMode.dark);
    } else {
      setThemeMode(ThemeMode.light);
    }
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

/// Global Animation Preference Provider (persisted in SharedPreferences)
class AnimationPreferenceNotifier extends StateNotifier<bool> {
  static const _prefKey = 'mc_animations_enabled';

  AnimationPreferenceNotifier() : super(true) {
    _loadPreference();
  }

  Future<void> _loadPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getBool(_prefKey);
      if (val != null) {
        state = val;
      }
    } catch (_) {}
  }

  Future<void> setAnimationsEnabled(bool enabled) async {
    state = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled);
    } catch (_) {}
  }

  Future<void> setEnabled(bool enabled) => setAnimationsEnabled(enabled);
}

final animationsEnabledProvider =
    StateNotifierProvider<AnimationPreferenceNotifier, bool>((ref) {
  return AnimationPreferenceNotifier();
});

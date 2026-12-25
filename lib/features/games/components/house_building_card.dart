import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/theme/games_pro_theme.dart';
import 'package:mathcity_ai/core/theme/seasonal_theme.dart';

/// Full-Width "Uy qurish" Card for Math Games Hub matching Figma Design
class HouseBuildingCard extends StatelessWidget {
  final Map<String, dynamic> game;
  final VoidCallback onTap;

  const HouseBuildingCard({
    super.key,
    required this.game,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;

    final title = game['title'] as String? ?? 'Uy qurish';
    final desc = game['description'] as String? ?? '6 bosqichli 3D orzu uyi';
    final rewardBadge = game['rewardBadge'] as String? ?? '+680 XP';
    final players = game['players'] as String? ?? '1 o‘yinchi';
    final duration = game['duration'] as String? ?? '5 daqiqa';
    final stars = game['stars'] as int? ?? 1;
    final imageAsset = game['imageAsset'] as String? ?? GamesProTheme.uyQurishAsset;
    final iconData = game['icon'] as IconData? ?? Icons.home_work_rounded;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth = constraints.maxWidth;
        final bool isSmall = maxWidth < 340;
        final double cardHeight = isSmall ? 152.0 : 166.0;
        final double leftWidth = isSmall ? maxWidth * 0.38 : maxWidth * 0.36;

        return ScaleTap(
          onTap: onTap,
          scaleDown: 0.98,
          child: Container(
            height: cardHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        LiquidGlassPalette.midnightNavy.withValues(alpha: 0.84),
                        LiquidGlassPalette.darkLavender.withValues(alpha: 0.72),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.86),
                        LiquidGlassPalette.iceBlue.withValues(alpha: 0.50),
                      ],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.88),
                width: 1.2,
              ),
              boxShadow: GamesProTheme.softShadow(isDark),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Row(
                children: [
                  // 1. Left Side: Mint background with 3D House Image & Stars
                  SizedBox(
                    width: leftWidth,
                    height: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Mint Background Container
                        Container(
                          color: isDark
                              ? const Color(0xFF1A382E)
                              : const Color(0xFFD8F3E5),
                          padding: const EdgeInsets.all(8),
                          child: SafeGameAssetImage(
                            assetPath: imageAsset,
                            gradient: GamesProTheme.uyQurishGradient,
                            fallbackIcon: iconData,
                            fit: BoxFit.contain,
                          ),
                        ),

                        // Top-Left: White Pill with Stars
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E1F2B).withValues(alpha: 0.92)
                                  : Colors.white.withValues(alpha: 0.95),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(3, (i) {
                                final isFilled = i < stars;
                                return Padding(
                                  padding: EdgeInsets.only(left: i == 0 ? 0 : 1.5),
                                  child: Icon(
                                    Icons.star_rounded,
                                    size: 11,
                                    color: isFilled
                                        ? const Color(0xFFF59E0B)
                                        : (isDark ? Colors.grey.shade600 : const Color(0xFFD1D5DB)),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. Right Side: Info & "Boshlash" Button
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isSmall ? 10 : 14,
                        isSmall ? 10 : 12,
                        isSmall ? 10 : 14,
                        isSmall ? 10 : 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Mint Pill: ⚡ +680 XP
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF064E3B)
                                  : const Color(0xFFD1FAE5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.bolt_rounded,
                                  size: 13,
                                  color: isDark
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFF059669),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  rewardBadge,
                                  style: TextStyle(
                                    color: isDark
                                        ? const Color(0xFF34D399)
                                        : const Color(0xFF059669),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Title & Subtitle
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isSmall ? 17 : 20,
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? Colors.white : GamesProTheme.textDarkNavy,
                                  letterSpacing: -0.3,
                                  fontFamily: 'Nunito',
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                desc,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isSmall ? 10.0 : 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: GamesProTheme.textMuted(isDark),
                                  fontFamily: 'Nunito',
                                ),
                              ),
                            ],
                          ),

                          // Meta: Players • Duration
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.person_outline_rounded,
                                  size: 11,
                                  color: GamesProTheme.textMuted(isDark),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  players,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: GamesProTheme.textMuted(isDark),
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '•',
                                  style: TextStyle(
                                    color: GamesProTheme.textMuted(isDark),
                                    fontSize: 9,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Icon(
                                  Icons.access_time_rounded,
                                  size: 11,
                                  color: GamesProTheme.textMuted(isDark),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  duration,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: GamesProTheme.textMuted(isDark),
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Trophy: Hali o'ynalmagan
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.emoji_events_outlined,
                                  size: 12,
                                  color: Color(0xFFF59E0B),
                                ),
                                const SizedBox(width: 3.5),
                                Text(
                                  'Hali o‘ynalmagan',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: GamesProTheme.textMuted(isDark),
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Action Button: "Boshlash"
                          Container(
                            width: double.infinity,
                            height: isSmall ? 32 : 36,
                            decoration: BoxDecoration(
                              color: GamesProTheme.primaryPurple,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: GamesProTheme.glowShadow(
                                GamesProTheme.primaryPurple,
                                opacity: 0.28,
                                blur: 8,
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.play_arrow_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Boshlash',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        fontFamily: 'Nunito',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

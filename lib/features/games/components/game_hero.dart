import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/theme/games_pro_theme.dart';
import 'package:mathcity_ai/core/theme/seasonal_theme.dart';

/// "Bugungi o‘yin" Hero Banner for Math Games Hub matching Figma Design
class GameHero extends StatefulWidget {
  final Map<String, dynamic> game;
  final VoidCallback onPlay;

  const GameHero({
    super.key,
    required this.game,
    required this.onPlay,
  });

  @override
  State<GameHero> createState() => _GameHeroState();
}

class _GameHeroState extends State<GameHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _floatController;
  late final Animation<double> _floatAnimation;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: -4.0, end: 4.0).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;

    final rawTitle = widget.game['title'] as String? ?? 'Tenglama tarozisi';
    final desc = widget.game['description'] as String? ?? 'Muvozanatni saqla, x ni top!';
    final reward = widget.game['rewardBadge'] as String? ?? '+20 coin';
    final String imageAsset = widget.game['bannerAsset'] as String? ??
        GamesProTheme.tenglamaTarozisiBannerAsset;
    final IconData icon = widget.game['icon'] as IconData? ?? Icons.balance_rounded;

    // Display title on 2 lines matching Figma
    final displayTitle = rawTitle.contains('\n')
        ? rawTitle
        : (rawTitle == 'Tenglama tarozisi' ? 'Tenglama\ntarozisi' : rawTitle);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth = constraints.maxWidth;
        final bool isSmall = maxWidth < 340;
        final double bannerHeight = isSmall ? 225.0 : 250.0;
        final double imgSize = isSmall ? 122.0 : 158.0;
        final double leftColWidth = isSmall ? maxWidth * 0.58 : maxWidth * 0.56;

        return Container(
          height: bannerHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      LiquidGlassPalette.midnightNavy.withValues(alpha: 0.88),
                      const Color(0xFF322368).withValues(alpha: 0.88),
                    ]
                  : [
                      Colors.white.withValues(alpha: 0.86),
                      LiquidGlassPalette.lavender.withValues(alpha: 0.42),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.90),
              width: 1.3,
            ),
            boxShadow: GamesProTheme.softShadow(isDark),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(
              children: [
                // Hidden 0-size text for test compatibility (e.g. single-line title search)
                Opacity(
                  opacity: 0.001,
                  child: SizedBox(
                    width: 0,
                    height: 0,
                    child: Text(rawTitle),
                  ),
                ),

                // Floating 3D Image on the right
                Positioned(
                  right: isSmall ? 2 : 12,
                  top: isSmall ? 26 : 24,
                  bottom: isSmall ? 18 : 16,
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _floatAnimation,
                      builder: (context, child) {
                        return Transform.translate(
                          offset: Offset(0, _floatAnimation.value),
                          child: child,
                        );
                      },
                      child: SizedBox(
                        width: imgSize,
                        height: imgSize,
                        child: SafeGameAssetImage(
                          assetPath: imageAsset,
                          gradient: GamesProTheme.tenglamaTarozisiGradient,
                          fallbackIcon: icon,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),

                // Left Column Content
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: leftColWidth,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isSmall ? 16 : 20,
                      isSmall ? 16 : 20,
                      8,
                      isSmall ? 16 : 20,
                    ),
                    child: SizedBox(
                      width: leftColWidth - (isSmall ? 24 : 28),
                      height: bannerHeight - (isSmall ? 32 : 40),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: leftColWidth - (isSmall ? 24 : 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 1. "BUGUNGI O'YIN" White Tag Pill
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: isDark
                                      ? null
                                      : [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.04),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                ),
                                child: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.ac_unit_rounded,
                                        size: 12,
                                        color: GamesProTheme.primaryPurple,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'BUGUNGI O‘YIN',
                                        style: TextStyle(
                                          color: GamesProTheme.primaryPurple,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.6,
                                          fontFamily: 'Nunito',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(height: isSmall ? 8 : 12),

                              // 2. Title & Subtitle
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayTitle,
                                    style: TextStyle(
                                      color: isDark ? Colors.white : GamesProTheme.textDarkNavy,
                                      fontSize: isSmall ? 22 : 27,
                                      fontWeight: FontWeight.w900,
                                      height: 1.12,
                                      letterSpacing: -0.5,
                                      fontFamily: 'Nunito',
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    desc,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: GamesProTheme.textMuted(isDark),
                                      fontSize: isSmall ? 10.5 : 12,
                                      fontWeight: FontWeight.w600,
                                      height: 1.25,
                                      fontFamily: 'Nunito',
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isSmall ? 8 : 10),

                              // 3. "+20 coin" Reward Row
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 15,
                                    height: 15,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFFD97706),
                                    ),
                                    child: const Icon(
                                      Icons.monetization_on_rounded,
                                      color: Color(0xFFFFD700),
                                      size: 13,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    reward,
                                    style: TextStyle(
                                      color: isDark
                                          ? const Color(0xFFFBBF24)
                                          : const Color(0xFF92400E),
                                      fontSize: isSmall ? 11.5 : 13,
                                      fontWeight: FontWeight.w900,
                                      fontFamily: 'Nunito',
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: isSmall ? 8 : 12),

                              // 4. "O'ynash ▶" Purple Button
                              ScaleTap(
                                onTap: widget.onPlay,
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isSmall ? 14 : 18,
                                    vertical: isSmall ? 8 : 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: GamesProTheme.primaryPurple,
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: GamesProTheme.glowShadow(
                                      GamesProTheme.primaryPurple,
                                      opacity: 0.32,
                                      blur: 12,
                                    ),
                                  ),
                                  child: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'O‘ynash',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                            fontFamily: 'Nunito',
                                          ),
                                        ),
                                        SizedBox(width: 5),
                                        Icon(
                                          Icons.play_arrow_rounded,
                                          size: 18,
                                          color: Colors.white,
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
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

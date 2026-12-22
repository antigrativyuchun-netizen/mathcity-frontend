import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';

/// Opens a frosted Liquid Glass & Winter difficulty selector ("Oson", "O‘rta", "Qiyin")
/// when the student taps "Misollarni yechish" on the Dashboard, then navigates
/// to `/kids/exercise?level=<1|2|3>`.
Future<void> showExerciseDifficultyPicker(BuildContext context) async {
  HapticFeedback.lightImpact();
  final chosenLevel = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => const _ExerciseDifficultySheet(),
  );
  if (chosenLevel != null && context.mounted) {
    context.push('/kids/exercise?level=$chosenLevel');
  }
}

class _ExerciseDifficultySheet extends StatelessWidget {
  const _ExerciseDifficultySheet();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);
    final isNewYear = SeasonalTheme.isNewYear;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  colors: isDark
                      ? const [Color(0xE8101B3D), Color(0xE02A1862)]
                      : const [Color(0xEEFFFFFF), Color(0xE0E5F2FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.24)
                      : Colors.white.withValues(alpha: 0.94),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.16),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: colors.muted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isNewYear) ...[
                          Image.asset(
                            SantaIllustration.assetPath,
                            height: 36,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            'Darajani tanlang',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: colors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Har bir to‘g‘ri misol = +1 coin · 20/20 to‘g‘ri = 25 coin!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.muted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _DifficultyOptionTile(
                      level: 1,
                      title: 'Oson',
                      subtitle: 'Qo‘shish va ayirish · Boshlang‘ich daraja',
                      emoji: '🌟',
                      gradient: const [Color(0xFF10B981), Color(0xFF059669)],
                      onTap: () => Navigator.pop(context, 1),
                    ),
                    const SizedBox(height: 10),
                    _DifficultyOptionTile(
                      level: 2,
                      title: 'O‘rta',
                      subtitle: 'Ko‘paytirish, bo‘lish va kasrlar · O‘rta daraja',
                      emoji: '⚡',
                      gradient: const [
                        LiquidGlassPalette.primaryPurple,
                        LiquidGlassPalette.royalPurple,
                      ],
                      onTap: () => Navigator.pop(context, 2),
                    ),
                    const SizedBox(height: 10),
                    _DifficultyOptionTile(
                      level: 3,
                      title: 'Qiyin',
                      subtitle: 'Tenglamalar, foizlar, ildiz va daraja · Yuqori',
                      emoji: '🔥',
                      gradient: const [Color(0xFFF59E0B), Color(0xFFEA580C)],
                      onTap: () => Navigator.pop(context, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DifficultyOptionTile extends StatelessWidget {
  final int level;
  final String title;
  final String subtitle;
  final String emoji;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _DifficultyOptionTile({
    required this.level,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    return LiquidGlassCard(
      onTap: onTap,
      enableBlur: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      borderRadius: 20,
      tintColor: gradient.first.withValues(alpha: 0.14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: gradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: gradient.first.withValues(alpha: 0.34),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Text(emoji, style: const TextStyle(fontSize: 20)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.muted,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 16,
            color: colors.muted,
          ),
        ],
      ),
    );
  }
}

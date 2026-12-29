import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';

/// Opens the Warm Atelier difficulty selector ("Oson", "O‘rta", "Qiyin")
/// when the student taps "Mashqlar" on the Dashboard, then navigates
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
    final lightweight = LiquidGlassMotion.limitedDevice;

    final sheetBody = Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
      decoration: BoxDecoration(
        color: AtelierColors.card(isDark),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AtelierColors.border(isDark)),
        boxShadow: lightweight
            ? null
            : [
                BoxShadow(
                  color: AtelierColors.tealDeep.withValues(alpha: 0.18),
                  blurRadius: 28,
                  offset: const Offset(0, -6),
                ),
              ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top bar: Trophy bonus pill + circular Close button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: AtelierColors.copperSoftFor(isDark),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.emoji_events_outlined,
                          size: 15,
                          color: AtelierColors.copperFor(isDark),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '20/20 = 25 coin',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AtelierColors.copperFor(isDark),
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AtelierColors.tint(isDark),
                      shape: BoxShape.circle,
                      border: Border.all(color: AtelierColors.border(isDark)),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AtelierColors.ink(isDark),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Title row with Emerald calculator icon
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: AtelierColors.emeraldBadgeGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.calculate_outlined,
                    color: Colors.white,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Darajani tanlang',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AtelierColors.ink(isDark),
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tezkor mashq • 20 ta misol',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AtelierColors.muted(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            _DifficultyOptionTile(
              title: 'Oson',
              coinBadge: '+1 coin',
              subtitle: 'Qo‘shish va ayirish • Boshlang‘ich',
              assetPath: 'assets/images/atelier/diff_easy.jpg',
              fallbackIcon: Icons.add_circle_outline_rounded,
              isCopper: false,
              onTap: () => Navigator.pop(context, 1),
            ),
            const SizedBox(height: 10),
            _DifficultyOptionTile(
              title: 'O‘rta',
              coinBadge: '+2 coin',
              subtitle: 'Ko‘paytirish, bo‘lish va kasrlar',
              assetPath: 'assets/images/atelier/diff_medium.jpg',
              fallbackIcon: Icons.shield_outlined,
              isCopper: false,
              onTap: () => Navigator.pop(context, 2),
            ),
            const SizedBox(height: 10),
            _DifficultyOptionTile(
              title: 'Qiyin',
              coinBadge: '+3 coin',
              subtitle: 'Tenglamalar, foizlar va ildizlar',
              assetPath: 'assets/images/atelier/diff_hard.png',
              fallbackIcon: Icons.local_fire_department_rounded,
              isCopper: true,
              onTap: () => Navigator.pop(context, 3),
            ),
          ],
        ),
      ),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: lightweight
              ? sheetBody
              : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: sheetBody,
                ),
        ),
      ),
    );
  }
}

class _DifficultyOptionTile extends StatelessWidget {
  final String title;
  final String coinBadge;
  final String subtitle;
  final String assetPath;
  final IconData fallbackIcon;
  final bool isCopper;
  final VoidCallback onTap;

  const _DifficultyOptionTile({
    required this.title,
    required this.coinBadge,
    required this.subtitle,
    required this.assetPath,
    required this.fallbackIcon,
    required this.isCopper,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isCopper
        ? AtelierColors.copperSoftFor(isDark)
            .withValues(alpha: isDark ? 0.55 : 0.70)
        : AtelierColors.tint(isDark);
    final borderColor = isCopper
        ? AtelierColors.copperFor(isDark).withValues(alpha: 0.30)
        : AtelierColors.border(isDark);
    final accentColor = isCopper
        ? AtelierColors.copperFor(isDark)
        : AtelierColors.tealAccent(isDark);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AtelierColors.card(isDark),
                  border: Border.all(color: borderColor),
                ),
                child: ClipOval(
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      fallbackIcon,
                      color: accentColor,
                      size: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AtelierColors.ink(isDark),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: AtelierColors.card(isDark),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: borderColor),
                          ),
                          child: Text(
                            coinBadge,
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: accentColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AtelierColors.muted(isDark),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AtelierColors.card(isDark),
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor),
                ),
                child: Icon(
                  Icons.play_arrow_outlined,
                  size: 18,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

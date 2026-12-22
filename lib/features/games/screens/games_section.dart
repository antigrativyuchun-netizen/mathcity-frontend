import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/seasonal_theme.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_card.dart';
import '../../../core/widgets/liquid_glass/santa_illustration.dart';

/// "O‘yinlar" button card displayed in the Home Screen below "Bugungi vazifalar".
/// Styled in Liquid Glass with New Year winter decorations inside and opens the
/// Math Games hub on tap.
class GamesSection extends StatelessWidget {
  const GamesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isNewYear = SeasonalTheme.isNewYear;

    return LiquidGlassCard(
      onTap: () => context.push('/kids/games'),
      padding: EdgeInsets.zero,
      borderRadius: 24,
      blurSigma: 20,
      tintColor: isNewYear
          ? (colors.isDark
              ? const Color(0xFF059669).withValues(alpha: 0.24)
              : const Color(0xFFBAE6FD).withValues(alpha: 0.28))
          : null,
      semanticLabel: 'O‘yinlar markazi',
      child: Stack(
        children: [
          if (isNewYear)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _GamesWinterDecorPainter(isDark: colors.isDark),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                // Left: 3D Game Controller Pill Icon + Festive Santa Hat
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isNewYear
                              ? const [
                                  Color(0xFF10B981),
                                  Color(0xFF6D28D9),
                                ]
                              : const [
                                  Color(0xFF936EFF),
                                  LiquidGlassPalette.primaryPurple,
                                  LiquidGlassPalette.royalPurple,
                                ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.48),
                          width: 1.15,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: LiquidGlassPalette.primaryPurple
                                .withValues(alpha: 0.34),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.sports_esports_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    if (isNewYear)
                      Positioned(
                        top: -8,
                        left: -7,
                        child: Image.asset(
                          SantaIllustration.assetPath,
                          height: 22,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Text(
                            '🎅',
                            style: TextStyle(fontSize: 14),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),

                // Middle: Title and Subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'O‘yinlar',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: colors.ink,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.3),
                                width: 1,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.stars_rounded,
                                    color: Color(0xFFF59E0B), size: 12),
                                SizedBox(width: 3),
                                Text(
                                  '+20 coin',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFF59E0B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Math Games • Coin yig‘ing',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Right: Chevron Arrow
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colors.isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : LiquidGlassPalette.iceBlue.withValues(alpha: 0.65),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.isDark
                          ? Colors.white.withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.9),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: colors.isDark
                        ? LiquidGlassPalette.lavender
                        : LiquidGlassPalette.royalPurple,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GamesWinterDecorPainter extends CustomPainter {
  final bool isDark;
  const _GamesWinterDecorPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;

    // Gentle snow frost curve on top edge
    final frost = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, 10)
      ..quadraticBezierTo(w * 0.72, 16, w * 0.45, 8)
      ..quadraticBezierTo(w * 0.18, 2, 0, 12)
      ..close();
    canvas.drawPath(
      frost,
      Paint()..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.48),
    );

    // Subtle pine branch accent bottom-right & golden stars
    final pine = Paint()
      ..color = const Color(0xFF059669).withValues(alpha: isDark ? 0.55 : 0.32)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(
        Offset(w - 4, h - 4),
        Offset(w - 14 - i * 8.0, h - 12 - i * 3.0),
        pine,
      );
    }

    // Little falling snowflake dots inside card
    final dotPaint = Paint()
      ..color = (isDark ? Colors.white : LiquidGlassPalette.primaryPurple)
          .withValues(alpha: isDark ? 0.25 : 0.14);
    for (var i = 0; i < 6; i++) {
      final px = w * (0.25 + i * 0.12);
      final py = h * (0.24 + (i % 3) * 0.26 + math.sin(i) * 0.05);
      canvas.drawCircle(Offset(px, py), i.isEven ? 2.1 : 1.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GamesWinterDecorPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

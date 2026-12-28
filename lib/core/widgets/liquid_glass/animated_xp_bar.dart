import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/seasonal_theme.dart';
import 'liquid_glass_card.dart';

/// Liquid Glass XP progress bar with smooth animated fill, traveling purple
/// sheen glow, and automatic level-up celebration confetti particles.
class AnimatedXPBar extends StatefulWidget {
  final int currentXp;
  final int level;
  final int xpPerLevel;
  final bool isDark;
  final VoidCallback? onTap;

  const AnimatedXPBar({
    super.key,
    required this.currentXp,
    required this.level,
    this.xpPerLevel = 100,
    this.isDark = false,
    this.onTap,
  });

  @override
  State<AnimatedXPBar> createState() => _AnimatedXPBarState();
}

class _AnimatedXPBarState extends State<AnimatedXPBar>
    with TickerProviderStateMixin {
  late AnimationController _sheenController;
  late AnimationController _confettiController;
  bool _showConfetti = false;
  double _prevProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _prevProgress = _computeProgress(widget.currentXp, widget.xpPerLevel);
    _sheenController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _showConfetti = false);
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LiquidGlassMotion.shouldPauseAnimations(context)) {
      if (_sheenController.isAnimating) _sheenController.stop();
    } else if (!_sheenController.isAnimating) {
      _sheenController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedXPBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prevProgress = _computeProgress(oldWidget.currentXp, oldWidget.xpPerLevel);
    if (widget.level > oldWidget.level &&
        !LiquidGlassMotion.shouldPauseAnimations(context)) {
      setState(() => _showConfetti = true);
      _confettiController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _sheenController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  static double _computeProgress(int xp, int xpPerLevel) {
    final safeStep = math.max(1, xpPerLevel);
    final remainder = xp % safeStep;
    return (remainder / safeStep).clamp(0.06, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final safeStep = math.max(1, widget.xpPerLevel);
    final xpInLevel = widget.currentXp % safeStep;
    final xpRemaining = math.max(0, safeStep - xpInLevel);
    final targetProgress = _computeProgress(widget.currentXp, safeStep);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final inkColor = widget.isDark ? Colors.white : LiquidGlassPalette.darkText;
    final subColor = widget.isDark
        ? LiquidGlassPalette.lavender
        : LiquidGlassPalette.royalPurple;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        LiquidGlassCard(
          onTap: widget.onTap,
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 11),
          borderRadius: 22,
          blurSigma: 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [
                          LiquidGlassPalette.primaryPurple,
                          LiquidGlassPalette.royalPurple,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: LiquidGlassPalette.primaryPurple
                              .withValues(alpha: 0.36),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        'XP',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Keyingi darajaga $xpRemaining XP qoldi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: inkColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$xpInLevel / $safeStep XP',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: subColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 8.5,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: widget.isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : LiquidGlassPalette.lavender
                                .withValues(alpha: 0.28),
                      ),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: disableAnim ? targetProgress : _prevProgress,
                          end: targetProgress,
                        ),
                        duration: disableAnim
                            ? Duration.zero
                            : const Duration(milliseconds: 520),
                        curve: Curves.easeOutCubic,
                        builder: (context, frac, _) {
                          final maxW = constraints.maxWidth.isFinite
                              ? constraints.maxWidth
                              : 0.0;
                          final minW = maxW < 10.0 ? maxW : 10.0;
                          final fillW = (maxW * frac).clamp(minW, maxW).toDouble();
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: fillW,
                              height: 8.5,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: const LinearGradient(
                                  colors: [
                                    LiquidGlassPalette.royalPurple,
                                    LiquidGlassPalette.primaryPurple,
                                    LiquidGlassPalette.lavender,
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: LiquidGlassPalette.primaryPurple
                                        .withValues(alpha: 0.48),
                                    blurRadius: 8,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: AnimatedBuilder(
                                  animation: _sheenController,
                                  builder: (context, _) {
                                    final x =
                                        -1.2 + _sheenController.value * 2.4;
                                    return FractionalTranslation(
                                      translation: Offset(x, 0),
                                      child: Container(
                                        width: 28,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              Colors.transparent,
                                              Colors.white
                                                  .withValues(alpha: 0.46),
                                              Colors.transparent,
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        if (_showConfetti)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _confettiController,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _LevelUpConfettiPainter(
                      progress: _confettiController.value,
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _LevelUpConfettiPainter extends CustomPainter {
  final double progress;
  const _LevelUpConfettiPainter({required this.progress});

  static const _colors = [
    LiquidGlassPalette.gold,
    LiquidGlassPalette.primaryPurple,
    LiquidGlassPalette.emerald,
    LiquidGlassPalette.lavender,
    Color(0xFFF472B6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = (1.0 - progress).clamp(0.0, 1.0);
    if (alpha <= 0.01) return;
    final paint = Paint()..style = PaintingStyle.fill;
    final origin = Offset(size.width * 0.5, size.height * 0.4);

    for (var i = 0; i < 16; i++) {
      final angle = (i / 16.0) * math.pi * 2;
      final dist =
          (18 + (i % 4) * 14) * Curves.easeOutCubic.transform(progress);
      final drop = progress * progress * 24;
      final p = Offset(
        origin.dx + math.cos(angle) * dist,
        origin.dy + math.sin(angle) * dist * 0.65 + drop,
      );
      paint.color = _colors[i % _colors.length].withValues(alpha: alpha);
      canvas.drawCircle(p, 2.8, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LevelUpConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

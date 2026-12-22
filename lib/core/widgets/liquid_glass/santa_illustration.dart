import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/seasonal_theme.dart';

/// Real transparent 3D Santa Claus illustration loaded from
/// `assets/images/new_year/santa_3d.png`, paired with gentle floating bob
/// motion, twinkling golden stars, and warm light aura around his gift box.
class SantaIllustration extends StatefulWidget {
  final double height;
  final bool animate;
  final String heroTag;

  const SantaIllustration({
    super.key,
    this.height = 148,
    this.animate = true,
    this.heroTag = 'new-year-santa-3d',
  });

  static const String assetPath = 'assets/images/new_year/santa_3d.png';

  @override
  State<SantaIllustration> createState() => _SantaIllustrationState();
}

class _SantaIllustrationState extends State<SantaIllustration>
    with SingleTickerProviderStateMixin {
  late AnimationController _floatController;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pause =
        !widget.animate || LiquidGlassMotion.shouldPauseAnimations(context);
    if (pause) {
      if (_floatController.isAnimating) _floatController.stop();
    } else if (!_floatController.isAnimating) {
      _floatController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.height * (486.0 / 512.0) * 1.18;
    return RepaintBoundary(
      child: SizedBox(
        width: w,
        height: widget.height + 10,
        child: AnimatedBuilder(
          animation: _floatController,
          builder: (context, child) {
            final t = _floatController.value;
            final bobY = math.sin(t * math.pi) * -4.0;
            final tilt = math.sin(t * math.pi) * 0.015;
            return Transform.translate(
              offset: Offset(0, bobY),
              child: Transform.rotate(
                angle: tilt,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    // Warm golden aura glow behind Santa & gift box
                    Positioned(
                      bottom: 8,
                      child: Container(
                        width: widget.height * 0.72,
                        height: widget.height * 0.55,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              LiquidGlassPalette.gold
                                  .withValues(alpha: 0.34 + t * 0.14),
                              LiquidGlassPalette.primaryPurple
                                  .withValues(alpha: 0.16),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Twinkling decorative star accents
                    Positioned(
                      top: 10,
                      left: 6,
                      child: _StarSparkle(
                        size: 14,
                        opacity: 0.65 + 0.35 * math.cos(t * math.pi * 2),
                      ),
                    ),
                    Positioned(
                      top: 18,
                      right: 4,
                      child: _StarSparkle(
                        size: 11,
                        opacity: 0.60 + 0.40 * math.sin(t * math.pi * 2),
                      ),
                    ),
                    Positioned(
                      bottom: 22,
                      right: 0,
                      child: _StarSparkle(
                        size: 12,
                        opacity: 0.55 + 0.45 * math.sin(t * math.pi * 2 + 1.2),
                      ),
                    ),
                    child!,
                  ],
                ),
              ),
            );
          },
          child: Semantics(
            image: true,
            label: 'Yangi yil Qorbobo sovg‘a bilan',
            child: Image.asset(
              SantaIllustration.assetPath,
              height: widget.height,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}

class _StarSparkle extends StatelessWidget {
  final double size;
  final double opacity;

  const _StarSparkle({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity.clamp(0.25, 1.0),
      child: Icon(
        Icons.auto_awesome_rounded,
        size: size,
        color: LiquidGlassPalette.gold,
      ),
    );
  }
}

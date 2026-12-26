import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/families_policy.dart';
import '../../../core/theme/seasonal_theme.dart';
import '../../../core/widgets/liquid_glass/santa_illustration.dart';
import '../../../core/widgets/new_year_decor.dart';

/// "Premium darslar" Hero Card on KidsHomeScreen
/// Placed between "Bugungi vazifalar" and "O'yinlar"
class ProLessonsCard extends StatefulWidget {
  final bool isPro;
  final double progress; // 0.0 to 1.0
  final Animation<double>? seasonalAnimation;
  final bool? seasonalDecorationsEnabled;

  const ProLessonsCard({
    super.key,
    required this.isPro,
    this.progress = 0.2,
    this.seasonalAnimation,
    this.seasonalDecorationsEnabled,
  });

  @override
  State<ProLessonsCard> createState() => _ProLessonsCardState();
}

class _ProLessonsCardState extends State<ProLessonsCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;
  bool _isPressed = false;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LiquidGlassMotion.shouldPauseAnimations(context)) {
      if (_shimmerController.isAnimating) _shimmerController.stop();
    } else if (!_shimmerController.isAnimating) {
      _shimmerController.repeat();
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final showSeasonalDecor =
        widget.seasonalDecorationsEnabled ?? SeasonalTheme.isNewYear;
    final targetScale = _isPressed ? 0.97 : (_isHovered ? 1.01 : 1.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedScale(
        scale: disableAnim ? 1.0 : targetScale,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: GestureDetector(
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTapCancel: () => setState(() => _isPressed = false),
          onTap: () {
            HapticFeedback.lightImpact();
            context.push('/kids/pro-lessons');
          },
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: LinearGradient(
                colors: showSeasonalDecor
                    ? const [
                        Color(0xFF14184E), // Winter Midnight Indigo
                        Color(0xFF4C1D7A), // Festive Royal Plum
                        Color(0xFF7D164A), // New Year Velvet Berry
                      ]
                    : const [
                        Color(0xFF1A0B3B),
                        Color(0xFF42147D),
                        Color(0xFF280D57),
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: showSeasonalDecor
                    ? LiquidGlassPalette.gold.withValues(alpha: 0.78)
                    : const Color(0xFFFFD700).withValues(alpha: 0.65),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6B21A8).withValues(alpha: 0.42),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.16),
                  blurRadius: 16,
                  offset: const Offset(0, 2),
                ),
                if (showSeasonalDecor)
                  BoxShadow(
                    color: LiquidGlassPalette.gold.withValues(alpha: 0.24),
                    blurRadius: 20,
                    spreadRadius: 0.5,
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: Stack(
                children: [
                  if (!disableAnim)
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _shimmerController,
                        builder: (context, _) {
                          return FractionallySizedBox(
                            alignment: Alignment(
                                -2.0 + _shimmerController.value * 4.0, 0),
                            widthFactor: 0.42,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    const Color(0xFFFFD700)
                                        .withValues(alpha: 0.14),
                                    Colors.white.withValues(alpha: 0.10),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  if (showSeasonalDecor) ...[
                    Positioned.fill(
                      child: NewYearDecorCanvas(
                        style: NewYearDecorStyle.premiumCard,
                        animation: widget.seasonalAnimation,
                        animate:
                            !disableAnim && widget.seasonalAnimation != null,
                        compact: MediaQuery.sizeOf(context).width <= 390,
                      ),
                    ),
                    // Pine branch & festive fairy lights garland
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 36,
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _FestiveGarlandPainter(),
                        ),
                      ),
                    ),
                    // Miniature 3D Santa cheering smoothly inside top-right winter sky
                    Positioned(
                      right: 12,
                      top: 38,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: 0.90,
                          child: Image.asset(
                            SantaIllustration.assetPath,
                            height: 58,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Bar: Crown Badge + "Max talab qilinadi" indicator
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFFFD700),
                                        Color(0xFFF59E0B)
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFFFD700)
                                            .withValues(alpha: 0.4),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('👑',
                                          style: TextStyle(fontSize: 12)),
                                      const SizedBox(width: 5),
                                      const Text(
                                        'PREMIUM DARSLAR',
                                        style: TextStyle(
                                          color: Color(0xFF581C87),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                      if (showSeasonalDecor) ...[
                                        const SizedBox(width: 2),
                                        const NewYearSantaHat(),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (!widget.isPro && !FamiliesPolicy.hidePurchases) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.lock_rounded,
                                            size: 12, color: Color(0xFFFFD700)),
                                        SizedBox(width: 4),
                                        Text(
                                          'Max talab qilinadi',
                                          style: TextStyle(
                                            color: Color(0xFFFFE082),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Title & Categories description
                        const Text(
                          'Premium darslar',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'SAT tayyorlov · Mental arifmetika',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Bottom Row: Free vs Pro CTA and Progress
                        if (widget.isPro) ...[
                          // Progress bar for Pro users
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Umumiy o‘zlashtirish',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${(widget.progress * 100).toInt()}%',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFFFD700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: widget.progress,
                              minHeight: 6,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.15),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFFFFD700)),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Flexible(
                                child: Text(
                                  'Davom ettirish',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.95),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.arrow_forward_rounded,
                                  color: Colors.white, size: 16),
                            ],
                          ),
                        ] else if (FamiliesPolicy.hidePurchases) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Xalqaro SAT va super tezkor hisoblash sirlari',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.8),
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Davom ettirish',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.95),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.arrow_forward_rounded,
                                        color: Colors.white, size: 16),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          // Free User: Lock & Gold "Pro sotib oling" CTA button
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Xalqaro SAT va super tezkor hisoblash sirlari',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.75),
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ElevatedButton(
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    context.push('/kids/pro-lessons');
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFB800),
                                    foregroundColor: const Color(0xFF4C1D95),
                                    elevation: 3,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.lock_open_rounded,
                                          size: 14, color: Color(0xFF4C1D95)),
                                      SizedBox(width: 4),
                                      Text(
                                        'Max olish',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF4C1D95),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FestiveGarlandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    // Soft frosty snow sheen at top rim
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, 16),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.28),
            const Color(0xFFDDF3FF).withValues(alpha: 0.08),
            Colors.transparent,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 0, w, 16)),
    );
    // Pine sprigs left & right corners
    final pine = Paint()
      ..color = const Color(0xFF047857).withValues(alpha: 0.85)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(Offset(0, 4), Offset(10 + i * 9.0, 14 + i * 2.5), pine);
      canvas.drawLine(
          Offset(w, 4), Offset(w - 10 - i * 9.0, 14 + i * 2.5), pine);
    }
    // Delicate glowing fairy light bulbs
    const bulbs = [
      LiquidGlassPalette.gold,
      Color(0xFF38BDF8),
      Color(0xFFF43F5E),
      LiquidGlassPalette.emerald,
    ];
    for (var i = 1; i <= 7; i++) {
      final t = i / 8.0;
      final bx = w * t;
      final by = 11 + math.sin(t * math.pi * 3) * 4.5;
      final c = bulbs[i % bulbs.length];
      canvas.drawCircle(
          Offset(bx, by), 5.0, Paint()..color = c.withValues(alpha: 0.24));
      canvas.drawCircle(
          Offset(bx, by), 2.1, Paint()..color = c.withValues(alpha: 0.92));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

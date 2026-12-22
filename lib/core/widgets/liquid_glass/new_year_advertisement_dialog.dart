import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/seasonal_theme.dart';
import 'premium_glass_button.dart';
import 'reward_podium.dart';
import 'santa_illustration.dart';
import 'snowfall_and_background.dart';

/// Frosted Liquid Glass Winter / New Year 2027 Advertisement & Contest Dialog.
///
/// Features:
/// - Blurred dark modal backdrop (`sigma: 14`) + spring scale (`0.85 -> 1.0`)
/// - Protruding 3D [SantaIllustration] above the top card edge
/// - Midnight Blue (`#101B3D`) & Winter Purple (`#39217C`) frosted glass panel
/// - Animated subtle gold border glow, top snow cap, pine branches & fairy lights
/// - Lightweight [SnowfallOverlay] and one-shot entrance gold confetti burst
/// - Dynamic title, body, badge, countdown timer, [RewardPodium] (or offer pricing),
///   primary [PremiumGlassButton], optional secondary action, auto-close progress
///   bar, and `44x44` circular glass close button (`X`).

class NewYearAdvertisementDialog extends StatefulWidget {
  final String badgeLabel;
  final String title;
  final String subtitle;
  final List<PodiumRewardEntry>? podiumEntries;
  final bool showPodium;
  final String primaryButtonLabel;
  final VoidCallback? onPrimaryPressed;
  final String? secondaryButtonLabel;
  final VoidCallback? onSecondaryPressed;
  final bool showCloseButton;
  final VoidCallback? onClose;
  final Widget? timerWidget;
  final Widget? priceWidget;
  final Widget? autoCloseCaption;
  final Widget? autoCloseProgressBar;
  final Widget? effectsOverlay;
  final Color? titleColor;
  final Color? subtitleColor;
  final bool? seasonalOverride;
  final double maxWidth;

  const NewYearAdvertisementDialog({
    super.key,
    this.badgeLabel = '✨ YANGI YIL 2027',
    this.title = '2027-yilning eng katta matematika musobaqasi!',
    this.subtitle =
        'Har kuni misol yechib XP va coin yig‘ing. Top-3 g‘oliblarni maxsus Yangi yil sovrinlari kutmoqda!',
    this.podiumEntries = PodiumRewardEntry.defaultNewYear2027,
    this.showPodium = true,
    this.primaryButtonLabel = 'Reytingga o‘tish 🚀',
    this.onPrimaryPressed,
    this.secondaryButtonLabel,
    this.onSecondaryPressed,
    this.showCloseButton = true,
    this.onClose,
    this.timerWidget,
    this.priceWidget,
    this.autoCloseCaption,
    this.autoCloseProgressBar,
    this.effectsOverlay,
    this.titleColor,
    this.subtitleColor,
    this.seasonalOverride,
    this.maxWidth = 420,
  });

  @override
  State<NewYearAdvertisementDialog> createState() =>
      _NewYearAdvertisementDialogState();
}

class _NewYearAdvertisementDialogState extends State<NewYearAdvertisementDialog>
    with TickerProviderStateMixin {
  late AnimationController _entranceController;
  late AnimationController _borderGlowController;
  late AnimationController _confettiController;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _borderGlowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pause = LiquidGlassMotion.shouldPauseAnimations(context);
    if (pause) {
      _entranceController.value = 1.0;
      _confettiController.value = 1.0;
      if (_borderGlowController.isAnimating) _borderGlowController.stop();
    } else {
      if (_entranceController.status == AnimationStatus.dismissed) {
        _entranceController.forward();
      }
      if (_confettiController.status == AnimationStatus.dismissed) {
        _confettiController.forward();
      }
      if (!_borderGlowController.isAnimating) {
        _borderGlowController.repeat();
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _borderGlowController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  void _handleClose() {
    HapticFeedback.selectionClick();
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context, rootNavigator: true).maybePop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final isNewYear = SeasonalTheme.resolve(
      context,
      override: widget.seasonalOverride,
    );
    final isNarrow = screen.width < 360;
    final isCompactH = screen.height < 740;
    final santaHeight = isNarrow || isCompactH ? 104.0 : 132.0;
    final topOverlapReserve = isNewYear ? (santaHeight * 0.46) : 12.0;

    return SafeArea(
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 12 : 18,
            vertical: 12,
          ),
          child: AnimatedBuilder(
            animation: _entranceController,
            builder: (context, child) {
              final curved = Curves.easeOutBack.transform(
                _entranceController.value.clamp(0.0, 1.0),
              );
              final fade = Curves.easeOut.transform(
                _entranceController.value.clamp(0.0, 1.0),
              );
              final scale = 0.85 + 0.15 * curved;
              return Opacity(
                opacity: fade,
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: widget.maxWidth,
                maxHeight: screen.height * 0.90,
              ),
              child: Material(
                color: Colors.transparent,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: topOverlapReserve),
                      child: AnimatedBuilder(
                        animation: _borderGlowController,
                        builder: (context, cardChild) {
                          final pulse = 0.5 +
                              0.5 *
                                  math.sin(
                                    _borderGlowController.value * math.pi * 2,
                                  );
                          return Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.52),
                                  blurRadius: 34,
                                  offset: const Offset(0, 16),
                                ),
                                BoxShadow(
                                  color: LiquidGlassPalette.gold.withValues(
                                    alpha: 0.18 + 0.10 * pulse,
                                  ),
                                  blurRadius: 24,
                                  spreadRadius: 1,
                                ),
                              ],
                              border: Border.all(
                                color: Color.lerp(
                                      LiquidGlassPalette.gold
                                          .withValues(alpha: 0.52),
                                      const Color(0xFFFFE58F)
                                          .withValues(alpha: 0.82),
                                      pulse,
                                    ) ??
                                    LiquidGlassPalette.gold,
                                width: 1.75,
                              ),
                            ),
                            child: cardChild,
                          );
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(27),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xF0101B3D),
                                    Color(0xEB221C58),
                                    Color(0xEE39217C),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Stack(
                                children: [
                                  if (isNewYear) ...[
                                    const Positioned.fill(
                                      child: SnowfallOverlay(
                                        isDark: true,
                                        flakeCount: 24,
                                        opacity: 0.60,
                                      ),
                                    ),
                                    // Top snow cap + subtle pine ornaments + fairy lights
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      height: 54,
                                      child: IgnorePointer(
                                        child: CustomPaint(
                                          painter: _WinterTopDecorPainter(),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (widget.effectsOverlay != null)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: widget.effectsOverlay!,
                                      ),
                                    ),
                                  if (_confettiController.isAnimating)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: AnimatedBuilder(
                                          animation: _confettiController,
                                          builder: (context, _) {
                                            return CustomPaint(
                                              painter: _GoldBurstPainter(
                                                progress:
                                                    _confettiController.value,
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  SingleChildScrollView(
                                    padding: EdgeInsets.fromLTRB(
                                      isNarrow ? 16 : 22,
                                      isNewYear
                                          ? (santaHeight * 0.50 +
                                              (isCompactH ? 8 : 16))
                                          : 22,
                                      isNarrow ? 16 : 22,
                                      isCompactH ? 12 : 20,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 13,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFFFFE066),
                                                LiquidGlassPalette.gold,
                                              ],
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            boxShadow: [
                                              BoxShadow(
                                                color: LiquidGlassPalette.gold
                                                    .withValues(alpha: 0.36),
                                                blurRadius: 12,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: Text(
                                            widget.badgeLabel,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontFamily: 'Nunito',
                                              color:
                                                  LiquidGlassPalette.darkText,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.45,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          widget.title,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: 'Nunito',
                                            color: widget.titleColor ??
                                                Colors.white,
                                            fontSize: isNarrow ? 18 : 20.5,
                                            fontWeight: FontWeight.w900,
                                            height: 1.22,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          widget.subtitle,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: 'Nunito',
                                            color: widget.subtitleColor ??
                                                Colors.white
                                                    .withValues(alpha: 0.86),
                                            fontSize: isNarrow ? 12.5 : 13.5,
                                            fontWeight: FontWeight.w600,
                                            height: 1.42,
                                          ),
                                        ),
                                        if (widget.timerWidget != null) ...[
                                          const SizedBox(height: 14),
                                          widget.timerWidget!,
                                        ],
                                        if (widget.priceWidget != null) ...[
                                          const SizedBox(height: 14),
                                          widget.priceWidget!,
                                        ],
                                        if (widget.showPodium &&
                                            (widget.podiumEntries?.isNotEmpty ??
                                                false)) ...[
                                          SizedBox(
                                              height: isCompactH ? 10 : 16),
                                          Container(
                                            padding: const EdgeInsets.fromLTRB(
                                                12, 10, 12, 10),
                                            decoration: BoxDecoration(
                                              color: Colors.white
                                                  .withValues(alpha: 0.08),
                                              borderRadius:
                                                  BorderRadius.circular(22),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.16),
                                              ),
                                            ),
                                            child: RewardPodium(
                                              entries: widget.podiumEntries!,
                                            ),
                                          ),
                                        ],
                                        SizedBox(height: isCompactH ? 12 : 18),
                                        PremiumGlassButton(
                                          label: widget.primaryButtonLabel,
                                          height: isCompactH ? 46 : 50,
                                          borderRadius: 18,
                                          onPressed: () {
                                            if (widget.onPrimaryPressed !=
                                                null) {
                                              widget.onPrimaryPressed!();
                                            } else {
                                              Navigator.of(
                                                context,
                                                rootNavigator: true,
                                              ).maybePop(true);
                                            }
                                          },
                                        ),
                                        if (widget.secondaryButtonLabel !=
                                                null &&
                                            widget.secondaryButtonLabel!
                                                .trim()
                                                .isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          SizedBox(
                                            width: double.infinity,
                                            height: 40,
                                            child: TextButton(
                                              onPressed:
                                                  widget.onSecondaryPressed ??
                                                      _handleClose,
                                              child: Text(
                                                widget.secondaryButtonLabel!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Nunito',
                                                  color: Colors.white
                                                      .withValues(alpha: 0.85),
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                        if (widget.autoCloseCaption !=
                                            null) ...[
                                          const SizedBox(height: 6),
                                          widget.autoCloseCaption!,
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (widget.showCloseButton)
                                    Positioned(
                                      top: 10,
                                      right: 10,
                                      child: Semantics(
                                        button: true,
                                        label: 'Yopish',
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            onTap: _handleClose,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            child: Container(
                                              width: 44,
                                              height: 44,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Colors.white
                                                    .withValues(alpha: 0.14),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.28),
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.close_rounded,
                                                color: Colors.white,
                                                size: 21,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (widget.autoCloseProgressBar != null)
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: widget.autoCloseProgressBar!,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Protruding 3D Santa popping cleanly out of the top edge
                    if (isNewYear)
                      Positioned(
                        top: 0,
                        child: IgnorePointer(
                          child: SantaIllustration(height: santaHeight),
                        ),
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

class _WinterTopDecorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;

    // 1. Soft top snow cap waves
    final snowPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, 16)
      ..quadraticBezierTo(w * 0.86, 26, w * 0.72, 14)
      ..quadraticBezierTo(w * 0.56, 5, w * 0.42, 18)
      ..quadraticBezierTo(w * 0.24, 28, w * 0.10, 14)
      ..quadraticBezierTo(w * 0.04, 10, 0, 16)
      ..close();
    canvas.drawPath(
      snowPath,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.26),
            LiquidGlassPalette.iceBlue.withValues(alpha: 0.14),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 0, w, 28)),
    );

    // 2. Subtle corner pine needles & festive fairy lights
    final pinePaint = Paint()
      ..color = const Color(0xFF065F46).withValues(alpha: 0.85)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < 4; i++) {
      final lx = 8.0 + i * 11.0;
      canvas.drawLine(Offset(0, 6), Offset(lx + 10, 18 + i * 3.0), pinePaint);
    }

    // String garland lights along upper edge
    final wirePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    final wirePath = Path()
      ..moveTo(0, 14)
      ..quadraticBezierTo(w * 0.25, 29, w * 0.5, 16)
      ..quadraticBezierTo(w * 0.75, 29, w, 14);
    canvas.drawPath(wirePath, wirePaint);

    const bulbColors = [
      LiquidGlassPalette.gold,
      Color(0xFF38BDF8),
      Color(0xFFF43F5E),
      LiquidGlassPalette.emerald,
    ];
    for (var i = 1; i <= 7; i++) {
      if (i == 4) continue; // Keep space behind Santa clean
      final t = i / 8.0;
      final bx = w * t;
      final by = 15 + math.sin(t * math.pi * 2) * 8.0;
      final c = bulbColors[i % bulbColors.length];
      canvas.drawCircle(
        Offset(bx, by),
        6.5,
        Paint()..color = c.withValues(alpha: 0.22),
      );
      canvas.drawCircle(
        Offset(bx, by),
        2.6,
        Paint()..color = c.withValues(alpha: 0.92),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GoldBurstPainter extends CustomPainter {
  final double progress;
  const _GoldBurstPainter({required this.progress});

  static const _colors = [
    LiquidGlassPalette.gold,
    Color(0xFFFFE58F),
    LiquidGlassPalette.lavender,
    LiquidGlassPalette.iceBlue,
    LiquidGlassPalette.emerald,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = (1.0 - progress).clamp(0.0, 1.0);
    if (alpha <= 0.01) return;
    final paint = Paint()..style = PaintingStyle.fill;
    final origin = Offset(size.width * 0.5, size.height * 0.22);

    for (var i = 0; i < 20; i++) {
      final angle = (i / 20.0) * math.pi * 2;
      final radius =
          (30 + (i % 5) * 26) * Curves.easeOutCubic.transform(progress);
      final drop = progress * progress * 55;
      final pos = Offset(
        origin.dx + math.cos(angle) * radius,
        origin.dy + math.sin(angle) * radius * 0.72 + drop,
      );
      paint.color = _colors[i % _colors.length].withValues(alpha: alpha * 0.85);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: pos, width: 6, height: 3.2),
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GoldBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

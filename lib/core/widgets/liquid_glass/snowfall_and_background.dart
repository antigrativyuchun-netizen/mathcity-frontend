import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme/seasonal_theme.dart';

/// Lightweight non-blocking snowfall overlay rendered via [CustomPaint] inside a
/// [RepaintBoundary]. Automatically pauses when the app moves to the background,
/// when reduced-motion is enabled, or on low-power mode.
class SnowfallOverlay extends ConsumerStatefulWidget {
  final int flakeCount;
  final double opacity;
  final bool isDark;
  final bool enabled;
  final bool lowPowerFallback;

  /// Paints a deterministic static winter scatter in golden/test builds when
  /// continuous tickers are disabled so visual screenshots still show snow.
  final bool staticPreviewWhenPaused;

  const SnowfallOverlay({
    super.key,
    this.flakeCount = 28,
    this.opacity = 0.72,
    this.isDark = false,
    this.enabled = true,
    this.lowPowerFallback = false,
    this.staticPreviewWhenPaused = true,
  });

  @override
  ConsumerState<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends ConsumerState<SnowfallOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant SnowfallOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.lowPowerFallback != widget.lowPowerFallback) {
      _syncTicker();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncTicker();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      if (_controller.isAnimating) _controller.stop();
    }
  }

  void _syncTicker() {
    final shouldPause = !widget.enabled ||
        widget.lowPowerFallback ||
        LiquidGlassMotion.shouldPauseAnimations(context, ref: ref);
    if (shouldPause) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    final paused = LiquidGlassMotion.shouldPauseAnimations(context, ref: ref) ||
        widget.lowPowerFallback;
    if (paused && !widget.staticPreviewWhenPaused) {
      return const SizedBox.shrink();
    }

    final effectiveCount = widget.lowPowerFallback
        ? (widget.flakeCount ~/ 2).clamp(8, 20)
        : widget.flakeCount;

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _SnowfallPainter(
                progress: paused ? 0.27 : _controller.value,
                flakeCount: effectiveCount,
                opacity: widget.opacity,
                isDark: widget.isDark,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _SnowfallPainter extends CustomPainter {
  final double progress;
  final int flakeCount;
  final double opacity;
  final bool isDark;

  const _SnowfallPainter({
    required this.progress,
    required this.flakeCount,
    required this.opacity,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < flakeCount; i++) {
      // Deterministic pseudo-random distribution without allocating lists
      final seedX = ((i * 73 + 19) % 100) / 100.0;
      final seedY = ((i * 41 + 7) % 100) / 100.0;
      final speed = 0.75 + ((i * 17) % 5) * 0.22;
      final radius = 1.3 + ((i * 13) % 4) * 0.75;
      final phase = (i * 0.87);

      final yFrac = (seedY + progress * speed) % 1.0;
      final sway = math.sin((progress * math.pi * 4) + phase) * 10.0;
      final x = (seedX * w + sway).clamp(0.0, w);
      final y = yFrac * h;

      final flakeAlpha = ((0.28 + ((i % 4) * 0.14)) * opacity).clamp(0.08, 0.9);
      paint.color = (isDark ? Colors.white : const Color(0xFFFFFFFF))
          .withValues(alpha: flakeAlpha);
      canvas.drawCircle(Offset(x, y), radius, paint);

      // Subtle soft halo around larger snowflakes
      if (radius >= 2.5) {
        paint.color =
            (isDark ? LiquidGlassPalette.iceBlue : LiquidGlassPalette.lavender)
                .withValues(alpha: flakeAlpha * 0.22);
        canvas.drawCircle(Offset(x, y), radius * 1.9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SnowfallPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.flakeCount != flakeCount ||
      oldDelegate.opacity != opacity ||
      oldDelegate.isDark != isDark;
}

/// Winter & Liquid Glass ambient dashboard background featuring:
/// - Slow shifting Aurora Gradient (Snow White / Ice Blue / Lavender in light,
///   Midnight Navy / Deep Winter Purple in dark)
/// - Faint floating math symbols (`π, √, +, ÷, ×`) with crisp legibility
/// - Optional seasonal [SnowfallOverlay] controlled by [SeasonalTheme].
class NewYearBackground extends ConsumerStatefulWidget {
  final bool isDark;
  final bool? seasonalOverride;
  final bool lowPowerFallback;
  final bool animateAurora;
  final Widget? child;

  const NewYearBackground({
    super.key,
    required this.isDark,
    this.seasonalOverride,
    this.lowPowerFallback = false,
    this.animateAurora = false,
    this.child,
  });

  @override
  ConsumerState<NewYearBackground> createState() => _NewYearBackgroundState();
}

class _NewYearBackgroundState extends ConsumerState<NewYearBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _auroraController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auroraController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 26),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant NewYearBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lowPowerFallback != widget.lowPowerFallback) {
      _syncTicker();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncTicker();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      if (_auroraController.isAnimating) _auroraController.stop();
    }
  }

  void _syncTicker() {
    final shouldPause = !widget.animateAurora ||
        widget.lowPowerFallback ||
        LiquidGlassMotion.shouldPauseAnimations(context, ref: ref);
    if (shouldPause) {
      if (_auroraController.isAnimating) _auroraController.stop();
    } else if (!_auroraController.isAnimating) {
      _auroraController.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auroraController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showSnow = SeasonalTheme.resolve(
      context,
      override: widget.seasonalOverride,
    );
    final paused = !widget.animateAurora ||
        LiquidGlassMotion.shouldPauseAnimations(context, ref: ref) ||
        widget.lowPowerFallback;

    final layer = Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _auroraController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _AuroraMathPainter(
                    progress: paused ? 0.18 : _auroraController.value,
                    isDark: widget.isDark,
                  ),
                  size: Size.infinite,
                );
              },
            ),
          ),
        ),
        if (showSnow && !LiquidGlassMotion.limitedDevice)
          SnowfallOverlay(
            isDark: widget.isDark,
            flakeCount: widget.isDark ? 18 : 14,
            opacity: widget.isDark ? 0.55 : 0.62,
            lowPowerFallback: widget.lowPowerFallback,
          ),
        if (widget.child != null) widget.child!,
      ],
    );

    return layer;
  }
}

class _AuroraMathPainter extends CustomPainter {
  final double progress;
  final bool isDark;

  const _AuroraMathPainter({
    required this.progress,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;

    final baseRect = Offset.zero & size;
    final baseGrad = isDark
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF081410),
              Color(0xFF0D1E18),
              Color(0xFF091813),
            ],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFF5FAF7),
              Color(0xFFF5FAF7),
              Color(0xFFEBF5EF),
            ],
          );
    canvas.drawRect(
        baseRect, Paint()..shader = baseGrad.createShader(baseRect));

    if (LiquidGlassMotion.limitedDevice) return;

    final swayX = math.sin(progress * math.pi * 2) * (w * 0.05);
    final swayY = math.cos(progress * math.pi * 2) * (h * 0.03);

    // Subtle Warm Atelier emerald mist orb 1 (top-right)
    final orb1Center = Offset(w * 0.85 + swayX, h * 0.12 + swayY);
    final orb1R = w * 0.65;
    canvas.drawCircle(
      orb1Center,
      orb1R,
      Paint()
        ..shader = RadialGradient(
          colors: isDark
              ? [
                  const Color(0xFF047857).withValues(alpha: 0.22),
                  Colors.transparent,
                ]
              : [
                  const Color(0xFFD1FAE5).withValues(alpha: 0.34),
                  Colors.transparent,
                ],
        ).createShader(Rect.fromCircle(center: orb1Center, radius: orb1R)),
    );

    // Subtle Warm Atelier warm mint orb 2 (lower-left)
    final orb2Center = Offset(w * 0.15 - swayX, h * 0.72 - swayY);
    final orb2R = w * 0.58;
    canvas.drawCircle(
      orb2Center,
      orb2R,
      Paint()
        ..shader = RadialGradient(
          colors: isDark
              ? [
                  const Color(0xFF064E3B).withValues(alpha: 0.20),
                  Colors.transparent,
                ]
              : [
                  const Color(0xFFEBF5EF).withValues(alpha: 0.55),
                  Colors.transparent,
                ],
        ).createShader(Rect.fromCircle(center: orb2Center, radius: orb2R)),
    );
  }

  @override
  bool shouldRepaint(covariant _AuroraMathPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isDark != isDark;
}

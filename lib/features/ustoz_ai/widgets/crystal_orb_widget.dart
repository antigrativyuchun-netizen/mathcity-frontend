import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/seasonal_theme.dart';

/// Animated 3D crystalline math orb for Ustoz AI.
///
/// Performance & battery guards:
/// - Weak phones (`LiquidGlassMotion.limitedDevice`), `lowPowerFallback`, or
///   reduce-motion (`MediaQuery.disableAnimations`) render a static lightweight
///   variant with zero animation ticks.
/// - Automatically pauses when the app is backgrounded, when this route/tab is
///   not visible (`TickerMode` off / `ModalRoute.isCurrent == false`), or when
///   the on-screen keyboard is open (`viewInsets.bottom > 0` / `paused: true`).
class UstozCrystalOrb extends StatefulWidget {
  final double size;
  final bool showMathOrbits;
  final bool lowPowerFallback;
  final bool paused;
  @visibleForTesting
  final bool allowAnimationInTest;

  const UstozCrystalOrb({
    super.key,
    this.size = 152,
    this.showMathOrbits = true,
    this.lowPowerFallback = false,
    this.paused = false,
    this.allowAnimationInTest = false,
  });

  @override
  State<UstozCrystalOrb> createState() => UstozCrystalOrbState();
}

class UstozCrystalOrbState extends State<UstozCrystalOrb>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  bool _appVisible = true;

  @visibleForTesting
  bool get isAnimatingForTest => _controller.isAnimating;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    if (visible != _appVisible) {
      _appVisible = visible;
      _syncAnimationState();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant UstozCrystalOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lowPowerFallback != widget.lowPowerFallback ||
        oldWidget.paused != widget.paused) {
      _syncAnimationState();
    }
  }

  bool _isLightweight(BuildContext context) {
    return widget.lowPowerFallback ||
        LiquidGlassMotion.limitedDevice ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }

  bool _shouldPause(BuildContext context) {
    if (_isLightweight(context)) return true;
    if (widget.paused || !_appVisible) return true;
    if (LiquidGlassMotion.shouldPauseAnimations(
      context,
      allowInTest: widget.allowAnimationInTest,
    )) {
      return true;
    }
    if (!TickerMode.of(context)) return true;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return true;
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return true;
    final view = View.maybeOf(context);
    if (view != null && view.viewInsets.bottom > 0) return true;
    return false;
  }

  void _syncAnimationState() {
    if (!mounted) return;
    final pause = _shouldPause(context);
    if (pause) {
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
    final lightweight = _isLightweight(context);
    final totalSize = widget.showMathOrbits ? widget.size * 1.48 : widget.size;

    if (lightweight) {
      return RepaintBoundary(
        child: SizedBox(
          width: totalSize,
          height: widget.size * 1.22,
          child: CustomPaint(
            painter: _CrystalOrbPainter(
              phase: 0.2,
              orbDiameter: widget.size,
              showOrbits: widget.showMathOrbits,
              lightweight: true,
            ),
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: SizedBox(
        width: totalSize,
        height: widget.size * 1.22,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value * math.pi * 2;
            final tiltY = math.sin(t) * 0.14;
            final tiltX = math.cos(t * 0.5) * 0.08;
            final floatY = math.sin(t) * 3.5;

            final transform = Matrix4.identity()
              ..setEntry(3, 2, 0.0018)
              ..translateByDouble(0.0, floatY, 0.0, 1.0)
              ..rotateY(tiltY)
              ..rotateX(tiltX);

            return Transform(
              alignment: Alignment.center,
              transform: transform,
              child: CustomPaint(
                painter: _CrystalOrbPainter(
                  phase: _controller.value,
                  orbDiameter: widget.size,
                  showOrbits: widget.showMathOrbits,
                  lightweight: false,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CrystalOrbPainter extends CustomPainter {
  final double phase;
  final double orbDiameter;
  final bool showOrbits;
  final bool lightweight;

  const _CrystalOrbPainter({
    required this.phase,
    required this.orbDiameter,
    required this.showOrbits,
    required this.lightweight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.47);
    final r = orbDiameter / 2;
    final angle = phase * math.pi * 2;

    // 3D floating ground shadow (skipped on lightweight phones)
    if (!lightweight) {
      final shadowScale = 1.0 - math.sin(angle) * 0.08;
      final shadowRect = Rect.fromCenter(
        center: Offset(center.dx, center.dy + r * 1.14),
        width: r * 1.26 * shadowScale,
        height: r * 0.24 * shadowScale,
      );
      final shadowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF6D28D9).withValues(alpha: 0.22),
            const Color(0xFF6D28D9).withValues(alpha: 0.06),
            Colors.transparent,
          ],
        ).createShader(shadowRect);
      canvas.drawOval(shadowRect, shadowPaint);

      // Soft lavender-rose ambient aura
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF8B5CF6).withValues(alpha: 0.26),
            const Color(0xFFF472B6).withValues(alpha: 0.12),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 1.44));
      canvas.drawCircle(center, r * 1.44, glowPaint);
    }

    // Back-half of 3D orbital ring + symbols behind the sphere
    if (showOrbits) {
      _drawOrbitRing(canvas, center, r, frontHalf: false);
      _drawOrbitingSymbols(canvas, center, r, angle, frontHalf: false);
    }

    // 3D Sphere base with off-center spherical shading
    final sphereRect = Rect.fromCircle(center: center, radius: r);
    final lightX = lightweight ? -0.35 : -0.35 + math.cos(angle) * 0.10;
    final lightY = lightweight ? -0.45 : -0.45 + math.sin(angle) * 0.08;
    final basePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(lightX, lightY),
        radius: 1.18,
        colors: const [
          Color(0xFFFFFFFF),
          Color(0xFFFCE7F3),
          Color(0xFFDDD6FE),
          Color(0xFFA78BFA),
          Color(0xFF6D28D9),
        ],
        stops: const [0.0, 0.28, 0.58, 0.84, 1.0],
      ).createShader(sphereRect);
    canvas.drawCircle(center, r, basePaint);

    // Clipped internal flowing 3D aurora ribbons & caustics
    canvas.save();
    canvas.clipPath(Path()..addOval(sphereRect));
    final drift = lightweight ? 0.0 : math.sin(angle) * (r * 0.10);
    final drift2 = lightweight ? 0.0 : math.cos(angle) * (r * 0.08);

    _drawRibbon(
      canvas,
      center,
      r,
      yOffset: -r * 0.18 + drift,
      amp: r * 0.36,
      stroke: r * 0.30,
      colors: const [Color(0xFF7C3AED), Color(0xFF6366F1), Color(0xFFA78BFA)],
      alpha: 0.78,
    );
    _drawRibbon(
      canvas,
      center,
      r,
      yOffset: r * 0.07 - drift,
      amp: r * 0.32,
      stroke: r * 0.26,
      colors: const [Color(0xFFF472B6), Color(0xFFEC4899), Color(0xFFF9A8D4)],
      alpha: 0.84,
    );
    if (!lightweight) {
      _drawRibbon(
        canvas,
        center,
        r,
        yOffset: r * 0.32 + drift2,
        amp: r * 0.24,
        stroke: r * 0.21,
        colors: const [Color(0xFF60A5FA), Color(0xFFC084FC), Color(0xFFEDE9FE)],
        alpha: 0.72,
      );

      // Subtle inner depth shadow on bottom-right edge for stronger 3D sphericity
      final innerShade = Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.55, 0.62),
          radius: 0.85,
          colors: [
            const Color(0xFF3B0764).withValues(alpha: 0.28),
            Colors.transparent,
          ],
        ).createShader(sphereRect);
      canvas.drawCircle(center, r, innerShade);
    }

    // Specular primary glass reflection (moves gently with 3D rotation)
    final specCenter = Offset(
      center.dx - r * 0.34 + (lightweight ? 0 : math.cos(angle) * r * 0.05),
      center.dy - r * 0.38 + (lightweight ? 0 : math.sin(angle) * r * 0.04),
    );
    final highlight = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.92),
          Colors.white.withValues(alpha: 0.22),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: specCenter, radius: r * 0.56));
    canvas.drawCircle(specCenter, r * 0.56, highlight);

    // Crisp miniature crescent gleam
    canvas.save();
    canvas.translate(center.dx - r * 0.34, center.dy - r * 0.42);
    canvas.rotate(-0.55);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.34, height: r * 0.14),
      Paint()..color = Colors.white.withValues(alpha: 0.78),
    );
    canvas.restore();
    canvas.restore();

    // Crisp crystalline Fresnel rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.95),
          const Color(0xFFC4B5FD).withValues(alpha: 0.70),
          const Color(0xFFF9A8D4).withValues(alpha: 0.75),
        ],
      ).createShader(sphereRect);
    canvas.drawCircle(center, r - 0.85, rimPaint);

    // Front-half of 3D orbital ring + foreground symbols passing in front of sphere
    if (showOrbits) {
      _drawOrbitRing(canvas, center, r, frontHalf: true);
      _drawOrbitingSymbols(canvas, center, r, angle, frontHalf: true);
    }
  }

  void _drawOrbitRing(
    Canvas canvas,
    Offset center,
    double r, {
    required bool frontHalf,
  }) {
    final orbitPaint = Paint()
      ..color = const Color(0xFF8B5CF6)
          .withValues(alpha: frontHalf ? 0.28 : 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = frontHalf ? 1.3 : 1.0;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.20);
    final oval =
        Rect.fromCenter(center: Offset.zero, width: r * 2.84, height: r * 1.06);
    canvas.drawArc(
      oval,
      frontHalf ? 0.0 : math.pi,
      math.pi,
      false,
      orbitPaint,
    );
    canvas.restore();
  }

  void _drawOrbitingSymbols(
    Canvas canvas,
    Offset center,
    double r,
    double baseAngle, {
    required bool frontHalf,
  }) {
    const items = [('π', 0.0), ('√', 1.57), ('∞', 3.14), ('x²', 4.71)];
    final rx = r * 1.36;
    final ry = r * 0.50;
    const tilt = -0.20;
    final cosT = math.cos(tilt);
    final sinT = math.sin(tilt);

    for (final (sym, offset) in items) {
      final theta = (lightweight ? 0.45 : baseAngle) + offset;
      final sinVal = math.sin(theta);
      final isFront = sinVal >= 0;
      if (isFront != frontHalf) continue;

      final localX = math.cos(theta) * rx;
      final localY = sinVal * ry;
      final rotX = localX * cosT - localY * sinT;
      final rotY = localX * sinT + localY * cosT;
      final depthScale = 0.85 + (sinVal + 1.0) * 0.14;
      final alpha = (0.34 + (sinVal + 1.0) * 0.24).clamp(0.28, 0.82);

      _drawSymbol(
        canvas,
        sym,
        Offset(center.dx + rotX, center.dy + rotY),
        scale: depthScale,
        alpha: alpha,
      );
    }
  }

  void _drawRibbon(
    Canvas canvas,
    Offset center,
    double r, {
    required double yOffset,
    required double amp,
    required double stroke,
    required List<Color> colors,
    required double alpha,
  }) {
    final path = Path()
      ..moveTo(center.dx - r * 1.2, center.dy + yOffset)
      ..cubicTo(
        center.dx - r * 0.45,
        center.dy + yOffset - amp,
        center.dx + r * 0.25,
        center.dy + yOffset + amp,
        center.dx + r * 1.2,
        center.dy + yOffset - amp * 0.35,
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: colors.map((c) => c.withValues(alpha: alpha)).toList(),
      ).createShader(Rect.fromCircle(center: center, radius: r));
    canvas.drawPath(path, paint);
  }

  void _drawSymbol(
    Canvas canvas,
    String text,
    Offset pos, {
    required double scale,
    required double alpha,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: (orbDiameter * 0.095 * scale).clamp(10.0, 16.0),
          fontWeight: FontWeight.w700,
          color: const Color(0xFF6D28D9).withValues(alpha: alpha),
          fontStyle: FontStyle.italic,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _CrystalOrbPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.orbDiameter != orbDiameter ||
      oldDelegate.lightweight != lightweight;
}

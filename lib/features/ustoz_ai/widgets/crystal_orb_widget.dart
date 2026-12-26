import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/seasonal_theme.dart';

/// Iridescent crystal math orb inspired by the Ustoz AI design.
/// Automatically falls back to a lightweight static render on weak phones
/// (`LiquidGlassMotion.limitedDevice`) or when reduce-motion is enabled.
class UstozCrystalOrb extends StatefulWidget {
  final double size;
  final bool showMathOrbits;
  final bool lowPowerFallback;

  const UstozCrystalOrb({
    super.key,
    this.size = 152,
    this.showMathOrbits = true,
    this.lowPowerFallback = false,
  });

  @override
  State<UstozCrystalOrb> createState() => _UstozCrystalOrbState();
}

class _UstozCrystalOrbState extends State<UstozCrystalOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pause = widget.lowPowerFallback ||
        LiquidGlassMotion.shouldPauseAnimations(context);
    if (pause) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lightweight = widget.lowPowerFallback ||
        LiquidGlassMotion.limitedDevice ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final totalSize = widget.showMathOrbits ? widget.size * 1.48 : widget.size;

    if (lightweight) {
      return RepaintBoundary(
        child: SizedBox(
          width: totalSize,
          height: widget.size * 1.16,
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
        height: widget.size * 1.16,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _CrystalOrbPainter(
                phase: _controller.value,
                orbDiameter: widget.size,
                showOrbits: widget.showMathOrbits,
                lightweight: false,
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
    final center = Offset(size.width / 2, size.height / 2);
    final r = orbDiameter / 2;

    // Soft lavender ambient glow underneath (skipped on lightweight phones)
    if (!lightweight) {
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF9B6BFF).withValues(alpha: 0.24),
            const Color(0xFFF472B6).withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 1.42));
      canvas.drawCircle(center, r * 1.42, glowPaint);
    }

    // Subtle orbital math ring + symbols (π, √, ∞, x²)
    if (showOrbits) {
      final orbitPaint = Paint()
        ..color = const Color(0xFF8B5CF6).withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-0.18);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 2.85, height: r * 1.18),
        orbitPaint,
      );
      canvas.restore();

      _drawSymbol(canvas, 'π', Offset(center.dx - r * 1.24, center.dy - r * 0.48));
      _drawSymbol(canvas, '√', Offset(center.dx - r * 1.12, center.dy + r * 0.34));
      _drawSymbol(canvas, '∞', Offset(center.dx + r * 1.15, center.dy - r * 0.28));
      _drawSymbol(canvas, 'x²', Offset(center.dx + r * 1.06, center.dy + r * 0.28));
    }

    // Crystal sphere base
    final sphereRect = Rect.fromCircle(center: center, radius: r);
    final basePaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.45),
        radius: 1.15,
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFFCE7F3),
          Color(0xFFE0E7FF),
          Color(0xFFC4B5FD),
        ],
        stops: [0.0, 0.34, 0.68, 1.0],
      ).createShader(sphereRect);
    canvas.drawCircle(center, r, basePaint);

    // Clipped internal flowing pastel ribbons
    canvas.save();
    canvas.clipPath(Path()..addOval(sphereRect));
    final drift = lightweight ? 0.0 : math.sin(phase * math.pi * 2) * (r * 0.08);

    _drawRibbon(
      canvas,
      center,
      r,
      yOffset: -r * 0.18 + drift,
      amp: r * 0.34,
      stroke: r * 0.30,
      colors: const [Color(0xFF7C3AED), Color(0xFF6366F1), Color(0xFFA78BFA)],
      alpha: 0.78,
    );
    _drawRibbon(
      canvas,
      center,
      r,
      yOffset: r * 0.06 - drift,
      amp: r * 0.30,
      stroke: r * 0.26,
      colors: const [Color(0xFFF472B6), Color(0xFFEC4899), Color(0xFFF9A8D4)],
      alpha: 0.84,
    );
    if (!lightweight) {
      _drawRibbon(
        canvas,
        center,
        r,
        yOffset: r * 0.34 + drift * 0.7,
        amp: r * 0.24,
        stroke: r * 0.20,
        colors: const [Color(0xFF93C5FD), Color(0xFFC084FC), Color(0xFFDDD6FE)],
        alpha: 0.72,
      );
    }

    // Top-left glass specular highlight
    final highlight = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.45, -0.55),
        radius: 0.65,
        colors: [
          Colors.white.withValues(alpha: 0.88),
          Colors.white.withValues(alpha: 0.16),
          Colors.transparent,
        ],
      ).createShader(sphereRect);
    canvas.drawCircle(center, r, highlight);
    canvas.restore();

    // Crisp crystalline rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.95),
          const Color(0xFFC4B5FD).withValues(alpha: 0.65),
          const Color(0xFFF9A8D4).withValues(alpha: 0.7),
        ],
      ).createShader(sphereRect);
    canvas.drawCircle(center, r - 0.8, rimPaint);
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

  void _drawSymbol(Canvas canvas, String text, Offset pos) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: (orbDiameter * 0.09).clamp(10.0, 14.0),
          fontWeight: FontWeight.w600,
          color: const Color(0xFF7C3AED).withValues(alpha: 0.55),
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

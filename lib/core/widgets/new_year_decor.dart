import 'dart:math' as math;

import 'package:flutter/material.dart';

enum NewYearDecorStyle { premiumCard, coinChip }

/// Paint-only decoration canvas. The caller supplies the Home screen's
/// existing animation so the seasonal layer adds no AnimationController.
class NewYearDecorCanvas extends StatelessWidget {
  const NewYearDecorCanvas({
    super.key,
    required this.style,
    this.animation,
    this.animate = false,
    this.compact = false,
  });

  final NewYearDecorStyle style;
  final Animation<double>? animation;
  final bool animate;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Widget canvas(double progress) => CustomPaint(
          painter: _NewYearDecorPainter(
            style: style,
            progress: progress,
            particleCount: compact ? 10 : 14,
          ),
          child: const SizedBox.expand(),
        );

    final Animation<double>? activeAnimation = animate ? animation : null;
    return IgnorePointer(
      child: RepaintBoundary(
        child: activeAnimation == null
            ? canvas(0)
            : AnimatedBuilder(
                animation: activeAnimation,
                builder: (context, _) => canvas(activeAnimation.value),
              ),
      ),
    );
  }
}

/// Overlays only the chip's upper edge; its icon and balance remain unobscured.
class NewYearCoinOverlay extends StatelessWidget {
  const NewYearCoinOverlay({
    super.key,
    required this.child,
    required this.enabled,
    required this.reduceMotion,
    required this.compact,
    this.animation,
  });

  final Widget child;
  final bool enabled;
  final bool reduceMotion;
  final bool compact;
  final Animation<double>? animation;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          child: NewYearDecorCanvas(
            style: NewYearDecorStyle.coinChip,
            animation: animation,
            animate: !reduceMotion,
            compact: compact,
          ),
        ),
      ],
    );
  }
}

class NewYearSantaHat extends StatelessWidget {
  const NewYearSantaHat({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
        child: SizedBox(
          width: 18,
          height: 17,
          child: CustomPaint(painter: _SantaHatPainter()),
        ),
      );
}

class _NewYearDecorPainter extends CustomPainter {
  _NewYearDecorPainter({
    required this.style,
    required this.progress,
    required this.particleCount,
  });

  final NewYearDecorStyle style;
  final double progress;
  final int particleCount;

  static const List<Offset> _particleSeeds = [
    Offset(.08, .22),
    Offset(.19, .54),
    Offset(.28, .34),
    Offset(.37, .78),
    Offset(.46, .48),
    Offset(.55, .19),
    Offset(.64, .64),
    Offset(.73, .34),
    Offset(.82, .72),
    Offset(.91, .47),
    Offset(.14, .88),
    Offset(.42, .92),
    Offset(.68, .89),
    Offset(.87, .14),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (style == NewYearDecorStyle.premiumCard) {
      _paintCardSnowCap(canvas, size);
      _paintFallingSnow(canvas, size);
      _paintGoldStars(canvas, size);
    } else {
      _paintCoinSnow(canvas, size);
    }
  }

  void _paintCardSnowCap(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(3, 10)
      ..cubicTo(size.width * .14, 7, size.width * .19, 12, size.width * .29, 8)
      ..cubicTo(size.width * .39, 4, size.width * .43, 10, size.width * .53, 7)
      ..cubicTo(size.width * .65, 3, size.width * .70, 10, size.width * .81, 6)
      ..cubicTo(size.width * .90, 4, size.width * .94, 8, size.width - 3, 6)
      ..lineTo(size.width - 3, 2)
      ..lineTo(3, 2)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF9FCFF), Color(0xFFDCEBFA)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 2, size.width, 10)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7,
    );
  }

  void _paintFallingSnow(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < particleCount; i++) {
      final seed = _particleSeeds[i];
      final drift = math.sin((progress * math.pi * 2) + i * 1.7) * .012;
      final fall = (seed.dy + progress * .72) % 1;
      paint.color = Colors.white.withValues(alpha: .12 + (i % 3) * .025);
      canvas.drawCircle(
        Offset((seed.dx + drift) * size.width, fall * size.height),
        i.isEven ? 1.25 : 1.0,
        paint,
      );
    }
  }

  void _paintGoldStars(Canvas canvas, Size size) {
    final pulse = .28 + .18 * (math.sin(progress * math.pi * 2) + 1) / 2;
    _drawSparkle(
      canvas,
      Offset(size.width * .91, size.height * .34),
      3.2,
      pulse,
    );
    _drawSparkle(
      canvas,
      Offset(size.width * .08, size.height * .68),
      2.4,
      pulse * .78,
    );
  }

  void _paintCoinSnow(Canvas canvas, Size size) {
    final cap = Path()
      ..moveTo(4, 7)
      ..quadraticBezierTo(size.width * .20, 4, size.width * .34, 6)
      ..quadraticBezierTo(size.width * .53, 8, size.width * .68, 5)
      ..quadraticBezierTo(size.width * .84, 3, size.width - 4, 6)
      ..lineTo(size.width - 4, 2)
      ..lineTo(4, 2)
      ..close();
    canvas.drawPath(
      cap,
      Paint()
        ..shader = const LinearGradient(
          colors: [Colors.white, Color(0xFFDCEBFA)],
        ).createShader(Rect.fromLTWH(0, 2, size.width, 6)),
    );

    final snowPaint = Paint()..color = Colors.white.withValues(alpha: .9);
    for (final point in [
      Offset(8, 4.5),
      Offset(size.width * .25, 3.5),
      Offset(size.width * .72, 3.5),
      Offset(size.width - 8, 4.5),
    ]) {
      canvas.drawCircle(point, 1.15, snowPaint);
    }

    final shimmerAlpha = .32 + .26 * (math.sin(progress * math.pi * 2) + 1) / 2;
    _drawSparkle(canvas, Offset(size.width - 7, 8), 2.2, shimmerAlpha);
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, double alpha) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + radius * .14,
        center.dy - radius * .14,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + radius * .14,
        center.dy + radius * .14,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - radius * .14,
        center.dy + radius * .14,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - radius * .14,
        center.dy - radius * .14,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = const Color(0xFFFFD76B).withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _NewYearDecorPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.style != style ||
      oldDelegate.particleCount != particleCount;
}

class _SantaHatPainter extends CustomPainter {
  const _SantaHatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cap = Path()
      ..moveTo(2, size.height * .72)
      ..quadraticBezierTo(
        size.width * .36,
        size.height * .18,
        size.width * .78,
        size.height * .13,
      )
      ..quadraticBezierTo(
        size.width * .72,
        size.height * .44,
        size.width - 2,
        size.height * .70,
      )
      ..close();
    canvas.drawPath(cap, Paint()..color = const Color(0xFFC62828));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1, size.height * .65, size.width - 2, size.height * .22),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFF7FAFF),
    );
    canvas.drawCircle(
      Offset(size.width * .80, size.height * .13),
      size.width * .15,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(size.width * .80, size.height * .13),
      size.width * .15,
      Paint()
        ..color = const Color(0xFFD5DFEC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6,
    );
  }

  @override
  bool shouldRepaint(covariant _SantaHatPainter oldDelegate) => false;
}

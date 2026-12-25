import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../config/app_config.dart';

/// Parses `#RRGGBB` / `#AARRGGBB` / `#RGB` strings cleanly with a safe fallback.
Color parseAdHexColor(String? raw, Color fallback) {
  if (raw == null) return fallback;
  var hex = raw.trim().replaceFirst('#', '');
  if (hex.length == 3) {
    hex = hex.split('').map((c) => '$c$c').join();
  }
  if (hex.length == 6) {
    hex = 'FF$hex';
  }
  if (hex.length != 8) return fallback;
  final parsed = int.tryParse(hex, radix: 16);
  if (parsed == null) return fallback;
  return Color(parsed);
}

/// Resolves relative media URLs like `/api/media/files/...` against the API host.
String resolveAdMediaUrl(String? rawUrl, {String? baseUrl}) {
  final trimmed = (rawUrl ?? '').trim();
  if (trimmed.isEmpty) return '';
  final base = Uri.tryParse(baseUrl ?? AppConfig.baseUrl);
  final relative = Uri.tryParse(trimmed);
  if (relative == null) return '';
  final uri = base?.resolveUri(relative);
  if (base == null || uri == null || uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty || uri.host != base.host || uri.port != base.port ||
      uri.hasQuery || uri.hasFragment ||
      !(uri.path.startsWith('/storage/v1/object/public/mathcity-public-media/') ||
        uri.path.startsWith('/api/media/files/'))) {
    return '';
  }
  return uri.toString();
}

/// Entrance animator supporting all 15 Ads Studio enter animations with safe opacity clamping.
class AdEntranceAnimator extends StatefulWidget {
  final String animationType;
  final int speedMs;
  final int delayMs;
  final Widget child;

  const AdEntranceAnimator({
    super.key,
    required this.animationType,
    this.speedMs = 450,
    this.delayMs = 0,
    required this.child,
  });

  @override
  State<AdEntranceAnimator> createState() => _AdEntranceAnimatorState();
}

class _AdEntranceAnimatorState extends State<AdEntranceAnimator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    final duration = Duration(milliseconds: widget.speedMs.clamp(120, 2000));
    _controller = AnimationController(vsync: this, duration: duration);
    final delay = widget.delayMs.clamp(0, 1500);
    if (delay == 0) {
      _controller.forward();
    } else {
      Future.delayed(Duration(milliseconds: delay), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _normalizedKey() {
    switch (widget.animationType) {
      case 'bottom_sheet':
        return 'slide_up';
      case 'top_slide':
        return 'slide_down';
      case 'zoom':
        return 'zoom_in';
      default:
        return widget.animationType;
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = _normalizedKey();
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final rawT = _controller.value.clamp(0.0, 1.0);
        final opacity = Curves.easeOut.transform((rawT * 2.0).clamp(0.0, 1.0)).clamp(0.0, 1.0);
        Widget current = child!;

        switch (key) {
          case 'fade':
            break;
          case 'slide_up':
            final dy = (1.0 - Curves.easeOutCubic.transform(rawT)) * 48.0;
            current = Transform.translate(offset: Offset(0, dy), child: current);
            break;
          case 'slide_down':
          case 'drop':
            final curve = key == 'drop' ? Curves.bounceOut : Curves.easeOutCubic;
            final dy = -(1.0 - curve.transform(rawT)) * 52.0;
            current = Transform.translate(offset: Offset(0, dy), child: current);
            break;
          case 'slide_left':
            final dx = (1.0 - Curves.easeOutCubic.transform(rawT)) * 56.0;
            current = Transform.translate(offset: Offset(dx, 0), child: current);
            break;
          case 'slide_right':
            final dx = -(1.0 - Curves.easeOutCubic.transform(rawT)) * 56.0;
            current = Transform.translate(offset: Offset(dx, 0), child: current);
            break;
          case 'bounce':
            final scale = 0.65 + (0.35 * Curves.bounceOut.transform(rawT));
            current = Transform.scale(scale: scale, child: current);
            break;
          case 'elastic':
            final scale = 0.55 + (0.45 * Curves.elasticOut.transform(rawT));
            current = Transform.scale(scale: scale, child: current);
            break;
          case 'flip':
            final angle = (1.0 - Curves.easeOutCubic.transform(rawT)) * (math.pi / 2.8);
            current = Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateY(angle),
              child: current,
            );
            break;
          case 'rotate_in':
            final c = Curves.easeOutBack.transform(rawT);
            final angle = (1.0 - c) * -0.25;
            final scale = 0.8 + (0.2 * c);
            current = Transform.rotate(
              angle: angle,
              child: Transform.scale(scale: scale, child: current),
            );
            break;
          case 'blur_in':
            final sigma = (1.0 - Curves.easeOut.transform(rawT)) * 8.0;
            if (sigma > 0.2) {
              current = ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: current,
              );
            }
            final scale = 0.94 + (0.06 * Curves.easeOut.transform(rawT));
            current = Transform.scale(scale: scale, child: current);
            break;
          case 'tada':
            final scale = rawT < 0.4
                ? 0.85 + rawT * 0.6
                : 1.0 + math.sin(rawT * math.pi * 6) * 0.04 * (1.0 - rawT);
            final rot = math.sin(rawT * math.pi * 8) * 0.06 * (1.0 - rawT);
            current = Transform.rotate(
              angle: rot,
              child: Transform.scale(scale: scale, child: current),
            );
            break;
          case 'jelly':
            final sx = 1.0 + math.sin(rawT * math.pi * 4) * 0.08 * (1.0 - rawT);
            final sy = 1.0 - math.sin(rawT * math.pi * 4) * 0.08 * (1.0 - rawT);
            current = Transform.scale(scaleX: sx, scaleY: sy, child: current);
            break;
          case 'heartbeat':
            final pulse = 1.0 + math.sin(rawT * math.pi * 4).abs() * 0.06 * (1.0 - rawT * 0.5);
            current = Transform.scale(scale: pulse, child: current);
            break;
          case 'zoom_in':
          default:
            final scale = 0.82 + (0.18 * Curves.easeOutBack.transform(rawT));
            current = Transform.scale(scale: scale, child: current);
            break;
        }

        return Opacity(opacity: opacity, child: current);
      },
      child: widget.child,
    );
  }
}

/// Subtle looping CTA button motion matching Studio's button animation selector.
class AdButtonAnimator extends StatefulWidget {
  final String animationType;
  final Widget child;

  const AdButtonAnimator({
    super.key,
    required this.animationType,
    required this.child,
  });

  @override
  State<AdButtonAnimator> createState() => _AdButtonAnimatorState();
}

class _AdButtonAnimatorState extends State<AdButtonAnimator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _isActive =>
      widget.animationType.isNotEmpty && widget.animationType != 'none';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (_isActive) {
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
    if (!_isActive) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        switch (widget.animationType) {
          case 'tada':
            final angle = math.sin(t * math.pi * 4) * 0.03 * (t < 0.6 ? 1.0 : 0.0);
            return Transform.rotate(angle: angle, child: child);
          case 'jelly':
            final sx = 1.0 + math.sin(t * math.pi * 2) * 0.025;
            final sy = 1.0 - math.sin(t * math.pi * 2) * 0.025;
            return Transform.scale(scaleX: sx, scaleY: sy, child: child);
          case 'heartbeat':
          case 'pulse':
          case 'bounce':
          default:
            final s = 1.0 + math.sin(t * math.pi * 2) * 0.025;
            return Transform.scale(scale: s, child: child);
        }
      },
      child: widget.child,
    );
  }
}

/// Renders all enabled visual effects (`glow`, `shimmer`, `pulse`, `glass`, `rotating_border`,
/// `sparkles`, `confetti`, `floating_math`, `shadow_pulse`, `light_sweep`) over the ad card.
class AdEffectsOverlay extends StatefulWidget {
  final Map<String, dynamic> effects;
  final double borderRadius;

  const AdEffectsOverlay({
    super.key,
    required this.effects,
    this.borderRadius = 24,
  });

  @override
  State<AdEffectsOverlay> createState() => _AdEffectsOverlayState();
}

class _AdEffectsOverlayState extends State<AdEffectsOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _enabled(String key) {
    final entry = widget.effects[key];
    if (entry is Map) return entry['enabled'] == true;
    return entry == true;
  }

  double _intensity(String key, [double def = 0.6]) {
    final entry = widget.effects[key];
    if (entry is Map && entry['intensity'] is num) {
      return ((entry['intensity'] as num).toDouble() / 100.0).clamp(0.1, 1.0);
    }
    return def;
  }

  bool get _hasAnimatedEffects =>
      _enabled('shimmer') ||
      _enabled('light_sweep') ||
      _enabled('sparkles') ||
      _enabled('confetti') ||
      _enabled('floating_math') ||
      _enabled('rotating_border') ||
      _enabled('pulse') ||
      _enabled('shadow_pulse') ||
      _enabled('glow');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    if (_hasAnimatedEffects) {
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
    if (widget.effects.isEmpty || !_hasAnimatedEffects && !_enabled('glass')) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (_enabled('glass'))
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(
                        alpha: 0.06 * _intensity('glass'),
                      ),
                    ),
                  ),
                if (_enabled('glow') || _enabled('shadow_pulse') || _enabled('pulse'))
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                      border: Border.all(
                        color: const Color(0xFFA855F7).withValues(
                          alpha: (0.25 + 0.25 * math.sin(t * math.pi * 2).abs()) *
                              _intensity('glow', 0.65),
                        ),
                        width: 1.8,
                      ),
                    ),
                  ),
                if (_enabled('rotating_border'))
                  CustomPaint(
                    painter: _RotatingBorderPainter(
                      progress: t,
                      radius: widget.borderRadius,
                      opacity: _intensity('rotating_border', 0.7),
                    ),
                  ),
                if (_enabled('shimmer') || _enabled('light_sweep'))
                  FractionallySizedBox(
                    alignment: Alignment(-2.2 + t * 4.4, 0),
                    widthFactor: 0.45,
                    heightFactor: 1.0,
                    child: Transform.rotate(
                      angle: 0.28,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0.0),
                              Colors.white.withValues(
                                alpha: 0.16 * _intensity('shimmer', 0.6),
                              ),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_enabled('sparkles')) ...[
                  _sparkle(top: 14, left: 18, phase: t, color: const Color(0xFFFDE047)),
                  _sparkle(top: 36, right: 26, phase: (t + 0.33) % 1.0, color: Colors.white),
                  _sparkle(bottom: 62, left: 22, phase: (t + 0.66) % 1.0, color: const Color(0xFFC4B5FD)),
                ],
                if (_enabled('confetti'))
                  CustomPaint(
                    painter: _ConfettiPainter(
                      progress: t,
                      intensity: _intensity('confetti', 0.6),
                    ),
                  ),
                if (_enabled('floating_math'))
                  ...[
                    _mathSym('π', top: 38, left: 14, dy: math.sin(t * math.pi * 2) * 5),
                    _mathSym('×', bottom: 72, right: 16, dy: math.cos(t * math.pi * 2) * 5),
                    _mathSym('÷', top: 82, right: 24, dy: math.sin((t + 0.4) * math.pi * 2) * 4),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _sparkle({
    double? top,
    double? bottom,
    double? left,
    double? right,
    required double phase,
    required Color color,
  }) {
    final op = (0.2 + 0.8 * math.sin(phase * math.pi)).clamp(0.0, 1.0);
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Opacity(
        opacity: op,
        child: Text(
          '✦',
          style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _mathSym(
    String symbol, {
    double? top,
    double? bottom,
    double? left,
    double? right,
    required double dy,
  }) {
    return Positioned(
      top: top != null ? top + dy : null,
      bottom: bottom != null ? bottom + dy : null,
      left: left,
      right: right,
      child: Text(
        symbol,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.16),
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _RotatingBorderPainter extends CustomPainter {
  final double progress;
  final double radius;
  final double opacity;

  _RotatingBorderPainter({
    required this.progress,
    required this.radius,
    required this.opacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..shader = SweepGradient(
        transform: GradientRotation(progress * math.pi * 2),
        colors: [
          const Color(0xFFFACC15).withValues(alpha: opacity),
          const Color(0xFFA855F7).withValues(alpha: opacity),
          const Color(0xFF38BDF8).withValues(alpha: opacity),
          const Color(0xFFFACC15).withValues(alpha: opacity),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_RotatingBorderPainter old) =>
      old.progress != progress || old.opacity != opacity;
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final double intensity;

  _ConfettiPainter({required this.progress, required this.intensity});

  static const _colors = [
    Color(0xFFFACC15),
    Color(0xFFEC4899),
    Color(0xFF38BDF8),
    Color(0xFF34D399),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    for (int i = 0; i < 8; i++) {
      final frac = (progress + i * 0.13) % 1.0;
      final x = (size.width * ((i * 0.14 + 0.08) % 0.88));
      final y = size.height * frac * 0.65;
      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(
          alpha: ((1.0 - frac) * 0.75 * intensity).clamp(0.0, 1.0),
        );
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(frac * math.pi * 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -5, 6, 9), const Radius.circular(1.5)),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.progress != progress || old.intensity != intensity;
}

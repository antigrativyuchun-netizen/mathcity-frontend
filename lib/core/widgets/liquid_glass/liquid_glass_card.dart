import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/seasonal_theme.dart';

/// Apple-inspired Liquid Glass surface card with frosted blur, specular top
/// highlight reflection, translucent gradient border, soft ambient depth, and
/// optional spring press feedback (`0.96`).
class LiquidGlassCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blurSigma;
  final bool enableBlur;
  final bool lowPowerFallback;
  final Color? tintColor;
  final List<Color>? gradientColors;
  final Color? borderColor;
  final double borderWidth;
  final List<BoxShadow>? boxShadow;
  final double? width;
  final double? height;
  final String? semanticLabel;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 24.0,
    this.blurSigma = 20.0,
    this.enableBlur = true,
    this.lowPowerFallback = false,
    this.tintColor,
    this.gradientColors,
    this.borderColor,
    this.borderWidth = 1.3,
    this.boxShadow,
    this.width,
    this.height,
    this.semanticLabel,
  });

  @override
  State<LiquidGlassCard> createState() => _LiquidGlassCardState();
}

class _LiquidGlassCardState extends State<LiquidGlassCard> {
  bool _isPressed = false;
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lightweight = LiquidGlassMotion.limitedDevice || widget.lowPowerFallback;
    final disableAnim = lightweight ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final effectiveSigma = LiquidGlassMotion.effectiveBlurSigma(
      enableBlur: widget.enableBlur,
      lowPowerFallback: widget.lowPowerFallback,
      preferredSigma: widget.blurSigma,
    );

    final radius = BorderRadius.circular(widget.borderRadius.clamp(16.0, 32.0));
    final defaultGrad = widget.gradientColors ??
        (isDark
            ? [
                LiquidGlassPalette.midnightNavy
                    .withValues(alpha: effectiveSigma > 0 ? 0.44 : 0.78),
                LiquidGlassPalette.darkLavender
                    .withValues(alpha: effectiveSigma > 0 ? 0.34 : 0.72),
              ]
            : [
                Colors.white
                    .withValues(alpha: effectiveSigma > 0 ? 0.44 : 0.82),
                LiquidGlassPalette.iceBlue
                    .withValues(alpha: effectiveSigma > 0 ? 0.28 : 0.62),
                LiquidGlassPalette.lavender
                    .withValues(alpha: effectiveSigma > 0 ? 0.14 : 0.34),
              ]);

    final tintedOverlay = widget.tintColor;
    final resolvedBorderColor = widget.borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: _isHovered ? 0.36 : 0.22)
            : Colors.white.withValues(alpha: _isHovered ? 0.96 : 0.82));

    final shadows = widget.boxShadow ??
        [
          BoxShadow(
            color: (isDark ? Colors.black : LiquidGlassPalette.primaryPurple)
                .withValues(alpha: isDark ? 0.32 : (_isHovered ? 0.16 : 0.10)),
            blurRadius: _isHovered ? 28 : 20,
            offset: const Offset(0, 8),
          ),
        ];

    Widget surface = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          colors: defaultGrad,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: resolvedBorderColor,
          width: widget.borderWidth,
        ),
        boxShadow: lightweight ? null : shadows,
      ),
      child: Stack(
        children: [
          if (tintedOverlay != null)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: tintedOverlay.withValues(alpha: isDark ? 0.16 : 0.10),
                ),
              ),
            ),
          // Top specular highlight reflection along curved top glass lip
          Positioned(
            top: 0,
            left: 14,
            right: 14,
            height: 2.5,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      Colors.white.withValues(alpha: isDark ? 0.34 : 0.92),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // App Store press/hover glossy refraction shimmer
          if (_isPressed || _isHovered)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _isPressed ? 0.22 : 0.12,
                  duration: const Duration(milliseconds: 140),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.75),
                          Colors.transparent,
                          LiquidGlassPalette.lavender.withValues(alpha: 0.35),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: widget.padding,
            child: widget.child,
          ),
        ],
      ),
    );

    if (effectiveSigma > 0) {
      surface = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: effectiveSigma,
            sigmaY: effectiveSigma,
          ),
          child: surface,
        ),
      );
    } else {
      surface = ClipRRect(borderRadius: radius, child: surface);
    }

    if (widget.onTap != null) {
      surface = MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() {
          _isHovered = false;
          _isPressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapCancel: () => setState(() => _isPressed = false),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTap: () {
            HapticFeedback.lightImpact();
            widget.onTap!();
          },
          child: AnimatedScale(
            scale: _isPressed ? 0.955 : (_isHovered ? 1.015 : 1.0),
            duration:
                disableAnim ? Duration.zero : const Duration(milliseconds: 160),
            curve: Curves.easeOutBack,
            child: surface,
          ),
        ),
      );
    }

    if (widget.semanticLabel != null) {
      surface = Semantics(
        button: widget.onTap != null,
        label: widget.semanticLabel,
        child: surface,
      );
    }

    return RepaintBoundary(child: surface);
  }
}

/// Compact frosted glass pill badge for header stats, promo tags, and tabs.
class LiquidGlassPill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final List<BoxShadow>? boxShadow;
  final Gradient? gradient;

  const LiquidGlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.boxShadow,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = backgroundColor ??
        (isDark
            ? LiquidGlassPalette.midnightNavy.withValues(alpha: 0.46)
            : Colors.white.withValues(alpha: 0.48));
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.90));

    final pill = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? bg : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border, width: 1.15),
        boxShadow: boxShadow ??
            [
              BoxShadow(
                color:
                    (isDark ? Colors.black : LiquidGlassPalette.primaryPurple)
                        .withValues(alpha: isDark ? 0.25 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
      ),
      child: child,
    );

    if (onTap == null) return pill;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        borderRadius: BorderRadius.circular(999),
        child: pill,
      ),
    );
  }
}

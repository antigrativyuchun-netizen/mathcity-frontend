import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/seasonal_theme.dart';

/// Premium tactile CTA button with gold or royal-glass gradient, sweeping
/// specular shine highlight, spring press scale (`0.96`), and haptic feedback.
class PremiumGlassButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final double borderRadius;
  final List<Color>? gradientColors;
  final Color? textColor;
  final bool enableShine;

  const PremiumGlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 50,
    this.borderRadius = 18,
    this.gradientColors,
    this.textColor,
    this.enableShine = true,
  });

  @override
  State<PremiumGlassButton> createState() => _PremiumGlassButtonState();
}

class _PremiumGlassButtonState extends State<PremiumGlassButton>
    with SingleTickerProviderStateMixin {
  AnimationController? _shineController;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pause = !widget.enableShine ||
        widget.onPressed == null ||
        LiquidGlassMotion.shouldPauseAnimations(context);
    if (pause) {
      _shineController?.stop();
    } else if (_shineController != null && !_shineController!.isAnimating) {
      _shineController!.repeat();
    }
  }

  @override
  void dispose() {
    _shineController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.gradientColors ??
        const [
          Color(0xFFFFD84D),
          LiquidGlassPalette.gold,
          Color(0xFFF59E0B),
        ];
    final fg = widget.textColor ?? LiquidGlassPalette.darkText;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return GestureDetector(
      onTapDown: widget.onPressed == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onPressed == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              widget.onPressed!();
            },
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration:
            disableAnim ? Duration.zero : const Duration(milliseconds: 130),
        curve: Curves.easeOutBack,
        child: Container(
          width: double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.55),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.36),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (widget.enableShine && _shineController != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _shineController!,
                        builder: (context, _) {
                          final x = -1.4 + _shineController!.value * 2.8;
                          return FractionalTranslation(
                            translation: Offset(x, 0),
                            child: Transform.rotate(
                              angle: 0.32,
                              child: Container(
                                width: 64,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.transparent,
                                      Colors.white.withValues(alpha: 0.34),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(widget.icon, color: fg, size: 19),
                        const SizedBox(width: 7),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            color: fg,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

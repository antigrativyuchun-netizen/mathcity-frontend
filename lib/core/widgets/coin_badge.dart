import 'package:flutter/material.dart';
import '../theme/seasonal_theme.dart';
import 'coin_icon.dart';

export 'coin_icon.dart';

/// Reusable Coin Badge displaying the official 3D gold coin ($) and animated
/// count-up balance inside a frosted Liquid Glass golden pill.
class CoinBadge extends StatefulWidget {
  final int count;
  final double size;
  final bool animate;

  const CoinBadge({
    super.key,
    required this.count,
    this.size = 28,
    this.animate = false,
  });

  @override
  State<CoinBadge> createState() => _CoinBadgeState();
}

class _CoinBadgeState extends State<CoinBadge>
    with SingleTickerProviderStateMixin {
  late int _previousCount;
  late AnimationController _bounceController;
  late Animation<double> _bounceAnimation;

  @override
  void initState() {
    super.initState();
    _previousCount = widget.count;
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _bounceAnimation = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween<double>(begin: 1.0, end: 1.25)
              .chain(CurveTween(curve: Curves.easeOutBack)),
          weight: 50),
      TweenSequenceItem(
          tween: Tween<double>(begin: 1.25, end: 1.0)
              .chain(CurveTween(curve: Curves.easeInCubic)),
          weight: 50),
    ]).animate(_bounceController);
  }

  @override
  void didUpdateWidget(covariant CoinBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count) {
      _previousCount = oldWidget.count;
      if (!LiquidGlassMotion.shouldPauseAnimations(context)) {
        _bounceController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final countStyle = TextStyle(
      fontFamily: 'Nunito',
      color: isDark ? const Color(0xFFFFF4D6) : const Color(0xFF291A04),
      fontWeight: FontWeight.w900,
      fontSize: 16,
      letterSpacing: 0.2,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  const Color(0xCC3B2B10),
                  const Color(0xB82A1D0B),
                ]
              : [
                  const Color(0xEEFFF9EC),
                  const Color(0xE8FFEFC8),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? LiquidGlassPalette.gold.withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: 0.92),
          width: 1.35,
        ),
        boxShadow: [
          BoxShadow(
            color: LiquidGlassPalette.goldWarm
                .withValues(alpha: isDark ? 0.24 : 0.20),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: disableAnimations
                ? const AlwaysStoppedAnimation(1.0)
                : _bounceAnimation,
            child: CoinIcon(
              size: widget.size,
              floating: widget.animate && !disableAnimations,
              popOnAppear: widget.animate && !disableAnimations,
              sparkle: widget.animate && !disableAnimations,
            ),
          ),
          const SizedBox(width: 7),
          if (disableAnimations)
            Text('${widget.count}', style: countStyle)
          else
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                  begin: _previousCount.toDouble(),
                  end: widget.count.toDouble()),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                return Text('${value.round()}', style: countStyle);
              },
            ),
        ],
      ),
    );
  }
}

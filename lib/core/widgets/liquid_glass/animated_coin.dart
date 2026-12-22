import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/seasonal_theme.dart';
import '../coin_icon.dart';

/// 3D golden MathCity coin paired with a smooth count-up balance animation
/// whenever [count] increases or changes.
class AnimatedCoin extends StatefulWidget {
  final int count;
  final double coinSize;
  final TextStyle? textStyle;
  final bool showCoin;
  final bool floating;
  final Duration duration;

  const AnimatedCoin({
    super.key,
    required this.count,
    this.coinSize = 22,
    this.textStyle,
    this.showCoin = true,
    this.floating = false,
    this.duration = const Duration(milliseconds: 650),
  });

  @override
  State<AnimatedCoin> createState() => _AnimatedCoinState();
}

class _AnimatedCoinState extends State<AnimatedCoin>
    with SingleTickerProviderStateMixin {
  late int _previousCount;
  late AnimationController _popController;
  late Animation<double> _popScale;

  @override
  void initState() {
    super.initState();
    _previousCount = widget.count;
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _popScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.22)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.22, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 45,
      ),
    ]).animate(_popController);
  }

  @override
  void didUpdateWidget(covariant AnimatedCoin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count) {
      _previousCount = oldWidget.count;
      if (!LiquidGlassMotion.shouldPauseAnimations(context)) {
        _popController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _popController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final style = widget.textStyle ??
        TextStyle(
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w900,
          fontSize: 15,
          letterSpacing: 0.1,
          color: isDark ? Colors.white : LiquidGlassPalette.darkText,
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showCoin) ...[
          ScaleTransition(
            scale: disableAnim ? const AlwaysStoppedAnimation(1.0) : _popScale,
            child: _Coin3DDisc(
              size: widget.coinSize,
              floating: widget.floating && !disableAnim,
            ),
          ),
          const SizedBox(width: 6),
        ],
        if (disableAnim)
          Text('${widget.count}', maxLines: 1, style: style)
        else
          TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: _previousCount.toDouble(),
              end: widget.count.toDouble(),
            ),
            duration: widget.duration,
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return Text('${value.round()}', maxLines: 1, style: style);
            },
          ),
      ],
    );
  }
}

class _Coin3DDisc extends StatelessWidget {
  final double size;
  final bool floating;

  const _Coin3DDisc({
    required this.size,
    required this.floating,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [
            Color(0xFFFFEA7A),
            LiquidGlassPalette.gold,
            Color(0xFFD97706)
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: LiquidGlassPalette.goldWarm.withValues(alpha: 0.42),
            blurRadius: size * 0.42,
            offset: Offset(0, math.max(1, size * 0.09)),
          ),
        ],
      ),
      child: CoinIcon(
        size: size,
        floating: floating,
        sparkle: false,
      ),
    );
  }
}

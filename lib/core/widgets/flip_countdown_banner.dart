import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../pricing/pricing_model.dart';

/// Premium Flip-Clock New Year Campaign Countdown Banner.
/// Automatically hides when expired or when `countdownEnabled` is false.
/// Uses server-offset clock (`pricing.remainingDiscountDuration`) — zero per-second DB calls.
class FlipCountdownBanner extends StatelessWidget {
  final PricingData pricing;
  final bool compact;

  const FlipCountdownBanner({
    super.key,
    required this.pricing,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!pricing.hasActiveDiscount || !pricing.countdownEnabled) {
      return const SizedBox.shrink();
    }
    final remaining = pricing.remainingDiscountDuration;
    if (remaining.inSeconds <= 0) return const SizedBox.shrink();

    final days = remaining.inDays.clamp(0, 999);
    final hours = (remaining.inHours % 24).clamp(0, 23);
    final minutes = (remaining.inMinutes % 60).clamp(0, 59);
    final seconds = (remaining.inSeconds % 60).clamp(0, 59);

    final isLastHour = remaining.inHours < 1;
    final isLast24h = !isLastHour && remaining.inHours < 24;
    final festive = pricing.festiveThemeEnabled;

    final pct = pricing.discountPercent > 0
        ? pricing.discountPercent
        : pricing.monthlyPlan.discountPercent;
    final bannerTitle = (pricing.bannerText?.isNotEmpty == true)
        ? pricing.bannerText!
        : '🎄 YANGI YIL MEGA CHEGIRMASI!';
    final subTitle = (pricing.description?.isNotEmpty == true)
        ? pricing.description!
        : 'Barcha PRO va MAX tariflariga $pct% chegirma!';

    final gradientColors = isLastHour
        ? const [Color(0xFF991B1B), Color(0xFFDC2626), Color(0xFFB45309)]
        : festive
            ? const [Color(0xFF4C1D95), Color(0xFF7C1D3E), Color(0xFF1E3A5F)]
            : const [Color(0xFF312E81), Color(0xFF4C1D95), Color(0xFF1E1B4B)];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 16,
        vertical: compact ? 12 : 16,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(compact ? 18 : 24),
        border: Border.all(
          color: const Color(0xFFFFD66B).withValues(alpha: 0.72),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFBE23).withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLastHour || isLast24h) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD66B),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                isLastHour ? '⚡ So‘nggi imkoniyat!' : '🔥 So‘nggi 24 soat!',
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1C1450),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            bannerTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: compact ? 13.5 : 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
              color: const Color(0xFFFFE58F),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: compact ? 11.5 : 12.5,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
          SizedBox(height: compact ? 8 : 11),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('⏳ ', style: TextStyle(fontSize: 13)),
              Flexible(
                child: Text(
                  'Aksiya tugashiga qoldi',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: compact ? 11 : 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 7 : 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _FlipUnitCard(
                  value: days.toString().padLeft(2, '0'),
                  label: 'KUN',
                  compact: compact,
                ),
                _buildColon(compact),
                _FlipUnitCard(
                  value: hours.toString().padLeft(2, '0'),
                  label: 'SOAT',
                  compact: compact,
                ),
                _buildColon(compact),
                _FlipUnitCard(
                  value: minutes.toString().padLeft(2, '0'),
                  label: 'DAQIQA',
                  compact: compact,
                ),
                _buildColon(compact),
                _FlipUnitCard(
                  value: seconds.toString().padLeft(2, '0'),
                  label: 'SONIYA',
                  compact: compact,
                ),
              ],
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 10),
            const Text(
              '🎁 Imkoniyatni qo‘ldan boy bermang!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFFF3C4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildColon(bool compact) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 3 : 5)
          .copyWith(bottom: compact ? 14 : 18),
      child: Text(
        ':',
        style: TextStyle(
          fontFamily: 'Nunito',
          fontSize: compact ? 16 : 20,
          fontWeight: FontWeight.w900,
          color: const Color(0xFFFFD66B),
        ),
      ),
    );
  }
}

class _FlipUnitCard extends StatelessWidget {
  final String value;
  final String label;
  final bool compact;

  const _FlipUnitCard({
    required this.value,
    required this.label,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: BoxConstraints(
            minWidth: compact ? 44 : 56,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 11,
            vertical: compact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF0E0929).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(compact ? 11 : 14),
            border: Border.all(
              color: const Color(0xFFFFD66B).withValues(alpha: 0.45),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.30),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                transitionBuilder: (child, anim) {
                  final rotate = Tween<double>(begin: math.pi / 2, end: 0)
                      .animate(CurvedAnimation(
                    parent: anim,
                    curve: Curves.easeOutCubic,
                  ));
                  return AnimatedBuilder(
                    animation: rotate,
                    child: child,
                    builder: (_, c) {
                      final transform = Matrix4.identity()
                        ..setEntry(3, 2, 0.004)
                        ..rotateX(rotate.value);
                      return Transform(
                        alignment: Alignment.center,
                        transform: transform,
                        child: c,
                      );
                    },
                  );
                },
                child: Text(
                  value,
                  key: ValueKey(value),
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: compact ? 18 : 24,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.05,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              // Subtle flip-clock split hinge line
              Positioned(
                left: 0,
                right: 0,
                child: Container(
                  height: 0.8,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: compact ? 8.5 : 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
            color: const Color(0xFFE0D7FF),
          ),
        ),
      ],
    );
  }
}

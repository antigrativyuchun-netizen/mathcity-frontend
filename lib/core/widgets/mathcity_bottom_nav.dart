import 'package:flutter/material.dart';
import '../../shared/widgets/glass_bottom_nav.dart';

/// Primary floating Liquid Glass bottom navigation bar for MathCity AI.
///
/// Wraps [GlassBottomNav] directly while preserving the legacy widget name and
/// constructor across all shell scaffolds and standalone screen fallbacks.
class MathCityBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final Map<int, int> badges;

  const MathCityBottomNav({
    super.key,
    required this.currentIndex,
    this.onTap,
    this.badges = const {},
  });

  @override
  Widget build(BuildContext context) {
    return GlassBottomNav(
      currentIndex: currentIndex,
      onTap: onTap,
      badges: badges,
    );
  }
}

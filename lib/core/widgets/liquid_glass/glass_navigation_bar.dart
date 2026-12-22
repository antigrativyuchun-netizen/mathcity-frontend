import 'package:flutter/material.dart';
import '../../../shared/widgets/glass_bottom_nav.dart';

/// Public Apple Liquid Glass bottom navigation bar component.
///
/// Unifies all layout, spacing, spring lens animation, frosted blur (`sigma 20`),
/// specular highlights, and badge support inside [GlassBottomNav].
class GlassNavigationBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final Map<int, int> badges;

  const GlassNavigationBar({
    super.key,
    required this.currentIndex,
    this.onTap,
    this.badges = const {},
  });

  static double resolvedBarHeight(
    BuildContext context, {
    bool inExtendBodyShell = false,
  }) =>
      GlassBottomNav.resolvedBarHeight(
        context,
        inExtendBodyShell: inExtendBodyShell,
      );

  static double scrollBottomPadding(
    BuildContext context, {
    double extra = 24.0,
  }) =>
      GlassBottomNav.scrollBottomPadding(context, extra: extra);

  @override
  Widget build(BuildContext context) {
    return GlassBottomNav(
      currentIndex: currentIndex,
      onTap: onTap,
      badges: badges,
    );
  }
}

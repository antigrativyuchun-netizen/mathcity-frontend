import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:mathcity_ai/core/theme/seasonal_theme.dart';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Item descriptor for the 5 primary tabs in [GlassBottomNav].
class GlassNavItem {
  final String label;
  final IconData icon;
  final String route;

  const GlassNavItem({
    required this.label,
    required this.icon,
    required this.route,
  });
}

/// iOS-inspired "Liquid Glass" floating pill bottom navigation bar.
///
/// Design & performance architecture:
/// - Uses a localized [BackdropFilter] wrapped in a [RepaintBoundary] only over
///   the pill area (never full screen), avoiding heavy fragment shader issues
///   across Android Impeller/Skia, iOS, and Flutter Web CanvasKit.
/// - Driven by a real [SpringSimulation] for fluid horizontal travel with gentle
///   stretch/squash and press elevation, respecting [MediaQuery.disableAnimations].
class GlassBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final Map<int, int> badges;
  final bool lowPowerFallback;

  static const double pillHeight = 68.0;
  static const double pillBottomMargin = 10.0;
  static const double _innerHorizontalPadding = 6.0;
  static const double _innerVerticalPadding = 5.0;

  /// Total vertical space occupied by the floating glass pill + safe area home indicator.
  static double floatingBarHeight(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return pillHeight + pillBottomMargin + safeBottom;
  }

  /// Exact bottom bar height when rendered inside a `Scaffold(extendBody: true)`
  /// shell (where [MediaQuery.paddingOf(context).bottom] may already include the
  /// bottom navigation bar height). Prevents double-counting in docked composers.
  static double resolvedBarHeight(
    BuildContext context, {
    bool inExtendBodyShell = false,
  }) {
    final media = MediaQuery.of(context);
    if (media.size.width >= 1024) return 0.0;
    final padBottom = media.padding.bottom;
    if (inExtendBodyShell && padBottom >= pillHeight + pillBottomMargin) {
      return padBottom;
    }
    return pillHeight + pillBottomMargin + padBottom;
  }

  /// Centralized bottom clearance for scrollable content rendered behind [GlassBottomNav].
  /// On desktop (>= 1024 px) where the side rail replaces the bottom bar, returns only
  /// safe-area bottom + [extra].
  static double scrollBottomPadding(
    BuildContext context, {
    double extra = 24.0,
  }) {
    final media = MediaQuery.of(context);
    if (media.size.width >= 1024) {
      return media.padding.bottom + extra;
    }
    return floatingBarHeight(context) + extra;
  }

  static const List<GlassNavItem> defaultItems = [
    GlassNavItem(label: 'Asosiy', icon: Icons.home_rounded, route: '/kids/home'),
    GlassNavItem(
      label: 'Darslar',
      icon: Icons.menu_book_rounded,
      route: '/kids/lessons',
    ),
    GlassNavItem(
      label: FamiliesPolicy.label,
      icon: FamiliesPolicy.icon,
      route: FamiliesPolicy.tab,
    ),
    GlassNavItem(
      label: 'Reyting',
      icon: Icons.leaderboard_rounded,
      route: '/kids/leaderboard',
    ),
    GlassNavItem(
      label: 'Profil',
      icon: Icons.person_rounded,
      route: '/kids/profile',
    ),
  ];

  const GlassBottomNav({
    super.key,
    required this.currentIndex,
    this.onTap,
    this.badges = const {},
    this.lowPowerFallback = false,
  });

  @override
  State<GlassBottomNav> createState() => _GlassBottomNavState();
}

class _GlassBottomNavState extends State<GlassBottomNav>
    with SingleTickerProviderStateMixin {
  late int _activeTab;
  int? _pressedIndex;
  late final AnimationController _lensController;
  bool _hasInit = false;

  static const SpringDescription _lensSpring = SpringDescription(
    mass: 0.95,
    stiffness: 340.0,
    damping: 22.0,
  );

  @override
  void initState() {
    super.initState();
    _activeTab = widget.currentIndex.clamp(0, GlassBottomNav.defaultItems.length - 1);
    _lensController = AnimationController.unbounded(
      vsync: this,
      value: _activeTab.toDouble(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final target = widget.currentIndex.clamp(0, GlassBottomNav.defaultItems.length - 1);
    if (!_hasInit) {
      _hasInit = true;
      _activeTab = target;
      _lensController.value = _activeTab.toDouble();
    } else if (_activeTab != target) {
      _activeTab = target;
      _animateLensTo(target.toDouble());
    }
  }

  @override
  void didUpdateWidget(covariant GlassBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.currentIndex.clamp(0, GlassBottomNav.defaultItems.length - 1);
    if (_activeTab != target) {
      setState(() => _activeTab = target);
      _animateLensTo(target.toDouble());
    }
  }

  void _animateLensTo(double target) {
    final reduceMotion = LiquidGlassMotion.limitedDevice ||
        widget.lowPowerFallback ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (reduceMotion) {
      _lensController.stop();
      _lensController.value = target;
      return;
    }
    final sim = SpringSimulation(
      _lensSpring,
      _lensController.value,
      target,
      _lensController.velocity.clamp(-4.0, 4.0),
    );
    _lensController.animateWith(sim);
  }

  void _handleTabTap(int index) {
    if (!kIsWeb) {
      HapticFeedback.selectionClick();
    }
    if (index != _activeTab) {
      setState(() => _activeTab = index);
      _animateLensTo(index.toDouble());
    }
    if (widget.onTap != null) {
      widget.onTap!(index);
    } else {
      final router = GoRouter.maybeOf(context);
      router?.go(GlassBottomNav.defaultItems[index].route);
    }
  }

  @override
  void dispose() {
    _lensController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final lightweight = LiquidGlassMotion.limitedDevice || widget.lowPowerFallback;
    final reduceMotion = lightweight || media.disableAnimations;
    final horizMargin = screenW < 360 ? 10.0 : 16.0;
    final isWide = screenW >= 600;
    final itemCount = GlassBottomNav.defaultItems.length;

    final double blurSigma = kIsWeb ? 18.0 : 22.0;

    // True Apple App Store / iOS Liquid Glass translucency: lets scrolling cards
    // and ambient aurora softly show through the frosted pill.
    final List<Color> glassFill = isDark
        ? [
            const Color(0xFF2B2168).withValues(alpha: lightweight ? 0.97 : 0.44),
            const Color(0xFF15103B).withValues(alpha: lightweight ? 0.97 : 0.32),
          ]
        : [
            Colors.white.withValues(alpha: lightweight ? 0.97 : 0.46),
            const Color(0xFFEAE4FF).withValues(alpha: lightweight ? 0.97 : 0.30),
          ];

    final Color activeColor =
        isDark ? const Color(0xFFFFFFFF) : const Color(0xFF4C2AD9);
    final Color inactiveColor = isDark
        ? const Color(0xFFC5C0EA).withValues(alpha: 0.88)
        : const Color(0xFF3F3963);

    final Widget pill = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: RepaintBoundary(
        child: Container(
          height: GlassBottomNav.pillHeight,
          margin: EdgeInsets.only(
            left: isWide ? 0 : horizMargin,
            right: isWide ? 0 : horizMargin,
            bottom: GlassBottomNav.pillBottomMargin,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            boxShadow: lightweight ? null : [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.38 : 0.14),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: const Color(0xFF6C47FF).withValues(alpha: isDark ? 0.22 : 0.12),
                blurRadius: 18,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              enabled: !lightweight,
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: CustomPaint(
                foregroundPainter: _SpecularGlassBorderPainter(
                  isDark: isDark,
                  radius: 32,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: glassFill,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // Top subtle specular reflection bar
                      Positioned(
                        top: 1.5,
                        left: 28,
                        right: 28,
                        height: 14,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white.withValues(alpha: isDark ? 0.16 : 0.48),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Sliding Liquid Lens Bubble — exact same inner bounds as tab Row
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: GlassBottomNav._innerHorizontalPadding,
                            vertical: GlassBottomNav._innerVerticalPadding,
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final slotW = constraints.maxWidth / itemCount;
                              return AnimatedBuilder(
                                animation: _lensController,
                                builder: (context, _) {
                                  final pos = _lensController.value
                                      .clamp(0.0, (itemCount - 1).toDouble());
                                  final speed = reduceMotion
                                      ? 0.0
                                      : _lensController.velocity.abs();
                                  final stretch = (speed / 16.0).clamp(0.0, 0.14);
                                  final isPressedActive =
                                      _pressedIndex != null && _pressedIndex == _activeTab;
                                  final liftScale =
                                      (!reduceMotion && isPressedActive) ? 1.07 : 1.0;

                                  final leftOffset = pos * slotW;
                                  return Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Positioned(
                                        left: leftOffset,
                                        top: 0,
                                        bottom: 0,
                                        width: slotW,
                                        child: Transform.scale(
                                          scaleX: (1.0 + stretch) * liftScale,
                                          scaleY: (1.0 - stretch * 0.22) * liftScale,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(27),
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: isDark
                                                    ? [
                                                        const Color(0xFF9678FF)
                                                            .withValues(alpha: 0.44),
                                                        const Color(0xFF6C47FF)
                                                            .withValues(alpha: 0.22),
                                                      ]
                                                    : [
                                                        Colors.white.withValues(alpha: 0.76),
                                                        const Color(0xFFDDF3FF)
                                                            .withValues(alpha: 0.46),
                                                      ],
                                              ),
                                              border: Border.all(
                                                color: isDark
                                                    ? Colors.white.withValues(alpha: 0.36)
                                                    : Colors.white.withValues(alpha: 0.92),
                                                width: 1.1,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFF6C47FF)
                                                      .withValues(alpha: isDark ? 0.28 : 0.16),
                                                  blurRadius: isPressedActive ? 14 : 10,
                                                  offset: Offset(0, isPressedActive ? 1 : 3),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),

                      // Interactive 5 Equal-Width Tabs aligned identically over the lens slots
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: GlassBottomNav._innerHorizontalPadding,
                            vertical: GlassBottomNav._innerVerticalPadding,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: List.generate(itemCount, (index) {
                              final item = GlassBottomNav.defaultItems[index];
                              final isSelected = index == _activeTab;
                              final isPressed = _pressedIndex == index;
                              final badgeCount = widget.badges[index] ?? 0;

                              return Expanded(
                                child: Semantics(
                                  button: true,
                                  selected: isSelected,
                                  label: item.label,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTapDown: (_) =>
                                          setState(() => _pressedIndex = index),
                                      onTapUp: (_) {
                                        setState(() => _pressedIndex = null);
                                        _handleTabTap(index);
                                      },
                                      onTapCancel: () =>
                                          setState(() => _pressedIndex = null),
                                      child: AnimatedScale(
                                        scale: (!reduceMotion && isPressed) ? 1.06 : 1.0,
                                        duration: reduceMotion
                                            ? Duration.zero
                                            : const Duration(milliseconds: 130),
                                        curve: Curves.easeOutCubic,
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(end: isSelected ? 1.0 : 0.0),
                                          duration: reduceMotion
                                              ? Duration.zero
                                              : const Duration(milliseconds: 220),
                                          curve: Curves.easeOutCubic,
                                          builder: (context, t, _) {
                                            final color = Color.lerp(
                                              inactiveColor,
                                              activeColor,
                                              t,
                                            )!;
                                            final iconScale = 1.0 + (0.08 * t);

                                            return Center(
                                              child: Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  SizedBox(
                                                    height: 24,
                                                    child: Center(
                                                      child: Transform.scale(
                                                        scale: iconScale,
                                                        child: Stack(
                                                          clipBehavior: Clip.none,
                                                          children: [
                                                            Icon(
                                                              item.icon,
                                                              size: 21,
                                                              color: color,
                                                            ),
                                                            if (badgeCount > 0)
                                                              Positioned(
                                                                right: -6,
                                                                top: -4,
                                                                child: Container(
                                                                  padding: const EdgeInsets.symmetric(
                                                                    horizontal: 4,
                                                                    vertical: 1,
                                                                  ),
                                                                  decoration: BoxDecoration(
                                                                    color: const Color(0xFFEF4444),
                                                                    borderRadius:
                                                                        BorderRadius.circular(99),
                                                                  ),
                                                                  child: Text(
                                                                    badgeCount > 99
                                                                        ? '99+'
                                                                        : '$badgeCount',
                                                                    style: const TextStyle(
                                                                      color: Colors.white,
                                                                      fontSize: 8.5,
                                                                      fontWeight: FontWeight.w900,
                                                                      height: 1.1,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                                    child: FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      child: Text(
                                                        item.label,
                                                        maxLines: 1,
                                                        softWrap: false,
                                                        overflow: TextOverflow.ellipsis,
                                                        textAlign: TextAlign.center,
                                                        style: TextStyle(
                                                          fontFamily: 'Nunito',
                                                          fontSize: 10.5,
                                                          height: 1.15,
                                                          fontWeight: t > 0.5
                                                              ? FontWeight.w800
                                                              : FontWeight.w600,
                                                          color: color,
                                                          shadows: [
                                                            Shadow(
                                                              color: isDark
                                                                  ? Colors.black.withValues(alpha: 0.35)
                                                                  : Colors.white.withValues(alpha: 0.55),
                                                              blurRadius: 2,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (isWide) {
      return SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: pill,
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: pill,
    );
  }
}

class _SpecularGlassBorderPainter extends CustomPainter {
  final bool isDark;
  final double radius;

  const _SpecularGlassBorderPainter({
    required this.isDark,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.36),
                const Color(0xFF8B6BFF).withValues(alpha: 0.20),
                Colors.white.withValues(alpha: 0.08),
              ]
            : [
                Colors.white.withValues(alpha: 0.92),
                const Color(0xFF6C47FF).withValues(alpha: 0.22),
                Colors.white.withValues(alpha: 0.30),
              ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularGlassBorderPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.radius != radius;
}

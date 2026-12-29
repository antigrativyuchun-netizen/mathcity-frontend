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

/// Apple iOS 26 "Liquid Glass" floating capsule bottom navigation bar.
///
/// Design & performance architecture:
/// - Concentric floating capsule geometry (outer r=34, inner lens r=29) with a
///   localized [BackdropFilter] wrapped in a [RepaintBoundary] only over the
///   capsule area, delivering crisp frosted glassmorphism across Android
///   Impeller/Skia, iOS, and Web without full-screen shader overhead.
/// - Layered optical glass surface with asymmetric specular caustic rim
///   highlights, inner top refraction sheen, and adaptive Light/Dark optics.
/// - Physics-driven sliding Liquid Glass lens powered by [SpringSimulation]
///   with velocity-linked liquid stretch/squash, tactile press bloom, and
///   optional horizontal finger scrubbing across tabs, while respecting
///   [MediaQuery.disableAnimations] and [lowPowerFallback].
class GlassBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final Map<int, int> badges;
  final bool lowPowerFallback;

  static const double pillHeight = 68.0;
  static const double pillBottomMargin = 10.0;
  static const double _capsuleRadius = pillHeight / 2; // 34.0 true capsule
  static const double _innerHorizontalPadding = 5.0;
  static const double _innerVerticalPadding = 5.0;
  static const double _lensRadius =
      (pillHeight - (_innerVerticalPadding * 2)) / 2; // 29.0 concentric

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
  bool _isDraggingLens = false;
  double _dragVelocity = 0.0;
  late final AnimationController _lensController;
  bool _hasInit = false;

  // Authentic iOS 26 Liquid Glass spring tuning: responsive, fluid, gentle settle.
  static const SpringDescription _lensSpring = SpringDescription(
    mass: 1.0,
    stiffness: 310.0,
    damping: 23.0,
  );

  @override
  void initState() {
    super.initState();
    _activeTab =
        widget.currentIndex.clamp(0, GlassBottomNav.defaultItems.length - 1);
    _lensController = AnimationController.unbounded(
      vsync: this,
      value: _activeTab.toDouble(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final target =
        widget.currentIndex.clamp(0, GlassBottomNav.defaultItems.length - 1);
    if (!_hasInit) {
      _hasInit = true;
      _activeTab = target;
      _lensController.value = _activeTab.toDouble();
    } else if (_activeTab != target && !_isDraggingLens) {
      _activeTab = target;
      _animateLensTo(target.toDouble());
    }
  }

  @override
  void didUpdateWidget(covariant GlassBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target =
        widget.currentIndex.clamp(0, GlassBottomNav.defaultItems.length - 1);
    if (_activeTab != target && !_isDraggingLens) {
      setState(() => _activeTab = target);
      _animateLensTo(target.toDouble());
    }
  }

  bool _shouldReduceMotion() {
    return LiquidGlassMotion.limitedDevice ||
        widget.lowPowerFallback ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }

  void _animateLensTo(double target, {double? initialVelocity}) {
    if (_shouldReduceMotion()) {
      _lensController.stop();
      _lensController.value = target;
      return;
    }
    final velocity = (initialVelocity ?? _lensController.velocity).clamp(
      -5.5,
      5.5,
    );
    final sim = SpringSimulation(
      _lensSpring,
      _lensController.value,
      target,
      velocity,
    );
    _lensController.animateWith(sim);
  }

  void _handleTabTap(int index, {double? initialVelocity}) {
    if (!kIsWeb) {
      HapticFeedback.selectionClick();
    }
    if (index != _activeTab) {
      setState(() => _activeTab = index);
      _animateLensTo(index.toDouble(), initialVelocity: initialVelocity);
    } else if ((_lensController.value - index).abs() > 0.01) {
      _animateLensTo(index.toDouble(), initialVelocity: initialVelocity);
    }
    if (widget.onTap != null) {
      widget.onTap!(index);
    } else {
      final router = GoRouter.maybeOf(context);
      router?.go(GlassBottomNav.defaultItems[index].route);
    }
  }

  void _handleDragStart(DragStartDetails details, double trackWidth, int count) {
    if (_shouldReduceMotion() || trackWidth <= 0) return;
    _lensController.stop();
    setState(() {
      _isDraggingLens = true;
      _pressedIndex = null;
      _dragVelocity = 0.0;
    });
    _updateDragPosition(details.localPosition.dx, trackWidth, count);
  }

  void _handleDragUpdate(
    DragUpdateDetails details,
    double trackWidth,
    int count,
  ) {
    if (!_isDraggingLens || trackWidth <= 0) return;
    final slotW = trackWidth / count;
    _dragVelocity = (details.delta.dx / slotW) * 18.0;
    _updateDragPosition(details.localPosition.dx, trackWidth, count);
  }

  void _updateDragPosition(double localDx, double trackWidth, int count) {
    final slotW = trackWidth / count;
    final rawIndex = ((localDx - slotW / 2) / slotW).clamp(
      0.0,
      (count - 1).toDouble(),
    );
    final nearest = rawIndex.round().clamp(0, count - 1);
    if (nearest != _activeTab && !kIsWeb) {
      HapticFeedback.selectionClick();
    }
    _lensController.value = rawIndex;
    if (nearest != _activeTab) {
      setState(() => _activeTab = nearest);
    }
  }

  void _handleDragEnd(DragEndDetails details, double trackWidth, int count) {
    if (!_isDraggingLens) return;
    final slotW = trackWidth > 0 ? trackWidth / count : 1.0;
    final releaseVelocity =
        (details.velocity.pixelsPerSecond.dx / slotW).clamp(-5.0, 5.0);
    final targetIndex = _lensController.value.round().clamp(0, count - 1);
    setState(() {
      _isDraggingLens = false;
      _dragVelocity = 0.0;
    });
    _handleTabTap(targetIndex, initialVelocity: releaseVelocity);
  }

  void _handleDragCancel() {
    if (!_isDraggingLens) return;
    setState(() {
      _isDraggingLens = false;
      _dragVelocity = 0.0;
    });
    _animateLensTo(_activeTab.toDouble());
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
    final lightweight =
        LiquidGlassMotion.limitedDevice || widget.lowPowerFallback;
    final reduceMotion = lightweight || media.disableAnimations;
    final horizMargin = screenW < 360 ? 10.0 : 18.0;
    final isWide = screenW >= 600;
    final itemCount = GlassBottomNav.defaultItems.length;

    // Rich dynamic glass blur (Apple iOS 26 translucent material)
    final double blurSigma = kIsWeb ? 22.0 : 28.0;

    // Warm Atelier Liquid Glass floating dock fill (frosted white → soft mint)
    final List<Color> glassFill = isDark
        ? [
            const Color(0xFF142A22).withValues(alpha: lightweight ? 0.96 : 0.78),
            const Color(0xFF0C1D17).withValues(alpha: lightweight ? 0.97 : 0.72),
            const Color(0xFF10251E).withValues(alpha: lightweight ? 0.96 : 0.76),
          ]
        : [
            Colors.white.withValues(alpha: lightweight ? 0.97 : 0.88),
            const Color(0xFFEBF5EF).withValues(alpha: lightweight ? 0.96 : 0.80),
            Colors.white.withValues(alpha: lightweight ? 0.97 : 0.84),
          ];

    // Warm Atelier Emerald Teal active & forest-muted inactive contrast
    final Color activeColor =
        isDark ? const Color(0xFF10B981) : const Color(0xFF047857);
    final Color inactiveColor = isDark
        ? const Color(0xFF96B8A8)
        : const Color(0xFF47685A);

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
            borderRadius: BorderRadius.circular(GlassBottomNav._capsuleRadius),
            boxShadow: lightweight
                ? null
                : [
                    // Wide diffused floating emerald ambient shadow
                    BoxShadow(
                      color: (isDark ? Colors.black : const Color(0xFF047857))
                          .withValues(alpha: isDark ? 0.48 : 0.16),
                      blurRadius: 32,
                      spreadRadius: -4,
                      offset: const Offset(0, 12),
                    ),
                    // Tight contact shadow directly beneath the glass capsule
                    BoxShadow(
                      color: (isDark ? Colors.black : const Color(0xFF047857))
                          .withValues(alpha: isDark ? 0.28 : 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(GlassBottomNav._capsuleRadius),
            child: BackdropFilter(
              enabled: !lightweight,
              filter: ImageFilter.blur(
                sigmaX: blurSigma,
                sigmaY: blurSigma,
                tileMode: TileMode.clamp,
              ),
              child: CustomPaint(
                foregroundPainter: _LiquidGlassShellBorderPainter(
                  isDark: isDark,
                  radius: GlassBottomNav._capsuleRadius,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius:
                        BorderRadius.circular(GlassBottomNav._capsuleRadius),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.52, 1.0],
                      colors: glassFill,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // Soft upper-surface specular light sweep across the glass
                      Positioned(
                        top: 1.0,
                        left: 20,
                        right: 20,
                        height: 20,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white
                                      .withValues(alpha: isDark ? 0.14 : 0.62),
                                  Colors.white
                                      .withValues(alpha: isDark ? 0.03 : 0.12),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Subtle bottom caustic bounce light inside the glass shell
                      Positioned(
                        bottom: 1.0,
                        left: 34,
                        right: 34,
                        height: 8,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  Colors.white
                                      .withValues(alpha: isDark ? 0.08 : 0.28),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Interactive inner track: Sliding Liquid Glass Lens + 5 Equal Tabs
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: GlassBottomNav._innerHorizontalPadding,
                            vertical: GlassBottomNav._innerVerticalPadding,
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final trackW = constraints.maxWidth;
                              final slotW = trackW / itemCount;

                              return GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onHorizontalDragStart: (d) =>
                                    _handleDragStart(d, trackW, itemCount),
                                onHorizontalDragUpdate: (d) =>
                                    _handleDragUpdate(d, trackW, itemCount),
                                onHorizontalDragEnd: (d) =>
                                    _handleDragEnd(d, trackW, itemCount),
                                onHorizontalDragCancel: _handleDragCancel,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    // 1. Physics-driven Apple iOS 26 Liquid Glass Lens Indicator
                                    AnimatedBuilder(
                                      animation: _lensController,
                                      builder: (context, _) {
                                        final pos = _lensController.value.clamp(
                                          0.0,
                                          (itemCount - 1).toDouble(),
                                        );
                                        final progress = itemCount > 1
                                            ? pos / (itemCount - 1)
                                            : 0.5;
                                        final speed = reduceMotion
                                            ? 0.0
                                            : (_isDraggingLens
                                                ? _dragVelocity.abs()
                                                : _lensController.velocity.abs());
                                        final stretch =
                                            (speed / 15.0).clamp(0.0, 0.14);
                                        final isPressedActive =
                                            _isDraggingLens ||
                                                (_pressedIndex != null &&
                                                    _pressedIndex == _activeTab);
                                        final bloomScale =
                                            (!reduceMotion && isPressedActive)
                                                ? 1.055
                                                : 1.0;

                                        final leftOffset = pos * slotW;
                                        return Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Positioned(
                                              left: leftOffset,
                                              top: 0,
                                              bottom: 0,
                                              width: slotW,
                                              child: IgnorePointer(
                                                child: Transform.scale(
                                                  scaleX: (1.0 + stretch) *
                                                      bloomScale,
                                                  scaleY:
                                                      (1.0 - stretch * 0.24) *
                                                          bloomScale,
                                                  child: _LiquidGlassLens(
                                                    isDark: isDark,
                                                    isElevated: isPressedActive,
                                                    lightShift: progress,
                                                    radius: GlassBottomNav
                                                        ._lensRadius,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),

                                    // 2. Interactive 5 Equal-Width Tabs aligned over lens slots
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: List.generate(itemCount, (index) {
                                        final item =
                                            GlassBottomNav.defaultItems[index];
                                        final isSelected = index == _activeTab;
                                        final isPressed =
                                            _pressedIndex == index;
                                        final badgeCount =
                                            widget.badges[index] ?? 0;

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
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                onTapDown: (_) => setState(
                                                  () => _pressedIndex = index,
                                                ),
                                                onTapUp: (_) {
                                                  setState(
                                                    () => _pressedIndex = null,
                                                  );
                                                  _handleTabTap(index);
                                                },
                                                onTapCancel: () => setState(
                                                  () => _pressedIndex = null,
                                                ),
                                                child: AnimatedScale(
                                                  scale: (!reduceMotion &&
                                                          isPressed)
                                                      ? 0.94
                                                      : 1.0,
                                                  duration: reduceMotion
                                                      ? Duration.zero
                                                      : const Duration(
                                                          milliseconds: 120,
                                                        ),
                                                  curve: Curves.easeOutCubic,
                                                  child: TweenAnimationBuilder<
                                                      double>(
                                                    tween: Tween<double>(
                                                      end:
                                                          isSelected ? 1.0 : 0.0,
                                                    ),
                                                    duration: reduceMotion
                                                        ? Duration.zero
                                                        : const Duration(
                                                            milliseconds: 220,
                                                          ),
                                                    curve: Curves.easeOutCubic,
                                                    builder: (context, t, _) {
                                                      final color = Color.lerp(
                                                        inactiveColor,
                                                        activeColor,
                                                        t,
                                                      )!;
                                                      final iconScale =
                                                          1.0 + (0.07 * t);

                                                      return Center(
                                                        child: Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            SizedBox(
                                                              height: 24,
                                                              child: Center(
                                                                child: Transform
                                                                    .translate(
                                                                  offset: Offset(
                                                                    0,
                                                                    -0.6 * t,
                                                                  ),
                                                                  child:
                                                                      Transform
                                                                          .scale(
                                                                    scale:
                                                                        iconScale,
                                                                    child: Stack(
                                                                      clipBehavior:
                                                                          Clip.none,
                                                                      children: [
                                                                        Icon(
                                                                          item.icon,
                                                                          size: 21.5,
                                                                          color:
                                                                              color,
                                                                        ),
                                                                        if (badgeCount >
                                                                            0)
                                                                          Positioned(
                                                                            right:
                                                                                -6,
                                                                            top:
                                                                                -4,
                                                                            child:
                                                                                Container(
                                                                              padding: const EdgeInsets.symmetric(
                                                                                horizontal:
                                                                                    4.5,
                                                                                vertical:
                                                                                    1,
                                                                              ),
                                                                              decoration:
                                                                                  BoxDecoration(
                                                                                color: const Color(0xFFFF3B30),
                                                                                borderRadius: BorderRadius.circular(99),
                                                                                border: Border.all(
                                                                                  color: isDark
                                                                                      ? const Color(0xFF1C1E2C)
                                                                                      : Colors.white,
                                                                                  width: 1.0,
                                                                                ),
                                                                              ),
                                                                              child:
                                                                                  Text(
                                                                                badgeCount > 99 ? '99+' : '$badgeCount',
                                                                                style: const TextStyle(
                                                                                  color: Colors.white,
                                                                                  fontSize: 8.5,
                                                                                  fontWeight: FontWeight.w800,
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
                                                            ),
                                                            const SizedBox(
                                                              height: 2,
                                                            ),
                                                            Padding(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                horizontal: 3,
                                                              ),
                                                              child: FittedBox(
                                                                fit: BoxFit
                                                                    .scaleDown,
                                                                child: Text(
                                                                  item.label,
                                                                  maxLines: 1,
                                                                  softWrap:
                                                                      false,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  textAlign:
                                                                      TextAlign
                                                                          .center,
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        10.5,
                                                                    height:
                                                                        1.15,
                                                                    letterSpacing:
                                                                        -0.15,
                                                                    fontWeight: t >
                                                                            0.5
                                                                        ? FontWeight
                                                                            .w700
                                                                        : FontWeight
                                                                            .w500,
                                                                    color:
                                                                        color,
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
                                  ],
                                ),
                              );
                            },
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
            constraints: const BoxConstraints(maxWidth: 520),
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

/// Raised concentric Liquid Glass lens bubble that glides behind the active tab.
class _LiquidGlassLens extends StatelessWidget {
  final bool isDark;
  final bool isElevated;
  final double lightShift;
  final double radius;

  const _LiquidGlassLens({
    required this.isDark,
    required this.isElevated,
    required this.lightShift,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final shiftX = -0.65 + (lightShift * 0.55);

    return CustomPaint(
      foregroundPainter: _LiquidGlassLensBorderPainter(
        isDark: isDark,
        lightShift: lightShift,
        radius: radius,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment(shiftX, -1.0),
            end: Alignment(-shiftX * 0.6, 1.0),
            stops: const [0.0, 0.48, 1.0],
            colors: isDark
                ? [
                    const Color(0xFF10B981)
                        .withValues(alpha: isElevated ? 0.28 : 0.20),
                    const Color(0xFF064E3B)
                        .withValues(alpha: isElevated ? 0.42 : 0.34),
                    const Color(0xFF10B981)
                        .withValues(alpha: isElevated ? 0.16 : 0.12),
                  ]
                : [
                    Colors.white.withValues(alpha: isElevated ? 0.99 : 0.96),
                    const Color(0xFFF5FAF7)
                        .withValues(alpha: isElevated ? 0.94 : 0.88),
                    Colors.white.withValues(alpha: isElevated ? 0.96 : 0.92),
                  ],
          ),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : const Color(0xFF047857))
                  .withValues(
                alpha: isDark
                    ? (isElevated ? 0.36 : 0.26)
                    : (isElevated ? 0.18 : 0.14),
              ),
              blurRadius: isElevated ? 14 : 9,
              spreadRadius: -1,
              offset: Offset(0, isElevated ? 4 : 2),
            ),
            if (!isDark)
              BoxShadow(
                color: const Color(0xFF5634EA)
                    .withValues(alpha: isElevated ? 0.10 : 0.06),
                blurRadius: 12,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Upper refractive dome highlight inside the lens droplet
              Positioned(
                top: 1.0,
                left: 8,
                right: 8,
                height: 16,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: isDark ? 0.26 : 0.80),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asymmetric specular glass rim for the outer floating capsule (iOS 26 optics).
class _LiquidGlassShellBorderPainter extends CustomPainter {
  final bool isDark;
  final double radius;

  const _LiquidGlassShellBorderPainter({
    required this.isDark,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Primary crisp optical edge refraction rim
    final outerRRect = RRect.fromRectAndRadius(
      rect.deflate(0.55),
      Radius.circular(radius),
    );
    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.32, 0.68, 1.0],
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.42),
                Colors.white.withValues(alpha: 0.14),
                Colors.white.withValues(alpha: 0.07),
                Colors.white.withValues(alpha: 0.24),
              ]
            : [
                Colors.white.withValues(alpha: 0.96),
                Colors.white.withValues(alpha: 0.56),
                Colors.black.withValues(alpha: 0.06),
                Colors.white.withValues(alpha: 0.74),
              ],
      ).createShader(rect);
    canvas.drawRRect(outerRRect, outerPaint);

    // 2. Subtle inner bevel highlight for physical glass thickness
    final innerRRect = RRect.fromRectAndRadius(
      rect.deflate(1.6),
      Radius.circular((radius - 1.1).clamp(0.0, radius)),
    );
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.14),
                Colors.white.withValues(alpha: 0.0),
                Colors.white.withValues(alpha: 0.06),
              ]
            : [
                Colors.white.withValues(alpha: 0.65),
                Colors.white.withValues(alpha: 0.0),
                Colors.white.withValues(alpha: 0.25),
              ],
      ).createShader(rect);
    canvas.drawRRect(innerRRect, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassShellBorderPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.radius != radius;
}

/// Dynamic caustic specular rim for the sliding active Liquid Glass lens.
class _LiquidGlassLensBorderPainter extends CustomPainter {
  final bool isDark;
  final double lightShift;
  final double radius;

  const _LiquidGlassLensBorderPainter({
    required this.isDark,
    required this.lightShift,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.55),
      Radius.circular(radius),
    );
    final alignX = -0.8 + (lightShift * 0.7);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05
      ..shader = LinearGradient(
        begin: Alignment(alignX, -1.0),
        end: Alignment(-alignX, 1.0),
        stops: const [0.0, 0.45, 1.0],
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.52),
                Colors.white.withValues(alpha: 0.14),
                Colors.white.withValues(alpha: 0.28),
              ]
            : [
                Colors.white.withValues(alpha: 1.0),
                Colors.white.withValues(alpha: 0.45),
                Colors.white.withValues(alpha: 0.82),
              ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassLensBorderPainter oldDelegate) =>
      oldDelegate.isDark != isDark ||
      oldDelegate.radius != radius ||
      (oldDelegate.lightShift - lightShift).abs() > 0.01;
}

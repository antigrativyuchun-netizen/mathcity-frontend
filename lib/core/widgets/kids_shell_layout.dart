import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../responsive.dart';
import '../theme/app_theme.dart';
import '../../shared/widgets/glass_bottom_nav.dart';
import 'mathcity_bottom_nav.dart';

/// Scope to signal whether child screens are hosted inside the persistent Shell.
/// When true, child screens omit their individual bottom bars to prevent duplicates.
class KidsNavShellScope extends InheritedWidget {
  final bool hasShell;
  final bool hasBottomBar;

  const KidsNavShellScope({
    super.key,
    required this.hasShell,
    this.hasBottomBar = false,
    required super.child,
  });

  static bool of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<KidsNavShellScope>()
            ?.hasShell ??
        false;
  }

  static bool hasBottomBarOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<KidsNavShellScope>();
    if (scope == null) return false;
    return scope.hasShell && scope.hasBottomBar;
  }

  @override
  bool updateShouldNotify(KidsNavShellScope oldWidget) =>
      hasShell != oldWidget.hasShell ||
      hasBottomBar != oldWidget.hasBottomBar;
}

/// Persistent Layout Shell for MathCity AI primary navigation tabs:
/// - Index 0: Asosiy (/kids/home)
/// - Index 1: Darslar (/kids/lessons)
/// - Index 2: AI Ustoz (/kids/ai-tutor)
/// - Index 3: Reyting (/kids/leaderboard)
/// - Index 4: Profil (/kids/profile)
///
/// Supports both [StatefulNavigationShell] (for stateful IndexedStack branch
/// preservation in production routing) and direct [child] (for ShellRoute tests).
class KidsShellLayout extends StatelessWidget {
  final Widget? child;
  final StatefulNavigationShell? navigationShell;

  const KidsShellLayout({
    super.key,
    this.child,
    this.navigationShell,
  }) : assert(child != null || navigationShell != null);

  int _calculateIndex(BuildContext context) {
    try {
      final location = GoRouterState.of(context).uri.path;
      if (location.startsWith('/kids/lessons')) {
        return 1;
      } else if (location.startsWith(FamiliesPolicy.tab)) {
        return 2;
      } else if (location.startsWith('/kids/leaderboard')) {
        return 3;
      } else if (location.startsWith('/kids/profile')) {
        return 4;
      } else if (location.startsWith('/kids/home')) {
        return 0;
      }
    } catch (_) {}
    if (navigationShell != null) return navigationShell!.currentIndex;
    return 0;
  }

  void _onSelectTab(BuildContext context, int index) {
    if (navigationShell != null) {
      navigationShell!.goBranch(
        index,
        initialLocation: index == navigationShell!.currentIndex,
      );
      return;
    }
    context.go(GlassBottomNav.defaultItems[index].route);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final currentIndex = _calculateIndex(context);
    final media = MediaQuery.of(context);
    final isKeyboardOpen = media.viewInsets.bottom > 0;
    final reduceMotion = media.disableAnimations;

    final rawContent = navigationShell ?? child!;
    final animatedContent = _SmoothShellTabWrapper(
      tabIndex: currentIndex,
      reduceMotion: reduceMotion,
      child: RepaintBoundary(child: rawContent),
    );

    if (context.isCompact) {
      return Scaffold(
        backgroundColor: colors.bg,
        extendBody: true,
        body: KidsNavShellScope(
          hasShell: true,
          hasBottomBar: !isKeyboardOpen,
          child: animatedContent,
        ),
        bottomNavigationBar: isKeyboardOpen
            ? null
            : MathCityBottomNav(
                currentIndex: currentIndex,
                onTap: (idx) => _onSelectTab(context, idx),
              ),
      );
    }

    if (context.isMedium) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Scaffold(
        backgroundColor: colors.bg,
        extendBody: true,
        body: DecoratedBox(
          decoration: mathCityWideBackdropDecoration(isDark),
          child: ResponsiveBody(
            tabletMaxWidth: Breakpoints.maxCardWidth,
            showWideBackdrop: false,
            child: KidsNavShellScope(
              hasShell: true,
              hasBottomBar: !isKeyboardOpen,
              child: animatedContent,
            ),
          ),
        ),
        bottomNavigationBar: isKeyboardOpen
            ? null
            : SafeArea(
                top: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  heightFactor: 1.0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: MathCityBottomNav(
                      currentIndex: currentIndex,
                      onTap: (idx) => _onSelectTab(context, idx),
                    ),
                  ),
                ),
              ),
      );
    }

    return AdaptiveScaffold(
      currentNavIndex: currentIndex,
      body: KidsNavShellScope(
        hasShell: true,
        hasBottomBar: false,
        child: animatedContent,
      ),
    );
  }
}

class _SmoothShellTabWrapper extends StatefulWidget {
  final int tabIndex;
  final bool reduceMotion;
  final Widget child;

  const _SmoothShellTabWrapper({
    required this.tabIndex,
    required this.reduceMotion,
    required this.child,
  });

  @override
  State<_SmoothShellTabWrapper> createState() => _SmoothShellTabWrapperState();
}

class _SmoothShellTabWrapperState extends State<_SmoothShellTabWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 190),
      value: 1.0,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0.85, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.015),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didUpdateWidget(covariant _SmoothShellTabWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabIndex != widget.tabIndex) {
      if (widget.reduceMotion) {
        _controller.value = 1.0;
      } else {
        _controller
          ..value = 0.0
          ..forward();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reduceMotion) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

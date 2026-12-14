import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';

/// Smooth staggered bottom-up entrance animation (transform + opacity only).
class HomeStaggerReveal extends StatefulWidget {
  final int index;
  final Widget child;

  const HomeStaggerReveal({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<HomeStaggerReveal> createState() => _HomeStaggerRevealState();
}

class _HomeStaggerRevealState extends State<HomeStaggerReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(curved);

    final delayMs = (widget.index * 45).clamp(0, 320);
    if (delayMs == 0) {
      _controller.forward();
    } else {
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnim) return widget.child;

    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

/// Tactile scale 0.97 press feedback wrapper for Home cards and buttons.
class HomePressableCard extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;

  const HomePressableCard({
    super.key,
    required this.onTap,
    required this.child,
  });

  @override
  State<HomePressableCard> createState() => _HomePressableCardState();
}

class _HomePressableCardState extends State<HomePressableCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return AnimatedScale(
      scale: (!disableAnim && _isPressed) ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        child: widget.child,
      ),
    );
  }
}

/// Header Plan Badge (Gold gradient for PRO, Purple-Pink shimmering crown for MAX, or "PRO olish" CTA for FREE).
class HomeProHeaderBadge extends StatefulWidget {
  final bool isPro;
  final String plan; // 'FREE' | 'PRO' | 'MAX'
  final VoidCallback onTapGetPro;

  const HomeProHeaderBadge({
    super.key,
    required this.isPro,
    this.plan = '',
    required this.onTapGetPro,
  });

  @override
  State<HomeProHeaderBadge> createState() => _HomeProHeaderBadgeState();
}

class _HomeProHeaderBadgeState extends State<HomeProHeaderBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shineController;

  @override
  void initState() {
    super.initState();
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _shineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final resolvedPlan = widget.plan.isNotEmpty
        ? widget.plan.toUpperCase()
        : (widget.isPro ? 'PRO' : 'FREE');
    final isMax = resolvedPlan == 'MAX';
    final isPro = resolvedPlan == 'PRO';

    if (isMax || isPro) {
      return HomePressableCard(
        onTap: widget.onTapGetPro,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Stack(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  gradient: isMax
                      ? const LinearGradient(
                          colors: [
                            Color(0xFF6D28D9),
                            Color(0xFF9333EA),
                            Color(0xFFEC4899),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : const LinearGradient(
                          colors: [
                            Color(0xFFFFEA70),
                            Color(0xFFF59E0B),
                            Color(0xFFD97706),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isMax
                        ? Colors.white.withValues(alpha: 0.65)
                        : const Color(0xFFFFF3B0).withValues(alpha: 0.75),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (isMax
                              ? const Color(0xFFEC4899)
                              : const Color(0xFFF59E0B))
                          .withValues(alpha: 0.44),
                      blurRadius: 9,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isMax
                          ? Icons.workspace_premium_rounded
                          : Icons.bolt_rounded,
                      size: 12,
                      color: isMax
                          ? const Color(0xFFFDE047)
                          : const Color(0xFF3E1C00),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      isMax ? 'MAX' : 'PRO',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: isMax ? Colors.white : const Color(0xFF3E1C00),
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              if (!disableAnim)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _shineController,
                      builder: (context, _) {
                        return FractionallySizedBox(
                          alignment: Alignment(
                              -2.2 + (_shineController.value * 4.4), 0),
                          widthFactor: 0.45,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  Colors.white
                                      .withValues(alpha: isMax ? 0.55 : 0.42),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return HomePressableCard(
      onTap: widget.onTapGetPro,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Stack(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFFFE066),
                    Color(0xFFF59E0B),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.34),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('👑', style: TextStyle(fontSize: 10)),
                  SizedBox(width: 3),
                  Text(
                    'PRO olish',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF3E1C00),
                    ),
                  ),
                ],
              ),
            ),
            if (!disableAnim)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _shineController,
                    builder: (context, _) {
                      return FractionallySizedBox(
                        alignment: Alignment(
                            -2.2 + (_shineController.value * 4.4), 0),
                        widthFactor: 0.4,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Colors.white.withValues(alpha: 0.40),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Two-column compact equal-height grid: Left = AI Ustoz, Right = Bugungi vazifalar.
class HomeAiAndTasksGrid extends StatefulWidget {
  final AppThemeColors colors;
  final int completedTasksCount;
  final int totalTasksCount;
  final String taskProgressText;
  final VoidCallback onTapAiTutor;
  final VoidCallback onTapDailyTasks;

  const HomeAiAndTasksGrid({
    super.key,
    required this.colors,
    required this.completedTasksCount,
    required this.totalTasksCount,
    required this.taskProgressText,
    required this.onTapAiTutor,
    required this.onTapDailyTasks,
  });

  @override
  State<HomeAiAndTasksGrid> createState() => _HomeAiAndTasksGridState();
}

class _HomeAiAndTasksGridState extends State<HomeAiAndTasksGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _onlinePulseController;

  @override
  void initState() {
    super.initState();
    _onlinePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _onlinePulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final isDark = colors.isDark;
    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final total = widget.totalTasksCount > 0 ? widget.totalTasksCount : 1;
    final done = widget.completedTasksCount.clamp(0, total);
    final taskRatio = (done / total).clamp(0.0, 1.0);

    final cardDecoration = BoxDecoration(
      color: isDark ? const Color(0xFF160E36).withValues(alpha: 0.90) : colors.card,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: isDark
            ? const Color(0xFF8B5CF6).withValues(alpha: 0.28)
            : colors.border,
        width: 1.1,
      ),
      boxShadow: [
        BoxShadow(
          color: isDark
              ? const Color(0xFF5B21B6).withValues(alpha: 0.16)
              : const Color(0xFF5B4CF0).withValues(alpha: 0.06),
          blurRadius: 14,
          offset: const Offset(0, 5),
        ),
      ],
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // LEFT CARD: AI USTOZ
          Expanded(
            child: HomePressableCard(
              onTap: widget.onTapAiTutor,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: cardDecoration,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF7C3AED)
                                    .withValues(alpha: 0.34),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/images/ai_ustoz_logo.png',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.smart_toy_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                        // Pulsing Green Online Indicator
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (disableAnim)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFF22C55E),
                                    ),
                                  )
                                else
                                  AnimatedBuilder(
                                    animation: _onlinePulseController,
                                    builder: (context, _) {
                                      final glow =
                                          0.25 + (_onlinePulseController.value * 0.45);
                                      final scale =
                                          0.92 + (_onlinePulseController.value * 0.22);
                                      return Transform.scale(
                                        scale: scale,
                                        child: Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: const Color(0xFF36D98A),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFF36D98A)
                                                    .withValues(alpha: glow),
                                                blurRadius: 7,
                                                spreadRadius: 1.5,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                const SizedBox(width: 4),
                                const Text(
                                  'Onlayn',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF22C55E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Ustoz',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Matematika ustozing',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colors.muted,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          // RIGHT CARD: BUGUNGI VAZIFALAR
          Expanded(
            child: HomePressableCard(
              onTap: widget.onTapDailyTasks,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: cardDecoration,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0, end: taskRatio),
                            duration: disableAnim
                                ? Duration.zero
                                : const Duration(milliseconds: 600),
                            curve: Curves.easeOutCubic,
                            builder: (context, val, _) {
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox(
                                    width: 42,
                                    height: 42,
                                    child: CircularProgressIndicator(
                                      value: val,
                                      strokeWidth: 4.2,
                                      strokeCap: StrokeCap.round,
                                      backgroundColor: isDark
                                          ? Colors.white.withValues(alpha: 0.12)
                                          : const Color(0xFFEDE9FE),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        Color(0xFF7C3AED),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$done/$total',
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: colors.ink,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13,
                          color: colors.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bugungi vazifalar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.taskProgressText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colors.muted,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

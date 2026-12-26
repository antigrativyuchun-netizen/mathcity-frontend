import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/seasonal_theme.dart';
import '../../../shared/models/weekly_activity_model.dart';
import '../../../shared/providers/student_provider.dart';
import '../../../shared/providers/weekly_activity_provider.dart';

class WeeklyStreakCard extends ConsumerStatefulWidget {
  final AppThemeColors colors;

  const WeeklyStreakCard({
    super.key,
    required this.colors,
  });

  @override
  ConsumerState<WeeklyStreakCard> createState() => _WeeklyStreakCardState();
}

class _WeeklyStreakCardState extends ConsumerState<WeeklyStreakCard>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;
  late final AnimationController _flickerController;
  late final AnimationController _celebrateController;

  int _previousStreak = 0;
  ActivityLevel _previousTodayLevel = ActivityLevel.none;
  bool _hasInitializedState = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnimation = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );

    _flickerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    )..repeat(reverse: true);

    _celebrateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _flickerController.dispose();
    _celebrateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activityState = ref.watch(weeklyActivityProvider);
    final student = ref.watch(studentProvider).student;
    final isProUser = student?.isPro ?? false;
    final data = activityState.data;
    final colors = widget.colors;
    final isDark = colors.isDark;
    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    final streak = data.currentStreak;
    final todayLevel = data.todayLevel;
    final todayNeedSave = data.todayNeedSave;

    if (!_hasInitializedState) {
      _previousStreak = streak;
      _previousTodayLevel = todayLevel;
      _hasInitializedState = true;
    } else if (streak > _previousStreak ||
        (_previousTodayLevel == ActivityLevel.none &&
            todayLevel != ActivityLevel.none)) {
      if (!disableAnim && !_celebrateController.isAnimating) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _celebrateController.forward(from: 0.0);
        });
      }
      _previousStreak = streak;
      _previousTodayLevel = todayLevel;
    } else if (streak != _previousStreak || todayLevel != _previousTodayLevel) {
      _previousStreak = streak;
      _previousTodayLevel = todayLevel;
    }

    // Dynamic right-side status text
    String statusText = 'Har kuni';
    Color statusColor = colors.muted;

    if (todayLevel == ActivityLevel.high) {
      statusText = 'Ajoyib kun! 🔥';
      statusColor = const Color(0xFFFF7A00);
    } else if (todayLevel == ActivityLevel.medium) {
      statusText = 'Zo‘r natija ⚡';
      statusColor = const Color(0xFFFBBF24);
    } else if (todayNeedSave) {
      statusText = 'Bugun saqlang';
      statusColor = const Color(0xFFF59E0B);
    } else if (todayLevel == ActivityLevel.low) {
      statusText = 'Yaxshi start ✨';
      statusColor = const Color(0xFF10B981);
    }

    final lightweight = LiquidGlassMotion.limitedDevice;
    final cardSigma = LiquidGlassMotion.effectiveBlurSigma(
      enableBlur: true,
      preferredSigma: 20.0,
    );
    final cardSurface = Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      Color(cardSigma > 0 ? 0x78101B3D : 0xCC101B3D),
                      Color(cardSigma > 0 ? 0x5E28195C : 0xBA28195C),
                    ]
                  : [
                      Colors.white.withValues(alpha: cardSigma > 0 ? 0.48 : 0.86),
                      Color(cardSigma > 0 ? 0x6EDDF3FF : 0xB8DDF3FF),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: streak > 0
                  ? const Color(0xFFFFBE23).withValues(alpha: isDark ? 0.45 : 0.65)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.22)
                      : Colors.white.withValues(alpha: 0.90)),
              width: streak > 0 ? 1.4 : 1.25,
            ),
            boxShadow: lightweight
                ? null
                : [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.30)
                          : const Color(0xFF7047F9).withValues(alpha: 0.11),
                      blurRadius: 20,
                      offset: const Offset(0, 7),
                    ),
                    if (streak > 0)
                      BoxShadow(
                        color: const Color(0xFFFFBE23).withValues(alpha: 0.14),
                        blurRadius: 14,
                      ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (streak > 0 && !disableAnim)
                          AnimatedBuilder(
                            animation: _flickerController,
                            builder: (context, child) {
                              final flickerScale =
                                  0.95 + (_flickerController.value * 0.12);
                              return Transform.scale(
                                scale: flickerScale,
                                child: child,
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFFD600),
                                    Color(0xFFFF7A00),
                                    Color(0xFFEF4444),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF7A00)
                                        .withValues(alpha: 0.45),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.local_fire_department_rounded,
                                color: Colors.white,
                                size: 12,
                              ),
                            ),
                          )
                        else
                          Icon(
                            Icons.local_fire_department_rounded,
                            color: streak > 0
                                ? const Color(0xFFFF7A00)
                                : colors.muted.withValues(alpha: 0.42),
                            size: 15,
                          ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: disableAnim
                              ? Text(
                                  '$streak kunlik seriya',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: colors.ink,
                                  ),
                                )
                              : TweenAnimationBuilder<int>(
                                  tween: IntTween(
                                      begin: _previousStreak, end: streak),
                                  duration: const Duration(milliseconds: 520),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, val, _) {
                                    return Text(
                                      '$val kunlik seriya',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: colors.ink,
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(
                              alpha: statusText == 'Har kuni' ? 0.10 : 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          statusText,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),

              // 7 Day Circles Row
              Row(
                children: List.generate(data.days.length, (index) {
                  final day = data.days[index];
                  return Expanded(
                    child: _buildDayItem(
                        day, isDark, colors, isProUser, disableAnim),
                  );
                }),
              ),
            ],
          ),
        );
    final cardRadius = BorderRadius.circular(24);
    if (cardSigma > 0) {
      return ClipRRect(
        borderRadius: cardRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: cardSigma, sigmaY: cardSigma),
          child: cardSurface,
        ),
      );
    }
    return ClipRRect(
      borderRadius: cardRadius,
      child: cardSurface,
    );
  }

  Widget _buildDayItem(
    ActivityDayItem day,
    bool isDark,
    AppThemeColors colors,
    bool isProUser,
    bool disableAnim,
  ) {
    final isToday = day.isToday;

    return GestureDetector(
      onTap: () => _showDayDetails(day, colors),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Weekday label
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              day.weekday,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 9,
                fontWeight: isToday ? FontWeight.w900 : FontWeight.w700,
                color: isToday
                    ? (isDark
                        ? const Color(0xFFC4B5FD)
                        : const Color(0xFF6C47FF))
                    : colors.muted,
              ),
            ),
          ),
          const SizedBox(height: 3),

          // Circle representation
          _buildDayCircle(day, isDark, colors, isProUser, disableAnim),
        ],
      ),
    );
  }

  Widget _buildDayCircle(
    ActivityDayItem day,
    bool isDark,
    AppThemeColors colors,
    bool isProUser,
    bool disableAnim,
  ) {
    final isToday = day.isToday;
    final isFuture = day.isFuture;
    final level = day.level;

    // 1. Future day: muted translucent default circle
    if (isFuture) {
      return Container(
        height: 22,
        width: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.08)
              : colors.field.withValues(alpha: 0.55),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.10)
                : colors.border.withValues(alpha: 0.7),
            width: 0.9,
          ),
        ),
        child: Center(
          child: Container(
            width: 3.5,
            height: 3.5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.muted.withValues(alpha: 0.28),
            ),
          ),
        ),
      );
    }

    // 2. Today with NO activity yet: bright purple ring + smooth pulse
    if (isToday && level == ActivityLevel.none) {
      final circle = Container(
        height: 23,
        width: 23,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.16)
              : const Color(0xFF7C3AED).withValues(alpha: 0.08),
          border: Border.all(
            color: const Color(0xFF8B5CF6),
            width: 1.7,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.30),
              blurRadius: 7,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Center(
          child: Icon(
            Icons.local_fire_department_rounded,
            color: Color(0xFFA78BFA),
            size: 12,
          ),
        ),
      );

      if (disableAnim) return circle;

      return AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, _) {
          final scale = 1.0 + (_pulseAnimation.value * 0.09);
          final glowAlpha = 0.22 + (_pulseAnimation.value * 0.34);

          return Transform.scale(
            scale: scale,
            child: Container(
              height: 23,
              width: 23,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? const Color(0xFF8B5CF6).withValues(alpha: 0.16)
                    : const Color(0xFF7C3AED).withValues(alpha: 0.08),
                border: Border.all(
                  color: const Color(0xFF8B5CF6),
                  width: 1.7,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF8B5CF6).withValues(alpha: glowAlpha),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.local_fire_department_rounded,
                  color: Color(0xFFA78BFA),
                  size: 12,
                ),
              ),
            ),
          );
        },
      );
    }

    // 3. Passed day with NO activity: NO "X" — soft muted circle with unlit flame / dot
    if (!isToday && level == ActivityLevel.none) {
      return Container(
        height: 22,
        width: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark
              ? const Color(0xFF94A3B8).withValues(alpha: 0.10)
              : const Color(0xFF8B5CF6).withValues(alpha: 0.07),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.11)
                : const Color(0xFF8B5CF6).withValues(alpha: 0.14),
            width: 0.9,
          ),
        ),
        child: Center(
          child: Icon(
            Icons.local_fire_department_rounded,
            color: colors.muted.withValues(alpha: 0.28),
            size: 11,
          ),
        ),
      );
    }

    // 4. Completed Day (Flame or PRO/High Super-Flame)
    final isSuperFlame = level == ActivityLevel.high ||
        (isProUser && day.lessonsCompleted >= 1 && day.score >= 15);
    final circleSize = isSuperFlame ? 25.0 : 22.0;

    final gradient = isSuperFlame
        ? const LinearGradient(
            colors: [
              Color(0xFFFFEA61),
              Color(0xFFFF8800),
              Color(0xFFEF233C),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : const LinearGradient(
            colors: [
              Color(0xFFFFD60A),
              Color(0xFFFF7A00),
              Color(0xFFEF4444),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );

    final shadows = isSuperFlame
        ? [
            BoxShadow(
              color: const Color(0xFFFFB703).withValues(alpha: 0.58),
              blurRadius: 10,
              spreadRadius: 1.5,
            ),
            BoxShadow(
              color: const Color(0xFFEF233C).withValues(alpha: 0.35),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ]
        : [
            BoxShadow(
              color: const Color(0xFFFF7A00).withValues(alpha: 0.42),
              blurRadius: 7,
              spreadRadius: 0.5,
            ),
          ];

    Widget flameCircle = Container(
      height: circleSize,
      width: circleSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: gradient,
        boxShadow: shadows,
        border: isSuperFlame
            ? Border.all(color: const Color(0xFFFFF3B0), width: 1.2)
            : (isToday ? Border.all(color: Colors.amber, width: 1.1) : null),
      ),
      child: Center(
        child: Icon(
          Icons.local_fire_department_rounded,
          color: Colors.white,
          size: isSuperFlame ? 15 : 13,
        ),
      ),
    );

    if (disableAnim) {
      return flameCircle;
    }

    return AnimatedBuilder(
      animation: Listenable.merge([
        _flickerController,
        if (isToday) _celebrateController,
      ]),
      builder: (context, child) {
        final phase = math.sin(_flickerController.value * math.pi);
        final flickerScale =
            isSuperFlame ? (0.96 + phase * 0.09) : (0.97 + phase * 0.05);
        final popBoost = isToday && _celebrateController.isAnimating
            ? (math.sin(_celebrateController.value * math.pi) * 0.28)
            : 0.0;

        return SizedBox(
          width: 28,
          height: 26,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Sparkle particles for Super Flame OR Today completion burst
              if (isSuperFlame || (isToday && _celebrateController.isAnimating))
                Positioned.fill(
                  child: CustomPaint(
                    painter: _SparkleParticlesPainter(
                      progress: _celebrateController.isAnimating
                          ? _celebrateController.value
                          : _flickerController.value,
                      isBurst: isToday && _celebrateController.isAnimating,
                    ),
                  ),
                ),
              Transform.scale(
                scale: flickerScale + popBoost,
                child: child,
              ),
            ],
          ),
        );
      },
      child: flameCircle,
    );
  }

  void _showDayDetails(ActivityDayItem day, AppThemeColors colors) {
    final isDark = colors.isDark;
    String badgeText;
    Color badgeBg;
    Color badgeTextColor;

    if (day.isFuture) {
      badgeText = 'Kutilmoqda ⏳';
      badgeBg = Colors.grey.withValues(alpha: 0.2);
      badgeTextColor = colors.muted;
    } else {
      switch (day.level) {
        case ActivityLevel.high:
          badgeText = 'Ko‘p faollik 🔥';
          badgeBg = const Color(0xFFFF7A00).withValues(alpha: 0.2);
          badgeTextColor = const Color(0xFFFF7A00);
          break;
        case ActivityLevel.medium:
          badgeText = 'O‘rtacha faollik ⚡';
          badgeBg = const Color(0xFFFBBF24).withValues(alpha: 0.2);
          badgeTextColor = const Color(0xFFD97706);
          break;
        case ActivityLevel.low:
          badgeText = 'Kam faollik 🌱';
          badgeBg = const Color(0xFF10B981).withValues(alpha: 0.2);
          badgeTextColor = const Color(0xFF059669);
          break;
        case ActivityLevel.none:
          badgeText =
              day.isToday ? 'Bugun hali bajarilmadi 🎯' : 'Bajarilmagan ❄️';
          badgeBg = colors.muted.withValues(alpha: 0.15);
          badgeTextColor = colors.muted;
          break;
      }
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final goalProgress = (day.score / 5.0).clamp(0.0, 1.0);
        final heroColor = day.isFuture
            ? const Color(0xFF38BDF8)
            : (day.level == ActivityLevel.high
                ? const Color(0xFFFF7A00)
                : day.level == ActivityLevel.medium
                    ? const Color(0xFFFFBE23)
                    : day.level == ActivityLevel.low
                        ? const Color(0xFF10B981)
                        : const Color(0xFF7047F9));
        final heroIcon = day.isFuture
            ? Icons.ac_unit_rounded
            : (day.level == ActivityLevel.high
                ? Icons.local_fire_department_rounded
                : day.level == ActivityLevel.medium
                    ? Icons.bolt_rounded
                    : day.level == ActivityLevel.low
                        ? Icons.auto_awesome_rounded
                        : Icons.flag_rounded);

        final sheetLightweight = LiquidGlassMotion.limitedDevice;
        final sheetSigma = LiquidGlassMotion.effectiveBlurSigma(
          enableBlur: true,
          preferredSigma: 24.0,
        );
        final sheetSurface = Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [
                            Color(0xF01C1338),
                            Color(0xED10253A),
                            Color(0xED102A24),
                          ]
                        : const [
                            Color(0xFAFFFFFF),
                            Color(0xF4F3F0FF),
                            Color(0xF2EFFAF5),
                          ],
                  ),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: const Color(0xFFFFBE23).withValues(alpha: isDark ? 0.45 : 0.65),
                    width: 1.5,
                  ),
                  boxShadow: sheetLightweight
                      ? null
                      : [
                          BoxShadow(
                            color: const Color(0xFF7047F9).withValues(alpha: 0.24),
                            blurRadius: 28,
                            offset: const Offset(0, -6),
                          ),
                        ],
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top handle
                      Center(
                        child: Container(
                          width: 44,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: colors.muted.withValues(alpha: 0.30),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Festive Hero Header Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              heroColor.withValues(alpha: isDark ? 0.24 : 0.14),
                              const Color(0xFF7047F9)
                                  .withValues(alpha: isDark ? 0.18 : 0.08),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: heroColor.withValues(alpha: 0.38),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    heroColor,
                                    Color.lerp(heroColor, Colors.white, 0.25)!,
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: heroColor.withValues(alpha: 0.42),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Icon(heroIcon, color: Colors.white, size: 25),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    day.weekdayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: colors.ink,
                                    ),
                                  ),
                                  if (day.date.isNotEmpty)
                                    Text(
                                      day.date,
                                      style: TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: colors.muted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: badgeTextColor.withValues(alpha: 0.32),
                                ),
                              ),
                              child: Text(
                                badgeText,
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: badgeTextColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Daily Score Progress Bar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Yangi yil seriya jarayoni',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: colors.muted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${day.score} / 5 bal',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: heroColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: goalProgress,
                          minHeight: 8,
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : const Color(0xFFE7E3FB),
                          valueColor: AlwaysStoppedAnimation<Color>(heroColor),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Stats breakdown
                      _buildStatRow(
                        icon: Icons.check_circle_rounded,
                        iconColor: const Color(0xFF10B981),
                        title: 'To‘g‘ri javoblar',
                        value: '${day.correctAnswers} ta',
                        sub: '+${day.correctAnswers} bal',
                        colors: colors,
                      ),
                      const SizedBox(height: 9),
                      _buildStatRow(
                        icon: Icons.menu_book_rounded,
                        iconColor: const Color(0xFF7047F9),
                        title: 'Tugatilgan darslar',
                        value: '${day.lessonsCompleted} ta',
                        sub: '+${day.lessonsCompleted * 5} bal',
                        colors: colors,
                      ),
                      const SizedBox(height: 9),
                      _buildStatRow(
                        icon: Icons.stars_rounded,
                        iconColor: const Color(0xFFFFBE23),
                        title: 'Jami kunlik bal',
                        value: '${day.score} bal',
                        sub: 'Daraja: ${day.level.labelUz}',
                        colors: colors,
                        isHighlight: true,
                      ),
                      const SizedBox(height: 14),

                      // Festive info note
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFBE23)
                              .withValues(alpha: isDark ? 0.12 : 0.10),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFFFFBE23).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              size: 18,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Har bir to‘g‘ri javob 1 bal, dars tugatish 5 bal beradi. Kamida 1 bal to‘plasangiz seriyangiz davom etadi!',
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.ink.withValues(alpha: 0.85),
                                  height: 1.32,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Premium Gradient Close button
                      SizedBox(
                        height: 50,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF7047F9),
                                Color(0xFF5928E5),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF7047F9)
                                    .withValues(alpha: 0.38),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: const Text(
                              'Tushundim',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
        final sheetRadius = BorderRadius.circular(30);
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ClipRRect(
            borderRadius: sheetRadius,
            child: sheetSigma > 0
                ? BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: sheetSigma,
                      sigmaY: sheetSigma,
                    ),
                    child: sheetSurface,
                  )
                : sheetSurface,
          ),
        );
      },
    );
  }

  Widget _buildStatRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required String sub,
    required AppThemeColors colors,
    bool isHighlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isHighlight
            ? (colors.isDark
                ? const Color(0xFF7C3AED).withValues(alpha: 0.15)
                : const Color(0xFF7C3AED).withValues(alpha: 0.08))
            : (colors.isDark
                ? Colors.white.withValues(alpha: 0.04)
                : colors.field),
        borderRadius: BorderRadius.circular(14),
        border: isHighlight
            ? Border.all(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.4),
                width: 1.2)
            : null,
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: isHighlight ? const Color(0xFF7C3AED) : colors.ink,
                ),
              ),
              Text(
                sub,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: colors.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SparkleParticlesPainter extends CustomPainter {
  final double progress;
  final bool isBurst;

  const _SparkleParticlesPainter({
    required this.progress,
    this.isBurst = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.shortestSide * 0.48;
    const count = 6;
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < count; i++) {
      final angle = (i * (2 * math.pi / count)) + (progress * math.pi * 0.8);
      final dist = isBurst
          ? baseRadius + (progress * 11.0)
          : baseRadius + (math.sin(progress * math.pi + i) * 3.0);
      final alpha = isBurst
          ? (1.0 - progress).clamp(0.0, 1.0)
          : (0.45 + 0.55 * math.sin(progress * math.pi + i * 0.9).abs())
              .clamp(0.0, 1.0);
      paint.color =
          (i.isEven ? const Color(0xFFFFD60A) : const Color(0xFFFF7A00))
              .withValues(alpha: alpha);

      final offset = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      canvas.drawCircle(offset, isBurst ? 1.8 : 1.35, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparkleParticlesPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.isBurst != isBurst;
  }
}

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
  late final AnimationController _celebrateController;

  int _previousStreak = 0;
  ActivityLevel _previousTodayLevel = ActivityLevel.none;
  bool _hasInitializedState = false;

  @override
  void initState() {
    super.initState();
    _celebrateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void dispose() {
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

    // Dynamic right-side status pill (Warm Atelier)
    String statusText = 'Saqlang';
    if (todayLevel == ActivityLevel.high) {
      statusText = 'Ajoyib!';
    } else if (todayLevel == ActivityLevel.medium) {
      statusText = 'Zo‘r!';
    } else if (todayLevel == ActivityLevel.low) {
      statusText = 'Faol';
    } else if (todayNeedSave) {
      statusText = 'Saqlang';
    }

    final xp = student?.totalXP ?? 0;
    final level = student?.level ?? 1;
    final xpInLevel = xp % 100;
    final xpPct = xpInLevel.clamp(0, 100);
    final progressVal = (xpPct / 100.0).clamp(0.08, 1.0);
    final lightweight = LiquidGlassMotion.limitedDevice;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [AtelierColors.cardDark, AtelierColors.tintDark]
              : [
                  Colors.white,
                  Colors.white,
                  AtelierColors.tintLight.withValues(alpha: 0.85),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AtelierColors.border(isDark)),
        boxShadow: lightweight ? null : AtelierColors.cardShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Emerald flame box + Streak count & Level/XP + Copper pill
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: AtelierColors.emeraldBadgeGradient,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AtelierColors.tealSoftFor(isDark),
                    width: 2,
                  ),
                  boxShadow: lightweight
                      ? null
                      : [
                          BoxShadow(
                            color: AtelierColors.teal.withValues(alpha: 0.36),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                ),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  color: AtelierColors.copperSoft,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$streak ',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                              color: AtelierColors.ink(isDark),
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          TextSpan(
                            text: 'kunlik seriya',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AtelierColors.ink(isDark),
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Daraja $level • $xpInLevel / 100 XP',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AtelierColors.muted(isDark),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: AtelierColors.copperSoftFor(isDark),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AtelierColors.copperFor(isDark)
                            .withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AtelierColors.copperFor(isDark),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          statusText,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AtelierColors.copperFor(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Middle row: Emerald XP progress bar + percentage
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: AtelierColors.tint(isDark),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color:
                          AtelierColors.border(isDark).withValues(alpha: 0.6),
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progressVal,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: AtelierColors.emeraldProgressGradient,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$xpPct%',
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AtelierColors.tealAccent(isDark),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Bottom row: 7-day Warm Atelier strip
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AtelierColors.tint(isDark).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AtelierColors.border(isDark).withValues(alpha: 0.8),
              ),
            ),
            child: Row(
              children: List.generate(data.days.length, (index) {
                final day = data.days[index];
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: index == data.days.length - 1 ? 0 : 4,
                    ),
                    child: _buildDayItem(
                      day,
                      isDark,
                      colors,
                      isProUser,
                      disableAnim,
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayItem(
    ActivityDayItem day,
    bool isDark,
    AppThemeColors colors,
    bool isProUser,
    bool disableAnim,
  ) {
    final isActive = day.isToday ||
        (!day.isFuture && day.level != ActivityLevel.none);
    final shortLabel = day.weekday.length > 2
        ? day.weekday.substring(0, 2)
        : day.weekday;

    return GestureDetector(
      onTap: () => _showDayDetails(day, colors),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          gradient: isActive ? AtelierColors.emeraldBadgeGradient : null,
          color: isActive
              ? null
              : AtelierColors.card(isDark).withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive
                ? AtelierColors.copperSoft.withValues(alpha: 0.45)
                : AtelierColors.border(isDark).withValues(alpha: 0.45),
          ),
          boxShadow: isActive && !LiquidGlassMotion.limitedDevice
              ? [
                  BoxShadow(
                    color: AtelierColors.teal.withValues(alpha: 0.34),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                shortLabel,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  color: isActive ? Colors.white : AtelierColors.muted(isDark),
                  height: 1.1,
                ),
              ),
            ),
            const SizedBox(height: 4),
            if (isActive)
              const Icon(
                Icons.local_fire_department_rounded,
                size: 14,
                color: AtelierColors.copperSoft,
              )
            else
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: AtelierColors.border(isDark),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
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
                ? const Color(0xFF047857).withValues(alpha: 0.15)
                : const Color(0xFF047857).withValues(alpha: 0.08))
            : (colors.isDark
                ? Colors.white.withValues(alpha: 0.04)
                : colors.field),
        borderRadius: BorderRadius.circular(14),
        border: isHighlight
            ? Border.all(
                color: const Color(0xFF047857).withValues(alpha: 0.4),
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
                  color: isHighlight ? const Color(0xFF047857) : colors.ink,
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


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
    final isActive =
        day.isToday || (!day.isFuture && day.level != ActivityLevel.none);
    final shortLabel =
        day.weekday.length > 2 ? day.weekday.substring(0, 2) : day.weekday;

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

    if (day.isFuture) {
      badgeText = 'Kutilmoqda ⏳';
    } else {
      switch (day.level) {
        case ActivityLevel.high:
          badgeText = 'Ko‘p faollik 🔥';
          break;
        case ActivityLevel.medium:
          badgeText = 'O‘rtacha faollik ⚡';
          break;
        case ActivityLevel.low:
          badgeText = 'Kam faollik 🌱';
          break;
        case ActivityLevel.none:
          badgeText =
              day.isToday ? 'Bugun hali bajarilmadi 🎯' : 'Bajarilmagan ❄️';
          break;
      }
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final goalProgress = (day.score / 5.0).clamp(0.0, 1.0);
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          decoration: BoxDecoration(
            color: AtelierColors.card(isDark),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AtelierColors.border(isDark)),
            boxShadow: sheetLightweight
                ? null
                : [
                    BoxShadow(
                      color: AtelierColors.tealDeep.withValues(alpha: 0.18),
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
                      color: AtelierColors.border(isDark),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Deep Emerald Hero Card (1:1 Warm Atelier Kunlik Seriya)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: AtelierColors.emeraldHeroGradient,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: sheetLightweight
                        ? null
                        : [
                            BoxShadow(
                              color: AtelierColors.tealDeep
                                  .withValues(alpha: 0.24),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AtelierColors.copperSoft,
                            ),
                            child: Icon(
                              heroIcon,
                              color: AtelierColors.copper,
                              size: 24,
                            ),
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
                                  style: const TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    height: 1.1,
                                  ),
                                ),
                                if (day.date.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    day.date,
                                    style: const TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AtelierColors.tealSoft,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 1,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.eco_rounded,
                                      size: 13,
                                      color: AtelierColors.tealSoft,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      badgeText,
                                      style: const TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Kunlik seriya maqsadi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AtelierColors.tealSoft,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${day.score} / 5 bal',
                            style: const TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: goalProgress,
                          minHeight: 7,
                          backgroundColor: Colors.white.withValues(alpha: 0.16),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AtelierColors.copperSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 3-Column Metric Cards Row (To'g'ri | Darslar | Jami)
                Row(
                  children: [
                    Expanded(
                      child: _buildSheetMetricTile(
                        icon: Icons.check_circle_outline_rounded,
                        iconColor: AtelierColors.tealAccent(isDark),
                        iconBg: AtelierColors.tealSoftFor(isDark),
                        value: '${day.correctAnswers} ta',
                        label: 'To‘g‘ri javoblar',
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildSheetMetricTile(
                        icon: Icons.menu_book_rounded,
                        iconColor: AtelierColors.tealAccent(isDark),
                        iconBg: AtelierColors.tealSoftFor(isDark),
                        value: '${day.lessonsCompleted} ta',
                        label: 'Tugatilgan darslar',
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildSheetMetricTile(
                        icon: Icons.star_outline_rounded,
                        iconColor: AtelierColors.copperFor(isDark),
                        iconBg: AtelierColors.copperSoftFor(isDark),
                        value: '${day.score} bal',
                        label: 'Jami kunlik bal',
                        isDark: isDark,
                        isCopperHighlight: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Subtle Mint Tip Banner
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AtelierColors.tint(isDark),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AtelierColors.border(isDark)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 18,
                        color: AtelierColors.tealAccent(isDark),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Har bir to‘g‘ri javob 1 bal, dars tugatish 5 bal beradi. Kamida 1 bal bilan seriyangiz saqlanadi!',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AtelierColors.muted(isDark),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Solid Emerald Pill CTA
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AtelierColors.teal,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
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

  Widget _buildSheetMetricTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String value,
    required String label,
    required bool isDark,
    bool isCopperHighlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: isCopperHighlight
            ? AtelierColors.copperSoftFor(isDark)
                .withValues(alpha: isDark ? 0.55 : 0.72)
            : AtelierColors.tint(isDark),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCopperHighlight
              ? AtelierColors.copperFor(isDark).withValues(alpha: 0.32)
              : AtelierColors.border(isDark),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: isCopperHighlight
                    ? AtelierColors.copperFor(isDark)
                    : AtelierColors.ink(isDark),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: isCopperHighlight
                  ? AtelierColors.copperFor(isDark)
                  : AtelierColors.muted(isDark),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:mathcity_ai/core/config/families_policy.dart';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_client.dart';
import '../../core/session/guest_session_manager.dart';
import '../../core/responsive/screen_size.dart';
import '../../core/storage/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/announcement_popup.dart';
import '../../core/widgets/popup_manager.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../core/widgets/kids_shell_layout.dart';
import '../../core/widgets/mathcity_bottom_nav.dart';
import '../../shared/widgets/glass_bottom_nav.dart';
import '../../core/widgets/plan_widgets.dart';
import '../../shared/providers/student_provider.dart';
import '../../shared/providers/weekly_activity_provider.dart';
import '../daily_rewards/daily_rewards_service.dart';
import '../daily_rewards/daily_rewards_sheet.dart';
import '../practice/exercise_difficulty_sheet.dart';
import '../pro_lessons/components/pro_lessons_card.dart';
import 'kids_desktop_screen.dart';
import 'kids_tablet_screen.dart';
import 'widgets/weekly_streak_card.dart';

class KidsHomeScreen extends ConsumerStatefulWidget {
  const KidsHomeScreen({
    super.key,
    @visibleForTesting this.seasonalDecorationsOverride,
    @visibleForTesting this.seasonalBrandingOverride,
  });

  @visibleForTesting
  final bool? seasonalDecorationsOverride;
  @visibleForTesting
  final bool? seasonalBrandingOverride;

  @override
  ConsumerState<KidsHomeScreen> createState() => _KidsHomeScreenState();
}

class _KidsHomeScreenState extends ConsumerState<KidsHomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _mathAnimController;
  int _completedTasksCount = 0;
  int _totalTasksCount = 3;
  bool _hasLoadedDailyTasks = false;
  String _taskProgressText = '5 ta matematika masalasini to‘g‘ri yeching';
  int _houseStage = 0;
  bool _isLoadingHouse = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _mathAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    _loadDailyTasks();
    _loadHouseProgress();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        PopupManager.onDashboardLoaded(context, ref);
        PopupManager.startLivePolling(context, ref);
        _checkActiveMiniTestResume();
        _maybeAutoOpenDailyRewards();
      }
    });
  }

  Future<void> _checkActiveMiniTestResume() async {
    if (ApiClient.isGuestModeActive) return;
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) return;
    final uid = ref.read(studentProvider).student?.id;
    if (uid == null || uid.isEmpty) return;
    final activeLessonId = await StorageService.getLatestActiveLessonId(uid);
    if (activeLessonId != null && activeLessonId.isNotEmpty && mounted) {
      context.push('/kids/lesson/$activeLessonId');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted && !_mathAnimController.isAnimating &&
          !LiquidGlassMotion.shouldPauseAnimations(context) &&
          ref.read(animationsEnabledProvider)) {
        _mathAnimController.repeat();
      }
      if (mounted) {
        PopupManager.onDashboardLoaded(context, ref);
        _loadHouseProgress();
        ref.read(weeklyActivityProvider.notifier).refresh();
      }
    } else {
      if (_mathAnimController.isAnimating) {
        _mathAnimController.stop();
      }
    }
  }

  Future<void> _loadHouseProgress() async {
    if (ApiClient.isGuestModeActive) {
      setState(() => _houseStage = GuestSessionManager.instance.houseStage);
      return;
    }
    if (_isLoadingHouse) return;
    _isLoadingHouse = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getInt('mc_house_building_stage') ?? 0;
      if (mounted) setState(() => _houseStage = cached);

      if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) return;

      final res = await ApiClient().dio.get(
            '/games/house-building',
            options: Options(
              validateStatus: (status) => true,
              sendTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
            ),
          );
      if (res.statusCode == 200 &&
          res.data != null &&
          res.data['success'] == true) {
        final s = (res.data['data']['currentStage'] as num?)?.toInt() ?? 0;
        if (mounted) {
          setState(() => _houseStage = s);
        }
        await prefs.setInt('mc_house_building_stage', s);
      }
    } catch (_) {
    } finally {
      _isLoadingHouse = false;
    }
  }

  int _quotaForPlan(String? plan) {
    final upper = (plan ?? 'FREE').toUpperCase();
    if (upper == 'MAX') return 9;
    if (upper == 'PRO') return 5;
    return 3;
  }

  Future<void> _maybeAutoOpenDailyRewards() async {
    if (ApiClient.isGuestModeActive) return;
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) return;
    final student = ref.read(studentProvider).student;
    if (student == null || student.id.isEmpty) return;

    final notifier = ref.read(dailyRewardsProvider.notifier);
    final status = await notifier.loadStatus();
    if (!mounted || status == null || !status.canClaimToday) return;

    final shouldShow =
        await notifier.shouldAutoShowToday(student.id, status.serverDate);
    if (!mounted || !shouldShow) return;

    await notifier.markAutoShownForDate(student.id, status.serverDate);
    if (!mounted) return;
    await showDailyRewardsPopup(context, isAutoLaunch: true);
  }

  Future<void> _loadDailyTasks() async {
    if (ApiClient.isGuestModeActive) return;
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      final data =
          await ref.read(studentProvider.notifier).fetchDailyMissions();
      if (data != null && mounted) {
        final missions = (data['missions'] as List<dynamic>? ?? [])
            .where(FamiliesPolicy.allowMission).toList();
        final completed = missions.where((m) => m['isCompleted'] == true).length;
        String taskDesc = '5 ta matematika masalasini to‘g‘ri yeching';
        if (missions.isNotEmpty) {
          final firstPending = missions.firstWhere(
            (m) => m['isCompleted'] != true,
            orElse: () => missions.first,
          );
          final title = firstPending['title'] ?? 'Matematika vazifasi';
          final curr = firstPending['currentProgress'] ??
              firstPending['currentCount'] ??
              0;
          final target = firstPending['targetProgress'] ??
              firstPending['targetCount'] ??
              5;
          taskDesc = '$title ($curr/$target)';
        }
        setState(() {
          _completedTasksCount = completed;
          _totalTasksCount = missions.isNotEmpty
              ? missions.length
              : _quotaForPlan(ref.read(studentProvider).student?.effectivePlan);
          _hasLoadedDailyTasks = true;
          _taskProgressText = taskDesc;
        });
      }
    } catch (_) {}
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LiquidGlassMotion.shouldPauseAnimations(context, ref: ref)) {
      if (_mathAnimController.isAnimating) _mathAnimController.stop();
    } else if (!_mathAnimController.isAnimating) {
      _mathAnimController.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PopupManager.stopLivePolling();
    AnnouncementManager.stopLivePolling();
    _mathAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 0.4 & 0.5 Qoidasi: Katta ekranlarda (planshet/desktop) moslashuvchan ko'rinish
    if (context.isMedium) {
      return const KidsTabletScreen();
    }
    if (context.isExpanded) {
      return const KidsDesktopScreen();
    }

    final colors = AppThemeColors.of(context);

    ref.listen<int>(
      studentProvider.select((s) => s.upgradeEventSeq),
      (prev, next) {
        if (prev != null && next > prev && mounted) {
          final plan = ref.read(studentProvider).upgradedToPlan ?? 'PRO';
          showPlanUpgradeCelebration(context, plan);
        }
      },
    );

    final studentState = ref.watch(studentProvider);
    final student = studentState.student;

    final coins = student?.coinBalance ?? 0;
    final xp = student?.totalXP ?? 0;
    final name = (student != null && student.displayName.trim().isNotEmpty)
        ? student.displayName.trim()
        : 'O‘quvchi';
    final handle = (student?.username != null &&
            student!.username!.trim().isNotEmpty)
        ? (student.username!.startsWith('@')
            ? student.username!
            : '@${student.username}')
        : (name.startsWith('@') ? name : '@$name');
    final totalTasks = _hasLoadedDailyTasks
        ? _totalTasksCount
        : _quotaForPlan(student?.effectivePlan);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showNewYearDecor =
        widget.seasonalDecorationsOverride ?? SeasonalTheme.isNewYear;

    return Scaffold(
      backgroundColor: AtelierColors.bg(isDark),
      body: SafeArea(
        bottom: !KidsNavShellScope.of(context),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            KidsNavShellScope.of(context)
                ? GlassBottomNav.scrollBottomPadding(context, extra: 12)
                : 92,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ============================================================
              // 1. WARM ATELIER HEADER: Logo + @handle/MathCity AI + Coin & XP Pills
              // ============================================================
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AtelierColors.card(isDark),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? AtelierColors.borderDark
                            : Colors.white,
                        width: 2,
                      ),
                      boxShadow: LiquidGlassMotion.limitedDevice
                          ? null
                          : [
                              BoxShadow(
                                color: AtelierColors.teal
                                    .withValues(alpha: isDark ? 0.30 : 0.20),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: MathCityLogo(
                        size: 40,
                        showText: false,
                        seasonalOverride: widget.seasonalBrandingOverride,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          handle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AtelierColors.muted(isDark),
                            height: 1.15,
                          ),
                        ),
                        Text(
                          'MathCity AI',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                            color: AtelierColors.ink(isDark),
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Coin pill (opens Daily Rewards on tap)
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              showDailyRewardsPopup(context);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: AtelierColors.card(isDark),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AtelierColors.copperFor(isDark)
                                      .withValues(alpha: 0.28),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x0D000000),
                                    blurRadius: 4,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.monetization_on_rounded,
                                    size: 14,
                                    color: AtelierColors.copperFor(isDark),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$coins coin',
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AtelierColors.copperFor(isDark),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // XP pill
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AtelierColors.teal,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: LiquidGlassMotion.limitedDevice
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: AtelierColors.teal
                                            .withValues(alpha: 0.30),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 14,
                                  color: AtelierColors.copperSoft,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '$xp XP',
                                  style: const TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ============================================================
              // 2. ELEVATED ATELIER KUNLIK SERIYA CARD (Streak + XP + 7 Days)
              // ============================================================
              WeeklyStreakCard(colors: colors),
              const SizedBox(height: 14),

              // ============================================================
              // 3. 2-COLUMN GRID: MASHQLAR & VAZIFALAR
              // ============================================================
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildAtelierMashqlarCard(isDark),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildAtelierVazifalarCard(
                        isDark: isDark,
                        completed: _completedTasksCount,
                        total: totalTasks,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ============================================================
              // 4. PREMIUM DARSLAR DEEP EMERALD HERO CARD
              // ============================================================
              ProLessonsCard(
                isPro: studentState.hasPremiumLessonsAccess,
                coins: coins,
                seasonalAnimation: _mathAnimController,
                seasonalDecorationsEnabled: showNewYearDecor,
              ),
              const SizedBox(height: 14),

              // ============================================================
              // 5. 2-COLUMN GRID: REYTING & O‘YINLAR
              // ============================================================
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildAtelierSmallBentoCard(
                        isDark: isDark,
                        onTap: () => context.go('/kids/leaderboard'),
                        iconBg: AtelierColors.copperSoftFor(isDark),
                        iconBorder: AtelierColors.copperFor(isDark)
                            .withValues(alpha: 0.22),
                        icon: Icon(
                          Icons.emoji_events_rounded,
                          color: AtelierColors.copperFor(isDark),
                          size: 22,
                        ),
                        badgeText: '${student?.rank ?? 1}-o‘rin',
                        badgeBg: AtelierColors.tint(isDark),
                        badgeColor: AtelierColors.copperFor(isDark),
                        title: 'Reyting',
                        subtitle: 'Haftalik jadval',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildAtelierSmallBentoCard(
                        isDark: isDark,
                        onTap: () => context.push('/kids/games'),
                        iconBg: AtelierColors.teal,
                        icon: const Icon(
                          Icons.sports_esports_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        badgeText: '+20 coin',
                        badgeBg: AtelierColors.copperSoftFor(isDark),
                        badgeColor: AtelierColors.copperFor(isDark),
                        title: 'O‘yinlar',
                        subtitle: 'Tezkor bellashuv',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ============================================================
              // 6. FULL-WIDTH UY QURISH (SHAHAR) CARD WITH 6 SKYLINE BARS
              // ============================================================
              _buildAtelierHouseCard(isDark),
            ],
          ),
        ),
      ),
      bottomNavigationBar: KidsNavShellScope.of(context)
          ? null
          : const MathCityBottomNav(currentIndex: 0),
    );
  }

  Widget _buildAtelierMashqlarCard(bool isDark) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        showExerciseDifficultyPicker(context);
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AtelierColors.card(isDark),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AtelierColors.border(isDark)),
          boxShadow: LiquidGlassMotion.limitedDevice
              ? null
              : AtelierColors.cardShadow(isDark),
        ),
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
                    color: AtelierColors.teal,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.calculate_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AtelierColors.tealSoftFor(isDark),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Tezkor',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AtelierColors.tealAccent(isDark),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mashqlar',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AtelierColors.ink(isDark),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Misol yeching',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AtelierColors.muted(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AtelierColors.tint(isDark),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.north_east_rounded,
                    size: 15,
                    color: AtelierColors.tealAccent(isDark),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAtelierVazifalarCard({
    required bool isDark,
    required int completed,
    required int total,
  }) {
    final safeTotal = total <= 0 ? 3 : total;
    final filledSegments = ((completed / safeTotal) * 5).round().clamp(0, 5);
    final shortSub = _taskProgressText.length > 26
        ? '5 ta savol ($completed/$safeTotal)'
        : _taskProgressText;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        context.push('/kids/daily-tasks');
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AtelierColors.card(isDark),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AtelierColors.border(isDark)),
          boxShadow: LiquidGlassMotion.limitedDevice
              ? null
              : AtelierColors.cardShadow(isDark),
        ),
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
                    color: AtelierColors.copperSoftFor(isDark),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: AtelierColors.copperFor(isDark)
                          .withValues(alpha: 0.22),
                    ),
                  ),
                  child: Icon(
                    Icons.fact_check_rounded,
                    color: AtelierColors.copperFor(isDark),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AtelierColors.copperSoftFor(isDark),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$completed/$safeTotal',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AtelierColors.copperFor(isDark),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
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
                  'Vazifalar',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AtelierColors.ink(isDark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  shortSub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AtelierColors.muted(isDark),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: List.generate(5, (i) {
                    final filled = i < filledSegments;
                    return Expanded(
                      child: Container(
                        height: 6,
                        margin: EdgeInsets.only(right: i == 4 ? 0 : 4),
                        decoration: BoxDecoration(
                          color: filled
                              ? AtelierColors.teal
                              : AtelierColors.tint(isDark),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAtelierSmallBentoCard({
    required bool isDark,
    required VoidCallback onTap,
    required Color iconBg,
    Color? iconBorder,
    required Widget icon,
    required String badgeText,
    required Color badgeBg,
    required Color badgeColor,
    required String title,
    required String subtitle,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AtelierColors.card(isDark),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AtelierColors.border(isDark)),
          boxShadow: LiquidGlassMotion.limitedDevice
              ? null
              : AtelierColors.cardShadow(isDark),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(14),
                    border: iconBorder != null
                        ? Border.all(color: iconBorder)
                        : null,
                  ),
                  child: Center(child: icon),
                ),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badgeText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: badgeColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AtelierColors.ink(isDark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AtelierColors.muted(isDark),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAtelierHouseCard(bool isDark) {
    const barHeights = [12.0, 16.0, 20.0, 16.0, 20.0, 14.0];
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        context.push('/kids/house-building');
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [AtelierColors.cardDark, AtelierColors.tintDark]
                : [
                    Colors.white,
                    Colors.white,
                    AtelierColors.tintLight.withValues(alpha: 0.85),
                  ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AtelierColors.border(isDark)),
          boxShadow: LiquidGlassMotion.limitedDevice
              ? null
              : AtelierColors.cardShadow(isDark),
        ),
        child: Row(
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
              ),
              child: const Icon(
                Icons.location_city_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Uy qurish',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AtelierColors.ink(isDark),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: AtelierColors.tealSoftFor(isDark),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Shahar',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AtelierColors.tealAccent(isDark),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$_houseStage/6 bino qurilgan',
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
            const SizedBox(width: 8),
            // 6 miniature skyline bars (only when viewport width allows)
            if (MediaQuery.sizeOf(context).width >= 350) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(6, (i) {
                  final built = i < _houseStage;
                  return Container(
                    width: 8,
                    height: barHeights[i],
                    margin: EdgeInsets.only(right: i == 5 ? 0 : 2.5),
                    decoration: BoxDecoration(
                      color: built
                          ? AtelierColors.teal
                          : AtelierColors.tint(isDark),
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(3)),
                      border: Border.all(
                        color: built
                            ? AtelierColors.teal
                            : AtelierColors.border(isDark),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(width: 8),
            ],
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AtelierColors.teal,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

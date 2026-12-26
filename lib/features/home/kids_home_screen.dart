import 'package:mathcity_ai/core/config/families_policy.dart';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
import '../../core/widgets/coin_badge.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../core/widgets/new_year_decor.dart';
import '../../core/widgets/kids_shell_layout.dart';
import '../../core/widgets/mathcity_bottom_nav.dart';
import '../../shared/widgets/glass_bottom_nav.dart';
import '../../core/widgets/plan_widgets.dart';
import '../../core/widgets/user_avatar.dart';
import '../../core/widgets/xp_coin.dart';
import '../../shared/providers/student_provider.dart';
import '../../shared/providers/weekly_activity_provider.dart';
import '../daily_rewards/daily_rewards_service.dart';
import '../daily_rewards/daily_rewards_sheet.dart';
import '../games/screens/games_section.dart';
import '../practice/exercise_difficulty_sheet.dart';
import '../pro_lessons/components/pro_lessons_card.dart';
import 'kids_desktop_screen.dart';
import 'kids_tablet_screen.dart';
import 'widgets/home_redesign_widgets.dart';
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
    final disableAnim = MediaQuery.of(context).disableAnimations;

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
    final level = student?.level ?? 1;
    final name = (student != null && student.displayName.trim().isNotEmpty)
        ? student.displayName.trim()
        : 'O‘quvchi';

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showNewYearDecor =
        widget.seasonalDecorationsOverride ?? SeasonalTheme.isNewYear;
    final compactDecor = MediaQuery.sizeOf(context).width <= 390;

    return Scaffold(
      backgroundColor:
          isDark ? LiquidGlassPalette.deepNight : LiquidGlassPalette.snowWhite,
      body: Stack(
        children: [
          NewYearBackground(
            isDark: isDark,
            seasonalOverride: showNewYearDecor,
          ),
          SafeArea(
            bottom: !KidsNavShellScope.of(context),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                KidsNavShellScope.of(context)
                    ? GlassBottomNav.scrollBottomPadding(context, extra: 12)
                    : 88,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AnimatedBuilder(
                        animation: _mathAnimController,
                        builder: (context, child) {
                          final dy = disableAnim
                              ? 0.0
                              : math.sin(
                                      _mathAnimController.value * math.pi * 2) *
                                  -2.4;
                          return Transform.translate(
                            offset: Offset(0, dy),
                            child: child,
                          );
                        },
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            MathCityLogo(
                              size: 30,
                              showText: false,
                              seasonalOverride: widget.seasonalBrandingOverride,
                            ),
                            if (showNewYearDecor)
                              const Positioned(
                                top: -6,
                                right: -4,
                                child: IgnorePointer(
                                  child: Text(
                                    '🎅',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'MathCity AI',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.2,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Consumer(
                        builder: (context, ref, _) {
                          final rewardsState = ref.watch(dailyRewardsProvider);
                          final canClaim =
                              rewardsState.status?.canClaimToday ?? false;
                          return GestureDetector(
                            onTap: () => showDailyRewardsPopup(context),
                            child: LiquidGlassPill(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              backgroundColor: canClaim
                                  ? const Color(0xFFFFBE23)
                                      .withValues(alpha: 0.22)
                                  : null,
                              borderColor: canClaim
                                  ? const Color(0xFFFFBE23)
                                      .withValues(alpha: 0.65)
                                  : null,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.card_giftcard_rounded,
                                    size: 16,
                                    color: canClaim
                                        ? const Color(0xFFE09F00)
                                        : LiquidGlassPalette.primaryPurple,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Mukofot',
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: colors.ink,
                                    ),
                                  ),
                                  if (canClaim) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF16C784),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // ==============================================================
                  // 1. TOP HEADER: Liquid Glass Username Pill + XP Glow & 3D Coin Pills
                  // ==============================================================
                  Row(
                    children: [
                      // Username & PRO pill
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: LiquidGlassPill(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    student?.username != null &&
                                            student!.username!.trim().isNotEmpty
                                        ? (student.username!.startsWith('@')
                                            ? student.username!
                                            : '@${student.username}')
                                        : (name.startsWith('@')
                                            ? name
                                            : '@$name'),
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: colors.ink,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  HomeProHeaderBadge(
                                    isPro: student?.isProOrMax == true,
                                    plan: student?.effectivePlan ?? 'FREE',
                                    onTapGetPro: FamiliesPolicy.hidePurchases
                                        ? null
                                        : () => context.push('/kids/pro'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // XP Glow & 3D Coin pills
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color: LiquidGlassPalette.primaryPurple
                                        .withValues(
                                            alpha: isDark ? 0.34 : 0.16),
                                    blurRadius: 12,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: XpBadge(count: xp, size: 22),
                            ),
                            const SizedBox(width: 6),
                            NewYearCoinOverlay(
                              enabled: showNewYearDecor,
                              animation: _mathAnimController,
                              reduceMotion: disableAnim,
                              compact: compactDecor,
                              child: CoinBadge(
                                count: coins,
                                size: 22,
                                animate: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ==============================================================
                  // 2. ANIMATED GRADIENT AVATAR + LIQUID GLASS WEEKLY STREAK
                  // ==============================================================
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () => context.go('/kids/profile'),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            UserAvatar(
                              avatarUrl: student?.avatarUrl,
                              displayName: name,
                              size: 58,
                              borderWidth: 2.6,
                              useAnimatedGradientRing: true,
                            ),
                            Positioned(
                              bottom: -4,
                              right: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6.5, vertical: 2.5),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      LiquidGlassPalette.primaryPurple,
                                      LiquidGlassPalette.royalPurple,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: Colors.white, width: 1.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: LiquidGlassPalette.primaryPurple
                                          .withValues(alpha: 0.45),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  'Lvl $level',
                                  style: const TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: WeeklyStreakCard(colors: colors),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ==============================================================
                  // 3. ANIMATED XP PROGRESS BAR (With Purple Glow & Level Confetti)
                  // ==============================================================
                  HomeStaggerReveal(
                    index: 1,
                    child: AnimatedXPBar(
                      currentXp: xp,
                      level: level,
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ==============================================================
                  // 4. PREMIUM DARSLAR HERO CARD (Prominent at Top)
                  // ==============================================================
                  HomeStaggerReveal(
                    index: 2,
                    child: ProLessonsCard(
                      isPro: studentState.hasPremiumLessonsAccess,
                      seasonalAnimation: _mathAnimController,
                      seasonalDecorationsEnabled: showNewYearDecor,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ==============================================================
                  // 5. TWO FEATURE CARDS: "Reyting" & "Uy qurish" (Liquid Glass)
                  // ==============================================================
                  HomeStaggerReveal(
                    index: 3,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Card 1: Reyting
                          Expanded(
                            child: LiquidGlassCard(
                              onTap: () => context.go('/kids/leaderboard'),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 15, vertical: 15),
                              borderRadius: 24,
                              blurSigma: 17,
                              tintColor: isDark
                                  ? LiquidGlassPalette.gold
                                      .withValues(alpha: 0.25)
                                  : null,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFFFE082),
                                          LiquidGlassPalette.gold,
                                          LiquidGlassPalette.goldWarm,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color:
                                            Colors.white.withValues(alpha: 0.6),
                                        width: 1,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: LiquidGlassPalette.goldWarm
                                              .withValues(alpha: 0.34),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.emoji_events_rounded,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Reyting',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900,
                                          color: colors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        student != null
                                            ? 'Siz ${student.rank}-o‘rindasiz'
                                            : 'Hali reytingda emassiz',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: LiquidGlassPalette.goldWarm,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Card 2: Uy qurish
                          Expanded(
                            child: LiquidGlassCard(
                              onTap: () => context.push('/kids/house-building'),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 15, vertical: 15),
                              borderRadius: 24,
                              blurSigma: 17,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF936EFF),
                                          LiquidGlassPalette.primaryPurple,
                                          LiquidGlassPalette.royalPurple,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.45),
                                        width: 1,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: LiquidGlassPalette
                                              .primaryPurple
                                              .withValues(alpha: 0.35),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.home_work_rounded,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Uy qurish',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900,
                                          color: colors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _houseStage >= 6
                                            ? 'Uy to‘liq tayyor! 🏆'
                                            : '$_houseStage/6 bosqich',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: isDark
                                              ? LiquidGlassPalette.lavender
                                              : LiquidGlassPalette.royalPurple,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ==============================================================
                  // 6. AI USTOZ & BUGUNGI VAZIFALAR (2-Column Equal-Height Grid)
                  // ==============================================================
                  HomeStaggerReveal(
                    index: 4,
                    child: HomeAiAndTasksGrid(
                      colors: colors,
                      completedTasksCount: _completedTasksCount,
                      totalTasksCount: _hasLoadedDailyTasks
                          ? _totalTasksCount
                          : _quotaForPlan(student?.effectivePlan),
                      taskProgressText: _taskProgressText,
                      onTapAiTutor: () => context.go(FamiliesPolicy.tab),
                      onTapDailyTasks: () => context.push('/kids/daily-tasks'),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Games Section ("O‘yinlar" & "Arqon tortish")
                  HomeStaggerReveal(
                    index: 5,
                    child: const GamesSection(),
                  ),

                  const SizedBox(height: 16),

                  // ==============================================================
                  // 7. MAIN HERO CARD AT BOTTOM: "MISOLLAR ISHLASH"
                  // ==============================================================
                  HomeStaggerReveal(
                    index: 6,
                    child: _buildExercisesHeroCard(disableAnim),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: KidsNavShellScope.of(context)
          ? null
          : const MathCityBottomNav(currentIndex: 0),
    );
  }

  Widget _buildExercisesHeroCard(bool disableAnim) {
    final student = ref.watch(studentProvider).student;
    final showFestive = SeasonalTheme.resolve(
      context,
      override: widget.seasonalDecorationsOverride,
    );
    return HomePressableCard(
      onTap: () => showExerciseDifficultyPicker(context),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(
            colors: [
              Color(0xFF5B3BE8),
              Color(0xFF7A58F8),
              Color(0xFF9886FE),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: const Color(0xFFDDD6FE).withValues(alpha: 0.4),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6C47FF).withValues(alpha: 0.4),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _mathAnimController,
                    builder: (context, _) {
                      final progress =
                          disableAnim ? 0.0 : _mathAnimController.value;
                      return CustomPaint(
                        painter: _FloatingMathSymbolsPainter(
                          progress: progress,
                          showFestive: showFestive,
                        ),
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome,
                                        color: Color(0xFFFFD66B), size: 14),
                                    SizedBox(width: 5),
                                    Text(
                                      'MISOLLAR ISHLASH',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const XpCoin(size: 16, showGlow: false),
                                  const SizedBox(width: 4),
                                  Text(
                                    '+${student?.baseXpPerCorrect ?? 10} XP',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const CoinIcon(size: 16),
                                  const SizedBox(width: 4),
                                  Text(
                                    '+${student?.baseCoinsPerCorrect ?? 1} coin',
                                    style: const TextStyle(
                                      color: Colors.amberAccent,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Misollar ishlash',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bilimingni sinovdan o‘tkaz va tangalar yut!',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF5B3BE8),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () {
                          showExerciseDifficultyPicker(context);
                        },
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Misollarni yechish',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: Color(0xFF5B3BE8),
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: Color(0xFF5B3BE8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom painter for floating mathematical symbols and light beams
class _FloatingMathSymbolsPainter extends CustomPainter {
  final double progress; // 0.0 to 1.0
  final bool showFestive;

  const _FloatingMathSymbolsPainter({
    required this.progress,
    this.showFestive = false,
  });

  static const List<({String symbol, double x, double y, double size})>
      _symbols = [
    (symbol: '+', x: 0.12, y: 0.22, size: 24),
    (symbol: '−', x: 0.82, y: 0.18, size: 22),
    (symbol: '×', x: 0.65, y: 0.68, size: 20),
    (symbol: '÷', x: 0.28, y: 0.78, size: 22),
    (symbol: 'π', x: 0.88, y: 0.58, size: 20),
    (symbol: '√', x: 0.44, y: 0.16, size: 24),
    (symbol: 'x²', x: 0.72, y: 0.38, size: 18),
    (symbol: '25+17=?', x: 0.15, y: 0.52, size: 14),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < _symbols.length; i++) {
      final s = _symbols[i];
      final offset = (progress + (i * 0.125)) % 1.0;
      final waveY = math.sin(offset * math.pi * 2) * 8.0;
      final opacity = 0.12 + (math.sin(offset * math.pi * 2) + 1.0) * 0.08;

      final textSpan = TextSpan(
        text: s.symbol,
        style: TextStyle(
          color: Colors.white.withValues(alpha: opacity.clamp(0.06, 0.35)),
          fontSize: s.size,
          fontWeight: FontWeight.w900,
          fontFamily: 'Nunito',
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      final posX = (s.x * size.width);
      final posY = (s.y * size.height) + waveY;
      textPainter.paint(canvas, Offset(posX, posY));
    }

    if (showFestive) {
      final snowPaint = Paint()..color = Colors.white.withValues(alpha: 0.24);
      final goldPaint = Paint()
        ..color = const Color(0xFFFFD66B).withValues(alpha: 0.28);
      for (int i = 0; i < 10; i++) {
        final dx = ((i * 0.19 + 0.07) % 0.94) * size.width;
        final drift = ((i * 0.27 + progress) % 1.0) * size.height;
        canvas.drawCircle(
          Offset(dx, drift),
          i.isEven ? 2.1 : 1.5,
          i % 3 == 0 ? goldPaint : snowPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FloatingMathSymbolsPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.showFestive != showFestive;
}

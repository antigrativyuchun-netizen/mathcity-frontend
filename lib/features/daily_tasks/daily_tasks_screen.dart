import 'package:mathcity_ai/core/config/families_policy.dart';
import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/coin_icon.dart';
import '../../shared/providers/student_provider.dart';
import '../daily_rewards/daily_rewards_sheet.dart';

/// Pure helper returning the tiered daily task quota for a plan.
int dailyTaskQuotaForPlan(String? plan) {
  switch ((plan ?? 'FREE').toUpperCase()) {
    case 'MAX':
      return 9;
    case 'PRO':
      return 5;
    default:
      return 3;
  }
}

/// Pure fallback catalog aligned with backend `daily_tasks` migration so
/// offline/test environments accurately reflect FREE (3), PRO (5), and MAX (9).
List<Map<String, dynamic>> buildFallbackDailyMissionsForPlan(String? plan) {
  const allTasks = <Map<String, dynamic>>[
    {
      'id': 'dt-solve-5',
      'key': 'mission_solve_5',
      'title': '5 ta matematik savolni yeching',
      'description': 'Misollar yoki darslarda 5 ta to‘g‘ri javob toping.',
      'minTier': 'FREE',
      'route': '/kids/exercise',
      'iconName': 'calculate',
      'targetCount': 5,
      'currentCount': 0,
      'rewardCoins': 2,
      'rewardXP': 25,
      'isCompleted': false,
      'isClaimed': false,
    },
    {
      'id': 'dt-earn-50-xp',
      'key': 'mission_earn_50_xp',
      'title': '50 XP to‘plang',
      'description': 'Bugun dars, misol va o‘yinlardan 50 XP yig‘ing.',
      'minTier': 'FREE',
      'route': '/kids/lessons',
      'iconName': 'bolt',
      'targetCount': 50,
      'currentCount': 0,
      'rewardCoins': 2,
      'rewardXP': 30,
      'isCompleted': false,
      'isClaimed': false,
    },
    {
      'id': 'dt-play-1-game',
      'key': 'mission_play_1_game',
      'title': 'Bitta matematik o‘yinda qatnashing',
      'description': 'Math Games bo‘limida kamida 1 ta o‘yin o‘ynang.',
      'minTier': 'FREE',
      'route': '/kids/games',
      'iconName': 'sports_esports',
      'targetCount': 1,
      'currentCount': 0,
      'rewardCoins': 3,
      'rewardXP': 35,
      'isCompleted': false,
      'isClaimed': false,
    },
    {
      'id': 'dt-complete-1-lesson',
      'key': 'mission_complete_1_lesson',
      'title': '1 ta darsni yakunlang',
      'description': 'Mavzu darslaridan kamida 1 tasini to‘liq o‘ting.',
      'minTier': 'PRO',
      'route': '/kids/lessons',
      'iconName': 'menu_book',
      'targetCount': 1,
      'currentCount': 0,
      'rewardCoins': 4,
      'rewardXP': 45,
      'isCompleted': false,
      'isClaimed': false,
    },
    {
      'id': 'dt-streak-5-correct',
      'key': 'mission_streak_5_correct',
      'title': 'Ketma-ket 5 ta to‘g‘ri javob bering',
      'description': 'Xato qilmasdan 5 ta misolni ketma-ket yeching.',
      'minTier': 'PRO',
      'route': '/kids/exercise',
      'iconName': 'local_fire_department',
      'targetCount': 5,
      'currentCount': 0,
      'rewardCoins': 5,
      'rewardXP': 55,
      'isCompleted': false,
      'isClaimed': false,
    },
    {
      'id': 'dt-solve-15',
      'key': 'mission_solve_15',
      'title': '15 ta matematik savolni yeching',
      'description': 'Bugun jami 15 ta to‘g‘ri javob yig‘ing.',
      'minTier': 'MAX',
      'route': '/kids/exercise',
      'iconName': 'quiz',
      'targetCount': 15,
      'currentCount': 0,
      'rewardCoins': 6,
      'rewardXP': 75,
      'isCompleted': false,
      'isClaimed': false,
    },
    {
      'id': 'dt-play-3-games',
      'key': 'mission_play_3_games',
      'title': '3 ta matematik o‘yin yakunlang',
      'description': 'Turli Math Games o‘yinlarida 3 marta o‘ynang.',
      'minTier': 'MAX',
      'route': '/kids/games',
      'iconName': 'emoji_events',
      'targetCount': 3,
      'currentCount': 0,
      'rewardCoins': 6,
      'rewardXP': 70,
      'isCompleted': false,
      'isClaimed': false,
    },
    {
      'id': 'dt-earn-150-xp',
      'key': 'mission_earn_150_xp',
      'title': '150 XP to‘plang',
      'description': 'Faol mashg‘ulotlar bilan kunlik 150 XP marrasiga yeting.',
      'minTier': 'MAX',
      'route': '/kids/lessons',
      'iconName': 'stars',
      'targetCount': 150,
      'currentCount': 0,
      'rewardCoins': 8,
      'rewardXP': 95,
      'isCompleted': false,
      'isClaimed': false,
    },
    {
      'id': 'dt-streak-10-correct',
      'key': 'mission_streak_10_correct',
      'title': 'Ketma-ket 10 ta to‘g‘ri javob bering',
      'description': 'Chalg‘imasdan 10 ta misolni ketma-ket to‘g‘ri yeching.',
      'minTier': 'MAX',
      'route': '/kids/exercise',
      'iconName': 'military_tech',
      'targetCount': 10,
      'currentCount': 0,
      'rewardCoins': 10,
      'rewardXP': 120,
      'isCompleted': false,
      'isClaimed': false,
    },
  ];
  final quota = dailyTaskQuotaForPlan(plan);
  return allTasks
      .take(quota)
      .map((item) => Map<String, dynamic>.from(item))
      .toList(growable: false);
}

class DailyTasksScreen extends ConsumerStatefulWidget {
  const DailyTasksScreen({super.key});

  @override
  ConsumerState<DailyTasksScreen> createState() => _DailyTasksScreenState();
}

class _DailyTasksScreenState extends ConsumerState<DailyTasksScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _missions = [];
  bool _isLoading = true;
  int _secondsUntilMidnight = 0;
  String? _claimingId;
  late AnimationController _pulseController;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _loadMissions();
    _startCountdownTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LiquidGlassMotion.shouldPauseAnimations(context, ref: ref)) {
      _pulseController.stop();
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadMissions() async {
    final student = ref.read(studentProvider).student;
    final effectivePlan = student?.effectivePlan ?? 'FREE';
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      if (!mounted) return;
      setState(() {
        _missions = buildFallbackDailyMissionsForPlan(effectivePlan);
        _secondsUntilMidnight = 3600 * 6;
        _isLoading = false;
      });
      return;
    }

    try {
      final resp = await ApiClient().dio.get('/daily-tasks/today');
      if (resp.statusCode == 200 && resp.data is Map && resp.data['success'] == true) {
        final data = resp.data['data'] as Map? ?? const {};
        final list = List<Map<String, dynamic>>.from(
          data['missions'] ?? const [],
        ).where(FamiliesPolicy.allowMission).toList();
        final secs = (data['secondsUntilMidnight'] as num?)?.toInt() ?? 0;
        if (!mounted) return;
        setState(() {
          _missions = list.isNotEmpty
              ? list
              : buildFallbackDailyMissionsForPlan(effectivePlan);
          _secondsUntilMidnight = secs;
          _isLoading = false;
        });
        return;
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      if (_missions.isEmpty) {
        _missions = buildFallbackDailyMissionsForPlan(effectivePlan);
      }
      _isLoading = false;
    });
  }

  void _startCountdownTimer() {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) return;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_secondsUntilMidnight > 0) {
        setState(() => _secondsUntilMidnight--);
      } else if (!_isLoading) {
        _loadMissions();
      }
    });
  }

  String _formatCountdown(int totalSeconds) {
    if (totalSeconds <= 0) return '00:00:00';
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }

  bool _isMissionClaimed(Map<String, dynamic> mission) {
    return mission['isClaimed'] == true ||
        mission['claimed'] == true ||
        (mission['status']?.toString().toUpperCase() == 'CLAIMED');
  }

  Future<void> _claimReward(
    String idOrKey,
    int rewardCoins,
    int rewardXP,
  ) async {
    if (_claimingId != null) return;
    setState(() => _claimingId = idOrKey);
    try {
      final result =
          await ref.read(studentProvider.notifier).claimDailyMission(idOrKey);
      if (!mounted) return;
      if (result['success'] == true) {
        final alreadyClaimed = result['alreadyClaimed'] == true;
        final actualCoins =
            (result['rewardCoins'] as num?)?.toInt() ?? rewardCoins;
        final actualXp = (result['rewardXP'] as num?)?.toInt() ?? rewardXP;
        setState(() {
          _missions = _missions.map((m) {
            final mk = (m['key'] ?? m['id'] ?? '').toString();
            if (mk == idOrKey || m['id']?.toString() == idOrKey) {
              return {
                ...m,
                'isCompleted': true,
                'isClaimed': true,
                'claimed': true,
                'status': 'CLAIMED',
              };
            }
            return m;
          }).toList();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: LiquidGlassPalette.emerald,
            content: Row(
              children: [
                Icon(
                  alreadyClaimed
                      ? Icons.verified_rounded
                      : Icons.auto_awesome_rounded,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    alreadyClaimed
                        ? 'Bu mukofot bugun allaqachon olingan (kuniga 1 marta).'
                        : '+$actualXp XP va +$actualCoins coin hisobingizga qo‘shildi!',
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await _loadMissions();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message']?.toString() ??
                  'Avval vazifani to‘liq bajaring!',
            ),
            backgroundColor: const Color(0xFFE11D48),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tarmoq xatosi. Qayta urinib ko‘ring.'),
            backgroundColor: Color(0xFFE11D48),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _claimingId = null);
    }
  }

  void _navigateToTaskRoute(String route) {
    final normalized = route.isEmpty ? '/kids/exercise' : route;
    const shellRoutes = {
      '/kids/home',
      '/kids/lessons',
      FamiliesPolicy.tab,
      '/kids/leaderboard',
      '/kids/profile',
    };
    if (shellRoutes.contains(normalized)) {
      context.go(normalized);
    } else {
      context.push(normalized);
    }
  }

  IconData _iconForMission(String iconName) {
    switch (iconName) {
      case 'calculate':
        return Icons.calculate_rounded;
      case 'bolt':
        return Icons.bolt_rounded;
      case 'sports_esports':
        return Icons.sports_esports_rounded;
      case 'menu_book':
        return Icons.menu_book_rounded;
      case 'smart_toy':
        return Icons.smart_toy_rounded;
      case 'local_fire_department':
        return Icons.local_fire_department_rounded;
      case 'quiz':
        return Icons.quiz_rounded;
      case 'emoji_events':
        return Icons.emoji_events_rounded;
      case 'stars':
        return Icons.stars_rounded;
      case 'military_tech':
        return Icons.military_tech_rounded;
      default:
        return Icons.task_alt_rounded;
    }
  }

  String _missionAssetForIcon(String iconName) {
    switch (iconName) {
      case 'bolt':
      case 'stars':
      case 'emoji_events':
      case 'military_tech':
        return 'assets/images/atelier/task_xp.png';
      case 'sports_esports':
      case 'menu_book':
        return 'assets/images/atelier/task_game.png';
      default:
        return 'assets/images/atelier/diff_easy.jpg';
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = ref.watch(studentProvider).student;
    final effectivePlan = (student?.effectivePlan ?? 'FREE').toUpperCase();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);

    final completedCount = _missions
        .where((m) => m['isCompleted'] == true || _isMissionClaimed(m))
        .length;
    final claimedCount = _missions.where(_isMissionClaimed).length;

    return Scaffold(
      backgroundColor: AtelierColors.bg(isDark),
      body: SafeArea(
        child: Column(
          children: [
            // Warm Atelier Top Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/kids/home');
                      }
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AtelierColors.card(isDark),
                        shape: BoxShape.circle,
                        border: Border.all(color: AtelierColors.border(isDark)),
                      ),
                      child: Icon(
                        Icons.chevron_left_rounded,
                        size: 22,
                        color: AtelierColors.ink(isDark),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Kunlik vazifalar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                        color: AtelierColors.ink(isDark),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    flex: 1,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () => showDailyRewardsPopup(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 7),
                              decoration: BoxDecoration(
                                color: AtelierColors.copperSoftFor(isDark),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AtelierColors.copperFor(isDark)
                                      .withValues(alpha: 0.30),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.card_giftcard_rounded,
                                    size: 15,
                                    color: AtelierColors.copperFor(isDark),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Mukofot',
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AtelierColors.copperFor(isDark),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: AtelierColors.copperSoftFor(isDark),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AtelierColors.copperFor(isDark)
                                    .withValues(alpha: 0.30),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CoinIcon(size: 15),
                                const SizedBox(width: 4),
                                Text(
                                  '${student?.coinBalance ?? 0}',
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: AtelierColors.copperFor(isDark),
                                    fontFeatures: const [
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
            ),
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: AtelierColors.tealAccent(isDark),
                      ),
                    )
                  : RefreshIndicator(
                      color: AtelierColors.teal,
                      onRefresh: _loadMissions,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildHeroSummaryCard(
                                  effectivePlan: effectivePlan,
                                  completedCount: completedCount,
                                  claimedCount: claimedCount,
                                  totalCount: _missions.length,
                                ),
                                const SizedBox(height: 18),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Bugungi vazifalar',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                          color: AtelierColors.ink(isDark),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '$effectivePlan • ${_missions.length} ta vazifa',
                                          style: TextStyle(
                                            fontFamily: 'Nunito',
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: AtelierColors.tealAccent(
                                                isDark),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ..._missions.map(
                                  (mission) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _buildMissionGlassCard(
                                      mission: mission,
                                      isDark: isDark,
                                      colors: colors,
                                    ),
                                  ),
                                ),
                                if (!FamiliesPolicy.hidePurchases &&
                                    effectivePlan != 'MAX') ...[
                                  const SizedBox(height: 6),
                                  _buildTierUpgradeHintCard(
                                    effectivePlan: effectivePlan,
                                    isDark: isDark,
                                    colors: colors,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSummaryCard({
    required String effectivePlan,
    required int completedCount,
    required int claimedCount,
    required int totalCount,
  }) {
    final safeTotal = totalCount == 0 ? 1 : totalCount;
    final progress = (completedCount / safeTotal).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AtelierColors.emeraldHeroGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: LiquidGlassMotion.limitedDevice
            ? null
            : [
                BoxShadow(
                  color: AtelierColors.tealDeep.withValues(alpha: 0.24),
                  blurRadius: 20,
                  offset: const Offset(0, 9),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: AtelierColors.copperSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$effectivePlan REJA',
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          color: AtelierColors.copper,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const Text(
                      'Yangi yil marafoni',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        color: AtelierColors.tealSoft,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.20),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_outlined,
                            color: AtelierColors.copperSoft, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          _formatCountdown(_secondsUntilMidnight),
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '$completedCount / $totalCount bajarildi',
            style: const TextStyle(
              fontFamily: 'Nunito',
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress < 0.05 ? 0.05 : progress,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AtelierColors.copperSoft,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(totalCount, (index) {
                    final mission = _missions[index];
                    final isDone = mission['isCompleted'] == true ||
                        _isMissionClaimed(mission);
                    final isClaimed = _isMissionClaimed(mission);
                    final isCurrent = !isDone &&
                        _missions.indexWhere((m) => m['isCompleted'] != true) ==
                            index;
                    return Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isClaimed
                            ? AtelierColors.tealMid
                            : isDone || isCurrent
                                ? AtelierColors.copperSoft
                                : Colors.white.withValues(alpha: 0.14),
                        border: Border.all(
                          color: isCurrent
                              ? AtelierColors.copperSoft
                              : Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Center(
                        child: isClaimed
                            ? const Icon(Icons.check_rounded,
                                size: 16, color: Colors.white)
                            : isDone
                                ? const Icon(Icons.card_giftcard_rounded,
                                    size: 15, color: AtelierColors.copper)
                                : Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                      color: isCurrent
                                          ? AtelierColors.copper
                                          : Colors.white,
                                    ),
                                  ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.card_giftcard_rounded,
                          size: 13, color: AtelierColors.copperSoft),
                      const SizedBox(width: 5),
                      Text(
                        '$totalCount/$totalCount = +15 coin',
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AtelierColors.tealSoft,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (claimedCount > 0) ...[
            const SizedBox(height: 10),
            Text(
              '$claimedCount ta mukofot allaqachon hisobingizga qo‘shildi',
              style: const TextStyle(
                fontFamily: 'Nunito',
                color: AtelierColors.tealSoft,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMissionGlassCard({
    required Map<String, dynamic> mission,
    required bool isDark,
    required AppThemeColors colors,
  }) {
    final idOrKey = (mission['key'] ?? mission['id'] ?? '').toString();
    final title = (mission['title'] ?? 'Vazifa').toString();
    final description = (mission['description'] ?? '').toString();
    final minTier = (mission['minTier'] ?? 'FREE').toString().toUpperCase();
    final route = (mission['route'] ?? '/kids/exercise').toString();
    final iconName = (mission['iconName'] ?? 'task').toString();
    final target = (mission['targetCount'] as num?)?.toInt() ?? 1;
    final current =
        ((mission['currentCount'] as num?)?.toInt() ?? 0).clamp(0, target);
    final rewardCoins = (mission['rewardCoins'] as num?)?.toInt() ?? 0;
    final rewardXP = (mission['rewardXP'] as num?)?.toInt() ?? 0;
    final isCompleted = mission['isCompleted'] == true;
    final isClaimed = _isMissionClaimed(mission);
    final progress = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    final isBusy = _claimingId == idOrKey;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AtelierColors.card(isDark),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isClaimed
              ? AtelierColors.teal.withValues(alpha: 0.45)
              : isCompleted
                  ? AtelierColors.copperFor(isDark).withValues(alpha: 0.55)
                  : AtelierColors.border(isDark),
          width: isCompleted || isClaimed ? 1.5 : 1,
        ),
        boxShadow: LiquidGlassMotion.limitedDevice
            ? null
            : AtelierColors.cardShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AtelierColors.tint(isDark),
                  border: Border.all(color: AtelierColors.border(isDark)),
                ),
                child: ClipOval(
                  child: Image.asset(
                    _missionAssetForIcon(iconName),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      isClaimed
                          ? Icons.check_circle_rounded
                          : _iconForMission(iconName),
                      color: AtelierColors.tealAccent(isDark),
                      size: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (minTier != 'FREE') ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AtelierColors.copperSoftFor(isDark),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              minTier,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: AtelierColors.copperFor(isDark),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AtelierColors.ink(isDark),
                              decoration: isClaimed
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        description,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AtelierColors.muted(isDark),
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (rewardXP > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: AtelierColors.tealSoftFor(isDark),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '+$rewardXP XP',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AtelierColors.tealAccent(isDark),
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        if (rewardCoins > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: AtelierColors.copperSoftFor(isDark),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '+$rewardCoins coin',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AtelierColors.copperFor(isDark),
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress < 0.03 ? 0.03 : progress,
                    minHeight: 6,
                    backgroundColor: AtelierColors.tint(isDark),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AtelierColors.tealAccent(isDark),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$current / $target',
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AtelierColors.ink(isDark),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (isClaimed)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AtelierColors.tealSoftFor(isDark),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded,
                          size: 16, color: AtelierColors.tealAccent(isDark)),
                      const SizedBox(width: 6),
                      Text(
                        'Olingan ✓',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: AtelierColors.tealAccent(isDark),
                        ),
                      ),
                    ],
                  ),
                )
              else if (isCompleted)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AtelierColors.copper,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: isBusy
                      ? null
                      : () => _claimReward(idOrKey, rewardCoins, rewardXP),
                  icon: const Icon(Icons.card_giftcard_rounded, size: 17),
                  label: Text(
                    isBusy ? 'Berilmoqda...' : 'Mukofotni olish',
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AtelierColors.teal,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () => _navigateToTaskRoute(route),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text(
                    'Bajarish',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTierUpgradeHintCard({
    required String effectivePlan,
    required bool isDark,
    required AppThemeColors colors,
  }) {
    final hint = effectivePlan == 'FREE'
        ? 'PRO tarifida 5 ta, MAX tarifida esa 9 ta kunlik vazifa va ko‘proq XP'
        : 'MAX tarifida har kuni 9 ta vazifa va Premium darslar ochiladi.';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AtelierColors.tint(isDark),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AtelierColors.border(isDark)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AtelierColors.copperSoftFor(isDark),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.workspace_premium_rounded,
              color: AtelierColors.copperFor(isDark),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              hint,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AtelierColors.ink(isDark),
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () => context.push('/tariflar'),
            child: Text(
              'Tariflar',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w900,
                color: AtelierColors.tealAccent(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/xp_coin.dart';
import '../../shared/providers/student_provider.dart';
import '../daily_rewards/daily_rewards_sheet.dart';

/// Pure helper returning the tiered daily task quota for a plan.
int dailyTaskQuotaForPlan(String? plan) {
  switch ((plan ?? 'FREE').toUpperCase()) {
    case 'MAX':
      return 10;
    case 'PRO':
      return 6;
    default:
      return 3;
  }
}

/// Pure fallback catalog aligned with backend `daily_tasks` migration so
/// offline/test environments accurately reflect FREE (3), PRO (6), and MAX (10).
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
      'id': 'dt-ask-ai-1',
      'key': 'mission_ask_ai_1',
      'title': 'AI Ustozdan 1 ta savol so‘rang',
      'description': 'Tushunmagan misolingiz bo‘yicha AI Ustoz bilan suhbatlashing.',
      'minTier': 'PRO',
      'route': '/kids/ai-tutor',
      'iconName': 'smart_toy',
      'targetCount': 1,
      'currentCount': 0,
      'rewardCoins': 3,
      'rewardXP': 40,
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
        );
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
      '/kids/ai-tutor',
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

  @override
  Widget build(BuildContext context) {
    final student = ref.watch(studentProvider).student;
    final effectivePlan = (student?.effectivePlan ?? 'FREE').toUpperCase();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);

    final completedCount = _missions
        .where((m) => m['isCompleted'] == true || _isMissionClaimed(m))
        .length;
    final claimedCount =
        _missions.where(_isMissionClaimed).length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NewYearBackground(
        isDark: isDark,
        seasonalOverride: true,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    LiquidGlassPill(
                      padding: const EdgeInsets.all(4),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/kids/home');
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                            color: colors.ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Kunlik vazifalar',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => showDailyRewardsPopup(context),
                      child: LiquidGlassPill(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        backgroundColor: const Color(0xFFFFBE23)
                            .withValues(alpha: isDark ? 0.22 : 0.16),
                        borderColor: const Color(0xFFFFBE23)
                            .withValues(alpha: isDark ? 0.55 : 0.65),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.card_giftcard_rounded,
                                size: 16, color: Color(0xFFE09F00)),
                            const SizedBox(width: 4),
                            Text(
                              'Mukofot',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    LiquidGlassPill(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      backgroundColor: const Color(0xFFFFBE23)
                          .withValues(alpha: isDark ? 0.16 : 0.12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CoinIcon(size: 16),
                          const SizedBox(width: 5),
                          Text(
                            '${student?.coinBalance ?? 0}',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: colors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _loadMissions,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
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
                                            fontSize: 18,
                                            fontWeight: FontWeight.w900,
                                            color: colors.ink,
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
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: LiquidGlassPalette
                                                  .primaryPurple,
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
                                  if (effectivePlan != 'MAX') ...[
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF7047F9),
            Color(0xFF5928E5),
            Color(0xFF3E18A8),
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5928E5).withValues(alpha: 0.30),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFBE23)
                                .withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFFFBE23)
                                  .withValues(alpha: 0.65),
                            ),
                          ),
                          child: Text(
                            '$effectivePlan REJA',
                            style: const TextStyle(
                              fontFamily: 'Nunito',
                              color: Color(0xFFFFE58F),
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const Text(
                          'Yangi yil marafoni',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            color: Color(0xFFE0D7FF),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$completedCount / $totalCount bajarildi',
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.timer_rounded,
                        color: Color(0xFFFFBE23), size: 15),
                    const SizedBox(width: 5),
                    Text(
                      _formatCountdown(_secondsUntilMidnight),
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFFFFBE23)),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(totalCount, (index) {
              final mission = _missions[index];
              final isDone = mission['isCompleted'] == true ||
                  _isMissionClaimed(mission);
              final isClaimed = _isMissionClaimed(mission);
              final isCurrent = !isDone &&
                  _missions
                          .indexWhere((m) => m['isCompleted'] != true) ==
                      index;
              return Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isClaimed
                      ? const Color(0xFF16C784)
                      : isDone
                          ? const Color(0xFFFFBE23)
                          : isCurrent
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.20),
                  border: Border.all(
                    color: isCurrent
                        ? const Color(0xFFFFBE23)
                        : Colors.white.withValues(alpha: 0.35),
                    width: isCurrent ? 2 : 1,
                  ),
                ),
                child: Center(
                  child: isClaimed
                      ? const Icon(Icons.check_rounded,
                          size: 16, color: Colors.white)
                      : isDone
                          ? const Icon(Icons.card_giftcard_rounded,
                              size: 15, color: Color(0xFF19162E))
                          : Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: isCurrent
                                    ? const Color(0xFF5928E5)
                                    : Colors.white,
                              ),
                            ),
                ),
              );
            }),
          ),
          if (claimedCount > 0) ...[
            const SizedBox(height: 10),
            Text(
              '$claimedCount ta mukofot allaqachon hisobingizga qo‘shildi',
              style: const TextStyle(
                fontFamily: 'Nunito',
                color: Color(0xFFD8F3DC),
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
    final current = ((mission['currentCount'] as num?)?.toInt() ?? 0).clamp(0, target);
    final rewardCoins = (mission['rewardCoins'] as num?)?.toInt() ?? 0;
    final rewardXP = (mission['rewardXP'] as num?)?.toInt() ?? 0;
    final isCompleted = mission['isCompleted'] == true;
    final isClaimed = _isMissionClaimed(mission);
    final progress = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    final isBusy = _claimingId == idOrKey;

    return LiquidGlassCard(
      borderRadius: 22,
      blurSigma: 18,
      padding: const EdgeInsets.all(16),
      tintColor: isClaimed
          ? LiquidGlassPalette.emerald.withValues(alpha: isDark ? 0.14 : 0.08)
          : isCompleted
              ? LiquidGlassPalette.gold.withValues(alpha: isDark ? 0.16 : 0.10)
              : null,
      borderColor: isClaimed
          ? LiquidGlassPalette.emerald.withValues(alpha: 0.45)
          : isCompleted
              ? LiquidGlassPalette.gold.withValues(alpha: 0.65)
              : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (isClaimed
                          ? LiquidGlassPalette.emerald
                          : LiquidGlassPalette.primaryPurple)
                      .withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isClaimed ? Icons.check_circle_rounded : _iconForMission(iconName),
                  color: isClaimed
                      ? LiquidGlassPalette.emerald
                      : LiquidGlassPalette.primaryPurple,
                  size: 24,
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
                              color: (minTier == 'MAX'
                                      ? LiquidGlassPalette.primaryPurple
                                      : const Color(0xFFE09F00))
                                  .withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              minTier,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: minTier == 'MAX'
                                    ? LiquidGlassPalette.primaryPurple
                                    : const Color(0xFFB47800),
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
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: colors.ink,
                              decoration: isClaimed
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (rewardXP > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: LiquidGlassPalette.primaryPurple
                        .withValues(alpha: isDark ? 0.24 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                    child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const XpCoin(size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '+$rewardXP XP',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFFD6CCFF)
                              : LiquidGlassPalette.royalPurple,
                        ),
                      ),
                    ],
                  ),
                ),
              if (rewardCoins > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: LiquidGlassPalette.gold
                        .withValues(alpha: isDark ? 0.22 : 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CoinIcon(size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '+$rewardCoins coin',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFFFFE58F)
                              : const Color(0xFF7A5200),
                        ),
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
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : const Color(0xFFE7E3FB),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isClaimed || isCompleted
                          ? LiquidGlassPalette.emerald
                          : LiquidGlassPalette.primaryPurple,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$current / $target',
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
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
                    color: LiquidGlassPalette.emerald.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded,
                          size: 17, color: LiquidGlassPalette.emerald),
                      SizedBox(width: 6),
                      Text(
                        'Olingan ✓',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: LiquidGlassPalette.emerald,
                        ),
                      ),
                    ],
                  ),
                )
              else if (isCompleted)
                SizedBox(
                  width: 190,
                  child: PremiumGlassButton(
                    label: isBusy ? 'Berilmoqda...' : 'Mukofotni olish',
                    icon: Icons.card_giftcard_rounded,
                    height: 44,
                    borderRadius: 14,
                    onPressed: isBusy
                        ? null
                        : () => _claimReward(idOrKey, rewardCoins, rewardXP),
                  ),
                )
              else
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LiquidGlassPalette.primaryPurple,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _navigateToTaskRoute(route),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text(
                    'Bajarish',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 13.5,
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
        ? 'PRO tarifida 6 ta, MAX tarifida esa 10 ta kunlik vazifa va ko‘proq XP mukofotlari ochiladi.'
        : 'MAX tarifiga o‘tish bilan har kuni 10 ta vazifa va Premium darslarga kirish ochiladi.';

    return LiquidGlassCard(
      borderRadius: 22,
      blurSigma: 18,
      padding: const EdgeInsets.all(16),
      tintColor: LiquidGlassPalette.primaryPurple
          .withValues(alpha: isDark ? 0.16 : 0.08),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFFFBE23).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.workspace_premium_rounded,
                color: Color(0xFFE09F00), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              hint,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: () => context.push('/tariflar'),
            child: const Text(
              'Tariflar',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w900,
                color: LiquidGlassPalette.primaryPurple,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

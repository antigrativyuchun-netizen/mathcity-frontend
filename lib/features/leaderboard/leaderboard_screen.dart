import 'dart:async';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/network/api_client.dart';
import '../../core/responsive/app_responsive_scaffold.dart';
import '../../core/responsive/screen_size.dart';
import '../../core/widgets/coin_icon.dart';
import '../../core/widgets/xp_coin.dart';
import '../../core/widgets/kids_shell_layout.dart';
import '../../core/widgets/mathcity_bottom_nav.dart';
import '../../shared/widgets/glass_bottom_nav.dart';
import '../../core/widgets/plan_widgets.dart';
import '../../core/widgets/user_avatar.dart';
import '../../shared/models/student_model.dart';
import '../../shared/providers/student_provider.dart';

class LeaderboardContestData {
  final String id;
  final String name;
  final int durationDays;
  final DateTime startDate;
  final DateTime endDate;
  final bool isEnded;
  final List<dynamic> prizes;

  LeaderboardContestData({
    required this.id,
    required this.name,
    required this.durationDays,
    required this.startDate,
    required this.endDate,
    required this.isEnded,
    required this.prizes,
  });

  factory LeaderboardContestData.fromJson(Map<String, dynamic> json) {
    return LeaderboardContestData(
      id: (json['id'] ?? 'contest-season-1').toString(),
      name: (json['name'] ?? '30 kunlik musobaqa').toString(),
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 30,
      startDate: DateTime.tryParse(json['startDate']?.toString() ?? '') ??
          DateTime.now(),
      endDate: DateTime.tryParse(json['endDate']?.toString() ?? '') ??
          DateTime.now().add(const Duration(days: 30)),
      isEnded: json['isEnded'] == true,
      prizes: (json['prizes'] as List?) ?? [],
    );
  }
}

class LeaderboardUser {
  final int rank;
  final String id;
  final String userId;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final int totalXP;
  final int coinBalance;
  final int level;
  final String plan;
  final bool isMe;

  LeaderboardUser({
    required this.rank,
    required this.id,
    required this.userId,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    required this.totalXP,
    required this.coinBalance,
    required this.level,
    this.plan = 'FREE',
    this.isMe = false,
  });

  factory LeaderboardUser.fromJson(Map<String, dynamic> json) {
    final rankVal = (json['rank'] as num?)?.toInt() ?? 1;
    final uname = (json['username'] ?? 'foydalanuvchi').toString();
    final rawUid = (json['userId'] ?? json['id'] ?? '').toString().trim();
    final uid = rawUid.isNotEmpty ? rawUid : '${uname}_$rankVal';
    final rawName =
        (json['displayName'] ?? json['username'] ?? 'O‘quvchi').toString();
    final rawAvatar = json['avatarUrl'] ?? json['avatar'];
    return LeaderboardUser(
      rank: rankVal,
      id: uid,
      userId: rawUid.isNotEmpty ? rawUid : uid,
      username: uname,
      displayName: rawName,
      avatarUrl: rawAvatar is String && rawAvatar.trim().isNotEmpty
          ? rawAvatar
          : null,
      totalXP: ((json['totalXP'] ?? json['xp']) as num?)?.toInt() ?? 0,
      coinBalance:
          ((json['coinBalance'] ?? json['coins']) as num?)?.toInt() ?? 0,
      level: (json['level'] as num?)?.toInt() ?? 1,
      plan: (json['plan'] ?? 'FREE').toString().toUpperCase(),
      isMe: json['isMe'] == true,
    );
  }
}

class LeaderboardScreen extends ConsumerStatefulWidget {
  /// Test-only fetcher override so network offline/retry flows can be
  /// verified deterministically in widget tests. Ignored in release builds.
  @visibleForTesting
  final Future<Response<dynamic>> Function(String scope, int limit)?
      testFetcher;

  const LeaderboardScreen({
    super.key,
    this.testFetcher,
  });

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  List<LeaderboardUser> _leaderboard = [];
  LeaderboardUser? _myRank;
  LeaderboardContestData? _contest;
  int _totalUsersCount = 0;
  bool _isLoading = true;
  bool _isFetchInFlight = false;
  String? _errorTitle;
  String? _errorMessage;
  bool _isOfflineError = false;
  Timer? _pollingTimer;
  Timer? _contestTimer;
  Timer? _highlightClearTimer;
  ProviderSubscription<StudentState>? _studentSub;

  final List<Map<String, String>> _scopes = const [
    {'id': 'top100', 'label': 'Top 100'},
    {'id': 'top50', 'label': 'Top 50'},
    {'id': 'top10', 'label': 'Top 10'},
    {'id': 'top5', 'label': 'Top 5'},
  ];
  String _selectedScope = 'top100';
  int _coinsToTop100 = 0;
  int _coinsToNextRank = 0;

  // Track previous ranks to animate rank climb and highlight users who move up
  final Map<String, int> _previousRanks = {};
  Set<String> _highlightedUserIds = {};

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();

    // Live background polling every 30 seconds while screen is open
    // (avoids hammering Edge Function cold-start queues while staying live)
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && !_isFetchInFlight) _loadLeaderboard(silent: true);
    });

    // Contest countdown tick every minute (or 30s)
    _contestTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });

    // Instant update reflection when user earns coins/XP or signs in from guest mode
    _studentSub = ref.listenManual(studentProvider, (previous, next) {
      if (previous?.isGuest != next.isGuest ||
          previous?.isAuthenticated != next.isAuthenticated ||
          previous?.student?.coinBalance != next.student?.coinBalance ||
          previous?.student?.totalXP != next.student?.totalXP) {
        _loadLeaderboard(silent: previous?.isGuest == next.isGuest);
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _contestTimer?.cancel();
    _highlightClearTimer?.cancel();
    _studentSub?.close();
    super.dispose();
  }

  String _formatContestRemaining(LeaderboardContestData? contest) {
    final end =
        contest?.endDate ?? DateTime.now().add(const Duration(days: 30));
    final now = DateTime.now();
    final diff = end.difference(now);

    if (contest?.isEnded == true || diff.isNegative) {
      return 'Yakunlandi';
    }

    if (diff.inDays >= 1) {
      final days = diff.inDays;
      final hours = diff.inHours % 24;
      return '${days}k ${hours}s';
    } else if (diff.inHours >= 1) {
      final hours = diff.inHours;
      final minutes = diff.inMinutes % 60;
      return '${hours}s ${minutes}d';
    } else {
      final minutes = diff.inMinutes;
      final seconds = diff.inSeconds % 60;
      return '${minutes}d ${seconds}s';
    }
  }

  bool get _isGuestMode =>
      ApiClient.isGuestModeActive || ref.read(studentProvider).isGuest;

  Future<void> _loadLeaderboard({bool silent = false}) async {
    if (_isGuestMode) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = null;
          _leaderboard = [];
          _myRank = null;
          _totalUsersCount = 0;
        });
      }
      return;
    }

    if (_isFetchInFlight && silent) return;
    _isFetchInFlight = true;

    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorTitle = null;
        _errorMessage = null;
        _isOfflineError = false;
      });
    }

    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    final hasTestFetcher = !kReleaseMode && widget.testFetcher != null;
    if (isTest && !hasTestFetcher) {
      final student = ref.read(studentProvider).student;
      _isFetchInFlight = false;
      setState(() {
        _leaderboard = [
          LeaderboardUser(
            rank: 1,
            id: 'demo-1',
            userId: 'demo-1',
            username: 'jasur_matem',
            displayName: 'Jasur',
            totalXP: 450,
            coinBalance: 85,
            level: 5,
          ),
          LeaderboardUser(
            rank: 2,
            id: 'demo-2',
            userId: 'demo-2',
            username: 'madina_algeb',
            displayName: 'Madina',
            totalXP: 320,
            coinBalance: 50,
            level: 4,
          ),
          LeaderboardUser(
            rank: 3,
            id: student?.id ?? 'demo-3',
            userId: student?.id ?? 'demo-3',
            username: student?.username ?? 'mirzobek',
            displayName: student?.displayName ?? 'Mirzobek',
            avatarUrl: student?.avatarUrl,
            totalXP: student?.totalXP ?? 10,
            coinBalance: student?.coinBalance ?? 0,
            level: student?.level ?? 1,
          ),
        ];
        _totalUsersCount = _leaderboard.length;
        _myRank = _leaderboard[2];
        _isLoading = false;
      });
      return;
    }

    try {
      int limit = 100;
      if (_selectedScope == 'top5') {
        limit = 5;
      } else if (_selectedScope == 'top10') {
        limit = 10;
      } else if (_selectedScope == 'top50') {
        limit = 50;
      } else if (_selectedScope == 'top100') {
        limit = 100;
      }

      Response<dynamic>? res;
      const transientStatuses = {502, 503, 504};
      const retryDelaysMs = [700, 1500, 2800];
      final maxAttempts = hasTestFetcher ? 1 : (retryDelaysMs.length + 1);

      for (int attempt = 0; attempt < maxAttempts; attempt++) {
        res = hasTestFetcher
            ? await widget.testFetcher!(_selectedScope, limit)
            : await ApiClient().dio.get(
                '/leaderboard',
                queryParameters: {'scope': _selectedScope, 'limit': limit},
                options: Options(
                  validateStatus: (status) => true,
                ),
              );
        final code = res.statusCode ?? 0;
        if (code == 200 ||
            !transientStatuses.contains(code) ||
            attempt == maxAttempts - 1) {
          break;
        }
        await Future<void>.delayed(
          Duration(milliseconds: retryDelaysMs[attempt]),
        );
        if (!mounted) return;
      }

      if (res != null &&
          res.statusCode == 200 &&
          res.data is Map &&
          res.data['success'] == true) {
        final resMap = Map<String, dynamic>.from(res.data as Map);
        final rawData = resMap['data'];
        final List<dynamic> listData;
        if (rawData is List) {
          listData = rawData;
        } else if (rawData is Map && rawData['leaderboard'] is List) {
          listData = rawData['leaderboard'] as List<dynamic>;
        } else if (resMap['leaderboard'] is List) {
          listData = resMap['leaderboard'] as List<dynamic>;
        } else {
          listData = [];
        }

        final list = listData
            .whereType<Map>()
            .map((item) =>
                LeaderboardUser.fromJson(Map<String, dynamic>.from(item)))
            .toList();

        final rawTotalCount = resMap['totalCount'] ??
            (rawData is Map ? rawData['totalCount'] : null);
        final parsedTotal = (rawTotalCount is num && rawTotalCount > 0)
            ? rawTotalCount.toInt()
            : list.length;

        final myRankJson = resMap['me'] ??
            (rawData is Map ? (rawData['me'] ?? rawData['myRank']) : null);
        final contestJson =
            resMap['contest'] ?? (rawData is Map ? rawData['contest'] : null);

        if (contestJson is Map) {
          _contest = LeaderboardContestData.fromJson(
            Map<String, dynamic>.from(contestJson),
          );
        }

        final climbingUsers = <String>{};
        for (final u in list) {
          final oldRank = _previousRanks[u.id];
          if (oldRank != null && u.rank < oldRank) {
            climbingUsers.add(u.id);
          }
          _previousRanks[u.id] = u.rank;
        }

        // Read detailed me stats directly from /leaderboard response first to avoid
        // redundant round-trips that amplify Edge Function load.
        if (myRankJson is Map) {
          _coinsToTop100 = (myRankJson['coinsToTop100'] as num?)?.toInt() ?? 0;
          _coinsToNextRank =
              (myRankJson['coinsToNextRank'] as num?)?.toInt() ?? 0;
        } else if (!hasTestFetcher && !silent) {
          try {
            final meRes = await ApiClient().dio.get(
                  '/students/leaderboard/me',
                  options: Options(
                    validateStatus: (status) => true,
                  ),
                );
            if (meRes.statusCode == 200 &&
                meRes.data != null &&
                meRes.data['success'] == true &&
                meRes.data['data'] != null) {
              final meData = meRes.data['data'];
              _coinsToTop100 = (meData['coinsToTop100'] as num?)?.toInt() ?? 0;
              _coinsToNextRank =
                  (meData['coinsToNextRank'] as num?)?.toInt() ?? 0;
            }
          } catch (_) {}
        }

        LeaderboardUser? resolvedMe;
        if (myRankJson is Map) {
          resolvedMe = LeaderboardUser.fromJson(
            Map<String, dynamic>.from(myRankJson),
          );
        } else {
          final curStudent = ref.read(studentProvider).student;
          final curUsername = (curStudent?.username ?? '').trim().toLowerCase();
          for (final u in list) {
            if (u.isMe ||
                (curStudent != null &&
                    (u.id == curStudent.id ||
                        u.userId == curStudent.id ||
                        (curUsername.isNotEmpty &&
                            u.username.toLowerCase() == curUsername)))) {
              resolvedMe = u;
              break;
            }
          }
        }

        if (mounted) {
          setState(() {
            _leaderboard = list;
            _totalUsersCount = parsedTotal;
            if (resolvedMe != null) {
              _myRank = resolvedMe;
            }
            if (climbingUsers.isNotEmpty) {
              _highlightedUserIds = climbingUsers;
              _highlightClearTimer?.cancel();
              _highlightClearTimer =
                  Timer(const Duration(milliseconds: 1400), () {
                if (mounted) {
                  setState(() => _highlightedUserIds.clear());
                }
              });
            }
            _isLoading = false;
            _errorTitle = null;
            _errorMessage = null;
            _isOfflineError = false;
          });
        }
        return;
      }
      if (mounted && !silent && _leaderboard.isEmpty) {
        final isAuth = res?.statusCode == 401;
        setState(() {
          _isLoading = false;
          _isOfflineError = false;
          _errorTitle = isAuth
              ? 'Hisobga qayta kiring'
              : 'Reytingni yuklab bo‘lmadi';
          _errorMessage = isAuth
              ? 'Sessiya muddati tugagan. Reytingni ko‘rish uchun hisobingizga qayta kiring.'
              : 'Server vaqtincha band (HTTP ${res?.statusCode ?? 503}). «Qayta urinish» tugmasini bosing.';
        });
      }
    } catch (e) {
      final isNetwork = _looksLikeNetworkError(e);
      if (mounted && !silent && _leaderboard.isEmpty) {
        setState(() {
          _isLoading = false;
          _isOfflineError = isNetwork;
          _errorTitle = isNetwork
              ? 'Internet aloqasi uzildi'
              : 'Reytingni yuklab bo‘lmadi';
          _errorMessage = isNetwork
              ? 'Reytingni yuklash uchun internetga ulaning va «Qayta urinish» tugmasini bosing. Darslar, o‘yinlar va oflayn Ustoz AI internetsiz ishlaydi.'
              : 'Kutilmagan xatolik yuz berdi. Iltimos, qayta urinib ko‘ring.';
        });
      }
    } finally {
      _isFetchInFlight = false;
      if (mounted && !silent) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _looksLikeNetworkError(Object error) {
    if (error is DioException) {
      return error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.unknown;
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection') ||
        msg.contains('network') ||
        msg.contains('timeout');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (context.isCompact) {
      return Scaffold(
        backgroundColor: AtelierColors.bg(isDark),
        extendBody: true,
        bottomNavigationBar: KidsNavShellScope.of(context)
            ? null
            : const MathCityBottomNav(currentIndex: 3),
        body: SafeArea(
          bottom: false,
          child: _buildLeaderboardStack(colors, isDark, isPhone: true),
        ),
      );
    }

    final isExpanded = context.isExpanded;
    final wideBody = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isExpanded ? 1100 : 720),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: _buildLeaderboardStack(colors, isDark, isPhone: false),
        ),
      ),
    );

    return AppResponsiveScaffold(
      currentNavIndex: 3,
      title: 'Haftalik yetakchilar reytingi',
      phoneBody: const SizedBox.shrink(),
      tabletBody: wideBody,
      desktopBody: wideBody,
    );
  }

  Widget _buildLeaderboardStack(AppThemeColors colors, bool isDark,
      {required bool isPhone}) {
    final isGuest = ApiClient.isGuestModeActive ||
        ref.watch(studentProvider.select((s) => s.isGuest));
    final myRankNum = _myRank?.rank ?? ref.watch(studentProvider).student?.rank;

    return Container(
      color: AtelierColors.bg(isDark),
      child: Column(
        children: [
          // Top Warm Atelier Header Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/kids/home');
                    }
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AtelierColors.card(isDark),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AtelierColors.border(isDark)),
                    ),
                    child: Icon(Icons.arrow_back_rounded,
                        color: AtelierColors.ink(isDark), size: 20),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Reyting',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: AtelierColors.ink(isDark),
                                height: 1.15,
                              ),
                            ),
                          ),
                          if (!isGuest && myRankNum != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AtelierColors.copperSoftFor(isDark),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '#$myRankNum',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AtelierColors.copperFor(isDark),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Matematika bo‘yicha umumiy reyting',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AtelierColors.muted(isDark),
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
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _loadLeaderboard();
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: AtelierColors.card(isDark),
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: AtelierColors.border(isDark)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_isLoading)
                              SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      AtelierColors.tealAccent(isDark)),
                                ),
                              )
                            else
                              Icon(Icons.refresh_rounded,
                                  color: AtelierColors.tealAccent(isDark),
                                  size: 16),
                            const SizedBox(width: 4),
                            Text(
                              'Yangilash',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AtelierColors.tealAccent(isDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Elevated Capsule Filter Pills: Top 100 / Top 50 / Top 10 / Top 5
          if (!isGuest)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                children: _scopes.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final s = entry.value;
                  final isSelected = _selectedScope == s['id'];
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                          right: idx == _scopes.length - 1 ? 0 : 8),
                      child: GestureDetector(
                        onTap: () {
                          if (_selectedScope != s['id']) {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedScope = s['id']!;
                            });
                            _loadLeaderboard();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                              vertical: 9, horizontal: 4),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AtelierColors.teal
                                : AtelierColors.card(isDark),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? AtelierColors.teal
                                  : AtelierColors.border(isDark),
                            ),
                            boxShadow: isSelected &&
                                    !LiquidGlassMotion.limitedDevice
                                ? [
                                    BoxShadow(
                                      color: AtelierColors.teal
                                          .withValues(alpha: 0.34),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (isSelected) ...[
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: AtelierColors.copperSoft,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Text(
                                  s['label']!,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                    color: isSelected
                                        ? Colors.white
                                        : AtelierColors.muted(isDark),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

          // Main Content
          Expanded(
            child: isGuest
                ? _buildGuestState(colors, isDark)
                : _isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: AtelierColors.tealAccent(isDark),
                        ),
                      )
                    : _errorMessage != null
                        ? _buildErrorState(colors)
                        : _leaderboard.isEmpty
                            ? _buildEmptyState(colors, isDark)
                            : RefreshIndicator(
                                onRefresh: () => _loadLeaderboard(),
                                color: AtelierColors.teal,
                                backgroundColor: AtelierColors.card(isDark),
                                child: Builder(
                                  builder: (context) {
                                    // Show EVERY user in the ranked list below the podium
                                    // (whether 1, 2, 3, or 100 users exist) so no learner is ever hidden.
                                    final visibleUsers = _leaderboard;
                                    final displayTotal = _totalUsersCount > 0
                                        ? _totalUsersCount
                                        : visibleUsers.length;
                                    final showFewBanner =
                                        visibleUsers.length < 3;

                                    Widget buildParticipantsHeader() {
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                            top: 2, bottom: 10),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'Barcha ishtirokchilar',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      AtelierColors.ink(isDark),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AtelierColors
                                                    .tealSoftFor(isDark),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '$displayTotal ta o‘quvchi',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      AtelierColors.tealAccent(
                                                          isDark),
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures()
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }

                                    if (!isPhone) {
                                      final currentStudent =
                                          ref.watch(studentProvider).student;
                                      return SingleChildScrollView(
                                        padding: const EdgeInsets.fromLTRB(
                                            16, 4, 16, 175),
                                        physics:
                                            const AlwaysScrollableScrollPhysics(
                                                parent:
                                                    BouncingScrollPhysics()),
                                        child: Column(
                                          children: [
                                            _buildContestBanner(colors, isDark),
                                            _buildTop3Podium(colors, isDark),
                                            buildParticipantsHeader(),
                                            GridView.builder(
                                              shrinkWrap: true,
                                              physics:
                                                  const NeverScrollableScrollPhysics(),
                                              gridDelegate:
                                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                                crossAxisCount: 2,
                                                crossAxisSpacing: 12,
                                                mainAxisSpacing: 10,
                                                mainAxisExtent: 86,
                                              ),
                                              itemCount: visibleUsers.length,
                                              itemBuilder: (context, idx) {
                                                final user = visibleUsers[idx];
                                                final isMyRow = user.isMe ||
                                                    (_myRank != null &&
                                                        (user.id ==
                                                                _myRank!.id ||
                                                            user.userId ==
                                                                _myRank!
                                                                    .userId)) ||
                                                    (currentStudent != null &&
                                                        (user.id ==
                                                                currentStudent
                                                                    .id ||
                                                            user.userId ==
                                                                currentStudent
                                                                    .id));
                                                final isHighlighted =
                                                    _highlightedUserIds
                                                        .contains(user.id);
                                                return _buildLeaderboardCard(
                                                  user: user,
                                                  isMyRow: isMyRow,
                                                  isHighlighted: isHighlighted,
                                                  colors: colors,
                                                  isDark: isDark,
                                                );
                                              },
                                            ),
                                            if (showFewBanner)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 6),
                                                child: _buildFewUsersBanner(
                                                    colors, isDark),
                                              ),
                                          ],
                                        ),
                                      );
                                    }

                                    // 0: ContestBanner, 1: Top3Podium, 2: ParticipantsHeader,
                                    // 3..3+visibleUsers.length-1: every user card, optional FewUsersBanner
                                    final totalCount = 3 +
                                        visibleUsers.length +
                                        (showFewBanner ? 1 : 0);

                                    return ListView.builder(
                                      padding: EdgeInsets.fromLTRB(
                                        16,
                                        4,
                                        16,
                                        _myRank != null
                                            ? 6
                                            : GlassBottomNav.resolvedBarHeight(
                                                    context,
                                                    inExtendBodyShell: true) +
                                                12,
                                      ),
                                      physics:
                                          const AlwaysScrollableScrollPhysics(
                                              parent: BouncingScrollPhysics()),
                                      itemCount: totalCount,
                                      itemBuilder: (context, index) {
                                        if (index == 0) {
                                          return _buildContestBanner(
                                              colors, isDark);
                                        }
                                        if (index == 1) {
                                          return _buildTop3Podium(
                                              colors, isDark);
                                        }
                                        if (index == 2) {
                                          return buildParticipantsHeader();
                                        }
                                        final userIndex = index - 3;
                                        if (userIndex >= visibleUsers.length) {
                                          return _buildFewUsersBanner(
                                              colors, isDark);
                                        }
                                        final user = visibleUsers[userIndex];
                                        final currentStudent =
                                            ref.watch(studentProvider).student;
                                        final isMyRow = user.isMe ||
                                            (_myRank != null &&
                                                (user.id == _myRank!.id ||
                                                    user.userId ==
                                                        _myRank!.userId)) ||
                                            (currentStudent != null &&
                                                (user.id == currentStudent.id ||
                                                    user.userId ==
                                                        currentStudent.id));
                                        final isHighlighted =
                                            _highlightedUserIds
                                                .contains(user.id);
                                        return _buildLeaderboardCard(
                                          user: user,
                                          isMyRow: isMyRow,
                                          isHighlighted: isHighlighted,
                                          colors: colors,
                                          isDark: isDark,
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),
          ),

          // Docked Warm Atelier Personal Rank Highlight Bar
          if (_myRank != null)
            Builder(
              builder: (context) {
                final curStudent = ref.watch(studentProvider).student;
                final realCoins =
                    (curStudent != null && curStudent.coinBalance > 0)
                        ? curStudent.coinBalance
                        : _myRank!.coinBalance;
                final realXP = (curStudent != null && curStudent.totalXP > 0)
                    ? curStudent.totalXP
                    : _myRank!.totalXP;

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    (isPhone || !context.isExpanded)
                        ? GlassBottomNav.resolvedBarHeight(
                                context,
                                inExtendBodyShell: true) +
                            6
                        : 16,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: AtelierColors.card(isDark),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AtelierColors.teal.withValues(alpha: 0.30),
                        width: 1.8,
                      ),
                      boxShadow: LiquidGlassMotion.limitedDevice
                          ? null
                          : AtelierColors.cardShadow(isDark),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '#${_myRank!.rank}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AtelierColors.tealAccent(isDark),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 10),
                        UserAvatar(
                          avatarUrl:
                              curStudent?.avatarUrl ?? _myRank!.avatarUrl,
                          displayName:
                              (curStudent?.displayName.isNotEmpty == true)
                                  ? curStudent!.displayName
                                  : (_myRank!.displayName.isNotEmpty
                                      ? _myRank!.displayName
                                      : _myRank!.username),
                          size: 36,
                          borderColor: AtelierColors.teal,
                          borderWidth: 1.5,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Siz ${_myRank!.rank}-o‘rindasiz',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: AtelierColors.ink(isDark),
                                      ),
                                    ),
                                  ),
                                  if (curStudent?.isProOrMax == true) ...[
                                    const SizedBox(width: 6),
                                    PlanBadge(
                                      plan: curStudent!.effectivePlan,
                                      compact: true,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '@${curStudent?.username ?? _myRank!.username} • ${_coinsToTop100 > 0 ? "Top 100 ga $_coinsToTop100 coin" : (_coinsToNextRank > 0 ? "+$_coinsToNextRank coin" : "Ajoyib!")}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AtelierColors.muted(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4.5),
                          decoration: BoxDecoration(
                            color: AtelierColors.copperSoftFor(isDark),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.monetization_on_rounded,
                                size: 13,
                                color: AtelierColors.copperFor(isDark),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '$realCoins',
                                style: TextStyle(
                                  fontSize: 11.5,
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
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4.5),
                          decoration: BoxDecoration(
                            color: AtelierColors.teal,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.bolt_rounded,
                                size: 13,
                                color: AtelierColors.copperSoft,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '$realXP',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardCard({
    required LeaderboardUser user,
    required bool isMyRow,
    required bool isHighlighted,
    required AppThemeColors colors,
    required bool isDark,
  }) {
    final curStudent = ref.watch(studentProvider).student;
    final displayCoins = (isMyRow &&
            curStudent != null &&
            curStudent.coinBalance > user.coinBalance)
        ? curStudent.coinBalance
        : user.coinBalance;
    final displayXP =
        (isMyRow && curStudent != null && curStudent.totalXP > user.totalXP)
            ? curStudent.totalXP
            : user.totalXP;

    final isFirst = user.rank == 1;
    final decoration = BoxDecoration(
      gradient: isFirst
          ? LinearGradient(
              colors: isDark
                  ? [
                      AtelierColors.copperSoftDark,
                      AtelierColors.cardDark,
                    ]
                  : [
                      AtelierColors.copperSoft,
                      Colors.white,
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : null,
      color: isFirst ? null : AtelierColors.card(isDark),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: isMyRow
            ? AtelierColors.teal
            : isFirst
                ? AtelierColors.copperFor(isDark).withValues(alpha: 0.45)
                : AtelierColors.border(isDark),
        width: isMyRow || isFirst ? 1.8 : 1,
      ),
      boxShadow: LiquidGlassMotion.limitedDevice
          ? null
          : AtelierColors.cardShadow(isDark),
    );
    final rankTextColor = isFirst
        ? AtelierColors.copperFor(isDark)
        : AtelierColors.muted(isDark);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: decoration.copyWith(
        color: isHighlighted ? AtelierColors.tealSoftFor(isDark) : null,
      ),
      child: Row(
        children: [
          // Rank Badge
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isFirst
                  ? AtelierColors.copperSoftFor(isDark)
                  : AtelierColors.tint(isDark),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: isFirst
                    ? AtelierColors.copperFor(isDark).withValues(alpha: 0.35)
                    : AtelierColors.border(isDark),
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              '#${user.rank}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: rankTextColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Real User Avatar
          UserAvatar(
            avatarUrl: user.avatarUrl,
            displayName:
                user.displayName.isNotEmpty ? user.displayName : user.username,
            size: 40,
            borderColor: isFirst
                ? AtelierColors.copperFor(isDark)
                : AtelierColors.border(isDark),
            borderWidth: isFirst ? 2.0 : 1.2,
          ),
          const SizedBox(width: 10),

          // Username & Level
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '@${user.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AtelierColors.ink(isDark),
                        ),
                      ),
                    ),
                    if (user.plan == 'MAX' || user.plan == 'PRO') ...[
                      const SizedBox(width: 6),
                      PlanBadge(plan: user.plan, compact: true),
                    ],
                    if (isMyRow) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AtelierColors.teal,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Siz',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                    if (isHighlighted) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AtelierColors.teal,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '↑ +1',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${user.level}-daraja',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AtelierColors.muted(isDark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Coins and XP
          Flexible(
            flex: 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CoinIcon(size: 15),
                  const SizedBox(width: 3),
                  Text(
                    '$displayCoins',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: AtelierColors.copperFor(isDark),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isFirst
                          ? AtelierColors.copperSoftFor(isDark)
                          : AtelierColors.tealSoftFor(isDark),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const XpCoin(size: 13, showGlow: false),
                        const SizedBox(width: 4),
                        Text(
                          '$displayXP XP',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isFirst
                                ? AtelierColors.copperFor(isDark)
                                : AtelierColors.tealAccent(isDark),
                            fontFeatures: const [FontFeature.tabularFigures()],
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
    );
  }

  Widget _buildContestBanner(AppThemeColors colors, bool isDark) {
    final contestTitle = _contest?.name ?? '30 kunlik musobaqa';
    final timerText = _formatContestRemaining(_contest);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AtelierColors.tealDeep,
            AtelierColors.teal,
            AtelierColors.tealMid,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: LiquidGlassMotion.limitedDevice
            ? null
            : AtelierColors.heroShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AtelierColors.tealDeep.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.20),
                  ),
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: AtelierColors.copperSoft,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contestTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '1, 2 va 3-o‘rin egalariga coin beriladi',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.90),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AtelierColors.tealDeep.withValues(alpha: 0.80),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.20),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 13, color: AtelierColors.copperSoft),
                    const SizedBox(width: 4),
                    Text(
                      timerText,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AtelierColors.copperSoft,
                        fontFeatures: [FontFeature.tabularFigures()],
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
              _buildPrizeChip('1-o‘rin', '500', isFirst: true),
              const SizedBox(width: 8),
              _buildPrizeChip('2-o‘rin', '250'),
              const SizedBox(width: 8),
              _buildPrizeChip('3-o‘rin', '150'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPrizeChip(String place, String coins, {bool isFirst = false}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: isFirst
              ? AtelierColors.copperSoft
              : AtelierColors.tealDeep.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(16),
          border: isFirst
              ? null
              : Border.all(color: Colors.white.withValues(alpha: 0.20)),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                place,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: isFirst ? AtelierColors.copper : Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.monetization_on_rounded,
                    size: 14,
                    color: isFirst
                        ? AtelierColors.copper
                        : AtelierColors.copperSoft,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    coins,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: isFirst
                          ? AtelierColors.inkLight
                          : AtelierColors.copperSoft,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTop3Podium(AppThemeColors colors, bool isDark) {
    if (_leaderboard.isEmpty) return const SizedBox.shrink();

    final first = _leaderboard.isNotEmpty ? _leaderboard[0] : null;
    final second = _leaderboard.length > 1 ? _leaderboard[1] : null;
    final third = _leaderboard.length > 2 ? _leaderboard[2] : null;

    final currentStudent = ref.watch(studentProvider).student;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [AtelierColors.cardDark, AtelierColors.tintDark]
              : const [Colors.white, Colors.white, AtelierColors.tintLight],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AtelierColors.border(isDark)),
        boxShadow: LiquidGlassMotion.limitedDevice
            ? null
            : AtelierColors.cardShadow(isDark),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 2nd Place - Left
          Expanded(
            child: second != null
                ? _buildPodiumColumn(
                    user: second,
                    rank: 2,
                    pedestalHeight: 80,
                    podiumColor: AtelierColors.border(isDark),
                    gradientColors: [
                      AtelierColors.card(isDark),
                      AtelierColors.card(isDark),
                    ],
                    badgeIcon: '2',
                    crown: false,
                    colors: colors,
                    isDark: isDark,
                    currentStudent: currentStudent,
                  )
                : _buildEmptyPodiumColumn(
                    rank: 2,
                    pedestalHeight: 80,
                    podiumColor: AtelierColors.border(isDark),
                    gradientColors: [
                      AtelierColors.card(isDark),
                      AtelierColors.card(isDark),
                    ],
                    badgeIcon: '2',
                    colors: colors,
                    isDark: isDark,
                  ),
          ),

          const SizedBox(width: 10),

          // 1st Place - Center (Tallest Warm Gold Pedestal)
          Expanded(
            child: first != null
                ? _buildPodiumColumn(
                    user: first,
                    rank: 1,
                    pedestalHeight: 112,
                    podiumColor: AtelierColors.copperFor(isDark),
                    gradientColors: [
                      AtelierColors.copperSoftFor(isDark),
                      AtelierColors.card(isDark),
                    ],
                    badgeIcon: '1',
                    crown: true,
                    colors: colors,
                    isDark: isDark,
                    currentStudent: currentStudent,
                  )
                : _buildEmptyPodiumColumn(
                    rank: 1,
                    pedestalHeight: 112,
                    podiumColor: AtelierColors.copperFor(isDark),
                    gradientColors: [
                      AtelierColors.copperSoftFor(isDark),
                      AtelierColors.card(isDark),
                    ],
                    badgeIcon: '1',
                    colors: colors,
                    isDark: isDark,
                  ),
          ),

          const SizedBox(width: 10),

          // 3rd Place - Right
          Expanded(
            child: third != null
                ? _buildPodiumColumn(
                    user: third,
                    rank: 3,
                    pedestalHeight: 64,
                    podiumColor: AtelierColors.border(isDark),
                    gradientColors: [
                      AtelierColors.card(isDark),
                      AtelierColors.card(isDark),
                    ],
                    badgeIcon: '3',
                    crown: false,
                    colors: colors,
                    isDark: isDark,
                    currentStudent: currentStudent,
                  )
                : _buildEmptyPodiumColumn(
                    rank: 3,
                    pedestalHeight: 64,
                    podiumColor: AtelierColors.border(isDark),
                    gradientColors: [
                      AtelierColors.card(isDark),
                      AtelierColors.card(isDark),
                    ],
                    badgeIcon: '3',
                    colors: colors,
                    isDark: isDark,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPodiumColumn({
    required int rank,
    required double pedestalHeight,
    required Color podiumColor,
    required List<Color> gradientColors,
    required String badgeIcon,
    required AppThemeColors colors,
    required bool isDark,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AtelierColors.tint(isDark),
            border: Border.all(color: AtelierColors.border(isDark)),
          ),
          child: Icon(
            Icons.person_outline_rounded,
            size: 20,
            color: AtelierColors.muted(isDark),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Bo‘sh o‘rin',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AtelierColors.muted(isDark),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          height: pedestalHeight,
          decoration: BoxDecoration(
            color: AtelierColors.card(isDark),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(
              top: BorderSide(color: AtelierColors.border(isDark)),
              left: BorderSide(color: AtelierColors.border(isDark)),
              right: BorderSide(color: AtelierColors.border(isDark)),
            ),
          ),
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AtelierColors.tint(isDark),
                shape: BoxShape.circle,
                border: Border.all(color: AtelierColors.border(isDark)),
              ),
              alignment: Alignment.center,
              child: Text(
                '$rank',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AtelierColors.muted(isDark),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPodiumColumn({
    required LeaderboardUser user,
    required int rank,
    required double pedestalHeight,
    required Color podiumColor,
    required List<Color> gradientColors,
    required String badgeIcon,
    required bool crown,
    required AppThemeColors colors,
    required bool isDark,
    required StudentModel? currentStudent,
  }) {
    final isMe = user.isMe ||
        (_myRank != null &&
            (user.id == _myRank!.id || user.userId == _myRank!.userId)) ||
        (currentStudent != null &&
            (user.id == currentStudent.id || user.userId == currentStudent.id));

    final displayName = isMe
        ? 'Siz'
        : (user.displayName.isNotEmpty &&
                user.displayName.toLowerCase() != 'siz'
            ? user.displayName
            : user.username);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (crown)
          Icon(
            Icons.workspace_premium_rounded,
            size: 22,
            color: AtelierColors.copperFor(isDark),
          )
        else
          const SizedBox(height: 14),
        const SizedBox(height: 4),

        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: crown
                    ? AtelierColors.copperSoftFor(isDark)
                    : AtelierColors.tint(isDark),
              ),
              child: UserAvatar(
                avatarUrl: user.avatarUrl,
                displayName: displayName,
                size: crown ? 52 : 42,
                borderColor: crown
                    ? AtelierColors.teal
                    : AtelierColors.border(isDark),
                borderWidth: crown ? 2.5 : 1.5,
              ),
            ),
            Positioned(
              bottom: -7,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: crown
                      ? AtelierColors.copperSoftFor(isDark)
                      : AtelierColors.tint(isDark),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: crown
                        ? AtelierColors.copperFor(isDark).withValues(alpha: 0.35)
                        : AtelierColors.border(isDark),
                  ),
                ),
                child: Text(
                  '#$rank',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: crown
                        ? AtelierColors.copperFor(isDark)
                        : AtelierColors.muted(isDark),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AtelierColors.ink(isDark),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.monetization_on_rounded,
              size: 12,
              color: AtelierColors.copperFor(isDark),
            ),
            const SizedBox(width: 3),
            Text(
              '${user.coinBalance}',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AtelierColors.copperFor(isDark),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          height: pedestalHeight,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(
              top: BorderSide(
                color: crown
                    ? AtelierColors.copperFor(isDark).withValues(alpha: 0.30)
                    : AtelierColors.border(isDark),
              ),
              left: BorderSide(
                color: crown
                    ? AtelierColors.copperFor(isDark).withValues(alpha: 0.30)
                    : AtelierColors.border(isDark),
              ),
              right: BorderSide(
                color: crown
                    ? AtelierColors.copperFor(isDark).withValues(alpha: 0.30)
                    : AtelierColors.border(isDark),
              ),
            ),
          ),
          child: crown
              ? Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      '$rank',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: AtelierColors.copperFor(isDark),
                      ),
                    ),
                  ),
                )
              : Center(
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AtelierColors.tint(isDark),
                      shape: BoxShape.circle,
                      border: Border.all(color: AtelierColors.border(isDark)),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$rank',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AtelierColors.muted(isDark),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(AppThemeColors colors, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AtelierColors.tealSoftFor(isDark),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.eco_rounded,
                size: 36,
                color: AtelierColors.tealAccent(isDark),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Yana o‘quvchilar qo‘shilishini kuting',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AtelierColors.ink(isDark),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Hozircha yangi do‘stlaringiz safimizga qo‘shilmoqda. Misollarni yechib, birinchi bo‘lib peshqadamga aylaning!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AtelierColors.muted(isDark),
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFewUsersBanner(AppThemeColors colors, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AtelierColors.card(isDark),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AtelierColors.border(isDark)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AtelierColors.tealSoftFor(isDark),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.eco_rounded,
              size: 21,
              color: AtelierColors.tealAccent(isDark),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Yana o‘quvchilar qo‘shilishini kuting',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AtelierColors.ink(isDark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Tez orada yangi do‘stlaringiz safimizga qo‘shiladi.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AtelierColors.muted(isDark),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestState(AppThemeColors colors, bool isDark) {
    final inShell = KidsNavShellScope.of(context);
    final bottomPad = inShell
        ? GlassBottomNav.resolvedBarHeight(context, inExtendBodyShell: true) +
            16.0
        : MediaQuery.paddingOf(context).bottom + 24.0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPad),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
            decoration: BoxDecoration(
              color: AtelierColors.card(isDark),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AtelierColors.border(isDark)),
              boxShadow: LiquidGlassMotion.limitedDevice
                  ? null
                  : AtelierColors.cardShadow(isDark),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AtelierColors.copperSoftFor(isDark),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(
                    Icons.emoji_events_rounded,
                    size: 34,
                    color: AtelierColors.copperFor(isDark),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Reyting hisob bilan ishlaydi',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AtelierColors.ink(isDark),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Umumiy reytingda qatnashish va ballaringizni saqlash uchun hisobga kiring. Mehmon rejimida esa barcha darslar, mashqlar, o‘yinlar va oflayn Ustoz AI bepul ochiq!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: AtelierColors.muted(isDark),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('leaderboard_guest_login_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AtelierColors.teal,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    onPressed: () => context.go('/login'),
                    icon: const Icon(Icons.person_outline_rounded, size: 20),
                    label: const Text(
                      'Hisobga kirish',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(AppThemeColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inShell = KidsNavShellScope.of(context);
    final bottomPad = inShell
        ? GlassBottomNav.resolvedBarHeight(context, inExtendBodyShell: true) +
            16.0
        : MediaQuery.paddingOf(context).bottom + 24.0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPad),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
            decoration: BoxDecoration(
              color: AtelierColors.card(isDark),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AtelierColors.border(isDark)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: _isOfflineError
                        ? AtelierColors.copperSoftFor(isDark)
                        : AtelierColors.tealSoftFor(isDark),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    _isOfflineError
                        ? Icons.wifi_off_rounded
                        : Icons.cloud_off_rounded,
                    size: 32,
                    color: _isOfflineError
                        ? AtelierColors.copperFor(isDark)
                        : AtelierColors.tealAccent(isDark),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _errorTitle ?? 'Internet aloqasi uzildi',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AtelierColors.ink(isDark),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage ??
                      'Reytingni yuklab bo‘lmadi. Internetga ulanib qayta urinib ko‘ring.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: AtelierColors.muted(isDark),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('leaderboard_retry_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AtelierColors.teal,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    onPressed: _isLoading ? null : () => _loadLeaderboard(),
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    label: const Text(
                      'Qayta urinish',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'package:uuid/uuid.dart';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/pricing/payment_policy.dart';
import 'package:flutter/widgets.dart';
import '../../core/auth/auth_service.dart';
import '../../core/supabase/account_signals.dart';
import '../../core/supabase/supabase_client_service.dart';
import '../../core/network/api_client.dart';
import '../../core/session/authenticated_session_manager.dart';
import '../../core/session/guest_progress_store.dart';
import '../../core/session/guest_session_manager.dart';
import '../../core/widgets/neutral_age_check_dialog.dart';
import '../../core/storage/storage_service.dart';
import '../../core/storage/offline_lessons.dart';
import '../models/student_model.dart';
import '../../features/profile/hudud_session_provider.dart';
import 'weekly_activity_provider.dart';

class StudentState {
  final StudentModel? student;
  final bool isLoading;
  final String? errorMessage;
  final bool isAgeDenied;
  final int lastCoinsAwarded;
  final String? upgradedToPlan;
  final int upgradeEventSeq;

  StudentState({
    this.student,
    this.isLoading = false,
    this.errorMessage,
    this.isAgeDenied = false,
    this.lastCoinsAwarded = 0,
    this.upgradedToPlan,
    this.upgradeEventSeq = 0,
  });

  bool get isGuest => student?.isGuest == true;
  bool get isAuthenticated => student != null && !student!.isGuest;
  bool get isPro => student?.isProOrMax == true;
  bool get isMax => student?.isMax == true;
  bool get isProOnly => student?.isPro == true;
  bool get hasPremiumLessonsAccess => student?.hasPremiumLessonsAccess == true;
  String get effectivePlan => student?.effectivePlan ?? 'FREE';

  StudentState copyWith({
    StudentModel? student,
    bool? isLoading,
    String? errorMessage,
    bool? isAgeDenied,
    int? lastCoinsAwarded,
    String? upgradedToPlan,
    int? upgradeEventSeq,
  }) {
    return StudentState(
      student: student ?? this.student,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isAgeDenied: isAgeDenied ?? this.isAgeDenied,
      lastCoinsAwarded: lastCoinsAwarded ?? this.lastCoinsAwarded,
      upgradedToPlan: upgradedToPlan ?? this.upgradedToPlan,
      upgradeEventSeq: upgradeEventSeq ?? this.upgradeEventSeq,
    );
  }
}

typedef PracticeSubmitTransport = Future<Map<String, dynamic>?> Function(
  String questionId,
  String answer,
  String attemptId,
  int? timeSpentMs,
  String difficulty,
);

class StudentNotifier extends StateNotifier<StudentState>
    with WidgetsBindingObserver {
  final Ref? _ref;
  final AuthService _authService = AuthService();
  Timer? _planPollTimer;
  final _lessonChanges = StreamController<void>.broadcast();
  final _catalogChanges = StreamController<void>.broadcast();
  Stream<void> get lessonChanges => _lessonChanges.stream;
  Stream<void> get catalogChanges => _catalogChanges.stream;
  late final _signals = AccountSignals(_handleChanges);
  bool get signalsConnected => _signals.connected;

  void bindAccountSignals(String? uid) {
    if (uid == null || !_canSync(uid, ApiClient().sessionRevision)) {
      _signals.clear();
      return;
    }
    _signals.bind(SupabaseClientService.clientOrNull?.realtime, uid);
  }

  void _handleChanges(Set<AccountChange> changes) {
    if (!mounted || !_canSync(state.student?.id ?? '', ApiClient().sessionRevision)) {
      return;
    }
    final progress = changes.contains(AccountChange.progress);
    final catalog = changes.contains(AccountChange.catalog);
    if (catalog) _catalogChanges.add(null);
    if (progress || catalog) _lessonChanges.add(null);
    if (progress || changes.contains(AccountChange.profile)) {
      unawaited(refreshProfile());
    }
  }
  late final WidgetsBinding _widgetsBinding;
  String? _lastPracticeErrorMessage;

  @visibleForTesting
  PracticeSubmitTransport? submitPracticeOverride;

  StudentNotifier([this._ref]) : super(StudentState()) {
    _widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
    _widgetsBinding.addObserver(this);
    ApiClient().sessionExpired.addListener(_onSessionExpired);
    _loadTestStudent();
    _startPlanPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(syncPending().then((_) async {
        if (mounted) await refreshProfile();
      }));
    }
    if (state != AppLifecycleState.resumed ||
        kIsWeb ||
        !Platform.isAndroid ||
        !PaymentPolicy.isGooglePlayDistribution() ||
        !PaymentPolicy.isPlayBillingEnabled() ||
        !this.state.isAuthenticated ||
        ApiClient().authToken == null) {
      return;
    }
    unawaited(_syncGooglePlayEntitlement());
  }

  Future<void> _syncGooglePlayEntitlement() async {
    try {
      await ApiClient().dio.post('/subscriptions/google-play/sync');
      await refreshProfile();
    } catch (_) {
      if (mounted) {
        state = state.copyWith(
          errorMessage: 'Google Play obuna holatini yangilab bo‘lmadi.',
        );
      }
    }
  }

  int _planRank(String plan) {
    switch (plan.toUpperCase()) {
      case 'MAX':
        return 2;
      case 'PRO':
        return 1;
      default:
        return 0;
    }
  }

  String? _detectUpgradedPlan(String? prevPlan, String nextPlan) {
    if (prevPlan == null || prevPlan.isEmpty) return null;
    if (_planRank(nextPlan) > _planRank(prevPlan)) {
      return nextPlan.toUpperCase();
    }
    return null;
  }

  void _startPlanPolling() {
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTestEnv) return;
    _planPollTimer?.cancel();
    _planPollTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      final token = ApiClient().authToken;
      if (mounted &&
          token != null &&
          token.isNotEmpty &&
          state.student != null &&
          !state.student!.isGuest) {
        bindAccountSignals(state.student!.id);
        // Keep the offline queue moving independently of notifications. A
        // slower reconciliation also covers time-based expiry and ranking.
        unawaited(syncPending().then((_) async {
          if (mounted && (!signalsConnected || timer.tick % 10 == 0)) {
            await refreshProfile();
          }
        }));
      }
    });
  }

  void _loadTestStudent() {
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTestEnv && state.student == null) {
      state = state.copyWith(
        student: StudentModel(
          id: 'test-student-id',
          email: 'test@mathcity.ai',
          displayName: 'O‘quvchi',
          username: 'student',
          age: 10,
          mode: 'KIDS',
          grade: 4,
          coinBalance: 100,
          totalXP: 10,
          level: 1,
          cityLevel: 1,
          studyMinutes: 5,
          currentStreak: 1,
          longestStreak: 1,
          completedLessonsCount: 1,
          achievementsCount: 1,
          friendsCount: 0,
          attemptedQuestionCount: 5,
          correctQuestionCount: 5,
          subscription: SubscriptionModel(
            status: 'FREE_TRIAL_ACTIVE',
            trialDaysRemaining: 30,
            isProActive: false,
            planName: 'MathCity Free Trial',
            priceMonthlyUzs: 52000,
          ),
        ),
      );
      return;
    }

  }

  Future<void> _persistToCache(StudentModel student) async {
    // STRICT RULE: Guest state must NEVER be written to local disk/cache.
    if (student.isGuest || GuestSessionManager.instance.isActive) {
      GuestSessionManager.instance.syncGuestStudent(student);
      return;
    }
    try {
      await AuthenticatedSessionManager.instance
          .persistStudentSnapshot(student);
    } catch (_) {}
  }

  void setStudentForTest(StudentModel s) {
    state = state.copyWith(student: s);
  }

  void _onSessionExpired() {
    _ref?.read(hududSessionProvider.notifier).revokeAndClose();
    stopHeartbeat();
    _answeredQuestionIds.clear();
    state = StudentState();
  }

  @override
  void dispose() {
    ApiClient().sessionExpired.removeListener(_onSessionExpired);
    _widgetsBinding.removeObserver(this);
    _heartbeatTimer?.cancel();
    _planPollTimer?.cancel();
    _signals.clear();
    unawaited(_lessonChanges.close());
    unawaited(_catalogChanges.close());
    super.dispose();
  }

  bool _canSync(String owner, int revision) =>
      mounted &&
      owner.isNotEmpty &&
      state.isAuthenticated &&
      state.student?.id == owner &&
      ApiClient().sessionRevision == revision &&
      !ApiClient.isGuestModeActive &&
      !GuestSessionManager.instance.isActive &&
      AccountAccess.signedIn &&
      !AccountAccess.profilePending;

  Future<bool> updateAvatar(String avatarUrl) async {
    final owner = state.student?.id;
    final revision = ApiClient().sessionRevision;
    if (owner == null || !_canSync(owner, revision)) return false;
    try {
      final res = await ApiClient().dio.patch(
        '/users/me/avatar',
        options: Options(extra: {'sessionRevision': revision}),
        data: {
          'avatarUrl': avatarUrl,
          if (avatarUrl.isNotEmpty) 'mediaConsent': 'profile-image-v1',
        },
      );
      if (!_canSync(owner, revision) || res.data['success'] != true) {
        return false;
      }
      final updated = state.student!.copyWith(avatarUrl: avatarUrl);
      state = state.copyWith(student: updated);
      unawaited(_persistToCache(updated));
      return true;
    } catch (_) {
      // Do not queue a private image for background upload or another user.
      return false;
    }
  }

  Future<bool> updateProfileDetails({
    required String displayName,
    required int grade,
    int? age,
  }) async {
    final owner = state.student?.id;
    final revision = ApiClient().sessionRevision;
    if (owner == null || !_canSync(owner, revision)) return false;
    final updated = state.student!.copyWith(
      displayName: displayName,
      grade: grade,
    );
    state = state.copyWith(student: updated);
    unawaited(_persistToCache(updated));
    try {
      final res = await ApiClient().dio.put(
        '/students/profile',
        options: Options(extra: {'sessionRevision': revision}),
        data: {'displayName': displayName, 'grade': grade},
      );
      return _canSync(owner, revision) && res.data['success'] == true;
    } on DioException catch (error) {
      if (!_canSync(owner, revision) ||
          error.type == DioExceptionType.cancel ||
          (error.response?.statusCode ?? 500) < 500) {
        return false;
      }
      return StorageService.addToSyncQueue({
        'action': 'UPDATE_PROFILE',
        'displayName': displayName,
        'grade': grade,
        'timestamp': DateTime.now().toIso8601String(),
      }, userId: owner);
    } catch (_) {
      return false;
    }
  }

  Future<bool> activatePro({
    String planType = 'MONTHLY',
    String provider = 'CLICK',
    String targetPlan = 'PRO',
  }) async {
    final result = await activatePlanWithResult(
      planType: planType,
      provider: provider,
      targetPlan: targetPlan,
    );
    return result['success'] == true;
  }

  Future<Map<String, dynamic>> activatePlanWithResult({
    String planType = 'MONTHLY',
    String provider = 'CLICK',
    String targetPlan = 'PRO',
  }) async {
    const error =
        'Obuna faqat provayder tasdiqlagan xariddan keyin faollashadi.';
    state = state.copyWith(isLoading: false, errorMessage: error);
    return {'success': false, 'error': error};
  }

  /// Only publish a server-validated session (or the device's own cached
  /// snapshot during a transient offline/503 outage when a stored token exists).
  /// A slow response must never replace a newer login, logout or guest session.
  Future<AuthResult> initializeSession({bool fromStoredSession = false}) async {
    const failed = AuthResult(success: false);
    if (GuestSessionManager.instance.isActive) return failed;
    if (!fromStoredSession && !AccountAccess.eligible) return failed;
    final revision = ApiClient().sessionRevision;
    final result = await AuthenticatedSessionManager.instance.restoreSession();
    if (!mounted || GuestSessionManager.instance.isActive ||
        revision != ApiClient().sessionRevision) {
      return failed;
    }
    if (result.success && result.student != null) {
      await AuthenticatedSessionManager.instance.startAccountServices(
        profileCompleted: result.student!.profileCompleted,
        directOAuth: fromStoredSession,
      );
      if (!mounted || !AccountAccess.signedIn || revision != ApiClient().sessionRevision) return failed;
      state = StudentState(student: result.student);
      unawaited(_persistToCache(result.student!));
      if (!AccountAccess.profilePending) unawaited(syncPending());
      return result;
    }
    // Keep signed-in users logged in when opening offline / during a server outage.
    // Explicit 401/403/404 already cleared tokens inside AuthService.restoreSession().
    if (result.isServerUnavailable) {
      final hasToken = await StorageService.hasAuthToken();
      final cached = hasToken
          ? await AuthenticatedSessionManager.instance.loadValidCachedStudent()
          : null;
      if (cached != null &&
          !cached.isGuest &&
          mounted &&
          !GuestSessionManager.instance.isActive &&
          revision == ApiClient().sessionRevision) {
        final token = await StorageService.getAuthToken();
        if (token != null && token.isNotEmpty) {
          ApiClient().setAuthToken(token);
          if (fromStoredSession) {
            AccountAccess.markDirectAuthenticated(
              profileCompleted: cached.profileCompleted,
            );
          } else {
            AccountAccess.authenticated(
              profileCompleted: cached.profileCompleted,
            );
          }
          state = StudentState(student: cached);
          return AuthResult(success: true, student: cached, token: token);
        }
      }
    }
    return result;
  }

  Timer? _heartbeatTimer;
  DateTime _lastInteractionTime = DateTime.now();

  void recordInteraction() {
    _lastInteractionTime = DateTime.now();
  }

  void startHeartbeat() {
    _heartbeatTimer?.cancel();
    if (!state.isAuthenticated || GuestSessionManager.instance.isActive) return;
    _heartbeatTimer =
        Timer.periodic(const Duration(seconds: 15), (timer) async {
      if (DateTime.now().difference(_lastInteractionTime).inSeconds > 60) {
        return;
      }

      final token =
          ApiClient().authToken ?? await StorageService.getAuthToken();
      if (token == null ||
          token.isEmpty ||
          state.student == null ||
          state.student!.isGuest) {
        stopHeartbeat();
        return;
      }

      try {
        final res = await ApiClient()
            .dio
            .post('/activity/heartbeat', data: {'seconds': 15});
        if (res.data['success'] == true && res.data['data'] != null) {
          final todayMin = res.data['data']['todayMinutes'];
          if (mounted && todayMin != null && state.student != null) {
            state = state.copyWith(
              student: state.student!.copyWith(studyMinutes: todayMin),
            );
          }
        }
      } catch (e) {
        if (e is DioException && e.response?.statusCode == 401) {
          stopHeartbeat();
        } else {
          debugPrint('ℹ️ [StudentNotifier] Heartbeat xatoligi: $e');
        }
      }
    });
  }

  void stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  int _profileRequest = 0;

  /// Reload student profile from backend and update subscription/coins/xp/streak
  Future<void> refreshProfile() async {
    final owner = state.student?.id;
    final revision = ApiClient().sessionRevision;
    if (owner == null || !_canSync(owner, revision) ||
        state.student?.profileCompleted == false) {
      return;
    }
    final request = ++_profileRequest;
    try {
      final res = await ApiClient().dio.get('/profile/summary',
          options: Options(extra: {'sessionRevision': revision}));
      if (request != _profileRequest || !_canSync(owner, revision)) return;
      if (res.data['success'] == true && res.data['data'] != null) {
        final d = res.data['data'];
        if (mounted && state.student != null) {
          final prevPlan = state.student!.effectivePlan;
          final rawPlan = (d['plan'] ?? '').toString().toUpperCase();
          final isMax = rawPlan == 'MAX' || d['isMax'] == true;
          final isPro = rawPlan == 'PRO' || d['isPro'] == true || isMax;
          final effectivePlan = isMax ? 'MAX' : (isPro ? 'PRO' : 'FREE');
          final planExpiresAt = d['planExpiresAt']?.toString();
          final subJson = d['subscription'] is Map
              ? <String, dynamic>{
                  ...Map<String, dynamic>.from(d['subscription'] as Map),
                  if (d['rewardPreview'] != null)
                    'rewardPreview': d['rewardPreview'],
                }
              : <String, dynamic>{
                  'status': isPro || isMax ? 'PRO_ACTIVE' : 'FREE_TRIAL_ACTIVE',
                  'isProActive': isPro || isMax,
                  'isMaxActive': isMax,
                  'plan': effectivePlan,
                  'planName': isMax
                      ? 'MathCity Max'
                      : (isPro ? 'MathCity Pro' : 'MathCity Free'),
                  'proExpiresAt': (isPro || isMax) ? planExpiresAt : null,
                  'coinMultiplier': (d['coinMultiplier'] as num?)?.toInt() ??
                      (isMax ? 5 : (isPro ? 2 : 1)),
                  'xpMultiplier': (d['xpMultiplier'] as num?)?.toInt() ??
                      (isMax ? 5 : (isPro ? 2 : 1)),
                  if (d['rewardPreview'] != null)
                    'rewardPreview': d['rewardPreview'],
                };
          final updatedSub = SubscriptionModel.fromJson(subJson);
          final upgraded = _detectUpgradedPlan(prevPlan, effectivePlan);
          state = state.copyWith(
            upgradedToPlan: upgraded ?? state.upgradedToPlan,
            upgradeEventSeq: upgraded != null
                ? state.upgradeEventSeq + 1
                : state.upgradeEventSeq,
            student: state.student!.copyWith(
              coinBalance:
                  d['coinBalance'] ?? d['coins'] ?? state.student!.coinBalance,
              totalXP: d['totalXP'] ?? d['xp'] ?? state.student!.totalXP,
              level: d['level'] ?? state.student!.level,
              studyMinutes:
                  d['studyMinutesToday'] ?? state.student!.studyMinutes,
              currentStreak: d['currentStreak'] ?? state.student!.currentStreak,
              longestStreak: d['longestStreak'] ?? state.student!.longestStreak,
              completedLessonsCount: d['completedLessonsCount'] ??
                  state.student!.completedLessonsCount,
              completedTopicsCount: d['completedTopicsCount'] ??
                  state.student!.completedTopicsCount,
              friendsCount: d['friendsCount'] ?? state.student!.friendsCount,
              achievementsCount: d['unlockedAchievementsCount'] ??
                  state.student!.achievementsCount,
              rank: d['rank'] ?? state.student!.rank,
              avatarUrl: d['avatarUrl'] ?? state.student!.avatarUrl,
              displayName: d['displayName'] ?? state.student!.displayName,
              username: d['username'] ?? state.student!.username,
              plan: effectivePlan,
              planExpiresAt: (isPro || isMax)
                  ? (planExpiresAt ?? state.student!.planExpiresAt)
                  : null,
              clearPlanExpiresAt: !isPro && !isMax,
              subscription: updatedSub,
            ),
          );
          unawaited(_persistToCache(state.student!));
          return;
        }
      }
    } catch (_) {}

    try {
      if (request != _profileRequest || !_canSync(owner, revision)) return;
      final res = await ApiClient().dio.get('/students/profile',
          options: Options(extra: {'sessionRevision': revision}));
      if (request != _profileRequest || !_canSync(owner, revision)) return;
      if (res.data['success'] == true) {
        final prevPlan = state.student?.effectivePlan;
        final userData = res.data['data'];
        final student = StudentModel.fromJson(userData);
        if (student.id != owner) return;
        final upgraded = _detectUpgradedPlan(prevPlan, student.effectivePlan);
        state = state.copyWith(
          student: student,
          upgradedToPlan: upgraded ?? state.upgradedToPlan,
          upgradeEventSeq: upgraded != null
              ? state.upgradeEventSeq + 1
              : state.upgradeEventSeq,
        );
        unawaited(_persistToCache(student));
      }
    } catch (_) {}
  }

  void markLessonCompleted(
      {required String lessonId,
      required int rewardCoins,
      required int rewardXP}) {
    if (state.student == null) return;
    final isGuest = state.student!.isGuest;
    final isNew = !state.student!.completedLessons.contains(lessonId);
    final updatedList = List<String>.from(state.student!.completedLessons);
    if (isNew) {
      updatedList.add(lessonId);
      if (isGuest) {
        GuestSessionManager.instance.recordLessonCompleted(lessonId);
      } else {
        final ref = _ref;
        if (ref != null) {
          try {
            ref.read(weeklyActivityProvider.notifier).optimisticRecordLesson();
          } catch (_) {}
        }
      }
    }
    final newCoins = state.student!.coinBalance + (isNew ? rewardCoins : 0);
    final newXP = state.student!.totalXP + (isNew ? rewardXP : 0);
    final updated = state.student!.copyWith(
      completedLessons: updatedList,
      completedLessonsCount: updatedList.length,
      coinBalance: newCoins,
      totalXP: newXP,
    );
    state = state.copyWith(student: updated);
    if (!isGuest) {
      unawaited(_persistToCache(updated));
    } else {
      GuestSessionManager.instance.syncGuestStudent(updated);
    }
  }

  Future<Map<String, dynamic>?> fetchWeeklyActivity() async {
    if (!state.isAuthenticated || GuestSessionManager.instance.isActive) {
      return null;
    }
    try {
      final res = await ApiClient().dio.get(
            '/activity/week',
            options: Options(
              validateStatus: (status) => true,
              sendTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 6),
            ),
          );
      if (res.statusCode == 200 &&
          res.data != null &&
          res.data['success'] == true) {
        return res.data['data'];
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> fetchStudyHistory() async {
    try {
      final res = await ApiClient().dio.get('/profile/study-history');
      if (res.data['success'] == true) {
        return res.data['data'];
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> fetchDailyMissions() async {
    try {
      final res = await ApiClient().dio.get(
            '/daily-tasks/today',
            options: Options(
              validateStatus: (status) => true,
            ),
          );
      if (res.statusCode == 200 &&
          res.data != null &&
          res.data['success'] == true) {
        return res.data['data'];
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>> claimDailyMission(String idOrKey) async {
    try {
      final res = await ApiClient().dio.post('/daily-tasks/$idOrKey/claim');
      if (res.data['success'] == true) {
        final d = res.data['data'] as Map? ?? const {};
        final alreadyClaimed = d['alreadyClaimed'] == true;
        final coins = alreadyClaimed
            ? 0
            : ((d['coinsAwarded'] ?? d['rewardCoins'] ?? 0) as num).toInt();
        final xp = alreadyClaimed
            ? 0
            : ((d['xpAwarded'] ?? d['rewardXP'] ?? 0) as num).toInt();
        final newCoinBalance = (d['newCoinBalance'] as num?)?.toInt();
        final newTotalXp = (d['newTotalXP'] as num?)?.toInt();
        final newLevel = (d['newLevel'] as num?)?.toInt();
        if (state.student != null && !alreadyClaimed) {
          final updatedCoins =
              newCoinBalance ?? (state.student!.coinBalance + coins);
          final updatedXp = newTotalXp ?? (state.student!.totalXP + xp);
          final updatedLevel = newLevel ?? ((updatedXp ~/ 100) + 1);
          final updated = state.student!.copyWith(
            coinBalance: updatedCoins,
            totalXP: updatedXp,
            level: updatedLevel,
          );
          state = state.copyWith(
            student: updated,
            lastCoinsAwarded: coins,
          );
          unawaited(_persistToCache(updated));
        }
        return {
          'success': true,
          'alreadyClaimed': alreadyClaimed,
          'rewardCoins': coins,
          'rewardXP': xp,
          'data': d,
        };
      }
      return {
        'success': false,
        'error': res.data['error'] ?? 'Mukofotni olib bo‘lmadi.'
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Mukofotni olishda xatolik yuz berdi.'
      };
    }
  }

  Future<Map<String, dynamic>> fetchAchievements() async {
    try {
      final res = await ApiClient().dio.get('/achievements');
      if (res.data['success'] == true) {
        final rawData = res.data['data'];
        final achievementsList = rawData is List
            ? rawData
            : (rawData is Map ? rawData['achievements'] : null);
        final isProFlag = res.data['isPro'] == true ||
            (rawData is Map && rawData['isPro'] == true);
        final unlockedCount = res.data['unlockedCount'] ??
            (rawData is Map ? rawData['unlockedCount'] : null);
        return {
          'success': true,
          'isPro': isProFlag,
          'data': achievementsList ?? const [],
          'unlockedCount': unlockedCount,
        };
      }
      return {
        'success': false,
        'isPro': false,
        'error': res.data['error'] ??
            'Yutuqlarni yuklab bo‘lmadi, qayta urinib ko‘ring.'
      };
    } on DioException catch (dioErr) {
      final statusCode = dioErr.response?.statusCode;
      if (statusCode == 403) {
        final data = dioErr.response?.data;
        if (data is Map && data['isProRequired'] == true) {
          return {'success': false, 'isPro': false, 'isProRequired': true};
        }
        return {
          'success': false,
          'isPro': false,
          'error': 'Ruxsat berilmadi (403). Profilingizni tekshiring.'
        };
      }
      if (statusCode == 401) {
        return {
          'success': false,
          'isPro': false,
          'error': 'Avtorizatsiyadan o‘tilmagan. Iltimos, hisobingizga kiring.'
        };
      }
      return {
        'success': false,
        'isPro': false,
        'error': 'Yutuqlarni yuklab bo‘lmadi, qayta urinib ko‘ring.'
      };
    } catch (_) {
      return {
        'success': false,
        'isPro': false,
        'error': 'Yutuqlarni yuklab bo‘lmadi, qayta urinib ko‘ring.'
      };
    }
  }

  Future<Map<String, dynamic>> claimAchievement(String key) async {
    try {
      final res = await ApiClient().dio.post('/achievements/$key/claim');
      if (res.data['success'] == true) {
        final d = res.data['data'];
        final coins = d['coinsAwarded'] ?? d['rewardCoins'] ?? 0;
        final xp = d['xpAwarded'] ?? d['rewardXP'] ?? 0;
        final newCoins = d['newCoinBalance'];
        final newXP = d['newTotalXP'];
        if (state.student != null) {
          state = state.copyWith(
            student: state.student!.copyWith(
              coinBalance: newCoins ?? (state.student!.coinBalance + coins),
              totalXP: newXP ?? (state.student!.totalXP + xp),
            ),
            lastCoinsAwarded: coins,
          );
        }
        return {'success': true, 'data': d};
      }
      return {
        'success': false,
        'error': res.data['error'] ?? 'Mukofotni olib bo‘lmadi.'
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Mukofotni olishda xatolik yuz berdi.'
      };
    }
  }

  Future<Map<String, dynamic>?> fetchLearningStats() async {
    try {
      final res = await ApiClient().dio.get('/stats');
      if (res.data['success'] == true) {
        return res.data['data'];
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> fetchSettings() async {
    try {
      final res = await ApiClient().dio.get('/settings');
      if (res.data['success'] == true) {
        return res.data['data'];
      }
    } catch (_) {}
    return null;
  }

  Future<bool> updateSettings(Map<String, dynamic> patch) async {
    try {
      final res = await ApiClient().dio.patch('/settings', data: patch);
      return res.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> exportUserData() async {
    try {
      final res = await ApiClient().dio.get('/me/export');
      if (res.data['success'] == true) {
        return res.data['data'];
      }
    } catch (_) {}
    return null;
  }

  Future<bool> deleteAccountConfirm({String? username}) async {
    if (!state.isAuthenticated) return false;
    final owner = state.student!.id;
    final revision = ApiClient().sessionRevision;
    try {
      final res = await ApiClient().dio.delete(
        '/me',
        data: {'username': username},
        options: Options(extra: {'sessionRevision': revision}),
      );
      if (res.data['success'] == true) {
        if (mounted && state.student?.id == owner &&
            revision == ApiClient().sessionRevision) {
          await logout();
        } else {
          await StorageService.clearStudentProgress(owner);
        }
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<Map<String, dynamic>?> finishGameResult(
      String gameKey, int score, int durationSeconds) async {
    try {
      final res = await ApiClient().dio.post('/games/$gameKey/finish', data: {
        'score': score,
        'durationSeconds': durationSeconds,
      });
      if (res.data['success'] == true) {
        final d = res.data['data'];
        final newCoinBalance = d['newCoinBalance'];
        final newTotalXP = d['newTotalXP'];
        final coinsEarned = d['coinsEarned'] ?? 0;
        if (state.student != null && newCoinBalance != null) {
          state = state.copyWith(
            student: state.student!.copyWith(
              coinBalance: newCoinBalance,
              totalXP: newTotalXP ?? state.student!.totalXP,
            ),
            lastCoinsAwarded: coinsEarned,
          );
          unawaited(_persistToCache(state.student!));
        }
        return d;
      }
    } catch (_) {}
    return null;
  }

  void updateCoins(int delta) {
    if (state.student != null) {
      final newCoins = (state.student!.coinBalance + delta).clamp(0, 999999);
      final updated = state.student!.copyWith(coinBalance: newCoins);
      state = state.copyWith(student: updated);
      unawaited(_persistToCache(updated));
    }
  }

  void updateXP(int delta) {
    if (state.student != null) {
      final newXP = state.student!.totalXP + delta;
      final newLevel = (newXP ~/ 200) + 1;
      final updated = state.student!.copyWith(totalXP: newXP, level: newLevel);
      state = state.copyWith(student: updated);
      unawaited(_persistToCache(updated));
    }
  }

  /// Applies server-verified Daily Reward XP & streak update to student state.
  void applyDailyRewardXp({
    required int awardedXp,
    int? newTotalXP,
    int? newLevel,
    int? currentStreak,
    int? longestStreak,
  }) {
    final s = state.student;
    if (s == null) return;
    final updatedXp = newTotalXP ?? (s.totalXP + awardedXp);
    final updatedLevel = newLevel ?? ((updatedXp ~/ 100) + 1);
    final updated = s.copyWith(
      totalXP: updatedXp,
      level: updatedLevel,
      currentStreak: currentStreak ?? s.currentStreak,
      longestStreak: longestStreak ?? s.longestStreak,
    );
    state = state.copyWith(student: updated);
    unawaited(_persistToCache(updated));
  }

  void setMode(String mode) {
    if (state.student != null) {
      state = state.copyWith(
        student: state.student!.copyWith(mode: mode),
      );
    }
  }

  final Set<String> _answeredQuestionIds = <String>{};
  Set<String> get answeredQuestionIds => _answeredQuestionIds;

  // --- Real-time Question Submission with EXACTLY 1 COIN RULE ---
  double _difficultyCoeff(String difficulty) {
    switch (difficulty.toUpperCase()) {
      case 'HARD':
        return 2.0;
      case 'MEDIUM':
        return 1.5;
      default:
        return 1.0;
    }
  }

  Future<Map<String, dynamic>> submitAnswer(
    String questionId,
    String answer, {
    int? timeSpentMs,
    bool isCorrectLocally = true,
    String? correctAnswer,
    String? explanation,
    String difficulty = 'EASY',
    String? attemptId,
    bool exactOneCoin = false,
  }) async {
    final resolvedAttemptId = attemptId ?? const Uuid().v4();

    final s = state.student;
    final String planTier = s?.effectivePlan ?? 'FREE';
    final int coinMult = s?.coinMultiplier ?? 1;
    final int baseCoins =
        exactOneCoin ? 1 : (s?.baseCoinsPerCorrect ?? coinMult);
    final int baseXp =
        s?.baseXpPerCorrect ?? (10 * (s?.xpMultiplier ?? coinMult));
    final double diffCoeff = exactOneCoin ? 1.0 : _difficultyCoeff(difficulty);

    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    final useServerPath = !state.isGuest &&
        (!isTestEnv || submitPracticeOverride != null);

    if (useServerPath) {
      final revision = ApiClient().sessionRevision;
      _lastPracticeErrorMessage = null;
      final serverData = submitPracticeOverride != null
          ? await submitPracticeOverride!(
              questionId,
              answer,
              resolvedAttemptId,
              timeSpentMs,
              difficulty,
            )
          : await _syncAnswerToServer(
              questionId: questionId,
              answer: answer,
              correctAnswer: correctAnswer,
              isCorrectLocally: isCorrectLocally,
              attemptId: resolvedAttemptId,
              timeSpentMs: timeSpentMs,
              difficulty: difficulty,
              exactOneCoin: exactOneCoin,
            );

      if (!mounted ||
          state.student?.id != s?.id ||
          revision != ApiClient().sessionRevision) {
        return {
          'isCorrect': isCorrectLocally,
          'coinsAwarded': 0,
          'xpAwarded': 0,
          'syncFailed': true,
          'attemptId': resolvedAttemptId,
        };
      }
      if (serverData == null) {
        return {
          'isCorrect': isCorrectLocally,
          'coinsAwarded': 0,
          'xpAwarded': 0,
          'planTier': planTier,
          'coinMultiplier': coinMult,
          'difficultyCoeff': diffCoeff,
          'newCoinBalance': state.student?.coinBalance ?? 0,
          'newTotalXP': state.student?.totalXP ?? 0,
          'newLevel': state.student?.level ?? 1,
          'correctAnswer': correctAnswer ?? answer,
          'explanation': explanation ?? '',
          'syncFailed': true,
          'offline': true,
          'attemptId': resolvedAttemptId,
          'errorMessage': _lastPracticeErrorMessage ??
              'Internet ulanmagan yoki server javob bermadi. Coinlar berilmadi.',
        };
      }

      final resolvedCorrect = serverData['isCorrect'] == true;
      final coinsAwarded = resolvedCorrect
          ? ((serverData['coinsAwarded'] as num?)?.toInt() ?? 0)
          : 0;
      final xpAwarded = resolvedCorrect
          ? ((serverData['xpAwarded'] as num?)?.toInt() ?? 0)
          : 0;
      final resolvedPlanTier =
          (serverData['planTier'] ?? planTier).toString().toUpperCase();
      final resolvedCoinMult =
          (serverData['coinMultiplier'] as num?)?.toInt() ?? coinMult;
      final resolvedDiffCoeff =
          (serverData['difficultyCoeff'] as num?)?.toDouble() ?? diffCoeff;
      final resolvedExplanation =
          serverData['explanation']?.toString() ?? explanation;
      final resolvedCorrectAnswer =
          serverData['correctAnswer']?.toString() ?? correctAnswer;

      if (mounted && state.student != null) {
        final prevCoins = state.student!.coinBalance;
        final prevXp = state.student!.totalXP;
        final newCoins = (serverData['newCoinBalance'] as num?)?.toInt() ??
            (serverData['coinBalance'] as num?)?.toInt() ??
            (prevCoins + coinsAwarded);
        final newXP = (serverData['newTotalXP'] as num?)?.toInt() ??
            (serverData['totalXP'] as num?)?.toInt() ??
            (prevXp + xpAwarded);
        final newLevel =
            (serverData['newLevel'] as num?)?.toInt() ?? ((newXP ~/ 200) + 1);
        final newAttempted = state.student!.attemptedQuestionCount + 1;
        final newCorrect =
            state.student!.correctQuestionCount + (resolvedCorrect ? 1 : 0);

        state = state.copyWith(
          lastCoinsAwarded: coinsAwarded,
          student: state.student!.copyWith(
            coinBalance: newCoins,
            totalXP: newXP,
            level: newLevel,
            attemptedQuestionCount: newAttempted,
            correctQuestionCount: newCorrect,
          ),
        );
        unawaited(_persistToCache(state.student!));

        final ref = _ref;
        if (resolvedCorrect && ref != null) {
          try {
            ref.read(weeklyActivityProvider.notifier).optimisticRecordAnswer();
          } catch (_) {}
        }
      }

      return {
        'isCorrect': resolvedCorrect,
        'coinsAwarded': coinsAwarded,
        'xpAwarded': xpAwarded,
        'planTier': resolvedPlanTier,
        'coinMultiplier': resolvedCoinMult,
        'difficultyCoeff': resolvedDiffCoeff,
        'newCoinBalance': (serverData['newCoinBalance'] as num?)?.toInt() ??
            (serverData['coinBalance'] as num?)?.toInt() ??
            (state.student?.coinBalance ?? 0),
        'newTotalXP': (serverData['newTotalXP'] as num?)?.toInt() ??
            (serverData['totalXP'] as num?)?.toInt() ??
            (state.student?.totalXP ?? 0),
        'newLevel': (serverData['newLevel'] as num?)?.toInt() ??
            (state.student?.level ?? 1),
        'correctAnswer': resolvedCorrectAnswer ?? answer,
        'explanation': resolvedExplanation ??
            (resolvedCorrect ? 'To‘g‘ri javob!' : 'Noto‘g‘ri javob.'),
        'alreadyRewarded': serverData['alreadyRewarded'] == true,
        'syncFailed': false,
        'offline': false,
        'attemptId': resolvedAttemptId,
      };
    }

    // Guest practice is local and never contributes to an account balance.
    final bool alreadyAnswered = _answeredQuestionIds.contains(questionId);
    if (isCorrectLocally && !alreadyAnswered) {
      _answeredQuestionIds.add(questionId);
    }
    final int coinsAwarded = (isCorrectLocally && !alreadyAnswered)
        ? (baseCoins * diffCoeff).round()
        : 0;
    final int xpAwarded = (isCorrectLocally && !alreadyAnswered)
        ? (baseXp * diffCoeff).round()
        : 0;

    if (mounted && state.student != null) {
      final newCoins = state.student!.coinBalance + coinsAwarded;
      final newXP = state.student!.totalXP + xpAwarded;
      final newLevel = (newXP ~/ 200) + 1;
      state = state.copyWith(
        lastCoinsAwarded: coinsAwarded,
        student: state.student!.copyWith(
          coinBalance: newCoins,
          totalXP: newXP,
          level: newLevel,
          attemptedQuestionCount: state.student!.attemptedQuestionCount + 1,
          correctQuestionCount:
              state.student!.correctQuestionCount + (isCorrectLocally ? 1 : 0),
        ),
      );
    }

    return {
      'isCorrect': isCorrectLocally,
      'coinsAwarded': coinsAwarded,
      'xpAwarded': xpAwarded,
      'planTier': planTier,
      'coinMultiplier': coinMult,
      'difficultyCoeff': diffCoeff,
      'newCoinBalance': state.student?.coinBalance ?? 0,
      'newTotalXP': state.student?.totalXP ?? 0,
      'newLevel': state.student?.level ?? 1,
      'correctAnswer': correctAnswer ?? answer,
      'explanation': explanation ??
          (isCorrectLocally ? 'To‘g‘ri javob!' : 'Noto‘g‘ri javob.'),
      'syncFailed': false,
      'offline': false,
      'attemptId': resolvedAttemptId,
    };
  }

  Future<Map<String, dynamic>?> _syncAnswerToServer({
    required String questionId,
    required String answer,
    String? correctAnswer,
    bool isCorrectLocally = true,
    required String attemptId,
    int? timeSpentMs,
    String difficulty = 'EASY',
    bool exactOneCoin = false,
  }) async {
    final owner = state.student?.id;
    final revision = ApiClient().sessionRevision;
    if (owner == null || !_canSync(owner, revision)) return null;
    try {
      final res = await ApiClient().dio.post(
            '/practice/submit',
            data: {
              'questionId': questionId,
              'selectedOption': answer,
              'answer': answer,
              if (correctAnswer != null) 'correctAnswer': correctAnswer,
              'isCorrect': correctAnswer != null
                  ? answer.trim().toLowerCase() ==
                      correctAnswer.trim().toLowerCase()
                  : isCorrectLocally,
              'exactOneCoin': exactOneCoin,
              'difficulty': difficulty,
              'attemptId': attemptId,
              'idempotencyKey': attemptId,
              if (timeSpentMs != null) 'timeSpentMs': timeSpentMs,
            },
            options: Options(
              extra: {'sessionRevision': revision},
              sendTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 6),
            ),
          );

      if (!_canSync(owner, revision)) return null;

      if (res.data['success'] == true && res.data['data'] != null) {
        return Map<String, dynamic>.from(res.data['data'] as Map);
      }
      _lastPracticeErrorMessage =
          res.data['message']?.toString() ?? 'Server javobi noto‘g‘ri qaytdi.';
    } on DioException catch (e) {
      if (!_canSync(owner, revision) || e.type == DioExceptionType.cancel) {
        return null;
      }
      final status = e.response?.statusCode ?? 0;
      if (status == 429) {
        _lastPracticeErrorMessage = e.response?.data?['message']?.toString() ??
            'Juda tez javob berildi. Bir oz kuting.';
        return null;
      }
      if (status >= 400 && status < 500) {
        _lastPracticeErrorMessage = e.response?.data?['message']?.toString() ??
            'Javobni tekshirib bo‘lmadi.';
        return null;
      }
      final saved = await StorageService.addToSyncQueue({
        'questionId': questionId,
        'answer': answer,
        'difficulty': difficulty,
        'attemptId': attemptId,
        'timeSpentMs': timeSpentMs,
        'timestamp': DateTime.now().toIso8601String(),
      }, userId: owner, queue: OfflineQueue.practice);
      if (saved && _canSync(owner, revision)) {
        _lastPracticeErrorMessage =
            'Internet aloqasi uzilgan. Javob saqlandi, coinlar internet ulanganda hisoblanadi.';
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  bool _syncing = false;
  Future<void> syncPending() async {
    final owner = state.student?.id;
    final revision = ApiClient().sessionRevision;
    if (_syncing || owner == null || !_canSync(owner, revision)) return;
    _syncing = true;
    try {
      final count = await OfflineLessons.sync(
        owner: owner,
        active: () => _canSync(owner, revision),
        post: (path, body) async {
          final res = await ApiClient().dio.post(path, data: body,
              options: Options(extra: {'sessionRevision': revision}));
          if (res.data?['success'] != true) return {};
          return Map<String, dynamic>.from(res.data['data'] as Map);
        },
      );
      if (!_canSync(owner, revision)) return;
      if (count > 0) await refreshProfile();
      if (_canSync(owner, revision)) await syncOfflineAnswers();
      if (_canSync(owner, revision)) await syncOfflineQueue();
    } finally {
      _syncing = false;
    }
  }

  Future<void> syncOfflineAnswers() => _syncOffline(OfflineQueue.practice);

  Future<void> syncOfflineQueue() => _syncOffline(OfflineQueue.profile);

  Future<void> _syncOffline(OfflineQueue queue) async {
    final owner = state.student?.id;
    final revision = ApiClient().sessionRevision;
    if (owner == null || !_canSync(owner, revision)) return;
    final items = await StorageService.getSyncQueue(userId: owner, queue: queue);
    var priorFailure = false;
    for (final item in items) {
      if (!_canSync(owner, revision)) return;
      final options = Options(extra: {'sessionRevision': revision});
      try {
        final Response<dynamic> res;
        if (queue == OfflineQueue.profile) {
          // Never replay old photos or unrecognized mutations.
          if (item['action'] != 'UPDATE_PROFILE') continue;
          res = await ApiClient().dio.put(
            '/students/profile',
            options: options,
            data: {'displayName': item['displayName'], 'grade': item['grade']},
          );
        } else if (item['action'] == 'PERFECT_BONUS') {
          if (priorFailure) continue;
          res = await ApiClient().dio.post('/practice/bonus',
              options: options,
              data: {'idempotencyKey': item['attemptId']});
        } else {
          res = await ApiClient().dio.post(
            '/practice/submit',
            options: options,
            data: {
              'questionId': item['questionId'],
              'selectedOption': item['answer'],
              'answer': item['answer'],
              'difficulty': item['difficulty'] ?? 'EASY',
              'attemptId': item['attemptId'],
              'idempotencyKey': item['attemptId'],
              if (item['timeSpentMs'] != null) 'timeSpentMs': item['timeSpentMs'],
            },
          );
        }
        if (!_canSync(owner, revision)) return;
        if (res.data['success'] != true) {
          priorFailure = true;
          continue;
        }
        await StorageService.removeSyncedItem(item, userId: owner, queue: queue);
        if (!_canSync(owner, revision)) return;
        if (queue == OfflineQueue.practice && res.data['data'] != null) {
          final data = res.data['data'];
          final coins = (data['newCoinBalance'] as num?)?.toInt();
          if (coins != null) {
            final updated = state.student!.copyWith(
              coinBalance: coins,
              totalXP: (data['newTotalXP'] as num?)?.toInt(),
              level: (data['newLevel'] as num?)?.toInt(),
            );
            state = state.copyWith(student: updated);
            unawaited(_persistToCache(updated));
          }
        }
      } catch (_) {
        priorFailure = true;
        // Keep unacknowledged entries in their original owner's queue.
      }
    }
  }

  /// Awards the exact +5 bonus coins when a student solves all 20 exercises
  /// correctly in a session (`20 + 5 = 25 coins total`).
  Future<int> awardPerfectExerciseBonus({
    int bonusCoins = 5,
    String? sessionId,
  }) async {
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    final idem = 'bonus_${sessionId ?? const Uuid().v4()}';

    if (isTestEnv && submitPracticeOverride == null) {
      updateCoins(bonusCoins);
      return bonusCoins;
    }

    final owner = state.student?.id;
    final revision = ApiClient().sessionRevision;
    if (owner == null || !_canSync(owner, revision)) return 0;
    final receipt = <String, dynamic>{
      'action': 'PERFECT_BONUS',
      'attemptId': idem,
    };
    final pending = await StorageService.getSyncQueue(
        userId: owner, queue: OfflineQueue.practice);
    if (!_canSync(owner, revision)) return 0;
    if (!pending.any((item) => item['attemptId'] == idem)) {
      if (!await StorageService.addToSyncQueue(receipt,
          userId: owner, queue: OfflineQueue.practice)) {
        return 0;
      }
    }
    if (pending.isNotEmpty || !_canSync(owner, revision)) return 0;
    try {
      final res = await ApiClient().dio.post('/practice/bonus',
          data: {'idempotencyKey': idem},
          options: Options(
            extra: {'sessionRevision': revision},
            sendTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 6),
          ));
      if (!_canSync(owner, revision)) return 0;
      if (res.data['success'] == true && res.data['data'] != null) {
        await StorageService.removeSyncedItem({...receipt, 'userId': owner},
            userId: owner, queue: OfflineQueue.practice);
        if (!_canSync(owner, revision)) return 0;
        final data = Map<String, dynamic>.from(res.data['data'] as Map);
        final awarded = (data['coinsAwarded'] as num?)?.toInt() ?? 0;
        final newBalance = (data['coinBalance'] as num?)?.toInt() ??
            (data['newCoinBalance'] as num?)?.toInt();
        if (state.student != null) {
          final updatedBalance =
              newBalance ?? (state.student!.coinBalance + awarded);
          state = state.copyWith(
            lastCoinsAwarded: awarded,
            student: state.student!.copyWith(coinBalance: updatedBalance),
          );
          unawaited(_persistToCache(state.student!));
        }
        return awarded;
      }
    } catch (_) {
      // Replay the same operation after reconnect.
    }
    return 0;
  }

  Future<Map<String, dynamic>> submitQuestion(String questionId, String answer,
          {int? timeSpentMs}) =>
      submitAnswer(questionId, answer, timeSpentMs: timeSpentMs);

  // --- Purchase Building for 100 Coins ---
  Future<bool> purchaseBuilding(
      String buildingKey, int gridX, int gridY) async {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      if (state.student != null && state.student!.coinBalance >= 100) {
        state = state.copyWith(
          student: state.student!.copyWith(
            coinBalance: state.student!.coinBalance - 100,
          ),
        );
        return true;
      }
      return false;
    }

    try {
      final res = await ApiClient().dio.post('/city/purchase', data: {
        'buildingKey': buildingKey,
        'gridX': gridX,
        'gridY': gridY,
      });

      if (res.data['success'] == true) {
        final data = res.data['data'];
        final newBalance = data['newCoinBalance'] ?? 0;
        final newCityLevel =
            data['newCityLevel'] ?? (state.student?.cityLevel ?? 1);

        if (state.student != null) {
          final updated = state.student!.copyWith(
            coinBalance: newBalance,
            cityLevel: newCityLevel,
          );
          state = state.copyWith(student: updated);
          unawaited(_persistToCache(updated));
        }
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ purchaseBuilding API xatoligi: $e');
    }

    // Local fallback: deduct 100 coins
    if (state.student != null && state.student!.coinBalance >= 100) {
      final updated = state.student!.copyWith(
        coinBalance: state.student!.coinBalance - 100,
      );
      state = state.copyWith(student: updated);
      unawaited(_persistToCache(updated));
      return true;
    }
    return false;
  }

  void updateStudentLocally(StudentModel updatedStudent) {
    state = state.copyWith(student: updatedStudent);
    unawaited(_persistToCache(updatedStudent));
  }

  void updateCoinBalance(int newBalance) {
    if (state.student != null) {
      final updated = state.student!.copyWith(coinBalance: newBalance);
      state = state.copyWith(student: updated);
      unawaited(_persistToCache(updated));
    }
  }

  // --- Subscription restore ---
  Future<bool> restoreSubscription() async {
    state = state.copyWith(isLoading: true);
    try {
      final res = await ApiClient().dio.post('/subscriptions/restore');
      if (res.data['success'] == true) {
        state = state.copyWith(isLoading: false);
        await refreshProfile();
        return res.data['data']?['subscription']?['isProActive'] == true;
      }
    } catch (e) {
      debugPrint('⚠️ restoreSubscription API xatoligi: $e');
    }
    state = state.copyWith(isLoading: false);
    return false;
  }

  Future<bool> restorePurchases() => restoreSubscription();

  Future<bool> _activateSignIn(
    AuthResult result, {
    bool directOAuth = false,
  }) async {
    final api = ApiClient();
    final revision = api.sessionRevision;
    if (!mounted ||
        ApiClient.isGuestModeActive ||
        result.token != api.authToken ||
        (!directOAuth && !AccountAccess.eligible)) {
      return false;
    }
    await AuthenticatedSessionManager.instance.startAccountServices(
      profileCompleted: result.profileCompleted && result.student!.profileCompleted,
      directOAuth: directOAuth,
    );
    return mounted && revision == api.sessionRevision && AccountAccess.signedIn;
  }

  // --- Google Sign-In Integration ---
  Future<AuthResult> signInWithGoogle({
    GoogleAccountPicker? pickAccount,
    DateTime? dateOfBirth,
    String? countryCode,
    bool directEntry = false,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _authService.signInWithGoogle(
      pickAccount: pickAccount,
      dateOfBirth: dateOfBirth,
      countryCode: countryCode,
      directEntry: directEntry,
      onWarmUpStatus: onWarmUpStatus,
    );

    if (result.success && result.student != null) {
      if (!await _activateSignIn(result, directOAuth: directEntry)) {
        return const AuthResult(success: false);
      }
      state = state.copyWith(student: result.student, isLoading: false);
    } else {
      state = state.copyWith(
        isLoading: false,
        errorMessage: (result.errorMessage != null &&
                !result.errorMessage!.contains('bekor'))
            ? result.errorMessage
            : null,
      );
    }
    return result;
  }

  // --- Email/Username/Password Login ---
  Future<AuthResult> loginWithCredentials({
    required String identifier,
    required String password,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _authService.login(
      identifier: identifier,
      password: password,
      onWarmUpStatus: onWarmUpStatus,
    );

    if (result.success && result.student != null) {
      if (!await _activateSignIn(result)) return const AuthResult(success: false);
      state = state.copyWith(
          student: result.student, isLoading: false, errorMessage: null);
    } else {
      state = state.copyWith(
        isLoading: false,
        errorMessage: result.errorMessage ??
            'Server hozir uyg‘onmoqda yoki mavjud emas. Birozdan so‘ng qayta urinib ko‘ring.',
      );
    }
    return result;
  }

  // --- Email/Password Login (Legacy wrapper) ---
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    final result = await loginWithCredentials(
      identifier: email,
      password: password,
    );
    return result.success;
  }

  // --- Student Registration with Username/Email ---
  Future<AuthResult> registerStudent({
    required String name,
    required String loginOrEmail,
    required String password,
    String? confirmPassword,
    DateTime? dob,
    String countryCode = 'OTHER',
    bool acceptedTerms = false,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _authService.register(
      name: name,
      loginOrEmail: loginOrEmail,
      password: password,
      confirmPassword: confirmPassword,
      dob: dob,
      countryCode: countryCode,
      acceptedTerms: acceptedTerms,
      onWarmUpStatus: onWarmUpStatus,
    );

    if (result.success && result.student != null) {
      if (!await _activateSignIn(result)) return const AuthResult(success: false);
      state = state.copyWith(
          student: result.student, isLoading: false, errorMessage: null);
    } else {
      state = state.copyWith(
        isLoading: false,
        isAgeDenied: result.isAgeDenied,
        errorMessage: result.errorMessage,
      );
    }
    return result;
  }

  // --- Student Registration (Legacy wrapper) ---
  Future<bool> register({
    required String name,
    required DateTime dob,
    required bool acceptedTerms,
    required String email,
    required String password,
  }) async {
    final result = await registerStudent(
      name: name,
      loginOrEmail: email,
      acceptedTerms: acceptedTerms,
      password: password,
      dob: dob,
    );
    return result.success;
  }

  // --- Complete Profile ---
  Future<AuthResult> completeProfile({
    required String? username,
    String? firstName,
    String? lastName,
    String? displayName,
    required int day,
    required int month,
    required int year,
    String countryCode = 'UZ',
    bool parentalConsent = false,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _authService.completeProfile(
      username: username,
      firstName: firstName,
      lastName: lastName,
      displayName: displayName,
      day: day,
      month: month,
      year: year,
      countryCode: countryCode,
      parentalConsent: parentalConsent,
    );
    if (result.success && result.student != null) {
      if (!await _activateSignIn(result)) return const AuthResult(success: false);
      state = state.copyWith(student: result.student, isLoading: false);
      unawaited(_persistToCache(result.student!));
    } else {
      state =
          state.copyWith(isLoading: false, errorMessage: result.errorMessage);
    }
    return result;
  }

  // --- Complete Onboarding (Backwards-compatible) ---
  Future<bool> completeOnboarding({
    required String username,
    required int day,
    required int month,
    required int year,
  }) async {
    final res = await completeProfile(
      username: username,
      day: day,
      month: month,
      year: year,
    );
    return res.success;
  }

  // --- In-App Account Deletion ---
  Future<bool> deleteAccount() async {
    if (!state.isAuthenticated) return false;
    final owner = state.student!.id;
    _ref?.read(hududSessionProvider.notifier).revokeAndClose();
    final success = await _authService.deleteAccount();
    if (success) {
      await StorageService.clearStudentProgress(owner);
      if (mounted && state.student?.id == owner) {
        stopHeartbeat();
        _answeredQuestionIds.clear();
        AccountAccess.close();
        state = StudentState();
      }
    } else if (mounted) {
      _ref?.read(hududSessionProvider.notifier).syncWithStudent(state);
    }
    return success;
  }

  void enterGuestMode({GuestProgressStore? progress}) {
    _ref?.read(hududSessionProvider.notifier).revokeAndClose();
    stopHeartbeat();
    _answeredQuestionIds.clear();
    ApiClient.setGuestMode(true);
    final guest = GuestSessionManager.instance.startSession(progress: progress);
    state = StudentState(
      student: guest,
      isLoading: false,
      errorMessage: null,
    );
  }

  // --- Multi-Account Logout & Clean State Revocation ---
  // NEVER auto-enter Guest Mode after logout; leave user unauthenticated on /login.
  Future<void> logout() async {
    _ref?.read(hududSessionProvider.notifier).revokeAndClose();
    _answeredQuestionIds.clear();
    final owner = state.student?.id;
    final wasGuest = state.student?.isGuest == true;
    stopHeartbeat();
    GuestSessionManager.instance.endSession();
    ApiClient.setGuestMode(false);
    if (!wasGuest) {
      await AuthenticatedSessionManager.instance.clearAuthenticatedSession();
      // The profile snapshot may already be absent after a failed refresh.
      if (owner != null) await StorageService.clearStudentProgress(owner);
    }
    if (!mounted || state.student?.id != owner) return;
    AccountAccess.close();
    state = StudentState();
  }
}

final studentProvider =
    StateNotifierProvider<StudentNotifier, StudentState>((ref) {
  return StudentNotifier(ref);
});

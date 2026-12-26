import 'dart:async';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_client.dart';
import '../../shared/models/student_model.dart';
import '../../shared/providers/student_provider.dart';

class DailyRewardDay {
  final int day;
  final String title;
  final int baseXp;
  final int multiplier;
  final int effectiveXp;
  final String? badge;
  final bool isClaimed;
  final bool isToday;
  final bool isLocked;

  const DailyRewardDay({
    required this.day,
    required this.title,
    required this.baseXp,
    required this.multiplier,
    required this.effectiveXp,
    this.badge,
    required this.isClaimed,
    required this.isToday,
    required this.isLocked,
  });

  factory DailyRewardDay.fromJson(Map<String, dynamic> json) {
    final dayNum = (json['day'] as num?)?.toInt() ?? 1;
    final baseXp = (json['baseXp'] as num?)?.toInt() ??
        DailyRewardsStatus.scheduleForDay(dayNum);
    final mult = (json['multiplier'] as num?)?.toInt() ?? 1;
    final effXp = (json['effectiveXp'] as num?)?.toInt() ?? (baseXp * mult);
    return DailyRewardDay(
      day: dayNum,
      title: (json['title'] ?? '$dayNum-kun').toString(),
      baseXp: baseXp,
      multiplier: mult,
      effectiveXp: effXp,
      badge: json['badge']?.toString(),
      isClaimed: json['isClaimed'] == true,
      isToday: json['isToday'] == true,
      isLocked: json['isLocked'] == true,
    );
  }
}

class DailyRewardsStatus {
  static const List<int> baseXpSchedule = <int>[
    35, // 1-kun
    70, // 2-kun
    105, // 3-kun
    105, // 4-kun
    140, // 5-kun
    175, // 6-kun
    210, // 7-kun
  ];

  static int scheduleForDay(int day) {
    final idx = (day - 1).clamp(0, baseXpSchedule.length - 1);
    return baseXpSchedule[idx];
  }

  /// Monotonic clock immune to device wall-clock changes.
  static final Stopwatch _monotonicClock = Stopwatch()..start();

  static String formatSeconds(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(h)}:${two(m)}:${two(sec)}';
  }

  final String serverDate;
  final String? serverTime;
  final String? lastClaimAt;
  final String? nextClaimAt;
  final int remainingSeconds;
  final int _fetchedAtMonotonicMs;
  final bool claimedToday;
  final bool canClaimToday;
  final int currentDay;
  final int cycleNumber;
  final int streakCount;
  final int longestStreak;
  final String tier;
  final bool isProActive;
  final int multiplier;
  final int todayClaimedXp;
  final List<DailyRewardDay> days;
  final bool serverSupported;

  DailyRewardsStatus({
    required this.serverDate,
    this.serverTime,
    this.lastClaimAt,
    this.nextClaimAt,
    this.remainingSeconds = 0,
    int? fetchedAtMonotonicMs,
    required this.claimedToday,
    required this.canClaimToday,
    required this.currentDay,
    required this.cycleNumber,
    required this.streakCount,
    required this.longestStreak,
    required this.tier,
    required this.isProActive,
    required this.multiplier,
    required this.todayClaimedXp,
    required this.days,
    this.serverSupported = true,
  }) : _fetchedAtMonotonicMs =
            fetchedAtMonotonicMs ?? _monotonicClock.elapsedMilliseconds;

  /// Remaining seconds computed monotonically from server-returned duration.
  int get liveRemainingSeconds {
    if (remainingSeconds <= 0) return 0;
    final elapsedSec =
        (_monotonicClock.elapsedMilliseconds - _fetchedAtMonotonicMs) ~/ 1000;
    final left = remainingSeconds - (elapsedSec > 0 ? elapsedSec : 0);
    return left > 0 ? left : 0;
  }

  String get formattedRemainingTime => formatSeconds(liveRemainingSeconds);

  factory DailyRewardsStatus.fallback({
    StudentModel? student,
    bool serverSupported = false,
  }) {
    final isRealMax = student?.isMax == true &&
        !((student?.subscription.status ?? '')
            .toUpperCase()
            .contains('FREE_TRIAL'));
    final isRealPro = !isRealMax &&
        student?.isPro == true &&
        !((student?.subscription.status ?? '')
            .toUpperCase()
            .contains('FREE_TRIAL'));
    final isRealPaid = isRealMax || isRealPro;
    final mult = isRealMax ? 5 : (isRealPro ? 2 : 1);
    final nowTashkent = DateTime.now().toUtc().add(const Duration(hours: 5));
    final dateStr = nowTashkent.toIso8601String().substring(0, 10);
    return DailyRewardsStatus(
      serverDate: dateStr,
      claimedToday: false,
      canClaimToday: serverSupported,
      currentDay: 1,
      cycleNumber: 1,
      streakCount: student?.currentStreak ?? 0,
      longestStreak: student?.longestStreak ?? 0,
      tier: student?.effectivePlan ?? 'FREE',
      isProActive: isRealPaid,
      multiplier: mult,
      todayClaimedXp: 0,
      serverSupported: serverSupported,
      days: List.generate(7, (i) {
        final d = i + 1;
        final baseXp = baseXpSchedule[i];
        return DailyRewardDay(
          day: d,
          title: '$d-kun',
          baseXp: baseXp,
          multiplier: mult,
          effectiveXp: baseXp * mult,
          badge: d == 7 ? 'Haftalik Bonus' : null,
          isClaimed: false,
          isToday: d == 1,
          isLocked: d > 1,
        );
      }),
    );
  }

  factory DailyRewardsStatus.fromJson(Map<String, dynamic> json) {
    final rawDays = (json['days'] as List<dynamic>? ?? [])
        .map((e) => DailyRewardDay.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final claimedToday = json['claimedToday'] == true;
    final currentDay = ((json['currentDay'] as num?)?.toInt() ?? 1).clamp(1, 7);
    final isPro = json['isProActive'] == true;
    final tierUpper = (json['tier'] ?? 'FREE').toString().toUpperCase();
    final mult = (json['multiplier'] as num?)?.toInt() ??
        (isPro ? (tierUpper == 'MAX' ? 5 : 2) : 1);
    final days = rawDays.length == 7
        ? rawDays
        : List.generate(7, (i) {
            final d = i + 1;
            final baseXp = baseXpSchedule[i];
            return DailyRewardDay(
              day: d,
              title: '$d-kun',
              baseXp: baseXp,
              multiplier: mult,
              effectiveXp: baseXp * mult,
              badge: d == 7 ? 'Haftalik Bonus' : null,
              isClaimed: claimedToday ? d <= currentDay : d < currentDay,
              isToday: d == currentDay,
              isLocked: d > currentDay,
            );
          });

    final serverTimeStr = json['serverTime']?.toString();
    final lastClaimAtStr = json['lastClaimAt']?.toString();
    final nextClaimAtStr = json['nextClaimAt']?.toString();
    int remainingSec = (json['remainingSeconds'] as num?)?.toInt() ?? 0;
    if (remainingSec <= 0 &&
        claimedToday &&
        serverTimeStr != null &&
        nextClaimAtStr != null) {
      final st = DateTime.tryParse(serverTimeStr)?.toUtc();
      final nt = DateTime.tryParse(nextClaimAtStr)?.toUtc();
      if (st != null && nt != null) {
        final diff = nt.difference(st).inSeconds;
        if (diff > 0) remainingSec = diff;
      }
    }

    return DailyRewardsStatus(
      serverDate: (json['serverDate'] ?? '').toString(),
      serverTime: serverTimeStr,
      lastClaimAt: lastClaimAtStr,
      nextClaimAt: nextClaimAtStr,
      remainingSeconds: remainingSec < 0 ? 0 : remainingSec,
      claimedToday: claimedToday,
      canClaimToday: json['canClaimToday'] ?? !claimedToday,
      currentDay: currentDay,
      cycleNumber: (json['cycleNumber'] as num?)?.toInt() ?? 1,
      streakCount: (json['streakCount'] as num?)?.toInt() ?? 0,
      longestStreak: (json['longestStreak'] as num?)?.toInt() ?? 0,
      tier: (json['tier'] ?? 'FREE').toString().toUpperCase(),
      isProActive: isPro,
      multiplier: mult,
      todayClaimedXp: (json['todayClaimedXp'] as num?)?.toInt() ?? 0,
      days: days,
      serverSupported: true,
    );
  }
}

class DailyRewardsState {
  final DailyRewardsStatus? status;
  final bool isLoading;
  final bool isClaiming;
  final int? lastAwardedXp;
  final String? errorMessage;

  const DailyRewardsState({
    this.status,
    this.isLoading = false,
    this.isClaiming = false,
    this.lastAwardedXp,
    this.errorMessage,
  });

  DailyRewardsState copyWith({
    DailyRewardsStatus? status,
    bool? isLoading,
    bool? isClaiming,
    int? lastAwardedXp,
    bool clearLastAwarded = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DailyRewardsState(
      status: status ?? this.status,
      isLoading: isLoading ?? this.isLoading,
      isClaiming: isClaiming ?? this.isClaiming,
      lastAwardedXp:
          clearLastAwarded ? null : (lastAwardedXp ?? this.lastAwardedXp),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

typedef DailyRewardsStatusFetch = Future<Map<String, dynamic>?> Function();
typedef DailyRewardsClaimPost = Future<Map<String, dynamic>?> Function(
  String idempotencyKey,
);

class DailyRewardsNotifier extends StateNotifier<DailyRewardsState> {
  final Ref _ref;

  @visibleForTesting
  DailyRewardsStatusFetch? fetchOverride;
  @visibleForTesting
  DailyRewardsClaimPost? claimOverride;

  DailyRewardsNotifier(this._ref) : super(const DailyRewardsState());

  static const String _autoShownPrefix = 'mc_daily_reward_auto_shown_';
  static const String lastPopupShownAtKey = 'mc_last_popup_shown_at_utc';
  static const Duration minPopupCooldown = Duration(minutes: 5);

  Future<DailyRewardsStatus?> loadStatus({bool force = false}) async {
    if (state.isLoading && !force) return state.status;
    state = state.copyWith(isLoading: true, clearError: true);

    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

    try {
      Map<String, dynamic>? raw;
      if (fetchOverride != null) {
        raw = await fetchOverride!();
      } else if (isTestEnv) {
        final s = _ref.read(studentProvider).student;
        final fallback = DailyRewardsStatus.fallback(
          student: s,
          serverSupported: true,
        );
        state = state.copyWith(status: fallback, isLoading: false);
        return fallback;
      } else {
        final res = await ApiClient().dio.get(
              '/daily-rewards/status',
              options: Options(
                validateStatus: (code) => code != null && code < 500,
                sendTimeout: const Duration(seconds: 7),
                receiveTimeout: const Duration(seconds: 7),
              ),
            );
        if (res.statusCode == 200 &&
            res.data is Map &&
            res.data['success'] == true &&
            res.data['data'] is Map) {
          raw = Map<String, dynamic>.from(res.data['data'] as Map);
        } else if (res.statusCode == 404) {
          final fallback = DailyRewardsStatus.fallback(
            student: _ref.read(studentProvider).student,
            serverSupported: false,
          );
          state = state.copyWith(status: fallback, isLoading: false);
          return fallback;
        }
      }

      if (raw != null) {
        final parsed = DailyRewardsStatus.fromJson(raw);
        state = state.copyWith(status: parsed, isLoading: false);
        return parsed;
      }
    } catch (e) {
      debugPrint('ℹ️ [DailyRewards] Status xatosi: $e');
    }

    final fallback = DailyRewardsStatus.fallback(
      student: _ref.read(studentProvider).student,
      serverSupported: false,
    );
    state = state.copyWith(status: fallback, isLoading: false);
    return fallback;
  }

  Future<({bool success, bool alreadyClaimed, int awardedXp, String message})>
      claimToday() async {
    if (state.isClaiming) {
      return (
        success: false,
        alreadyClaimed: false,
        awardedXp: 0,
        message: 'Yuklanmoqda...',
      );
    }

    state = state.copyWith(isClaiming: true, clearError: true);
    final statusBefore = state.status;
    final student = _ref.read(studentProvider).student;
    final dateKey = statusBefore?.serverDate.isNotEmpty == true
        ? statusBefore!.serverDate
        : DateTime.now().toUtc().add(const Duration(hours: 5)).toIso8601String().substring(0, 10);
    final uid = student?.id ?? 'guest';
    final idemKey = 'daily_reward:$uid:$dateKey';

    try {
      Map<String, dynamic>? payload;
      if (claimOverride != null) {
        payload = await claimOverride!(idemKey);
      } else {
        final res = await ApiClient().dio.post(
          '/daily-rewards/claim',
          data: {'idempotencyKey': idemKey},
          options: Options(
            validateStatus: (code) => code != null && code < 500,
            sendTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 8),
          ),
        );
        if (res.statusCode == 200 &&
            res.data is Map &&
            res.data['success'] == true &&
            res.data['data'] is Map) {
          payload = Map<String, dynamic>.from(res.data['data'] as Map);
        } else {
          state = state.copyWith(
            isClaiming: false,
            errorMessage: 'Server bilan bog‘lanib bo‘lmadi.',
          );
          return (
            success: false,
            alreadyClaimed: false,
            awardedXp: 0,
            message: 'Kunlik mukofot hozir serverda tasdiqlanmadi. Keyinroq urinib ko‘ring.',
          );
        }
      }

      if (payload == null) {
        state = state.copyWith(isClaiming: false);
        return (
          success: false,
          alreadyClaimed: false,
          awardedXp: 0,
          message: 'Serverdan javob kelmadi.',
        );
      }

      final alreadyClaimed = payload['alreadyClaimed'] == true;
      final awardedXp =
          alreadyClaimed ? 0 : ((payload['awardedXp'] as num?)?.toInt() ?? 0);
      final newTotalXp = (payload['newTotalXP'] as num?)?.toInt();
      final newLevel = (payload['newLevel'] as num?)?.toInt();
      final newStreak = (payload['streakCount'] as num?)?.toInt();
      final newLongest = (payload['longestStreak'] as num?)?.toInt();

      DailyRewardsStatus? nextStatus;
      if (payload['status'] is Map) {
        nextStatus = DailyRewardsStatus.fromJson(
          Map<String, dynamic>.from(payload['status'] as Map),
        );
      } else {
        nextStatus = await loadStatus(force: true);
      }

      if (awardedXp > 0) {
        _ref.read(studentProvider.notifier).applyDailyRewardXp(
              awardedXp: awardedXp,
              newTotalXP: newTotalXp,
              newLevel: newLevel,
              currentStreak: newStreak,
              longestStreak: newLongest,
            );
      }

      await markAutoShownForDate(uid, nextStatus?.serverDate ?? dateKey);

      state = state.copyWith(
        status: nextStatus,
        isClaiming: false,
        lastAwardedXp: awardedXp > 0 ? awardedXp : null,
      );

      if (alreadyClaimed || awardedXp <= 0) {
        return (
          success: true,
          alreadyClaimed: true,
          awardedXp: 0,
          message: 'Bugungi kunlik mukofot allaqachon olingan!',
        );
      }
      return (
        success: true,
        alreadyClaimed: false,
        awardedXp: awardedXp,
        message: 'Tabriklaymiz! +$awardedXp XP balansingizga qo‘shildi!',
      );
    } catch (e) {
      debugPrint('ℹ️ [DailyRewards] Claim xatosi: $e');
      state = state.copyWith(
        isClaiming: false,
        errorMessage: 'Mukofotni olishda xatolik yuz berdi.',
      );
      return (
        success: false,
        alreadyClaimed: false,
        awardedXp: 0,
        message: 'Tarmoq xatosi: mukofotni olib bo‘lmadi.',
      );
    }
  }

  /// Authoritative calendar day key in Asia/Tashkent (UTC+5).
  static String tashkentDateKey([DateTime? now]) {
    final t = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 5));
    return t.toIso8601String().substring(0, 10);
  }

  /// Checks whether a global popup (announcement or daily reward auto-open)
  /// may appear now. Persisted in SharedPreferences so restarts never bypass
  /// the 5-minute cooldown.
  static Future<bool> canAutoShowAnyPopup() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(lastPopupShownAtKey);
    if (raw == null || raw.isEmpty) return true;
    final last = DateTime.tryParse(raw)?.toUtc();
    if (last == null) return true;
    return DateTime.now().toUtc().difference(last) >= minPopupCooldown;
  }

  static Future<void> markAnyPopupShownNow() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      lastPopupShownAtKey,
      DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// Checks whether today's daily reward popup should auto-open once for this user & server day.
  /// Strictly requires serverDate (never relies on device clock) and enforces the 5-min cooldown.
  Future<bool> shouldAutoShowToday(String userId, String serverDate) async {
    if (userId.isEmpty || serverDate.trim().isEmpty) return false;
    final status = state.status;
    if (status == null || !status.serverSupported || status.claimedToday) {
      return false;
    }
    if (!await canAutoShowAnyPopup()) return false;
    final prefs = await SharedPreferences.getInstance();
    final legacyKey = '$_autoShownPrefix${userId}_$serverDate';
    final seenDate = prefs.getString('reward_popup_seen_today_$userId');
    if (prefs.getBool(legacyKey) == true) return false;
    if (seenDate == serverDate) return false;
    return true;
  }

  Future<void> markAutoShownForDate(
    String userId,
    String serverDate, {
    int? cycleDay,
  }) async {
    if (userId.isEmpty || serverDate.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_autoShownPrefix${userId}_$serverDate', true);
    await prefs.setString('reward_popup_seen_today_$userId', serverDate);
    await prefs.setString(
      'last_reward_popup_seen_at_$userId',
      DateTime.now().toUtc().toIso8601String(),
    );
    await markAnyPopupShownNow();
    if (cycleDay != null) {
      await prefs.setInt('reward_popup_cycle_day_$userId', cycleDay);
    }
  }
}

final dailyRewardsProvider =
    StateNotifierProvider<DailyRewardsNotifier, DailyRewardsState>((ref) {
  return DailyRewardsNotifier(ref);
});

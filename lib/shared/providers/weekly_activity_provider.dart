import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/storage_service.dart';
import '../models/weekly_activity_model.dart';

const String _kWeeklyActivityCacheKey = 'mathcity_cached_weekly_activity';

class WeeklyActivityState {
  final WeeklyActivityData data;
  final bool isLoading;
  final String? error;

  const WeeklyActivityState({
    required this.data,
    this.isLoading = false,
    this.error,
  });

  WeeklyActivityState copyWith({
    WeeklyActivityData? data,
    bool? isLoading,
    String? error,
  }) {
    return WeeklyActivityState(
      data: data ?? this.data,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class WeeklyActivityNotifier extends StateNotifier<WeeklyActivityState> {
  Timer? _midnightTimer;

  WeeklyActivityNotifier()
      : super(WeeklyActivityState(
          data: WeeklyActivityData.empty(),
          isLoading: true,
        )) {
    loadActivity();
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    super.dispose();
  }

  Future<void> loadActivity() async {
    if (ApiClient.isGuestModeActive) {
      state = WeeklyActivityState(data: WeeklyActivityData.empty());
      return;
    }
    // 1. Try local cache first for instant UI response (offline-first)
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJsonStr = prefs.getString(_kWeeklyActivityCacheKey);
      if (cachedJsonStr != null) {
        final decoded = jsonDecode(cachedJsonStr) as Map<String, dynamic>;
        final cachedData = WeeklyActivityData.fromJson(decoded);
        if (mounted) {
          state = state.copyWith(data: cachedData, isLoading: false);
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('WeeklyActivityNotifier cache read error: $e');
      }
    }

    if (!mounted) return;
    // 2. Fetch fresh data from server
    await refresh();
  }

  Future<void> refresh() async {
    if (ApiClient.isGuestModeActive) {
      state = WeeklyActivityState(data: WeeklyActivityData.empty());
      return;
    }
    try {
      final token = await StorageService.getAuthToken();
      if (!mounted) return;
      if (token == null || token.isEmpty) {
        // Unauthenticated or guest mode: skip remote activity fetch to prevent 401/404 errors
        if (mounted) {
          state = state.copyWith(isLoading: false);
        }
        return;
      }

      final res = await ApiClient().dio.get(
            '/activity/week',
            options: Options(
              validateStatus: (status) => true,
              sendTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 6),
            ),
          );

      if (!mounted) return;

      if (res.statusCode == 200 &&
          res.data != null &&
          res.data['success'] == true) {
        final rawData = res.data['data'] as Map<String, dynamic>;
        final freshData = WeeklyActivityData.fromJson(rawData);

        if (mounted) {
          state = state.copyWith(data: freshData, isLoading: false, error: null);
        }

        // Cache locally
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
              _kWeeklyActivityCacheKey, jsonEncode(freshData.toJson()));
        } catch (_) {}

        // Schedule midnight refresh
        _scheduleMidnightRefresh(freshData.secondsUntilMidnight);
      } else {
        if (mounted) {
          state = state.copyWith(isLoading: false);
        }
      }
    } catch (e) {
      // Non-blocking: keep showing cached or empty data
      if (mounted) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  void _scheduleMidnightRefresh(int secondsUntilMidnight) {
    _midnightTimer?.cancel();
    if (_isTestEnv) return;
    if (secondsUntilMidnight > 0 && secondsUntilMidnight < 86400) {
      _midnightTimer = Timer(Duration(seconds: secondsUntilMidnight + 2), () {
        refresh();
      });
    }
  }

  /// Optimistically increments today's correct answers when an exercise is solved
  void optimisticRecordAnswer() {
    final current = state.data;
    final updatedDays = current.days.map((d) {
      if (d.isToday) {
        final newCorrect = d.correctAnswers + 1;
        final newScore = newCorrect + (d.lessonsCompleted * 5);
        final newLevel = _calcLevel(newScore);
        return d.copyWith(
          correctAnswers: newCorrect,
          score: newScore,
          level: newLevel,
        );
      }
      return d;
    }).toList();

    final todayDay = updatedDays.firstWhere(
      (d) => d.isToday,
      orElse: () => ActivityDayItem(
        date: '',
        weekday: 'Du',
        weekdayName: 'Dushanba',
      ),
    );

    int newStreak = current.currentStreak;
    bool newNeedSave = current.todayNeedSave;

    // If today just qualified for streak
    if (todayDay.score >= 1) {
      if (newNeedSave) {
        newStreak += 1;
        newNeedSave = false;
      } else if (newStreak == 0) {
        newStreak = 1;
      }
    }

    final updatedData = current.copyWith(
      days: updatedDays,
      todayScore: todayDay.score,
      todayLevel: todayDay.level,
      currentStreak: newStreak,
      maxStreak: newStreak > current.maxStreak ? newStreak : current.maxStreak,
      todayNeedSave: newNeedSave,
    );

    state = state.copyWith(data: updatedData);

    // Sync in background after small delay (skipped in test environment to avoid pending FakeAsync timer)
    if (!_isTestEnv) {
      Future.delayed(const Duration(milliseconds: 500), () {
        refresh();
      });
    }
  }

  /// Optimistically increments today's completed lessons when a lesson completes
  void optimisticRecordLesson() {
    final current = state.data;
    final updatedDays = current.days.map((d) {
      if (d.isToday) {
        final newLessons = d.lessonsCompleted + 1;
        final newScore = d.correctAnswers + (newLessons * 5);
        final newLevel = _calcLevel(newScore);
        return d.copyWith(
          lessonsCompleted: newLessons,
          score: newScore,
          level: newLevel,
        );
      }
      return d;
    }).toList();

    final todayDay = updatedDays.firstWhere(
      (d) => d.isToday,
      orElse: () => ActivityDayItem(
        date: '',
        weekday: 'Du',
        weekdayName: 'Dushanba',
      ),
    );

    int newStreak = current.currentStreak;
    bool newNeedSave = current.todayNeedSave;

    if (todayDay.score >= 1) {
      if (newNeedSave) {
        newStreak += 1;
        newNeedSave = false;
      } else if (newStreak == 0) {
        newStreak = 1;
      }
    }

    final updatedData = current.copyWith(
      days: updatedDays,
      todayScore: todayDay.score,
      todayLevel: todayDay.level,
      currentStreak: newStreak,
      maxStreak: newStreak > current.maxStreak ? newStreak : current.maxStreak,
      todayNeedSave: newNeedSave,
    );

    state = state.copyWith(data: updatedData);

    if (!_isTestEnv) {
      Future.delayed(const Duration(milliseconds: 500), () {
        refresh();
      });
    }
  }

  static ActivityLevel _calcLevel(int score) {
    if (score >= 25) return ActivityLevel.high;
    if (score >= 10) return ActivityLevel.medium;
    if (score >= 1) return ActivityLevel.low;
    return ActivityLevel.none;
  }
}

final weeklyActivityProvider =
    StateNotifierProvider<WeeklyActivityNotifier, WeeklyActivityState>((ref) {
  return WeeklyActivityNotifier();
});

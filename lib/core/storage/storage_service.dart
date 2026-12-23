import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _secureStorage = FlutterSecureStorage();
  static const String _keyToken = 'auth_token';
  static const String _keyRefreshToken = 'refresh_token';
  static const String _keyUserMode = 'user_mode';
  static const String _keyUserAge = 'user_age';
  static const String _keyUserName = 'user_name';
  static const String _keyCachedStudent = 'cached_student_profile_v2';
  static const String _keySyncQueue = 'pending_offline_sync_queue';

  static bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  static Future<void> saveAuthToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
    if (!_isTestEnv) {
      try {
        await _secureStorage.write(key: _keyToken, value: token);
      } catch (_) {}
    }
  }

  static Future<String?> getAuthToken() async {
    if (!_isTestEnv) {
      try {
        final secureVal = await _secureStorage.read(key: _keyToken);
        if (secureVal != null && secureVal.trim().isNotEmpty) {
          return secureVal.trim();
        }
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    final prefVal = prefs.getString(_keyToken);
    if (prefVal != null && prefVal.trim().isNotEmpty) {
      if (!_isTestEnv) {
        try {
          await _secureStorage.write(key: _keyToken, value: prefVal.trim());
        } catch (_) {}
      }
      return prefVal.trim();
    }
    return null;
  }

  static Future<bool> hasAuthToken() async {
    final token = await getAuthToken();
    return token != null && token.isNotEmpty;
  }

  static Future<void> clearAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyRefreshToken);
    if (!_isTestEnv) {
      try {
        await _secureStorage.delete(key: _keyToken);
        await _secureStorage.delete(key: _keyRefreshToken);
      } catch (_) {}
    }
  }

  static Future<void> saveRefreshToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyRefreshToken, token);
    if (!_isTestEnv) {
      try {
        await _secureStorage.write(key: _keyRefreshToken, value: token);
      } catch (_) {}
    }
  }

  static Future<String?> getRefreshToken() async {
    if (!_isTestEnv) {
      try {
        final secureVal = await _secureStorage.read(key: _keyRefreshToken);
        if (secureVal != null && secureVal.trim().isNotEmpty) {
          return secureVal.trim();
        }
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyRefreshToken);
  }

  /// Bulletproof offline-first StudentModel snapshot persistence
  static Future<void> saveCachedStudent(
      Map<String, dynamic> studentJson) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(studentJson);
      await prefs.setString(_keyCachedStudent, encoded);
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> getCachedStudent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyCachedStudent);
      if (raw != null && raw.isNotEmpty) {
        return jsonDecode(raw) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> clearCachedStudent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyCachedStudent);
    } catch (_) {}
  }

  /// Offline Mutation Sync Queue
  static Future<void> addToSyncQueue(Map<String, dynamic> action) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_keySyncQueue) ?? [];
      list.add(jsonEncode(action));
      await prefs.setStringList(_keySyncQueue, list);
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> getSyncQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_keySyncQueue);
      if (list == null || list.isEmpty) return [];
      return list
          .map((e) {
            try {
              return jsonDecode(e) as Map<String, dynamic>;
            } catch (_) {
              return <String, dynamic>{};
            }
          })
          .where((m) => m.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> clearSyncQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySyncQueue);
    } catch (_) {}
  }

  static Future<void> saveUserData({
    required String mode,
    required int age,
    required String name,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserMode, mode);
    await prefs.setInt(_keyUserAge, age);
    await prefs.setString(_keyUserName, name);
  }

  static Future<Map<String, dynamic>> getUserData() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'mode': prefs.getString(_keyUserMode) ?? 'KIDS',
      'age': prefs.getInt(_keyUserAge) ?? 10,
      'name': prefs.getString(_keyUserName) ?? 'O‘quvchi',
    };
  }

  static String _activeTestKey(String userId, String lessonId) =>
      'active_lesson_test_v1_${userId}_$lessonId';

  static String _latestActiveLessonKey(String userId) =>
      'active_lesson_last_v1_$userId';

  static Future<void> saveActiveLessonTest({
    required String userId,
    required String lessonId,
    String? attemptId,
    required Map<String, int> answers,
    int step = 4,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        'userId': userId,
        'lessonId': lessonId,
        'attemptId': attemptId,
        'step': step,
        'answers': answers,
        'updatedAt': DateTime.now().toIso8601String(),
      };
      await prefs.setString(_activeTestKey(userId, lessonId), jsonEncode(payload));
      await prefs.setString(_latestActiveLessonKey(userId), lessonId);
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> getActiveLessonTest({
    required String userId,
    required String lessonId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_activeTestKey(userId, lessonId));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearActiveLessonTest({
    required String userId,
    required String lessonId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeTestKey(userId, lessonId));
      final latest = prefs.getString(_latestActiveLessonKey(userId));
      if (latest == lessonId) {
        await prefs.remove(_latestActiveLessonKey(userId));
      }
    } catch (_) {}
  }

  static Future<String?> getLatestActiveLessonId(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lessonId = prefs.getString(_latestActiveLessonKey(userId));
      if (lessonId == null || lessonId.isEmpty) return null;
      final active = await getActiveLessonTest(userId: userId, lessonId: lessonId);
      return active != null ? lessonId : null;
    } catch (_) {
      return null;
    }
  }

  static const String _keyWelcomeSeen = 'mc_welcome_seen_v2';
  static const String _keyKidsGuestMode = 'mc_kids_guest_mode_v1';
  static const String _keyAgeGatePassed = 'mc_age_gate_passed_v1';
  static const String _keyAgeGateRegion = 'mc_age_gate_region_v1';
  static const String _keyAgeGateConsentAge = 'mc_age_gate_consent_age_v1';

  static Future<void> saveAgeGateOutcome({
    required bool isGuest,
    required String countryCode,
    required int consentAge,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyAgeGatePassed, true);
      await prefs.setBool(_keyKidsGuestMode, isGuest);
      await prefs.setString(_keyAgeGateRegion, countryCode.toUpperCase());
      await prefs.setInt(_keyAgeGateConsentAge, consentAge);
    } catch (_) {}
  }

  static Future<bool> hasPassedAgeGate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyAgeGatePassed) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isKidsGuestMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyKidsGuestMode) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> getAgeGateRegion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyAgeGateRegion) ?? 'OTHER';
    } catch (_) {
      return 'OTHER';
    }
  }

  static Future<void> clearKidsGuestMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyKidsGuestMode);
      await prefs.remove(_keyAgeGatePassed);
    } catch (_) {}
  }

  static Future<bool> hasSeenWelcome() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyWelcomeSeen) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markWelcomeSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyWelcomeSeen, true);
    } catch (_) {}
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!_isTestEnv) {
      try {
        await _secureStorage.deleteAll();
      } catch (_) {}
    }
  }
}

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'session_credentials.dart';

class StorageService {
  static const String _keyUserMode = 'user_mode';
  static const String _keyUserAge = 'user_age';
  static const String _keyUserName = 'user_name';
  static const String _keyCachedStudent = 'cached_student_profile_v2';
  static const String _keySyncQueue = 'pending_offline_sync_queue';

  static Future<void> saveAuthToken(String token) =>
      SessionCredential.access.save(token);

  static Future<String?> getAuthToken() => SessionCredential.access.read();

  static Future<bool> hasAuthToken() async {
    final token = await getAuthToken();
    return token != null && token.isNotEmpty;
  }

  static Future<void> clearAuthToken() async {
    await Future.wait([
      SessionCredential.access.remove(),
      SessionCredential.refresh.remove(),
    ]);
  }

  static Future<void> saveRefreshToken(String token) =>
      SessionCredential.refresh.save(token);

  static Future<String?> getRefreshToken() => SessionCredential.refresh.read();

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

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await Future.wait(SessionCredential.values.map((entry) => entry.remove()));
  }
}

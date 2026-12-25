import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'session_credentials.dart';

enum OfflineQueue {
  profile('pending_offline_sync_queue'),
  lesson('offline_lesson_results'),
  practice('offline_practice_answers');

  const OfflineQueue(this.key);
  final String key;
}

class StorageService {
  // main.dart applies AppConfig.storageScope to SharedPreferences at startup.
  static const String _keyUserMode = 'user_mode';
  static const String _keyUserAge = 'user_age';
  static const String _keyUserName = 'user_name';
  static const String _keyCachedStudent = 'cached_student_profile_v2';

  static bool _validOwner(String id) =>
      id.trim().isNotEmpty && id != 'local_guest' && id != 'guest';

  // Legacy queues have no verified owner. Never adopt them on sign-in.
  static String _queueKey(OfflineQueue queue, String userId) =>
      '${queue.key}.v2.$userId';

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

  static Future<bool> addToSyncQueue(
    Map<String, dynamic> action, {
    required String userId,
    OfflineQueue queue = OfflineQueue.profile,
  }) async {
    if (!_validOwner(userId)) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _queueKey(queue, userId);
      final list = prefs.getStringList(key) ?? [];
      if (queue == OfflineQueue.lesson) {
        final op = action['operationId'];
        if (op is! String || op.isEmpty) return false;
        for (final row in list) {
          final existing = jsonDecode(row);
          if (existing['operationId'] == op) {
            return row == jsonEncode({...action, 'userId': userId});
          }
        }
      }
      list.add(jsonEncode({...action, 'userId': userId}));
      return await prefs.setStringList(key, list);
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> getSyncQueue({
    required String userId,
    OfflineQueue queue = OfflineQueue.profile,
  }) async {
    if (!_validOwner(userId)) return [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_queueKey(queue, userId));
      if (list == null || list.isEmpty) return [];
      return list
          .map((e) {
            try {
              return jsonDecode(e) as Map<String, dynamic>;
            } catch (_) {
              return <String, dynamic>{};
            }
          })
          .where((m) => m['userId'] == userId)
          .toList();
    } catch (_) {
      return [];
    }
  }

  // Re-read before acknowledging. An upload may have overlapped a new
  // submission or logout, so never overwrite the queue with a stale snapshot.
  static Future<void> removeSyncedItem(
    Map<String, dynamic> item, {
    required String userId,
    OfflineQueue queue = OfflineQueue.profile,
  }) async {
    if (!_validOwner(userId) || item['userId'] != userId) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _queueKey(queue, userId);
      final list = prefs.getStringList(key);
      if (list == null || !list.remove(jsonEncode(item))) return;
      if (list.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setStringList(key, list);
      }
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
    if (!_validOwner(userId)) return;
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
      if (decoded is Map<String, dynamic> &&
          decoded['userId'] == userId &&
          decoded['lessonId'] == lessonId) {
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
      if (await getActiveLessonTest(userId: userId, lessonId: lessonId) != null) {
        await prefs.remove(_activeTestKey(userId, lessonId));
      }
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

  static Future<void> clearStudentProgress(String userId) async {
    if (!_validOwner(userId)) return;
    final prefs = await SharedPreferences.getInstance();
    final keys = {
      _latestActiveLessonKey(userId),
      for (final queue in OfflineQueue.values) _queueKey(queue, userId),
      'lesson_scores.v1.$userId',
    };
    // IDs may themselves contain underscores. Confirm the payload owner
    // before deleting a lesson whose key shares this student's prefix.
    final prefix = _activeTestKey(userId, '');
    for (final key in prefs.getKeys().where((key) => key.startsWith(prefix))) {
      try {
        final raw = prefs.get(key);
        if (raw is! String) continue;
        final data = jsonDecode(raw);
        if (data is Map && data['userId'] == userId) keys.add(key);
      } on FormatException {
        // Cannot attribute a malformed legacy entry to this account.
      }
    }
    await Future.wait(keys.where(prefs.containsKey).map(prefs.remove));
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait(SessionCredential.values.map((entry) => entry.remove()));
    final owner = (await getCachedStudent())?['id'];
    if (owner is String) await clearStudentProgress(owner);
    // Clear only this build's account data. Keep device settings, the age
    // retry timer, other owners' progress and the other environment intact.
    final keys = {
      _keyCachedStudent,
      _keyUserMode,
      _keyUserAge,
      _keyUserName,
      'cached_coin_balance',
      'cached_total_xp',
      for (final queue in OfflineQueue.values) queue.key,
    };
    await Future.wait(keys.where(prefs.containsKey).map(prefs.remove));
  }
}

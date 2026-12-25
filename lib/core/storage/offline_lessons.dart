import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'storage_service.dart';

typedef LessonPost = Future<Map<String, dynamic>> Function(
    String path, Map<String, dynamic> body);

/// A queued attempt is owned by the signed-in student. The local percentage
/// is for the offline view. Only the server can calculate a wallet award.
class OfflineLessons {
  static final _syncing = <String>{};
  static final _id = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  static Future<Map<String, dynamic>> scores(String owner) async {
    final prefs = await SharedPreferences.getInstance();
    final results = <String, dynamic>{};
    try {
      final saved =
          jsonDecode(prefs.getString('lesson_scores.v1.$owner') ?? '{}');
      if (saved is Map<String, dynamic>) results.addAll(saved);
    } on FormatException {
      // Corrupt display data must not prevent a valid queue from syncing.
    }
    for (final row in await StorageService.getSyncQueue(
        userId: owner, queue: OfflineQueue.lesson)) {
      final id = row['lessonId'];
      if (id is String && row['percent'] is int) {
        _record(results, id, row['percent'], row['operationId']);
      }
    }
    return results;
  }

  static void _record(
      Map<String, dynamic> results, String id, int percent, String op) {
    final last = results[id];
    if (last is Map && last['operationId'] == op) return;
    final previous = last is Map ? last : const {};
    final best = previous['bestPercent'] as int? ?? 0;
    results[id] = {
      'bestPercent': percent > best ? percent : best,
      'percent': percent,
      'attempts': (previous['attempts'] as int? ?? 0) + 1,
      'operationId': op,
    };
  }

  static Future<int> sync({
    required String owner,
    required bool Function() active,
    required LessonPost post,
  }) async {
    if (!active() || !_syncing.add(owner)) return 0;
    var acknowledged = 0;
    try {
      final rows = await StorageService.getSyncQueue(
          userId: owner, queue: OfflineQueue.lesson);
      for (final item in rows) {
        if (!active()) break;
        final lesson = item['lessonId'];
        final op = item['operationId'];
        final answers = item['answers'];
        if (lesson is! String ||
            !_id.hasMatch(lesson) ||
            op is! String ||
            answers is! Map ||
            answers.isEmpty) {
          continue;
        }
        try {
          final route = '/lessons/$lesson/test';
          var attempt = item['attemptId'];
          if (attempt == null) {
            final data = await post('$route/start', {
              'operationId': op,
              'questionIds': answers.keys.toList(),
            });
            if (!active()) break;
            attempt = data['attemptId'];
          }
          if (attempt is! String || attempt.isEmpty) continue;
          final result = await post('$route/submit', {
            'attemptId': attempt,
            'answers': answers,
          });
          if (!active()) break;
          final percent = result['percent'];
          if (result['attemptId'] != attempt ||
              percent is! int ||
              percent < 0 ||
              percent > 100) {
            continue;
          }
          final prefs = await SharedPreferences.getInstance();
          if (!active()) break;
          final key = 'lesson_scores.v1.$owner';
          final confirmed =
              jsonDecode(prefs.getString(key) ?? '{}') as Map<String, dynamic>;
          _record(confirmed, lesson, percent, op);
          if (!await prefs.setString(key, jsonEncode(confirmed)) || !active()) {
            break;
          }
          await StorageService.removeSyncedItem(item,
              userId: owner, queue: OfflineQueue.lesson);
          acknowledged++;
        } catch (_) {
          // Network loss, catalog drift or an expired session never acknowledges a row.
          if (!active()) break;
        }
      }
    } finally {
      _syncing.remove(owner);
    }
    return acknowledged;
  }
}

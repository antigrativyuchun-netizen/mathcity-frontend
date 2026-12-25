import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A single optional, device-local record. No account IDs, question content,
/// individual answers, messages or rewards enter this store or a sync queue.
class GuestProgressStore {
  GuestProgressStore(this._prefs, Iterable<String> catalog)
      : _catalog = catalog.toSet();

  static const _key = 'guest_lesson_scores_v1';
  final SharedPreferences _prefs;
  final Set<String> _catalog;

  Map<String, Map<String, dynamic>> _scores(Map values) {
    final scores = <String, Map<String, dynamic>>{};
    for (final id in _catalog) {
      final row = values[id];
      if (row is! Map) continue;
      final last = row['percent'];
      final best = row['bestPercent'];
      final attempts = row['attempts'];
      if (last is! int ||
          last < 0 ||
          best is! int ||
          best < last ||
          best > 100 ||
          attempts is! int ||
          attempts < 1) {
        continue;
      }
      scores[id] = {'percent': last, 'bestPercent': best, 'attempts': attempts};
    }
    return scores;
  }

  Map<String, Map<String, dynamic>> restore() {
    final raw = _prefs.get(_key);
    if (raw is! String) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return _scores(decoded);
    } on FormatException {
      // A damaged local record must never prevent offline entry.
    }
    return {};
  }

  Future<bool> save(Map<String, Map<String, dynamic>> results) async {
    try {
      return await _prefs.setString(_key, jsonEncode(_scores(results)));
    } catch (_) {
      return false;
    }
  }

  static Future<bool> clear() async =>
      (await SharedPreferences.getInstance()).remove(_key);
}

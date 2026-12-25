import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/session/guest_progress_store.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(GuestLocalLessons.ensureLoaded);
  const lesson = 'lesson-g1-01';
  final guest = GuestSessionManager.instance;
  late SharedPreferences prefs;
  GuestProgressStore store() =>
      GuestProgressStore(prefs, GuestLocalLessons.lessonIds);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(guest.endSession);

  test(
      'opt-in restores summaries without duplicating attempts or sending answers',
      () async {
    guest.startSession(progress: store());
    guest.recordTestResult(lesson, {'percent': 100});
    guest.recordTestResult(lesson, {
      'percent': 45,
      'questions': ['private answer']
    });
    guest.recordTestResult('unknown', {'percent': 89});
    guest.appendAiMessage({'text': 'private chat'});
    expect(await guest.saveScores(), isTrue);
    expect(await guest.saveScores(), isTrue);
    final key = prefs.getKeys().single;
    expect(jsonDecode(prefs.getString(key)!), {
      lesson: {'percent': 45, 'bestPercent': 100, 'attempts': 2},
    });
    guest.endSession();
    guest.startSession();
    expect(guest.getTestResult(lesson), isNull);
    expect(guest.savesScores, isFalse);
    guest.recordTestResult(lesson, {'percent': 30});
    guest.endSession();
    await prefs.reload();
    final restored = guest.startSession(progress: store());
    expect(guest.aiMessages, isEmpty);
    expect(restored.coinBalance, 1);
    expect(restored.totalXP, 0);
    expect(restored.completedLessons, [lesson]);
    expect(restored.completedLessonsCount, 1);
    final model = GuestLocalLessons.resolve(lesson).lesson;
    expect(model.bestPercent, 100);
    expect(model.lastPercent, 45);
    expect(model.attempts, 2);
    expect(GuestLocalLessons.modulesForGrade(1).first.percent, 2);
    guest.endSession();
    await prefs.setString('other_setting', 'keep');
    expect(await GuestProgressStore.clear(), isTrue);
    expect(prefs.getKeys(), {'other_setting'});
    guest.startSession(progress: store());
    expect(guest.completedLessons, isEmpty);
    expect(guest.getTestResult(lesson), isNull);
  });

  test('broken data and out-of-range scores cannot unlock lessons', () async {
    guest.startSession(progress: store());
    guest.recordTestResult(lesson, {'percent': 59});
    expect(await guest.saveScores(), isTrue);
    final key = prefs.getKeys().single;
    guest.startSession(progress: store());
    expect(guest.completedLessons, isEmpty);
    expect(guest.getTestResult(lesson)?['attempts'], 1);
    for (final value in [
      '{',
      '[]',
      '{"lesson-g1-01":{"percent":75,"bestPercent":110,"attempts":1}}'
    ]) {
      await prefs.setString(key, value);
      guest.startSession(progress: store());
      expect(guest.completedLessons, isEmpty);
      expect(guest.getTestResult(lesson), isNull);
    }
  });
}

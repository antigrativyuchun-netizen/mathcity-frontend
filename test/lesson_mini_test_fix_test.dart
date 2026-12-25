import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:mathcity_ai/shared/models/lesson_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('guest next lesson uses the grade catalog and stops at its end',
      () async {
    await GuestLocalLessons.ensureLoaded();
    final modules = GuestLocalLessons.modulesForGrade(1)
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final first = GuestLocalLessons.lessonsForModule(modules.first.id);
    final second = GuestLocalLessons.lessonsForModule(modules[1].id);
    final last = GuestLocalLessons.lessonsForModule(modules.last.id);
    expect(first.first.id, 'lesson-g1-01');
    expect((await GuestLocalLessons.nextLesson(first.first))?.lesson.id,
        first[1].id);
    expect((await GuestLocalLessons.nextLesson(first.last))?.lesson.id,
        second.first.id);
    expect(await GuestLocalLessons.nextLesson(last.last), isNull);
  });

  test('guest lesson scores stay in memory only for that guest', () async {
    await GuestLocalLessons.ensureLoaded();
    final guest = GuestSessionManager.instance;
    guest.startSession();
    addTearDown(guest.endSession);
    const id = 'lesson-g1-01';
    guest.recordTestResult(id, {'percent': 95});
    guest.recordTestResult(id, {'percent': 45});
    final lesson = GuestLocalLessons.lessonsForModule('module-g1-p1').first;
    expect(lesson.isCompleted, isTrue);
    expect(lesson.bestPercent, 95);
    expect(lesson.lastPercent, 45);
    expect(lesson.attempts, 2);
    expect(GuestLocalLessons.modulesForGrade(1).first.percent, 2);
    guest.endSession();
    guest.startSession();
    final clean = GuestLocalLessons.resolve(id).lesson;
    expect(clean.bestPercent, 0);
    expect(clean.attempts, 0);
    expect(clean.isCompleted, isFalse);
    expect(GuestLocalLessons.modulesForGrade(1).first.percent, 0);
  });

  test('QuestionModel parses both options[] and optionsJson string + kind', () {
    final fromJsonStr = QuestionModel.fromJson({
      'id': 'q1',
      'prompt': '12 + 6 = ?',
      'kind': 'TEST',
      'optionsJson': '["18","20","16","22"]',
      'correctAnswer': '18',
    });
    expect(fromJsonStr.options, ['18', '20', '16', '22']);
    expect(fromJsonStr.kind, 'test');
    expect(fromJsonStr.correctAnswer, '18');

    final fromArr = QuestionModel.fromJson({
      'id': 'q2',
      'prompt': 'Qaysi rang?',
      'kind': 'practice',
      'options': ['Sariq', 'Katta', 'Dumaloq', 'Og‘ir'],
    });
    expect(fromArr.options, ['Sariq', 'Katta', 'Dumaloq', 'Og‘ir']);
    expect(fromArr.kind, 'practice');
  });

  test(
      'All 411 lessons separate practice from graded tests and have unique answer keys',
      () async {
    await GuestLocalLessons.ensureLoaded();
    expect(GuestLocalLessons.isFullBundleLoaded, isTrue);
    expect(GuestLocalLessons.loadedLessonCount, 411);

    final countDist = <int, int>{};
    final ids = <String>{};
    var practiceCount = 0;
    var lessonCount = 0;

    // Verify canonical sample lessons directly from bundle
    final g1 = GuestLocalLessons.resolve('lesson-g1-01');
    expect(g1.questions.length, 20);
    expect(g1.questions.every((q) => q['kind'] == 'test'), isTrue);
    expect(
        g1.questions.first['options'], ['Sariq', 'Katta', 'Dumaloq', 'Og‘ir']);

    final g3 = GuestLocalLessons.resolve('lesson-g3-addsub');
    expect(g3.questions.length, 20);
    expect(
        g3.questions.every((q) => (q['options'] as List).length >= 2), isTrue);

    final g7 = GuestLocalLessons.resolve('lesson-g7-01');
    expect(g7.questions.length, 15);
    expect(g7.questions.every((q) => q['kind'] == 'test'), isTrue);

    final keys = GuestLocalLessons.answerKeysByQuestionId;
    for (var grade = 1; grade <= 11; grade++) {
      for (final module in GuestLocalLessons.modulesForGrade(grade)) {
        expect(module.id, isNotEmpty);
        var moduleCount = 0;
        for (final lesson in GuestLocalLessons.lessonsForModule(module.id)) {
          lessonCount++;
          final tests = GuestLocalLessons.resolve(lesson.id).questions;
          countDist.update(tests.length, (n) => n + 1, ifAbsent: () => 1);
          final practice = lesson.practice;
          expect(practice.every((q) => q.kind == 'practice'), isTrue);
          expect(tests.every((q) => q['kind'] == 'test'), isTrue);
          practiceCount += practice.length;
          moduleCount += tests.length + practice.length;
          for (final q in [...practice, ...tests.map(QuestionModel.fromJson)]) {
            expect(q.id, isNotEmpty);
            expect(ids.add(q.id), isTrue, reason: q.id);
            expect(q.options.length, greaterThanOrEqualTo(2));
            expect(q.options.where((o) => o == q.correctAnswer), hasLength(1),
                reason: q.id);
            expect(keys[q.id]?['correctAnswer'], q.correctAnswer);
          }
        }
        expect(moduleCount, module.questionCount, reason: module.id);
      }
    }
    expect(lessonCount, 411);
    expect(countDist, {5: 168, 10: 1, 15: 12, 20: 230});
    expect(practiceCount, 669);
    expect(ids, hasLength(6299));
  });
}

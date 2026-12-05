import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/lessons/course_lesson_sequence.dart';
import 'package:mathcity_ai/shared/models/lesson_model.dart';
import 'package:mathcity_ai/shared/models/module_model.dart';

void main() {
  group('findNextCourseLesson', () {
    test('returns the next ordered lesson in the current module', () async {
      final modules = [_module('module-a', 1)];
      final lessons = {
        'module-a': [
          _lesson('lesson-3', 'module-a', 3),
          _lesson('lesson-2', 'module-a', 2),
          _lesson('lesson-1', 'module-a', 1),
        ],
      };

      final target = await findNextCourseLesson(
        modules: modules,
        currentLesson: _lesson('lesson-1', 'module-a', 1),
        loadModuleLessons: (id) async => lessons[id]!,
      );

      expect(target?.lesson.id, 'lesson-2');
      expect(target?.module.id, 'module-a');
    });

    test('moves to the first ordered lesson in the next module', () async {
      final modules = [_module('module-b', 2), _module('module-a', 1)];
      final lessons = {
        'module-a': [_lesson('lesson-a', 'module-a', 4)],
        'module-b': [
          _lesson('lesson-b2', 'module-b', 2),
          _lesson('lesson-b1', 'module-b', 1),
        ],
      };

      final target = await findNextCourseLesson(
        modules: modules,
        currentLesson: _lesson('lesson-a', 'module-a', 4),
        loadModuleLessons: (id) async => lessons[id]!,
      );

      expect(target?.lesson.id, 'lesson-b1');
      expect(target?.module.id, 'module-b');
    });

    test('returns null when the course has no following lesson', () async {
      final target = await findNextCourseLesson(
        modules: [_module('module-a', 1)],
        currentLesson: _lesson('lesson-a', 'module-a', 1),
        loadModuleLessons: (_) async => [_lesson('lesson-a', 'module-a', 1)],
      );

      expect(target, isNull);
    });
  });
}

ModuleModel _module(String id, int order) => ModuleModel(
      id: id,
      grade: 1,
      subject: 'Matematika',
      part: order,
      title: 'Mavzu $order',
      orderIndex: order,
      comingSoon: false,
      lessonCount: 1,
      questionCount: 0,
      totalMinutes: 0,
      percent: 0,
      earnedXp: 0,
      totalXp: 0,
    );

LessonModel _lesson(String id, String moduleId, int order) => LessonModel(
      id: id,
      courseId: 'course-a',
      moduleId: moduleId,
      grade: 1,
      mode: 'KIDS',
      title: 'Dars $order',
      topicKey: id,
      description: '',
      rewardXP: 10,
      rewardCoins: 2,
      orderIndex: order,
      sectionCount: 1,
      isCompleted: false,
    );

import '../../shared/models/lesson_model.dart';
import '../../shared/models/module_model.dart';

class CourseLessonTarget {
  final ModuleModel module;
  final LessonModel lesson;

  const CourseLessonTarget({
    required this.module,
    required this.lesson,
  });
}

Future<CourseLessonTarget?> findNextCourseLesson({
  required List<ModuleModel> modules,
  required LessonModel currentLesson,
  required Future<List<LessonModel>> Function(String moduleId)
      loadModuleLessons,
}) async {
  final orderedModules = [...modules]
    ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
  final lessonsByModule = <String, List<LessonModel>>{};

  Future<List<LessonModel>> lessonsFor(ModuleModel module) async {
    final cached = lessonsByModule[module.id];
    if (cached != null) return cached;
    final lessons = await loadModuleLessons(module.id);
    final orderedLessons = [...lessons]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    lessonsByModule[module.id] = orderedLessons;
    return orderedLessons;
  }

  var currentModuleIndex = currentLesson.moduleId == null
      ? -1
      : orderedModules
          .indexWhere((module) => module.id == currentLesson.moduleId);
  var currentLessonIndex = -1;

  if (currentModuleIndex >= 0) {
    final currentModuleLessons =
        await lessonsFor(orderedModules[currentModuleIndex]);
    currentLessonIndex = currentModuleLessons.indexWhere(
      (lesson) => lesson.id == currentLesson.id,
    );
  }

  if (currentLessonIndex < 0) {
    for (var moduleIndex = 0;
        moduleIndex < orderedModules.length;
        moduleIndex++) {
      if (moduleIndex == currentModuleIndex) continue;
      final moduleLessons = await lessonsFor(orderedModules[moduleIndex]);
      final lessonIndex = moduleLessons.indexWhere(
        (lesson) => lesson.id == currentLesson.id,
      );
      if (lessonIndex >= 0) {
        currentModuleIndex = moduleIndex;
        currentLessonIndex = lessonIndex;
        break;
      }
    }
  }

  if (currentModuleIndex < 0 || currentLessonIndex < 0) {
    throw StateError('Joriy dars kurs tuzilmasidan topilmadi.');
  }

  final currentModule = orderedModules[currentModuleIndex];
  final currentModuleLessons = await lessonsFor(currentModule);
  final nextLessonIndex = currentLessonIndex + 1;
  if (nextLessonIndex < currentModuleLessons.length) {
    return CourseLessonTarget(
      module: currentModule,
      lesson: currentModuleLessons[nextLessonIndex],
    );
  }

  for (var moduleIndex = currentModuleIndex + 1;
      moduleIndex < orderedModules.length;
      moduleIndex++) {
    final module = orderedModules[moduleIndex];
    if (module.comingSoon) continue;
    final moduleLessons = await lessonsFor(module);
    if (moduleLessons.isNotEmpty) {
      return CourseLessonTarget(module: module, lesson: moduleLessons.first);
    }
  }

  return null;
}

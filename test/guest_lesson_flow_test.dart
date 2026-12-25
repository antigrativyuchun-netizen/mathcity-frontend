import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/session/guest_progress_store.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:mathcity_ai/features/lessons/lesson_reader_screen.dart';
import 'package:mathcity_ai/features/lessons/module_lessons_screen.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(GuestLocalLessons.ensureLoaded);

  Future<void> openGuestModule(WidgetTester tester,
      {String? lessonId, bool saveScores = false}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer();
    final progress = saveScores
        ? GuestProgressStore(
            await SharedPreferences.getInstance(), GuestLocalLessons.lessonIds)
        : null;
    container.read(studentProvider.notifier).enterGuestMode(progress: progress);
    final router = GoRouter(
        initialLocation: lessonId == null ? '/' : '/kids/lesson/$lessonId',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                const ModuleLessonsScreen(moduleId: 'module-g1-p1'),
          ),
          GoRoute(
            path: '/kids/lesson/:id',
            builder: (_, state) =>
                LessonReaderScreen(lessonId: state.pathParameters['id']!),
          ),
        ]);
    addTearDown(() {
      router.dispose();
      container.dispose();
      GuestSessionManager.instance.endSession();
      ApiClient.setGuestMode(false);
    });
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> openPractice(WidgetTester tester,
      {String? lessonId, bool saveScores = false}) async {
    await openGuestModule(tester, lessonId: lessonId, saveScores: saveScores);
    if (lessonId == null) {
      await tester.tap(find.text('1. Narsalarning xossalari'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tap(tester, find.textContaining('Boshlaymiz'));
    await tap(tester, find.text('Keyingi bosqich'));
    await tap(tester, find.text('Keyingi bosqich'));
  }

  testWidgets('guest practice gives feedback without submitting a test',
      (tester) async {
    await openPractice(tester);
    expect(find.text('Tayyorlov mashqlari (3 ta)'), findsOneWidget);
    await tap(tester, find.text('A) Qulupnay 🍓'));
    expect(find.textContaining('Qulupnay qizil rangda'), findsOneWidget);
    expect(find.textContaining('XP va tanga'), findsNothing);
    expect(find.textContaining('Mini-testda 20 ta savol bor.'), findsOneWidget);
    await tap(tester, find.text('Keyingi bosqich'));
    expect(find.text('Javob berildi: 0/20'), findsOneWidget);
    expect(GuestSessionManager.instance.getTestResult('lesson-g1-01'), isNull);
  });

  Future<void> submit(WidgetTester tester, String id, int correct) async {
    final quiz = GuestLocalLessons.resolve(id).questions;
    for (final (index, q) in quiz.indexed) {
      final answer = q['correctAnswer'] as String;
      final choice = index < correct
          ? answer
          : (q['options'] as List<String>).firstWhere((o) => o != answer);
      final card = find
          .ancestor(
            of: find.text(q['prompt'] as String),
            matching: find.byType(Column),
          )
          .first;
      await tap(
          tester,
          find.descendant(
            of: card,
            matching: find.text(choice),
          ));
    }
    await tap(tester, find.text('Testni tekshirish'));
  }

  testWidgets('a five-question test allows a retry and passes at exactly 60%',
      (tester) async {
    const id = 'lesson-g3-01';
    await openPractice(tester, lessonId: id);
    expect(find.textContaining('Mini-testda 5 ta savol bor.'), findsOneWidget);
    await tap(tester, find.text('Keyingi bosqich'));
    await submit(tester, id, 2);
    final guest = GuestSessionManager.instance;
    expect(guest.getTestResult(id)?['percent'], 40);
    expect(guest.completedLessons, isEmpty);
    await tap(tester, find.text('Qayta urinish'));
    expect(find.text('Javob berildi: 0/5'), findsOneWidget);
    await submit(tester, id, 3);
    expect(guest.getTestResult(id)?['percent'], 60);
    expect(guest.getTestResult(id)?['attempts'], 2);
    expect(guest.completedLessons, contains(id));
    expect(guest.currentStudent?.coinBalance, 0);
    expect(guest.currentStudent?.totalXP, 0);
    expect(find.textContaining('Keyingi: '), findsOneWidget);
  });

  testWidgets('opted-in guest saves the result before offering Next',
      (tester) async {
    const id = 'lesson-g3-01';
    await openPractice(tester, lessonId: id, saveScores: true);
    await tap(tester, find.text('Keyingi bosqich'));
    await submit(tester, id, 3);
    expect(find.textContaining('Keyingi: '), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final summary =
        GuestProgressStore(prefs, GuestLocalLessons.lessonIds).restore();
    expect(summary, {
      id: {'percent': 60, 'bestPercent': 60, 'attempts': 1}
    });
  });

  testWidgets('guest score remains visible after Next lesson and Back',
      (tester) async {
    await openPractice(tester);
    await tap(tester, find.text('Keyingi bosqich'));
    await submit(tester, 'lesson-g1-01', 20);
    expect(
        GuestSessionManager.instance.getTestResult('lesson-g1-01')?['percent'],
        100);
    expect(find.text('lesson-g1-02'), findsNothing);
    expect(find.text('+0 XP'), findsNothing);
    await tap(tester, find.textContaining('Keyingi: O‘xshashlik va farq'));
    expect(find.text('1-qadam: Kirish'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('1. Narsalarning xossalari'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('1/41 mavzu · 2%'), findsOneWidget);
    expect(find.text('1 ta urinish'), findsOneWidget);
    expect(find.text('0 / 0 XP'), findsNothing);
    expect(find.textContaining('Qayta ko‘rish'), findsOneWidget);
  });
}

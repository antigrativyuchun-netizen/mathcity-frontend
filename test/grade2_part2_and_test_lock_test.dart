import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/features/lessons/lessons_screen.dart';
import 'package:mathcity_ai/features/lessons/module_lessons_screen.dart';
import 'package:mathcity_ai/features/lessons/lesson_reader_screen.dart';

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(GuestLocalLessons.ensureLoaded);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Grade 2 Part 2, Tez kunda Modules & Mini-Test Lock Tests', () {
    testWidgets(
        'LessonsScreen: Grade 2 shows open 1-qism & 2-qism (35/700) and locked 3-qism & 4-qism with snackbar',
        (tester) async {
      tester.view.physicalSize = const Size(400, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LessonsScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Switch to 2-sinf tab
      await tester.tap(find.text('2-sinf'));
      await tester.pumpAndSettle();

      expect(find.text('Matematika · 1-qism'), findsOneWidget);
      expect(find.text('Matematika · 2-qism'), findsOneWidget);
      expect(find.text('Matematika · 3-qism'), findsOneWidget);
      expect(find.text('Matematika · 4-qism'), findsOneWidget);

      // 2-qism displays real open counts (35 topics, 700 questions)
      expect(find.textContaining('35 ta mavzu'), findsWidgets);
      expect(find.textContaining('700 ta savol'), findsWidgets);
      expect(find.text('Tez kunda'), findsNWidgets(2));

      // Scroll and tap locked 3-qism -> shows required snackbar message
      await tester.scrollUntilVisible(
        find.text('Matematika · 3-qism'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Matematika · 3-qism'));
      await tester.pumpAndSettle();

      expect(
        find.text('Tez kunda yangi mavzular taqdim etiladi'),
        findsWidgets,
      );
    });

    testWidgets(
        'ModuleLessonsScreen(module-g2-p2): shows 0/35 summary, 3150 XP, lesson 1 unlocked and lesson 2 locked',
        (tester) async {
      tester.view.physicalSize = const Size(400, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ModuleLessonsScreen(moduleId: 'module-g2-p2'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('0/35 mavzu · 0%'), findsOneWidget);
      expect(find.text('0 / 3150 XP'), findsOneWidget);
      expect(find.text('2-sinf • Barcha 35 ta mavzu'), findsOneWidget);
      expect(find.text('1. Yuzlik. Yuzliklar bilan hisoblash'), findsOneWidget);
      expect(find.textContaining('Darslik: 42-dars'), findsOneWidget);
      expect(find.textContaining('Qulflangan'), findsWidgets);
    });

    testWidgets(
        'LessonReaderScreen: Orqaga works on Steps 2-4, disappears on Step 5, blocks back arrow with single-button dialog, disables Testni tekshirish until all answered',
        (tester) async {
      tester.view.physicalSize = const Size(400, 840);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LessonReaderScreen(lessonId: 'lesson-g2-p2-01'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Step 0 (Kirish) -> scroll to Boshlaymiz! and tap
      await tester.ensureVisible(find.textContaining('Boshlaymiz'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.textContaining('Boshlaymiz'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      // On Step 2 (index 1), "Orqaga" must be visible
      expect(find.text('Orqaga'), findsOneWidget);

      // Move to Step 3 -> Step 4 -> Step 5 (Nazorat mini-testi)
      for (int s = 0; s < 3; s++) {
        await tester.tap(find.text('Keyingi bosqich'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
      }

      // Now on Step 5 (Nazorat mini-testi)
      expect(find.text('Nazorat mini-testi'), findsOneWidget);
      expect(find.text('Orqaga'), findsNothing);

      // "Testni tekshirish" button must be disabled until all questions are answered
      final submitBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Testni tekshirish'),
      );
      expect(submitBtn.onPressed, isNull);

      // Top-left back arrow triggers lock dialog with ONLY "Davom etish"
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Test tugamaguncha chiqib bo‘lmaydi. Davom eting!'),
        findsOneWidget,
      );
      expect(find.text('Davom etish'), findsOneWidget);
      expect(find.text('Chiqish'), findsNothing);

      // Dismiss dialog and still remain in active test
      await tester.tap(find.text('Davom etish'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Nazorat mini-testi'), findsOneWidget);

      final quiz = GuestLocalLessons.resolve('lesson-g2-p2-01').questions;
      expect(quiz, isNotEmpty);
      late Finder choice;
      for (final question in quiz) {
        final card = find.ancestor(
          of: find.text(question['prompt'] as String),
          matching: find.byType(Column),
        ).first;
        choice = find.descendant(
          of: card,
          matching: find.text(question['correctAnswer'] as String),
        );
        await tester.ensureVisible(choice);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(choice);
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Now "Testni tekshirish" must be enabled!
      final enabledSubmitBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Testni tekshirish'),
      );
      expect(enabledSubmitBtn.onPressed, isNotNull);
      expect(Scrollable.of(tester.element(choice)).position.pixels,
          greaterThan(0));

      await tester.tap(find.text('Testni tekshirish'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      // Result view shows correct/incorrect & exit button
      final correctLabel = find.text('To‘g‘ri javob');
      final correctStats = find
          .ancestor(of: correctLabel, matching: find.byType(Column))
          .first;
      expect(correctLabel, findsOneWidget);
      expect(Scrollable.of(tester.element(correctLabel)).position.pixels, 0,
          reason: 'The score must be visible immediately after submission.');
      expect(
        find.descendant(of: correctStats, matching: find.text(quiz.length.toString())),
        findsOneWidget,
      );

      final incorrectLabel = find.text('Noto‘g‘ri javob');
      final incorrectStats = find
          .ancestor(of: incorrectLabel, matching: find.byType(Column))
          .first;
      expect(incorrectLabel, findsOneWidget);
      expect(
        find.descendant(of: incorrectStats, matching: find.text('0')),
        findsOneWidget,
      );
      expect(find.text('Mavzularga qaytish'), findsOneWidget);
    });
  });
}

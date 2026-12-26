import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/pro_lessons/components/pro_banner.dart';
import 'package:mathcity_ai/features/pro_lessons/components/pro_lessons_card.dart';
import 'package:mathcity_ai/features/pro_lessons/pro_lessons_screen.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  group('MathCity AI — End-to-End Pro Lessons & Paywall Flow Tests', () {
    testWidgets('1. Free user sees locked lessons, banner and Pro request on ProLessonsScreen', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;

      final freeStudent = StudentModel(
        id: 'u-free-1',
        email: 'free1@mathcity.uz',
        displayName: 'Olimjon',
        age: 10,
        mode: 'KIDS',
        grade: 4,
        level: 1,
        cityLevel: 1,
        coinBalance: 20,
        totalXP: 100,
        plan: 'FREE',
        subscription: SubscriptionModel(
          status: 'FREE_TRIAL_ACTIVE',
          trialDaysRemaining: 30,
          isProActive: false,
          isMaxActive: false,
          plan: 'FREE',
          planName: 'MathCity Free Trial',
          priceMonthlyUzs: 29000,
          coinMultiplier: 1,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith((ref) => StudentNotifier()..setStudentForTest(freeStudent)),
          ],
          child: const MaterialApp(
            home: ProLessonsScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Free banner must be visible
      expect(find.byType(ProBanner), findsOneWidget);
      expect(find.text('Premium darslarni oching'), findsOneWidget);
      expect(find.text('Max olish'), findsOneWidget);
      expect(find.text('Qulflangan'), findsWidgets);
    });

    testWidgets('2. MathCityProScreen defaults to Max 1 month (index 2) with dynamic price button', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: MathCityProScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Check default selected plan is Max 1 month
      expect(find.textContaining('Max ga ulanish'), findsWidgets);
    });

    testWidgets('3. MAX user sees unlocked lessons, MAX badge and active banner on ProLessonsScreen', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;

      final maxStudent = StudentModel(
        id: 'u-max-1',
        email: 'max1@mathcity.uz',
        displayName: 'Jasur Saidov',
        age: 11,
        mode: 'KIDS',
        grade: 5,
        level: 4,
        cityLevel: 3,
        coinBalance: 300,
        totalXP: 1500,
        plan: 'MAX',
        subscription: SubscriptionModel(
          status: 'PRO_ACTIVE',
          trialDaysRemaining: 0,
          isProActive: true,
          isMaxActive: true,
          plan: 'MAX',
          planName: 'MathCity Max',
          priceMonthlyUzs: 56000,
          coinMultiplier: 5,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith((ref) => StudentNotifier()..setStudentForTest(maxStudent)),
          ],
          child: const MaterialApp(
            home: ProLessonsScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // ProBanner should NOT be shown for Max user
      expect(find.byType(ProBanner), findsNothing);
      expect(find.text('MathCity Max faol — Barcha darslar ochiq'), findsOneWidget);
      expect(find.text('MAX'), findsOneWidget);
      expect(find.text('Ochiq'), findsWidgets);
    });

    testWidgets('4. ProLessonsCard on KidsHomeScreen switches from Max talab qilinadi to Davom ettirish', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProLessonsCard(isPro: false),
          ),
        ),
      );

      expect(find.text('Max talab qilinadi'), findsOneWidget);
      expect(find.text('Max olish'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProLessonsCard(isPro: true, progress: 0.6),
          ),
        ),
      );

      expect(find.text('Davom ettirish'), findsOneWidget);
      expect(find.text('Umumiy o‘zlashtirish'), findsOneWidget);
      expect(find.text('60%'), findsOneWidget);
    });
  });
}

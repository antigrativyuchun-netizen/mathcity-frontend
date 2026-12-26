import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/games/components/game_card.dart';
import 'package:mathcity_ai/features/games/components/game_hero.dart';
import 'package:mathcity_ai/features/games/equation_scale/equation_scale_screen.dart';
import 'package:mathcity_ai/features/games/fraction_pizza/fraction_pizza_screen.dart';
import 'package:mathcity_ai/features/games/games_hub_screen.dart';
import 'package:mathcity_ai/features/games/pattern_detective/pattern_detective_screen.dart';
import 'package:mathcity_ai/features/pro_lessons/components/locked_lesson_card.dart';
import 'package:mathcity_ai/features/pro_lessons/components/paywall_sheet.dart';
import 'package:mathcity_ai/features/pro_lessons/components/pro_banner.dart';
import 'package:mathcity_ai/features/pro_lessons/components/pro_lessons_card.dart';
import 'package:mathcity_ai/features/pro_lessons/pro_lessons_screen.dart';

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  group('MathCity AI — Pro Lessons & Math Games V2 UI Tests', () {
    testWidgets('1. ProLessonsCard renders title, badge and Free/Pro states cleanly', (tester) async {
      await tester.pumpWidget(
        
        const MaterialApp(
          home: Scaffold(
            body: ProLessonsCard(isPro: false, progress: 0.0),
          ),
        ),
      );
      
      expect(find.text('PREMIUM DARSLAR'), findsOneWidget);
      expect(find.text('Premium darslar'), findsOneWidget);
      expect(find.text('SAT tayyorlov · Mental arifmetika'), findsOneWidget);
      expect(find.text('Max olish'), findsOneWidget);

      // Render Pro version
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProLessonsCard(isPro: true, progress: 0.45),
          ),
        ),
      );

      expect(find.text('Umumiy o‘zlashtirish'), findsOneWidget);
      expect(find.text('45%'), findsOneWidget);
      expect(find.text('Davom ettirish'), findsOneWidget);
    });

    testWidgets('2. ProBanner and PaywallSheet display pricing and benefits cleanly', (tester) async {
      bool bannerClicked = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProBanner(
              onGetPro: () => bannerClicked = true,
            ),
          ),
        ),
      );

      expect(find.text('Premium darslarni oching'), findsOneWidget);
      await tester.tap(find.text('Max olish'));
      expect(bannerClicked, true);

      // Test PaywallSheet
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: PaywallSheet(lessonTitle: 'Heart of Algebra'),
            ),
          ),
        ),
      );

      expect(find.text('MathCity Max ga ulaning'), findsOneWidget);
      expect(find.textContaining('Heart of Algebra'), findsOneWidget);
      expect(find.text('Narx hozir mavjud emas'), findsNWidgets(2));
      expect(find.text('Tejamkor'), findsOneWidget);
      expect(find.text('Max sotib olish'), findsOneWidget);
    });

    testWidgets('3. LockedLessonCard renders locked vs unlocked appearance', (tester) async {
      final sampleLesson = {
        'id': 'sat_01',
        'orderNumber': '01',
        'title': 'Chiziqli tenglamalar',
        'duration': '20 daqiqa',
        'status': 'Qulflangan',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LockedLessonCard(
              lesson: sampleLesson,
              isLocked: true,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('01'), findsOneWidget);
      expect(find.text('Chiziqli tenglamalar'), findsOneWidget);
      expect(find.text('20 daqiqa'), findsOneWidget);
      expect(find.text('Qulflangan'), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    });

    testWidgets('4. ProLessonsScreen renders SAT and Mental Math tabs with sticky banner', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ProLessonsScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Premium darslar'), findsOneWidget);
      expect(find.text('SAT Tayyorlov'), findsWidgets);
      expect(find.text('Mental Arifmetika'), findsWidgets);
    });

    testWidgets('5. GameHero and GameCard components render properly', (tester) async {
      final sampleGame = {
        'id': 'tenglama_tarozisi',
        'title': 'Tenglama tarozisi',
        'description': 'Tarozi muvozanati • x ni top',
        'rewardBadge': '+20 coin',
        'players': '1 o‘yinchi',
        'duration': '1 daqiqa',
        'stars': 2,
        'icon': Icons.balance_rounded,
        'gradient': [const Color(0xFF0D9488), const Color(0xFF059669)],
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  GameHero(game: sampleGame, onPlay: () {}),
                  GameCard(
                    game: sampleGame,
                    isPro: false,
                    remainingPlays: 1,
                    highScore: 90,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('BUGUNGI O‘YIN'), findsOneWidget);
      expect(find.text('Tenglama tarozisi'), findsNWidgets(2));
      expect(find.text('+20 coin'), findsNWidgets(2));
      expect(find.text('Eng yaxshi: 90'), findsOneWidget);
      expect(find.text('Kunlik limit: 1/1'), findsOneWidget);
      expect(find.text('Boshlash'), findsOneWidget);
    });

    testWidgets('6. GamesHubScreen renders hero, category chips and games grid', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: GamesHubScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Math Games'), findsOneWidget);
      expect(find.text('Hammasi'), findsOneWidget);
      expect(find.text('Tezkorlik'), findsOneWidget);
      expect(find.text('Mantiq'), findsOneWidget);
      expect(find.text('Jamoaviy'), findsOneWidget);

      // Verify the 3 new games and existing games are present
      expect(find.text('Tenglama tarozisi'), findsWidgets);
      expect(find.text('Kasr pitsa'), findsWidgets);
      expect(find.text('Qonuniyat detektivi'), findsWidgets);
      expect(find.text('Arqon tortish'), findsWidgets);
    });

    testWidgets('7. EquationScaleScreen renders scale and equations without overflow', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: EquationScaleScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Tenglama tarozisi'), findsWidgets);
    });

    testWidgets('8. FractionPizzaScreen renders pizza orders without overflow', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: FractionPizzaScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Kasr pitsa'), findsWidgets);
    });

    testWidgets('9. PatternDetectiveScreen renders sequence cards without overflow', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PatternDetectiveScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Qonuniyat detektivi'), findsWidgets);
    });
  });
}

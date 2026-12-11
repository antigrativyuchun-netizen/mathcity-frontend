import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/features/games/components/game_card.dart';
import 'package:mathcity_ai/features/games/games_hub_screen.dart';
import 'package:mathcity_ai/features/pro_lessons/components/paywall_sheet.dart';
import 'package:mathcity_ai/features/pro_lessons/pro_lessons_screen.dart';

void main() {
  group('Math Games & Pro Lessons Redesign — Responsive & Theme Tests', () {
    const widths = [320.0, 360.0, 412.0];
    const sampleGame = {
      'id': 'tenglama_tarozisi',
      'title': 'Tenglama tarozisi',
      'description': 'Tarozi muvozanati • x ni top',
      'rewardBadge': '+20 coin',
      'icon': Icons.balance_rounded,
      'gradient': [Color(0xFF2E9E7A), Color(0xFF4CAF7D)],
      'imageAsset': 'assets/games/tenglama_tarozisi.png',
      'route': '/kids/games/equation-scale',
      'categories': ['Mantiq', 'Yangi'],
      'players': '1 o‘yinchi',
      'duration': '1 daqiqa',
      'stars': 2,
    };

    for (final width in widths) {
      testWidgets('GamesHubScreen renders at width ${width}px without overflow (Light mode)', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(
                brightness: Brightness.light,
                extensions: const [AppThemeColors.light],
              ),
              home: const GamesHubScreen(),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('Math Games'), findsOneWidget);
        expect(find.text('BUGUNGI O‘YIN'), findsOneWidget);
        expect(find.text('Tenglama tarozisi'), findsWidgets);
      });

      testWidgets('GamesHubScreen renders at width ${width}px without overflow (Dark mode)', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(
                brightness: Brightness.dark,
                extensions: const [AppThemeColors.dark],
              ),
              home: const GamesHubScreen(),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('Math Games'), findsOneWidget);
      });

      testWidgets('ProLessonsScreen renders at width ${width}px without overflow (Light mode)', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(
                brightness: Brightness.light,
                extensions: const [AppThemeColors.light],
              ),
              home: const ProLessonsScreen(),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('Premium darslar'), findsOneWidget);
        expect(find.text('SAT Tayyorlov'), findsWidgets);
        expect(find.text('Mental Arifmetika'), findsWidgets);
      });

      testWidgets('ProLessonsScreen renders at width ${width}px without overflow (Dark mode)', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(
                brightness: Brightness.dark,
                extensions: const [AppThemeColors.dark],
              ),
              home: const ProLessonsScreen(),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('Premium darslar'), findsOneWidget);
      });
    }

    testWidgets('Free vs Pro GameCard and LockedLessonCard states', (tester) async {
      // Free state: 1/1 remaining
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameCard(
              game: sampleGame,
              isPro: false,
              remainingPlays: 1,
              highScore: 40,
              onTap: () {},
            ),
          ),
        ),
      );
      expect(find.text('Kunlik limit: 1/1'), findsOneWidget);
      expect(find.text('Boshlash'), findsOneWidget);

      // Limit reached state: 0/1
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameCard(
              game: sampleGame,
              isPro: false,
              remainingPlays: 0,
              highScore: 40,
              onTap: () {},
            ),
          ),
        ),
      );
      expect(find.text('Kunlik limit: 0/1 (tugadi)'), findsOneWidget);
      expect(find.text('Ertaga qaytib keling'), findsOneWidget);

      // Pro state: Unlimited
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameCard(
              game: sampleGame,
              isPro: true,
              remainingPlays: 0,
              highScore: 40,
              onTap: () {},
            ),
          ),
        ),
      );
      expect(find.text('Kunlik limit: Cheksiz ∞'), findsOneWidget);
      expect(find.text('Boshlash'), findsOneWidget);
    });

    testWidgets('PaywallSheet renders cleanly on small viewport', (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: PaywallSheet(lessonTitle: 'Heart of Algebra'),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('MathCity Max ga ulaning'), findsOneWidget);
      expect(find.text('Narx hozir mavjud emas'), findsNWidgets(2));
      expect(find.text('Max sotib olish'), findsOneWidget);
    });
  });
}

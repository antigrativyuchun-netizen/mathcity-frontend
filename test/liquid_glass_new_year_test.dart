import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/theme/seasonal_theme.dart';
import 'package:mathcity_ai/core/widgets/announcement_popup.dart';
import 'package:mathcity_ai/core/widgets/kids_shell_layout.dart';
import 'package:mathcity_ai/core/widgets/liquid_glass/liquid_glass.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/practice/exercise_difficulty_sheet.dart';
import 'package:mathcity_ai/features/practice/exercise_screen.dart';
import 'package:mathcity_ai/shared/repositories/exercise_repository.dart';
import 'package:mathcity_ai/shared/widgets/glass_bottom_nav.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SeasonalTheme.overrideEnabledForTest = null;
  });

  tearDown(() {
    SeasonalTheme.overrideEnabledForTest = null;
  });

  group('Liquid Glass & New Year 2027 Reusable Components', () {
    testWidgets('LiquidGlassCard renders in Light, Dark, and lowPowerFallback',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: LiquidGlassCard(
              onTap: () => tapped = true,
              lowPowerFallback: true,
              child: const Text('Frosted'),
            ),
          ),
        ),
      );
      expect(find.text('Frosted'), findsOneWidget);
      await tester.tap(find.text('Frosted'));
      await tester.pump();
      expect(tapped, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: LiquidGlassCard(
              child: Text('Dark Frosted'),
            ),
          ),
        ),
      );
      expect(find.text('Dark Frosted'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AnimatedCoin displays initial and updated count',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AnimatedCoin(count: 150)),
        ),
      );
      await tester.pump();
      expect(find.text('150'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AnimatedCoin(count: 420)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('420'), findsOneWidget);
    });

    testWidgets('AnimatedXPBar renders progress and handles level up',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnimatedXPBar(currentXp: 40, level: 2, isDark: false),
          ),
        ),
      );
      expect(find.text('Keyingi darajaga 60 XP qoldi'), findsOneWidget);
      expect(find.text('40 / 100 XP'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnimatedXPBar(currentXp: 115, level: 3, isDark: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Keyingi darajaga 85 XP qoldi'), findsOneWidget);
      expect(find.text('15 / 100 XP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SnowfallOverlay & NewYearBackground respect SeasonalTheme',
        (tester) async {
      SeasonalTheme.overrideEnabledForTest = true;
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: NewYearBackground(
                isDark: false,
                seasonalOverride: true,
                child: Center(child: Text('Winter Sky')),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(SnowfallOverlay), findsOneWidget);

      SeasonalTheme.overrideEnabledForTest = false;
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: NewYearBackground(
                isDark: true,
                child: Center(child: Text('Calm Sky')),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(SnowfallOverlay), findsNothing);
    });

    testWidgets('SantaIllustration loads real santa_3d.png asset',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: SantaIllustration(height: 140))),
        ),
      );
      final img = tester.widget<Image>(find.byType(Image));
      expect(img.image, isA<AssetImage>());
      expect(
        (img.image as AssetImage).assetName,
        SantaIllustration.assetPath,
      );
    });

    testWidgets('RewardPodium renders 1st 500, 2nd 250, 3rd 150 dynamically',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 340,
              child: RewardPodium(
                entries: [
                  PodiumRewardEntry(
                      rank: 1, rankLabel: '1-O‘RIN', coinReward: 600),
                  PodiumRewardEntry(
                      rank: 2, rankLabel: '2-O‘RIN', coinReward: 300),
                  PodiumRewardEntry(
                      rank: 3, rankLabel: '3-O‘RIN', coinReward: 180),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1-O‘RIN'), findsOneWidget);
      expect(find.text('600'), findsOneWidget);
      expect(find.text('300'), findsOneWidget);
      expect(find.text('180'), findsOneWidget);
      expect(find.text('👑'), findsOneWidget);
    });

    testWidgets('GlassNavigationBar renders tabs and invokes onTap',
        (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: GlassNavigationBar(
              currentIndex: 0,
              onTap: (i) => selected = i,
            ),
          ),
        ),
      );
      expect(find.text('Asosiy'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
      await tester.tap(find.text('Reyting'));
      await tester.pump();
      expect(selected, 3);
    });

    testWidgets(
        'NewYearAdvertisementDialog & DynamicAdPopupDialog work without overflow at 320px',
        (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var ctaClicked = false;
      var closed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewYearAdvertisementDialog(
              onPrimaryPressed: () => ctaClicked = true,
              onClose: () => closed = true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('✨ YANGI YIL 2027'), findsOneWidget);
      expect(find.text('Reytingga o‘tish 🚀'), findsOneWidget);
      expect(find.text('500'), findsOneWidget);
      expect(find.byType(SantaIllustration), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(closed, isTrue);

      await tester.tap(find.text('Reytingga o‘tish 🚀'));
      expect(ctaClicked, isTrue);

      // Competition announcement from backend JSON
      final ad = AnnouncementItem.fromJson({
        'id': 'ny-2027',
        'type': 'COMPETITION',
        'title': 'Yangi Yil 2027 Chempionati!',
        'text': '1-o‘rin 700 coin, 2-o‘rin 350 coin, 3-o‘rin 200 coin!',
        'showCloseButton': true,
        'design': {
          'layout': 'popup',
          'buttons': [
            {'text': 'Reytingga o‘tish 🚀', 'route': '/kids/leaderboard'},
          ],
        },
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DynamicAdPopupDialog(item: ad)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Yangi Yil 2027 Chempionati!'), findsOneWidget);
      expect(find.text('700'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'KidsHomeScreen renders Liquid Glass Winter dashboard in Light & Dark at 320px without overflow',
        (tester) async {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 800),
                textScaler: TextScaler.linear(1.25),
              ),
              child: MaterialApp(
                theme: theme,
                home: const KidsHomeScreen(
                  seasonalDecorationsOverride: true,
                  seasonalBrandingOverride: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('MathCity AI'), findsOneWidget);
        expect(find.text('PREMIUM DARSLAR'), findsOneWidget);
        expect(find.text('SAT tayyorlov · Mental arifmetika'), findsOneWidget);
        expect(find.text('Reyting'), findsNWidgets(2));
        expect(find.text('Uy qurish'), findsOneWidget);
        expect(find.text('Mashqlar'), findsOneWidget);
        expect(find.text('Ustoz AI'), findsOneWidget);
        expect(find.text('Bugungi vazifalar'), findsOneWidget);
        expect(find.text('O‘yinlar'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      tester.view.resetPhysicalSize();
    });
  });

  group('Bottom Nav Sync, Difficulty Picker & Practice Accuracy/Coins', () {
    testWidgets(
        'KidsShellLayout syncs GlassBottomNav active tab to Reyting (index 3) on /kids/leaderboard',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final router = GoRouter(
        initialLocation: '/kids/home',
        routes: [
          ShellRoute(
            builder: (context, state, child) => KidsShellLayout(child: child),
            routes: [
              GoRoute(
                path: '/kids/home',
                builder: (_, __) => const Center(child: Text('HOME_TAB')),
              ),
              GoRoute(
                path: '/kids/lessons',
                builder: (_, __) => const Center(child: Text('LESSONS_TAB')),
              ),
              GoRoute(
                path: '/kids/practice',
                builder: (_, __) => const Center(child: Text('AI_TAB')),
              ),
              GoRoute(
                path: '/kids/leaderboard',
                builder: (_, __) =>
                    const Center(child: Text('LEADERBOARD_TAB')),
              ),
              GoRoute(
                path: '/kids/profile',
                builder: (_, __) => const Center(child: Text('PROFILE_TAB')),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      var nav = tester.widget<GlassBottomNav>(find.byType(GlassBottomNav));
      expect(nav.currentIndex, 0);

      // Navigate externally (e.g. clicking Reyting card on Home)
      router.go('/kids/leaderboard');
      await tester.pumpAndSettle();

      expect(find.text('LEADERBOARD_TAB'), findsOneWidget);
      nav = tester.widget<GlassBottomNav>(find.byType(GlassBottomNav));
      expect(nav.currentIndex, 3);

      // Navigate to Profile via route
      router.go('/kids/profile');
      await tester.pumpAndSettle();
      nav = tester.widget<GlassBottomNav>(find.byType(GlassBottomNav));
      expect(nav.currentIndex, 4);
    });

    testWidgets(
        'showExerciseDifficultyPicker displays Oson/O‘rta/Qiyin and routes with level query',
        (tester) async {
      String? pushedLocation;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (ctx, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showExerciseDifficultyPicker(ctx),
                  child: const Text('OPEN_PICKER'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/kids/exercise',
            builder: (_, state) {
              pushedLocation = state.uri.toString();
              return Text('LEVEL=${state.uri.queryParameters['level']}');
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OPEN_PICKER'));
      await tester.pumpAndSettle();

      expect(find.text('Darajani tanlang'), findsOneWidget);
      expect(find.text('Oson'), findsOneWidget);
      expect(find.text('O‘rta'), findsOneWidget);
      expect(find.text('Qiyin'), findsOneWidget);

      await tester.tap(find.text('O‘rta'));
      await tester.pumpAndSettle();

      expect(pushedLocation, '/kids/exercise?level=2');
      expect(find.text('LEVEL=2'), findsOneWidget);
    });

    test(
        'ExerciseRepository curated bank has valid answers across levels 1, 2, 3',
        () async {
      final raw =
          await rootBundle.loadString('assets/data/exercises_1000.json');
      final decoded = jsonDecode(raw) as List<dynamic>;
      expect(decoded.length, greaterThanOrEqualTo(1000));

      for (final item in decoded.cast<Map<String, dynamic>>()) {
        final opts =
            (item['options'] as List).map((e) => e.toString()).toList();
        final ans = item['answer'].toString();
        expect(opts.length, 4, reason: 'id=${item['id']} must have 4 options');
        expect(opts.toSet().length, 4,
            reason: 'id=${item['id']} must have unique options');
        expect(opts.contains(ans), isTrue,
            reason: 'id=${item['id']} answer must be in options');
        expect([1, 2, 3].contains(item['level']), isTrue);
      }

      final repo = ExerciseRepository();
      for (final lvl in [1, 2, 3]) {
        final session = await repo.getSessionExercises(level: lvl, count: 20);
        expect(session.length, 20);
        expect(session.every((e) => e.level == lvl), isTrue);
        expect(session.every((e) => e.options.contains(e.answer)), isTrue);
      }
    });

    testWidgets(
        'ExerciseScreen: wrong shows red feedback (0 coins), correct shows Santa +1 coin, 5 streak & 20/20 = 25 coins',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ExerciseScreen(initialLevel: 1, testLength: 20),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Question 1: "6 + 2 = ?" -> answer wrong first ('10' instead of '8')
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      expect(find.text('Misol 1 / 20'), findsOneWidget);
      expect(find.text('6 + 2 = ?'), findsOneWidget);
      await tester.tap(find.widgetWithText(InkWell, '10').first);
      await tester.pump();
      await tester.tap(find.text('Javobni tekshirish'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.close_rounded),
          findsNWidgets(2)); // exit X + wrong X
      expect(find.textContaining('Qorbobo sovg‘asi'), findsNothing);
      await tester.tap(find.text('Keyingi misol'));
      await tester.pumpAndSettle();

      // Now answer questions correctly for 20 fresh questions using a clean 20-question session
      await tester.pumpWidget(
        const ProviderScope(
          key: ValueKey('scope-20'),
          child: MaterialApp(
            home: ExerciseScreen(
              key: ValueKey('clean-20-run'),
              testLength: 20,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (var i = 0; i < 20; i++) {
        final a = (i + 2) * 3;
        final b = (i + 1) * 2;
        final sum = a + b;
        final optionFinder = find.widgetWithText(InkWell, '$sum').first;
        await tester.ensureVisible(optionFinder);
        await tester.tap(optionFinder);
        await tester.pump();
        await tester.tap(find.text('Javobni tekshirish'));
        await tester.pump(const Duration(milliseconds: 100));

        // On question 1..4 & general correct answers: Santa banner visible
        expect(find.text('Qorbobo sovg‘asi: +1 coin qo‘shildi! 🎄'),
            findsOneWidget);

        if ((i + 1) % 5 == 0) {
          expect(
            find.text('5 marta ketma-ket to‘g‘ri ishladingiz!'),
            findsOneWidget,
          );
        }

        // Advance cleanly
        if ((i + 1) % 5 == 0) {
          await tester.tap(find.text('Davom etish'));
        } else {
          await tester.tap(find.text('Keyingi misol'));
        }
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
      }

      // Completion screen with 20/20 perfect bonus => +25 tanga!
      expect(find.text('Mashq muvaffaqiyatli yakunlandi!'), findsOneWidget);
      final tangaTexts = tester
          .widgetList<Text>(find.textContaining('tanga'))
          .map((w) => w.data)
          .toList();
      expect(tangaTexts, contains('+25 tanga'));
      expect(
        find.text('🎁 20/20 mukammal natija! +5 bonus tanga (jami 25)'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}

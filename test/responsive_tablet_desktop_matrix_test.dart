@Tags(['golden'])
library;

import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:flutter/material.dart';
import 'helpers/eligible_account.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/core/responsive.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/widgets/announcement_popup.dart';
import 'package:mathcity_ai/core/widgets/coin_badge.dart';
import 'package:mathcity_ai/core/widgets/kids_shell_layout.dart';
import 'package:mathcity_ai/core/widgets/mathcity_bottom_nav.dart';
import 'package:mathcity_ai/core/widgets/xp_bar.dart';
import 'package:mathcity_ai/features/ai_teacher/ziyo_tutor_screen.dart';
import 'package:mathcity_ai/features/auth/login_screen.dart';
import 'package:mathcity_ai/features/home/kids_desktop_screen.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/home/kids_tablet_screen.dart';
import 'package:mathcity_ai/features/leaderboard/leaderboard_screen.dart';
import 'package:mathcity_ai/features/lessons/lesson_reader_screen.dart';
import 'package:mathcity_ai/features/lessons/lessons_screen.dart';
import 'package:mathcity_ai/features/lessons/module_lessons_screen.dart';
import 'package:mathcity_ai/features/practice/exercise_screen.dart';
import 'package:mathcity_ai/features/profile/profile_screen.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/features/support/support_screen.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(GuestLocalLessons.ensureLoaded);

  const wideSpecs = <(String label, Size size, bool isDesktop)>[
    ('768', Size(768, 1024), false),
    ('834', Size(834, 1194), false),
    ('tablet_landscape_834x600', Size(834, 600), false),
    ('1024', Size(1024, 768), true),
    ('1280', Size(1280, 800), true),
    ('1440', Size(1440, 900), true),
    ('1920', Size(1920, 1080), true),
  ];

  final adSample = AnnouncementItem.fromJson({
    'id': 'wide-ad-1',
    'type': 'SPECIAL_OFFER',
    'title': 'Maxsus 30% Chegirma',
    'text': 'PRO obuna 7 kun ichida 30% arzon!',
    'discountPercent': 30,
    'originalPrice': 29000,
    'discountPrice': 20300,
    'buttonText': 'PRO sotib olish',
    'buttonRoute': '/kids/pro',
    'design': {
      'layout': 'popup',
      'theme': 'theme-neon',
      'timer': {'show': false},
      'price': {'show': true, 'oldPrice': 29000, 'newPrice': 20300},
    },
  });

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  GoRouter buildShellRouter(String initialRoute) {
    return GoRouter(
      initialLocation: initialRoute,
      routes: [
        ShellRoute(
          builder: (context, state, child) => KidsShellLayout(child: child),
          routes: [
            GoRoute(
              path: '/kids/home',
              builder: (_, __) => const ResponsiveLayout(
                mobile: KidsHomeScreen(),
                tablet: KidsTabletScreen(),
                desktop: KidsDesktopScreen(),
              ),
            ),
            GoRoute(
              path: '/kids/lessons',
              builder: (_, __) => const LessonsScreen(),
            ),
            GoRoute(
              path: '/kids/practice',
              builder: (_, __) => const ZiyoTutorScreen(),
            ),
            GoRoute(
              path: '/kids/leaderboard',
              builder: (_, __) => const LeaderboardScreen(),
            ),
            GoRoute(
              path: '/kids/profile',
              builder: (_, __) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    );
  }

  group('Tablet & Desktop Breakpoints & Shell Architecture', () {
    for (final spec in wideSpecs) {
      testWidgets('Shell /kids/home layout verified cleanly at ${spec.$1}',
          (tester) async {
        tester.view.physicalSize = spec.$2;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final router = buildShellRouter('/kids/home');
        final container = ProviderContainer();
        var disposed = false;
        addTearDown(() {
          if (!disposed) container.dispose();
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              debugShowCheckedModeBanner: false,
              routerConfig: router,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        container.read(studentProvider.notifier).stopHeartbeat();

        expect(tester.takeException(), isNull);

        if (!spec.$3) {
          // Tablet (600-1023): bottom nav preserved, centered & capped <= 680px
          final navFinder = find.byType(MathCityBottomNav);
          expect(navFinder, findsOneWidget);
          final navRect = tester.getRect(navFinder);
          expect(navRect.width, lessThanOrEqualTo(680));
        } else {
          // Desktop (>= 1024): left sidebar with logo, XP & Coin, no bottom nav
          expect(find.byType(MathCityBottomNav), findsNothing);
          expect(find.text('MathCity AI'), findsWidgets);
          expect(find.byType(XPBar), findsWidgets);
          expect(find.byType(CoinBadge), findsWidgets);
        }

        await tester.pumpWidget(const SizedBox.shrink());
        disposed = true;
        container.dispose();
        await tester.pump(const Duration(milliseconds: 300));
      });
    }

    testWidgets(
        'No double sidebar when LessonsScreen & ProfileScreen render inside KidsShellLayout at 1280px',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      for (final path in [
        '/kids/lessons',
        '/kids/leaderboard',
        '/kids/profile'
      ]) {
        final router = buildShellRouter(path);
        final container = ProviderContainer();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              debugShowCheckedModeBanner: false,
              routerConfig: router,
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        container.read(studentProvider.notifier).stopHeartbeat();

        expect(tester.takeException(), isNull);
        // Strictly 1 'M²' sidebar logo (not duplicated!)
        expect(find.text('M²'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        await tester.pump(const Duration(seconds: 1));
      }
    });
  });

  group(
      'All Screens Overflow-Free & Width Constraints on 768, 834, 834x600, 1024, 1280, 1440, 1920',
      () {
    final screenBuilders = <(String name, Widget Function() builder)>[
      ('lessons', () => const LessonsScreen()),
      (
        'module_lessons',
        () => const ModuleLessonsScreen(moduleId: 'module-g1-p1')
      ),
      (
        'lesson_reader',
        () => const LessonReaderScreen(lessonId: 'lesson-k4-01')
      ),
      ('exercise', () => const ExerciseScreen()),
      ('ai_tutor', () => const ZiyoTutorScreen()),
      ('leaderboard', () => const LeaderboardScreen()),
      // Freeze the local calendar on the Saturday in the existing golden.
      ('profile', () => ProfileScreen(today: DateTime(2026, 12, 19))),
      ('pro', () => const MathCityProScreen(seasonalBrandingOverride: true)),
      ('ad_popup', () => Scaffold(body: DynamicAdPopupDialog(item: adSample))),
      ('support', () => const SupportScreen()),
      ('login', () => const LoginScreen(seasonalBrandingOverride: true)),
    ];

    for (final spec in wideSpecs) {
      for (final entry in screenBuilders) {
        if (entry.$1 == 'support') {
          continue; // Tested cleanly below with 200ms pump
        }
        testWidgets(
            '${entry.$1} renders cleanly without overflow at ${spec.$1}',
            (tester) async {
          tester.view.physicalSize = spec.$2;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer();
          if (entry.$1 == 'ai_tutor') useEligibleAccount(container);
          var disposed = false;
          addTearDown(() {
            if (!disposed) container.dispose();
          });

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                debugShowCheckedModeBanner: false,
                home: TickerMode(
                  enabled: false,
                  child: RepaintBoundary(child: entry.$2()),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          container.read(studentProvider.notifier).stopHeartbeat();

          expect(tester.takeException(), isNull);

          if (entry.$1 == 'profile' && spec.$3) {
            expect(find.text('Haftalik faollik'), findsOneWidget);
            expect(find.text('Sh'), findsOneWidget);
          }

          // Verify dialog max width <= 480 px
          if (entry.$1 == 'ad_popup') {
            final cardRect = tester.getRect(find.byType(Material).last);
            expect(cardRect.width, lessThanOrEqualTo(480));
          }

          // Verify desktop ExerciseScreen side progress panel exists at >= 1024 px
          if (entry.$1 == 'exercise' && spec.$3) {
            expect(find.text('Mini-test jarayoni'), findsOneWidget);
          }

          // Capture screenshot goldens for representative tablet (768) & desktop (1280)
          if (spec.$1 == '768' || spec.$1 == '1280') {
            await expectLater(
              find.byType(RepaintBoundary).first,
              matchesGoldenFile('goldens/wide/${entry.$1}_${spec.$1}.png'),
            );
          }

          await tester.pumpWidget(const SizedBox.shrink());
          disposed = true;
          container.dispose();
          await tester.pump(const Duration(seconds: 1));
        });
      }

      testWidgets('support renders centered bounded card at ${spec.$1}',
          (tester) async {
        tester.view.physicalSize = spec.$2;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: SupportScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        final tfRect = tester.getRect(find.byType(TextField));
        expect(tfRect.width, lessThanOrEqualTo(spec.$3 ? 760 : 680));
      });
    }

    testWidgets(
        'Smooth live browser resize transition across 390 -> 768 -> 1280 -> 1920 -> 360',
        (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            debugShowCheckedModeBanner: false,
            home: const ResponsiveLayout(
              mobile: KidsHomeScreen(),
              tablet: KidsTabletScreen(),
              desktop: KidsDesktopScreen(),
            ),
          ),
        ),
      );

      for (final sz in [
        const Size(390, 844),
        const Size(768, 1024),
        const Size(1280, 800),
        const Size(1920, 1080),
        const Size(360, 800),
      ]) {
        tester.view.physicalSize = sz;
        tester.view.devicePixelRatio = 1.0;
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
      }
      tester.view.resetPhysicalSize();
      container.read(studentProvider.notifier).stopHeartbeat();
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.pump(const Duration(seconds: 1));
    });
  });
}

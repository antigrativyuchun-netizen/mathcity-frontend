@Tags(['golden'])
library;

import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:flutter/material.dart';
import 'helpers/eligible_account.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/branding/app_branding.dart';
import 'package:mathcity_ai/core/widgets/announcement_popup.dart';
import 'package:mathcity_ai/features/ai_teacher/ziyo_tutor_screen.dart';
import 'package:mathcity_ai/features/auth/login_screen.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/leaderboard/leaderboard_screen.dart';
import 'package:mathcity_ai/features/lessons/lesson_reader_screen.dart';
import 'package:mathcity_ai/features/lessons/lessons_screen.dart';
import 'package:mathcity_ai/features/lessons/module_lessons_screen.dart';
import 'package:mathcity_ai/features/practice/exercise_screen.dart';
import 'package:mathcity_ai/features/profile/profile_screen.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/features/support/support_screen.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:mathcity_ai/shared/models/weekly_activity_model.dart';
import 'package:mathcity_ai/shared/providers/weekly_activity_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(GuestLocalLessons.ensureLoaded);

  const phoneSpecs = <(String label, Size size)>[
    ('360', Size(360, 800)),
    ('390', Size(390, 844)),
    ('430', Size(430, 932)),
  ];

  final adSample = AnnouncementItem.fromJson({
    'id': 'golden-ad-1',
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

  final goldenScreens = <(String name, Widget Function() builder)>[
    (
      'home',
      () => const KidsHomeScreen(
            seasonalDecorationsOverride: false,
            seasonalBrandingOverride: true,
          )
    ),
    ('lessons', () => const LessonsScreen()),
    (
      'module_lessons',
      () => const ModuleLessonsScreen(moduleId: 'module-g1-p1')
    ),
    ('lesson_reader', () => const LessonReaderScreen(lessonId: 'lesson-k4-01')),
    ('exercise', () => const ExerciseScreen()),
    ('ai_tutor', () => const ZiyoTutorScreen()),
    ('leaderboard', () => const LeaderboardScreen()),
    // Freeze the local calendar on the Saturday in the existing golden.
    ('profile', () => ProfileScreen(today: DateTime(2026, 12, 19))),
    ('pro', () => const MathCityProScreen(seasonalBrandingOverride: true)),
    ('ad_popup', () => Scaffold(body: DynamicAdPopupDialog(item: adSample))),
    ('login', () => const LoginScreen(seasonalBrandingOverride: true)),
  ];

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  group('Phone Golden Baseline (< 600px)', () {
    for (final spec in phoneSpecs) {
      for (final screen in goldenScreens) {
        testWidgets('${screen.$1} at ${spec.$1}px matches golden baseline',
            (tester) async {
          tester.view.physicalSize = spec.$2;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer(
            overrides: [
              weeklyActivityProvider.overrideWith(
                (ref) => _GoldenWeeklyActivityNotifier(),
              ),
            ],
          );
          if (screen.$1 == 'ai_tutor') useEligibleAccount(container);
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
                  child: RepaintBoundary(
                    child: screen.$2(),
                  ),
                ),
              ),
            ),
          );
          if (screen.$1 == 'ai_tutor') {
            await tester.runAsync(
              () => precacheImage(
                const AssetImage('assets/images/ai_ustoz_logo.png'),
                tester.element(find.byType(MaterialApp)),
              ),
            );
          }
          if (screen.$1 == 'home') {
            await tester.runAsync(() async {
              final ctx = tester.element(find.byType(MaterialApp));
              await precacheImage(const AssetImage(AppBranding.newYearMark), ctx);
              await precacheImage(
                  const AssetImage('assets/coins/gold_coin.png'), ctx);
              await precacheImage(
                  const AssetImage('assets/images/ai_ustoz_logo.png'), ctx);
            });
          }
          await tester.pump(const Duration(seconds: 1));
          container.read(studentProvider.notifier).stopHeartbeat();

          if (screen.$1 == 'home') {
            expect(
              find.byWidgetPredicate(
                (widget) =>
                    widget is Image &&
                    widget.image is AssetImage &&
                    (widget.image as AssetImage).assetName ==
                        AppBranding.newYearMark,
              ),
              findsOneWidget,
            );
          }
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(RepaintBoundary).first,
            matchesGoldenFile('goldens/phone/${screen.$1}_${spec.$1}.png'),
          );

          await tester.pumpWidget(const SizedBox.shrink());
          disposed = true;
          container.dispose();
          await tester.pump(const Duration(seconds: 1));
        });
      }

      testWidgets(
          'support at ${spec.$1}px preserves phone geometry and zero overflow',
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
        final headerRect = tester.getRect(find.text('MathCity Support'));
        final inputRect = tester.getRect(find.byType(TextField));
        // Full phone width input bar & top bar preserved (<600px path)
        expect(inputRect.width, greaterThan(130));
        expect(headerRect.top, lessThan(120));
      });
    }
  });
}

class _GoldenWeeklyActivityNotifier extends WeeklyActivityNotifier {
  _GoldenWeeklyActivityNotifier() {
    const weekdays = [
      ('Du', 'Dushanba'),
      ('Se', 'Seshanba'),
      ('Ch', 'Chorshanba'),
      ('Pa', 'Payshanba'),
      ('Ju', 'Juma'),
      ('Sh', 'Shanba'),
      ('Ya', 'Yakshanba'),
    ];
    state = WeeklyActivityState(
      data: WeeklyActivityData(
        days: [
          for (var index = 0; index < weekdays.length; index++)
            ActivityDayItem(
              date: '',
              weekday: weekdays[index].$1,
              weekdayName: weekdays[index].$2,
              isToday: index == 4,
              isFuture: index > 4,
            ),
        ],
      ),
    );
  }

  @override
  Future<void> loadActivity() async {}
}

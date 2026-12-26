@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/theme/seasonal_theme.dart';
import 'package:mathcity_ai/core/widgets/coin_badge.dart';
import 'package:mathcity_ai/core/widgets/new_year_decor.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/pro_lessons/components/pro_lessons_card.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:mathcity_ai/shared/providers/weekly_activity_provider.dart';
import 'package:mathcity_ai/shared/models/weekly_activity_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final nunito = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Nunito-Bold.ttf'));
    await nunito.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Seasonal New Year Home decor', () {
    test('season is inclusive from December 1 through January 15', () {
      expect(
        SeasonalTheme.isWithinNewYearSeason(DateTime(2026, 12, 1)),
        isTrue,
      );
      expect(
        SeasonalTheme.isWithinNewYearSeason(DateTime(2026, 12, 31)),
        isTrue,
      );
      expect(SeasonalTheme.isWithinNewYearSeason(DateTime(2027, 1, 1)), isTrue);
      expect(
        SeasonalTheme.isWithinNewYearSeason(DateTime(2027, 1, 15)),
        isTrue,
      );
      expect(
        SeasonalTheme.isWithinNewYearSeason(DateTime(2026, 11, 30)),
        isFalse,
      );
      expect(
        SeasonalTheme.isWithinNewYearSeason(DateTime(2027, 1, 16)),
        isFalse,
      );
    });

    testWidgets('premium card stays within 360dp at 2x text scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(2),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  NewYearCoinOverlay(
                    enabled: true,
                    reduceMotion: true,
                    compact: true,
                    child: const CoinBadge(count: 780, size: 22),
                  ),
                  const SizedBox(height: 16),
                  const ProLessonsCard(
                    isPro: false,
                    seasonalDecorationsEnabled: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));

      expect(tester.takeException(), isNull);
      expect(find.text('780'), findsOneWidget);
      expect(find.text('PREMIUM DARSLAR'), findsOneWidget);
      expect(find.text('Max talab qilinadi'), findsOneWidget);
      expect(find.text('Max olish'), findsOneWidget);
      expect(find.byType(NewYearSantaHat), findsOneWidget);
      expect(find.byType(NewYearDecorCanvas), findsNWidgets(2));
      // Reduced motion renders both decoration painters from their static frame.
      final canvases = tester.widgetList<NewYearDecorCanvas>(
        find.byType(NewYearDecorCanvas),
      );
      expect(canvases.every((canvas) => !canvas.animate), isTrue);
    });

    testWidgets('disabled flag leaves the premium card and coin undecorated', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                NewYearCoinOverlay(
                  enabled: false,
                  reduceMotion: false,
                  compact: false,
                  child: CoinBadge(count: 780, size: 22),
                ),
                ProLessonsCard(isPro: false, seasonalDecorationsEnabled: false),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('780'), findsOneWidget);
      expect(find.text('Max olish'), findsOneWidget);
      expect(find.byType(NewYearSantaHat), findsNothing);
      expect(find.byType(NewYearDecorCanvas), findsNothing);
    });

    testWidgets('coin overlay does not block its existing tap target', (
      tester,
    ) async {
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: GestureDetector(
                key: const Key('coin-tap-target'),
                onTap: () => tapped = true,
                child: const NewYearCoinOverlay(
                  enabled: true,
                  reduceMotion: true,
                  compact: true,
                  child: CoinBadge(count: 780, size: 22),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('coin-tap-target')));
      await tester.pump();

      expect(tapped, isTrue);
    });

    for (final scenario in [(true, 'on'), (false, 'off')]) {
      testWidgets('premium and coin preview matches ${scenario.$2} golden', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 300);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final key = Key('newyear-preview-${scenario.$2}');

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(fontFamily: 'Nunito'),
            home: Scaffold(
              backgroundColor: const Color(0xFFF6F5FA),
              body: Center(
                child: SizedBox(
                  width: 328,
                  child: RepaintBoundary(
                    key: key,
                    child: MediaQuery(
                      data: const MediaQueryData(disableAnimations: true),
                      child: TickerMode(
                        enabled: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: NewYearCoinOverlay(
                                enabled: scenario.$1,
                                reduceMotion: true,
                                compact: true,
                                child: const CoinBadge(count: 780, size: 22),
                              ),
                            ),
                            const SizedBox(height: 12),
                            ProLessonsCard(
                              isPro: false,
                              seasonalDecorationsEnabled: scenario.$1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        await expectLater(
          find.byKey(key),
          matchesGoldenFile('goldens/newyear/premium_360_${scenario.$2}.png'),
        );
      });
    }

    for (final enabled in [true, false]) {
      testWidgets(
          'KidsHomeScreen seasonal override $enabled reaches both chips', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 1500);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              studentProvider.overrideWith(
                (ref) => StudentNotifier()..setStudentForTest(_testStudent()),
              ),
              weeklyActivityProvider.overrideWith(
                (ref) => _IdleWeeklyActivityNotifier(),
              ),
            ],
            child: MaterialApp(
              home: KidsHomeScreen(seasonalDecorationsOverride: enabled),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('780'), findsOneWidget);
        expect(find.text('PREMIUM DARSLAR'), findsOneWidget);
        expect(find.text('Max olish'), findsOneWidget);
        expect(find.byType(NewYearDecorCanvas), findsNWidgets(enabled ? 2 : 0));
        expect(find.byType(NewYearSantaHat), findsNWidgets(enabled ? 1 : 0));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    }
  });
}

StudentModel _testStudent() => StudentModel(
      id: 'newyear-test-student',
      email: 'newyear-test@example.test',
      displayName: 'Ali',
      age: 10,
      mode: 'KIDS',
      grade: 4,
      level: 1,
      cityLevel: 1,
      coinBalance: 780,
      totalXP: 240,
      plan: 'FREE',
      subscription: SubscriptionModel(
        status: 'FREE_TRIAL_ACTIVE',
        trialDaysRemaining: 1,
        isProActive: false,
        isMaxActive: false,
        plan: 'FREE',
        planName: 'Bepul sinov',
        priceMonthlyUzs: 0,
        coinMultiplier: 1,
      ),
    );

class _IdleWeeklyActivityNotifier extends WeeklyActivityNotifier {
  _IdleWeeklyActivityNotifier() {
    state = WeeklyActivityState(data: WeeklyActivityData.empty());
  }

  @override
  Future<void> loadActivity() async {}
}

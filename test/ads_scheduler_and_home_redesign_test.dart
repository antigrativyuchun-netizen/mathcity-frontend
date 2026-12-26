import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/widgets/ad_platform_bridge.dart';
import 'package:mathcity_ai/core/widgets/ad_scheduler.dart';
import 'package:mathcity_ai/core/widgets/announcement_popup.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/home/widgets/home_redesign_widgets.dart';
import 'package:mathcity_ai/features/home/widgets/weekly_streak_card.dart';
import 'package:mathcity_ai/shared/models/weekly_activity_model.dart';
import 'package:mathcity_ai/shared/providers/weekly_activity_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestWeeklyNotifier extends WeeklyActivityNotifier {
  _TestWeeklyNotifier(WeeklyActivityData initial) {
    state = WeeklyActivityState(data: initial, isLoading: false);
  }

  @override
  Future<void> loadActivity() async {}

  @override
  Future<void> refresh() async {}
}

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    clearInMemorySessionStorage();
  });

  group('AdSessionScheduler Rules', () {
    test('enforces delay, 15m repeat after close, max 2/session, pause & learning-route defer',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final scheduler = AdSessionScheduler();
      const dateStr = '2026-12-02';
      const userId = 'u_test_1';

      final adHigh = AnnouncementItem(
        id: 'ad_high',
        type: 'AD',
        title: 'High Priority Ad',
        text: 'Promo',
        priority: 20,
        delaySeconds: 10,
        maxShowsPerSession: 2,
        repeatIntervalMinutes: 15,
        maxDailyShows: 3,
      );

      final adLow = AnnouncementItem(
        id: 'ad_low',
        type: 'ANNOUNCEMENT',
        title: 'Low Priority Ad',
        text: 'Info',
        priority: 5,
        delaySeconds: 0,
        maxShowsPerSession: 2,
        repeatIntervalMinutes: 15,
      );

      // Before delay for adHigh, only adLow (delay 0) is ready
      final initial = scheduler.selectReadyAd(
        candidates: [adLow, adHigh],
        userId: userId,
        isUserPro: false,
        prefs: prefs,
        dateStr: dateStr,
        currentRoute: '/kids/home',
      );
      expect(initial?.id, 'ad_low');

      // Advance 10 active seconds -> adHigh becomes ready and wins by priority
      scheduler.tickSecond(10);
      // Blocked while on learning route
      expect(
        scheduler.selectReadyAd(
          candidates: [adHigh],
          userId: userId,
          isUserPro: false,
          prefs: prefs,
          dateStr: dateStr,
          currentRoute: '/kids/exercise',
        ),
        isNull,
      );

      // Returning to home screen immediately serves deferred adHigh (1st show)
      final firstShow = scheduler.selectReadyAd(
        candidates: [adHigh],
        userId: userId,
        isUserPro: false,
        prefs: prefs,
        dateStr: dateStr,
        currentRoute: '/kids/home',
      );
      expect(firstShow?.id, 'ad_high');

      await scheduler.markAdShown(
        ad: adHigh,
        userId: userId,
        prefs: prefs,
        dateStr: dateStr,
      );
      expect(scheduler.getSessionShowCount(userId, 'ad_high'), 1);

      // While paused in background, ticks do NOT advance repeat timer
      scheduler.isPaused = true;
      scheduler.tickSecond(900);
      scheduler.isPaused = false;
      expect(
        scheduler.selectReadyAd(
          candidates: [adHigh],
          userId: userId,
          isUserPro: false,
          prefs: prefs,
          dateStr: dateStr,
          currentRoute: '/kids/home',
        ),
        isNull,
      );

      // Advance 15 minutes (900s) of active time -> 2nd show allowed
      scheduler.tickSecond(900);
      final secondShow = scheduler.selectReadyAd(
        candidates: [adHigh],
        userId: userId,
        isUserPro: false,
        prefs: prefs,
        dateStr: dateStr,
        currentRoute: '/kids/home',
      );
      expect(secondShow?.id, 'ad_high');

      await scheduler.markAdShown(
        ad: adHigh,
        userId: userId,
        prefs: prefs,
        dateStr: dateStr,
      );
      expect(scheduler.getSessionShowCount(userId, 'ad_high'), 2);

      // Even after another 20 active minutes, 3rd show in same session is blocked!
      scheduler.tickSecond(1200);
      expect(
        scheduler.selectReadyAd(
          candidates: [adHigh],
          userId: userId,
          isUserPro: false,
          prefs: prefs,
          dateStr: dateStr,
          currentRoute: '/kids/home',
        ),
        isNull,
      );
    });
  });

  group('DynamicAdPopupDialog UI', () {
    testWidgets('keeps a close action even when the campaign tries to hide it',
        (tester) async {
      final ad = AnnouncementItem(
        id: 'popup_1',
        type: 'AD',
        title: 'Yangi Reklama',
        text: 'Matematikadan katta yutuq',
        buttonText: 'Ko‘rish',
        buttonRoute: '/kids/pro',
        showCloseButton: false,
        animationType: 'bottom_sheet',
        autoCloseSeconds: 0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DynamicAdPopupDialog(item: ad),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Yangi Reklama'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    });
  });

  group('WeeklyStreakCard & KidsHomeScreen Redesign', () {
    testWidgets('WeeklyStreakCard never shows X icon on past missed days',
        (tester) async {
      final data = WeeklyActivityData(
        days: [
          ActivityDayItem(
            date: '2026-11-30',
            weekday: 'Du',
            weekdayName: 'Dushanba',
            level: ActivityLevel.none,
          ),
          ActivityDayItem(
            date: '2026-12-01',
            weekday: 'Se',
            weekdayName: 'Seshanba',
            score: 30,
            lessonsCompleted: 1,
            level: ActivityLevel.high,
          ),
          ActivityDayItem(
            date: '2026-12-02',
            weekday: 'Ch',
            weekdayName: 'Chorshanba',
            level: ActivityLevel.none,
            isToday: true,
          ),
        ],
        currentStreak: 1,
      );

      final container = ProviderContainer(
        overrides: [
          weeklyActivityProvider.overrideWith((_) => _TestWeeklyNotifier(data)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: WeeklyStreakCard(colors: AppThemeColors.light),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('1 kunlik seriya'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    });

    testWidgets('KidsHomeScreen renders new block order without overflow at 360px Dark Mode',
        (tester) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.dark,
            home: const KidsHomeScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
      expect(find.text('PRO olish'), findsOneWidget);
      expect(find.text('Premium darslar'), findsOneWidget);
      final aiCardTitle = find.descendant(
        of: find.byType(HomeAiAndTasksGrid),
        matching: find.text('Mashqlar'),
      );
      expect(aiCardTitle, findsOneWidget);
      expect(find.text('Bugungi vazifalar'), findsOneWidget);
      expect(find.text('Misollar ishlash'), findsOneWidget);

      final proTop = tester.getTopLeft(find.text('Premium darslar')).dy;
      final ratingTop = tester.getTopLeft(find.text('Reyting').first).dy;
      final aiTop = tester.getTopLeft(aiCardTitle).dy;
      final exerciseTop = tester.getTopLeft(find.text('Misollar ishlash')).dy;

      expect(proTop < ratingTop, isTrue);
      expect(ratingTop < aiTop, isTrue);
      expect(aiTop < exerciseTop, isTrue);
    });
  });
}

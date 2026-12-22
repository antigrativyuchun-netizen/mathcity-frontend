import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/storage/storage_service.dart';
import 'package:mathcity_ai/core/theme/games_pro_theme.dart';
import 'package:mathcity_ai/features/daily_rewards/daily_rewards_service.dart';
import 'package:mathcity_ai/features/daily_rewards/daily_rewards_sheet.dart';
import 'package:mathcity_ai/features/daily_tasks/daily_tasks_screen.dart';
import 'package:mathcity_ai/features/games/games_hub_screen.dart';
import 'package:mathcity_ai/features/onboarding/welcome_screen.dart';
import 'package:mathcity_ai/features/settings/tariflar_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

StudentModel _buildTestStudent({
  String id = 'u-test-1',
  String planType = 'FREE',
  String status = 'ACTIVE',
  int totalXP = 100,
  int coins = 25,
}) {
  final futureIso = DateTime.now()
      .add(const Duration(days: 30))
      .toIso8601String();
  final isPaid = planType == 'PRO' || planType == 'MAX';
  return StudentModel.fromJson({
    'id': id,
    'displayName': 'Test Oquvchi',
    'username': 'test_oquvchi',
    'grade': 5,
    'coinBalance': coins,
    'totalXP': totalXP,
    'level': 2,
    'plan': planType,
    'planExpiresAt': isPaid ? futureIso : null,
    'subscription': {
      'plan': planType,
      'status': isPaid ? 'PRO_ACTIVE' : status,
      'trialDaysRemaining': status.contains('TRIAL') ? 15 : 0,
      'isProActive': isPaid,
      'isMaxActive': planType == 'MAX',
      'proExpiresAt': isPaid ? futureIso : null,
    },
  });
}

class _StubStudentNotifier extends StudentNotifier {
  _StubStudentNotifier(StudentModel? initialStudent) {
    state = StudentState(student: initialStudent);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('New Year 2027 — Tiered Daily Tasks (FREE=3, PRO=6, MAX=10)', () {
    test('dailyTaskQuotaForPlan and fallback catalog counts match spec', () {
      expect(dailyTaskQuotaForPlan('FREE'), 3);
      expect(dailyTaskQuotaForPlan('PRO'), 6);
      expect(dailyTaskQuotaForPlan('MAX'), 10);

      final freeTasks = buildFallbackDailyMissionsForPlan('FREE');
      final proTasks = buildFallbackDailyMissionsForPlan('PRO');
      final maxTasks = buildFallbackDailyMissionsForPlan('MAX');

      expect(freeTasks.length, 3);
      expect(proTasks.length, 6);
      expect(maxTasks.length, 10);

      // Unique keys and real positive rewards
      expect(maxTasks.map((t) => t['key']).toSet().length, 10);
      for (final task in maxTasks) {
        expect((task['rewardXP'] as int) > 0, isTrue);
        expect((task['rewardCoins'] as int) >= 0, isTrue);
        expect(task['isCompleted'], isFalse);
        expect(task['isClaimed'], isFalse);
      }
    });

    testWidgets('DailyTasksScreen displays 3 for FREE, 6 for PRO, 10 for MAX',
        (tester) async {
      tester.view.physicalSize = const Size(412, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      for (final entry in [
        (plan: 'FREE', expected: '0 / 3 bajarildi', label: 'FREE • 3 ta vazifa'),
        (plan: 'PRO', expected: '0 / 6 bajarildi', label: 'PRO • 6 ta vazifa'),
        (plan: 'MAX', expected: '0 / 10 bajarildi', label: 'MAX • 10 ta vazifa'),
      ]) {
        final student = _buildTestStudent(planType: entry.plan);
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('scope_${entry.plan}'),
            overrides: [
              studentProvider.overrideWith((_) => _StubStudentNotifier(student)),
            ],
            child: MaterialApp(
              home: DailyTasksScreen(key: ValueKey('tasks_${entry.plan}')),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text(entry.expected), findsOneWidget);
        expect(find.text(entry.label), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('New Year 2027 — Daily Rewards Schedule, Claim, Reset & 2x PRO', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('7-day XP schedule matches exact curve and Free Trial gets 1x', () {
      expect(DailyRewardsStatus.baseXpSchedule, [35, 70, 105, 105, 140, 175, 210]);

      final freeTrialStudent = _buildTestStudent(
        planType: 'FREE',
        status: 'FREE_TRIAL_ACTIVE',
      );
      final trialFallback = DailyRewardsStatus.fallback(
        student: freeTrialStudent,
        serverSupported: true,
      );
      expect(trialFallback.isProActive, isFalse);
      expect(trialFallback.multiplier, 1);
      expect(trialFallback.days[0].effectiveXp, 35);
      expect(trialFallback.days[6].effectiveXp, 210);

      final paidProStudent = _buildTestStudent(
        planType: 'PRO',
        status: 'ACTIVE',
      );
      final proFallback = DailyRewardsStatus.fallback(
        student: paidProStudent,
        serverSupported: true,
      );
      expect(proFallback.isProActive, isTrue);
      expect(proFallback.multiplier, 2);
      expect(proFallback.days[0].effectiveXp, 70);
      expect(proFallback.days[6].effectiveXp, 420);
    });

    test('Day 7 wraps to Day 1 and missed day resets to Day 1', () {
      final wrapped = DailyRewardsStatus.fromJson({
        'serverDate': '2026-12-26',
        'claimedToday': false,
        'canClaimToday': true,
        'currentDay': 1,
        'cycleNumber': 2,
        'streakCount': 7,
        'longestStreak': 7,
        'tier': 'FREE',
        'isProActive': false,
        'multiplier': 1,
      });
      expect(wrapped.currentDay, 1);
      expect(wrapped.cycleNumber, 2);
      expect(wrapped.days[0].isToday, isTrue);
      expect(wrapped.days[0].isClaimed, isFalse);

      final missedReset = DailyRewardsStatus.fromJson({
        'serverDate': '2026-12-28',
        'claimedToday': false,
        'canClaimToday': true,
        'currentDay': 1,
        'cycleNumber': 2,
        'streakCount': 0,
        'longestStreak': 7,
        'tier': 'FREE',
        'isProActive': false,
        'multiplier': 1,
      });
      expect(missedReset.currentDay, 1);
      expect(missedReset.streakCount, 0);
    });

    test('Auto-show gate fires once per day and resets on next serverDate',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(dailyRewardsProvider.notifier);

      expect(await notifier.shouldAutoShowToday('u-1', '2026-12-19'), isTrue);
      await notifier.markAutoShownForDate('u-1', '2026-12-19');
      expect(await notifier.shouldAutoShowToday('u-1', '2026-12-19'), isFalse);
      // Next day -> shows again
      expect(await notifier.shouldAutoShowToday('u-1', '2026-12-20'), isTrue);
    });

    test('Claim updates student XP once and duplicate claim adds 0 XP',
        () async {
      final student = _buildTestStudent(id: 'u-xp-1', totalXP: 100);
      final container = ProviderContainer(
        overrides: [
          studentProvider.overrideWith((_) => _StubStudentNotifier(student)),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(dailyRewardsProvider.notifier);
      int claimCallCount = 0;

      notifier.fetchOverride = () async => {
            'serverDate': '2026-12-19',
            'claimedToday': claimCallCount > 0,
            'canClaimToday': claimCallCount == 0,
            'currentDay': 1,
            'cycleNumber': 1,
            'streakCount': claimCallCount > 0 ? 1 : 0,
            'longestStreak': 1,
            'tier': 'FREE',
            'isProActive': false,
            'multiplier': 1,
            'todayClaimedXp': claimCallCount > 0 ? 35 : 0,
          };

      notifier.claimOverride = (idemKey) async {
        claimCallCount++;
        final first = claimCallCount == 1;
        return {
          'claimed': first,
          'alreadyClaimed': !first,
          'awardedXp': first ? 35 : 0,
          'newTotalXP': 135,
          'newLevel': 2,
          'streakCount': 1,
          'longestStreak': 1,
          'status': {
            'serverDate': '2026-12-19',
            'claimedToday': true,
            'canClaimToday': false,
            'currentDay': 1,
            'cycleNumber': 1,
            'streakCount': 1,
            'longestStreak': 1,
            'tier': 'FREE',
            'isProActive': false,
            'multiplier': 1,
            'todayClaimedXp': 35,
          },
        };
      };

      await notifier.loadStatus(force: true);
      final firstResult = await notifier.claimToday();
      expect(firstResult.success, isTrue);
      expect(firstResult.alreadyClaimed, isFalse);
      expect(firstResult.awardedXp, 35);
      expect(container.read(studentProvider).student?.totalXP, 135);

      // Re-claim attempt on same day / after restart
      final dupResult = await notifier.claimToday();
      expect(dupResult.success, isTrue);
      expect(dupResult.alreadyClaimed, isTrue);
      expect(dupResult.awardedXp, 0);
      expect(container.read(studentProvider).student?.totalXP, 135);
    });

    testWidgets('DailyRewardsScreen renders Christmas copy with zero "Ibrat" text',
        (tester) async {
      tester.view.physicalSize = const Size(412, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final student = _buildTestStudent(planType: 'FREE');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith((_) => _StubStudentNotifier(student)),
          ],
          child: const MaterialApp(home: DailyRewardsScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Yangi yil mukofotlari!'), findsWidgets);
      expect(
        find.text('Har kuni qayting va sovg‘alaringizni qo‘lga kiriting!'),
        findsOneWidget,
      );
      expect(find.textContaining('KUNLIK SERIYA'), findsOneWidget);
      expect(find.text('2x mukofotlar — MathCity PRO'), findsOneWidget);
      expect(
        find.text('PRO bilan 2 barobar ko‘proq XP va Coin oling!'),
        findsOneWidget,
      );
      expect(find.textContaining('Ibrat'), findsNothing);
      expect(find.text('+35 XP'), findsOneWidget);
      expect(find.text('+210 XP'), findsOneWidget);
      expect(find.text('🎁 Mukofotni olish'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'DailyRewardsScreen shows exact 2x XP schedule (+70..+420) for PRO users',
        (tester) async {
      tester.view.physicalSize = const Size(412, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final proStudent = _buildTestStudent(planType: 'PRO');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider
                .overrideWith((_) => _StubStudentNotifier(proStudent)),
          ],
          child: const MaterialApp(home: DailyRewardsScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('+70 XP'), findsOneWidget);
      expect(find.text('+140 XP'), findsOneWidget);
      expect(find.text('+210 XP'), findsNWidgets(2));
      expect(find.text('+280 XP'), findsOneWidget);
      expect(find.text('+350 XP'), findsOneWidget);
      expect(find.text('+420 XP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'DailyRewardsDialog renders cleanly across phone/tablet/desktop in Light & Dark',
        (tester) async {
      final sizes = [
        const Size(320, 740),
        const Size(390, 844),
        const Size(768, 1024),
        const Size(1280, 800),
      ];
      final student = _buildTestStudent(planType: 'FREE');

      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final size in sizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                studentProvider
                    .overrideWith((_) => _StubStudentNotifier(student)),
              ],
              child: MaterialApp(
                theme: ThemeData(brightness: brightness),
                home: Scaffold(
                  body: DailyRewardsDialog(isAutoLaunch: false),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow/error at $size ($brightness)',
          );
        }
      }
      addTearDown(tester.view.resetPhysicalSize);
    });

    testWidgets('DailyRewardsDialog shows claimed CTA after claiming today',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final student = _buildTestStudent(planType: 'PRO');
      final container = ProviderContainer(
        overrides: [
          studentProvider.overrideWith((_) => _StubStudentNotifier(student)),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(dailyRewardsProvider.notifier);
      notifier.fetchOverride = () async => {
            'serverDate': '2026-12-21',
            'claimedToday': true,
            'canClaimToday': false,
            'streakCount': 3,
            'longestStreak': 3,
            'currentDay': 3,
            'cycleNumber': 1,
            'tier': 'PRO',
            'isProActive': true,
            'multiplier': 2,
            'todayClaimedXp': 210,
            'days': List.generate(7, (i) {
              final d = i + 1;
              final base = DailyRewardsStatus.scheduleForDay(d);
              return {
                'day': d,
                'title': '$d-kun',
                'baseXp': base,
                'multiplier': 2,
                'effectiveXp': base * 2,
                'isClaimed': d <= 3,
                'isToday': false,
                'isLocked': d > 3,
              };
            }),
          };
      await notifier.loadStatus(force: true);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: DailyRewardsDialog()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('3 KUNLIK SERIYA'), findsOneWidget);
      expect(find.text('✓ Bugungi mukofot olindi'), findsOneWidget);
      expect(find.text('🎁 Mukofotni olish'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('New Year 2027 — Welcome, Games Assets & Responsive Checks', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('WelcomeScreen renders 2027 copy, buttons, and marks seen',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: WelcomeScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Yangi yil — yangi bilimlar!'), findsOneWidget);
      expect(
        find.text(
          '2027-yilda matematikani MathCity AI bilan oson va qiziqarli o‘rganing!',
        ),
        findsOneWidget,
      );
      expect(find.text('Boshlash'), findsOneWidget);
      expect(find.text('Hisobga kirish'), findsOneWidget);
      expect(find.text('Ro‘yxatdan o‘tish'), findsOneWidget);
      expect(find.textContaining('Google'), findsOneWidget);
      expect(await StorageService.hasSeenWelcome(), isFalse);
      await StorageService.markWelcomeSeen();
      expect(await StorageService.hasSeenWelcome(), isTrue);
      expect(tester.takeException(), isNull);
    });

    test('All 9 unique game PNG assets exist and decode cleanly in bundle',
        () async {
      const assets = [
        GamesProTheme.tenglamaTarozisiAsset,
        GamesProTheme.kasrPitsaAsset,
        GamesProTheme.qonuniyatDetektiviAsset,
        GamesProTheme.arqonTortishAsset,
        GamesProTheme.tezkorHisobAsset,
        GamesProTheme.xotiraKartalariAsset,
        GamesProTheme.raqamlarLabirintiAsset,
        GamesProTheme.matematikDuelAsset,
        GamesProTheme.uyQurishAsset,
      ];
      // Strictly unique per game
      expect(assets.toSet().length, 9);

      for (final asset in assets) {
        final data = await rootBundle.load(asset);
        expect(data.lengthInBytes, greaterThan(1024), reason: asset);
      }
    });

    testWidgets(
        'GamesHubScreen and TariflarScreen render cleanly on 320px and 1280px',
        (tester) async {
      for (final size in [const Size(320, 844), const Size(1280, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: GamesHubScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Math Games'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: TariflarScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Tariflar va Obuna'), findsOneWidget);
        expect(find.textContaining('Yangi yil 2027'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      tester.view.resetPhysicalSize();
    });
  });
}

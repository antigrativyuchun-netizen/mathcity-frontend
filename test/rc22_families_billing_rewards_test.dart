import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:mathcity_ai/features/daily_rewards/daily_rewards_service.dart';
import 'package:mathcity_ai/features/daily_rewards/daily_rewards_sheet.dart';
import 'package:mathcity_ai/features/home/widgets/home_redesign_widgets.dart';
import 'package:mathcity_ai/features/pro_lessons/components/pro_banner.dart';
import 'package:mathcity_ai/features/pro_lessons/components/pro_lessons_card.dart';
import 'package:mathcity_ai/features/profile/widgets/profile_subscription_card.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/features/settings/tariflar_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

StudentModel _freeStudent() {
  return StudentModel.fromJson({
    'id': 'u-rc22-free',
    'email': 'rc22@example.test',
    'fullName': 'Test Oquvchi',
    'username': 'rc22_user',
    'role': 'STUDENT',
    'grade': 5,
    'plan': 'FREE',
    'coinBalance': 50,
    'totalXP': 100,
    'subscription': {'plan': 'FREE', 'status': 'ACTIVE'},
  });
}

void main() {
  group('RC22 Option 1 — Free Families build hides all purchases', () {
    test('FamiliesPolicy.hidePurchases is true by default', () {
      expect(FamiliesPolicy.hidePurchases, isTrue);
    });

    testWidgets('HomeProHeaderBadge hides PRO olish for FREE user',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: HomeProHeaderBadge(isPro: false, plan: 'FREE'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('PRO olish'), findsNothing);
    });

    testWidgets('ProLessonsCard hides Max olish and lock badge for FREE user',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProLessonsCard(
              isPro: false,
              seasonalDecorationsEnabled: false,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Max olish'), findsNothing);
      expect(find.text('Max talab qilinadi'), findsNothing);
      expect(find.text('Davom ettirish'), findsOneWidget);
    });

    testWidgets('ProBanner renders empty', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProBanner(onGetPro: () {}),
          ),
        ),
      );
      expect(find.text('Max olish'), findsNothing);
      expect(find.text('Premium darslarni oching'), findsNothing);
    });

    testWidgets('ProfileSubscriptionCard hides purchase CTAs and restore text',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ProfileSubscriptionCard(studentOverride: _freeStudent()),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Xaridlarni tiklash'), findsNothing);
      expect(find.textContaining('Google Play orqali'), findsNothing);
      expect(find.text("Premium'ga o'tish"), findsNothing);
      expect(find.text('Barcha darslar bepul ochiq'), findsOneWidget);
    });

    testWidgets('MathCityProScreen shows free Families card with no purchases',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
            ),
          ],
          child: const MaterialApp(
            home: MathCityProScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Barcha darslar bepul ochiq'), findsOneWidget);
      expect(find.textContaining('Max olish'), findsNothing);
      expect(find.textContaining('Pro olish'), findsNothing);
      expect(find.textContaining('Google Play orqali'), findsNothing);
      expect(find.textContaining('Xaridlarni tiklash'), findsNothing);
    });

    testWidgets('TariflarScreen shows free Families card with no restore text',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
            ),
          ],
          child: const MaterialApp(
            home: TariflarScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Barcha darslar bepul ochiq'), findsOneWidget);
      expect(find.textContaining('Xaridlarni tiklash'), findsNothing);
      expect(find.textContaining('Pro tarifiga o‘tish'), findsNothing);
    });
  });

  group('RC22 Daily Rewards — strict 24h server countdown', () {
    test('parses serverTime, nextClaimAt, and remainingSeconds cleanly', () {
      final status = DailyRewardsStatus.fromJson({
        'serverDate': '2026-12-26',
        'serverTime': '2026-12-26T10:00:00Z',
        'lastClaimAt': '2026-12-26T08:00:00Z',
        'nextClaimAt': '2026-12-27T08:00:00Z',
        'claimedToday': true,
        'canClaimToday': false,
        'currentDay': 2,
        'streakCount': 2,
        'longestStreak': 4,
        'tier': 'FREE',
        'multiplier': 1,
      });

      expect(status.claimedToday, isTrue);
      expect(status.canClaimToday, isFalse);
      expect(status.remainingSeconds, 22 * 3600);
      expect(status.formattedRemainingTime, startsWith('22:00:'));
    });

    test('formatSeconds handles zero, negative, and multi-hour values', () {
      expect(DailyRewardsStatus.formatSeconds(-10), '00:00:00');
      expect(DailyRewardsStatus.formatSeconds(0), '00:00:00');
      expect(DailyRewardsStatus.formatSeconds(3661), '01:01:01');
      expect(DailyRewardsStatus.formatSeconds(86399), '23:59:59');
    });

    testWidgets('DailyRewardsPanelContent displays countdown and hides PRO CTA',
        (tester) async {
      final notifier = DailyRewardsNotifier(
        _FakeRef(_freeStudent()),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
            ),
            dailyRewardsProvider.overrideWith((ref) {
              final n = DailyRewardsNotifier(ref);
              n.state = DailyRewardsState(
                status: DailyRewardsStatus.fromJson({
                  'serverDate': '2026-12-26',
                  'serverTime': '2026-12-26T10:00:00Z',
                  'nextClaimAt': '2026-12-27T09:30:00Z',
                  'remainingSeconds': 23 * 3600 + 30 * 60,
                  'claimedToday': true,
                  'canClaimToday': false,
                  'currentDay': 2,
                  'streakCount': 2,
                  'longestStreak': 2,
                  'tier': 'FREE',
                  'multiplier': 1,
                }),
              );
              return n;
            }),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: DailyRewardsPanelContent(
                  onClose: () {},
                  showGarland: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(notifier.state.isClaiming, isFalse);
      expect(find.textContaining('Keyingi mukofotgacha: 23:'), findsOneWidget);
      expect(find.text('2x mukofotlar — MathCity PRO'), findsNothing);
      expect(find.text('✓ Bugungi mukofot olindi'), findsOneWidget);
    });
  });
}

class _FakeRef implements Ref<Object?> {
  final StudentModel student;
  _FakeRef(this.student);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

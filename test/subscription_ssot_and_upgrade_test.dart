import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/subscription/subscription_service.dart';
import 'package:mathcity_ai/features/daily_rewards/daily_rewards_service.dart';
import 'package:mathcity_ai/features/daily_rewards/daily_rewards_sheet.dart';
import 'package:mathcity_ai/features/profile/widgets/profile_subscription_card.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

StudentModel _studentWithExpiry({
  required String plan,
  required DateTime expiresAtUtc,
  DateTime? startedAtUtc,
  bool autoRenewing = true,
  String status = 'PRO_ACTIVE',
  String? subscriptionState,
}) {
  return StudentModel.fromJson({
    'id': 'u-ssot-1',
    'displayName': 'Mirzobek',
    'username': 'mirzobek',
    'grade': 5,
    'plan': plan,
    'planExpiresAt': expiresAtUtc.toUtc().toIso8601String(),
    'subscription': {
      'plan': plan,
      'status': status,
      'subscriptionState': subscriptionState,
      'isProActive': plan == 'PRO' || plan == 'MAX',
      'isMaxActive': plan == 'MAX',
      'proExpiresAt': expiresAtUtc.toUtc().toIso8601String(),
      'startedAt': startedAtUtc?.toUtc().toIso8601String(),
      'autoRenewing': autoRenewing,
    },
  });
}

class _StubStudentNotifier extends StudentNotifier {
  _StubStudentNotifier(StudentModel? s) {
    state = StudentState(student: s);
  }
}

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();

  group('Single Source of Truth — Subscription Countdown & Timezone', () {
    test('Identical UTC expiry produces exact same days/hours/minutes (fixes 15 vs 16 bug)', () {
      final serverNow = DateTime.utc(2026, 12, 20, 6, 0, 0);
      final expiresAt = DateTime.utc(2027, 1, 4, 12, 24, 30);
      final startedAt = DateTime.utc(2026, 12, 5, 12, 24, 30);
      final student = _studentWithExpiry(
        plan: 'PRO',
        expiresAtUtc: expiresAt,
        startedAtUtc: startedAt,
        autoRenewing: true,
        subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
      );

      final snap = SubscriptionSnapshot.fromStudent(
        student,
        serverNowUtc: serverNow,
      );

      expect(snap.remainingDays, 15);
      expect(snap.remainingHours, 6);
      expect(snap.remainingMinutes, 24);
      expect(snap.formatCountdownFull(), '15 kun 6 soat 24 daqiqa qoldi');
      expect(snap.renewalOrExpiryLabel, 'Keyingi yangilanish: 04.01.2027');
      expect(snap.cycleProgress, closeTo(0.5089, 0.01));
    });

    test('Canceled subscription keeps access until expiry with Obuna tugashi label', () {
      final serverNow = DateTime.utc(2026, 12, 20, 20, 0, 0);
      // 2027-01-04 20:00 UTC == 2027-01-05 01:00 Asia/Tashkent (+05:00)
      final expiresAt = DateTime.utc(2027, 1, 4, 20, 0, 0);
      final student = _studentWithExpiry(
        plan: 'PRO',
        expiresAtUtc: expiresAt,
        autoRenewing: false,
        subscriptionState: 'SUBSCRIPTION_STATE_CANCELED',
      );

      final snap = SubscriptionSnapshot.fromStudent(
        student,
        serverNowUtc: serverNow,
      );

      expect(snap.isPro, isTrue);
      expect(snap.isCanceledUntilExpiry, isTrue);
      expect(snap.formattedExpiryDate, '05.01.2027');
      expect(snap.renewalOrExpiryLabel, 'Obuna tugashi: 05.01.2027');
    });

    test('FREE=1x, PRO=2x, MAX=5x multipliers in DailyRewardsStatus.fallback', () {
      final now = DateTime.utc(2026, 12, 20);
      final freeStudent = _studentWithExpiry(
        plan: 'FREE',
        expiresAtUtc: now.add(const Duration(days: 10)),
        status: 'FREE_TRIAL_ACTIVE',
      );
      final proStudent = _studentWithExpiry(
        plan: 'PRO',
        expiresAtUtc: now.add(const Duration(days: 10)),
        status: 'PRO_ACTIVE',
      );
      final maxStudent = _studentWithExpiry(
        plan: 'MAX',
        expiresAtUtc: now.add(const Duration(days: 10)),
        status: 'PRO_ACTIVE',
      );

      final freeStatus = DailyRewardsStatus.fallback(student: freeStudent, serverSupported: true);
      final proStatus = DailyRewardsStatus.fallback(student: proStudent, serverSupported: true);
      final maxStatus = DailyRewardsStatus.fallback(student: maxStudent, serverSupported: true);

      expect(freeStatus.multiplier, 1);
      expect(freeStatus.days[0].effectiveXp, 35);
      expect(freeStatus.days[6].effectiveXp, 210);

      expect(proStatus.multiplier, 2);
      expect(proStatus.days[0].effectiveXp, 70);
      expect(proStatus.days[6].effectiveXp, 420);

      expect(maxStatus.multiplier, 5);
      expect(maxStatus.days[0].effectiveXp, 175);
      expect(maxStatus.days[6].effectiveXp, 1050);
    });

    test('StudentModel.proDaysRemaining matches SubscriptionSnapshot floor math', () {
      final expires = DateTime.now().toUtc().add(const Duration(days: 15, hours: 6));
      final student = _studentWithExpiry(
        plan: 'PRO',
        expiresAtUtc: expires,
        subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
      );
      final snap = SubscriptionSnapshot.fromStudent(student);
      expect(student.proDaysRemaining, snap.remainingDays);
    });
  });

  group('UI Consistency — Circular Logo, Profile Card, Daily Rewards 5x MAX', () {
    testWidgets('MathCityProScreen renders circular ClipOval logo with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final student = _studentWithExpiry(
        plan: 'FREE',
        expiresAtUtc: DateTime.now().toUtc().add(const Duration(days: 10)),
        status: 'FREE_TRIAL_ACTIVE',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith((_) => _StubStudentNotifier(student)),
          ],
          child: const MaterialApp(
            home: MathCityProScreen(googlePlayBuildOverride: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ClipOval), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProfileSubscriptionCard shows exact countdown matching SubscriptionSnapshot', (tester) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final exp = DateTime.now().toUtc().add(const Duration(days: 15, hours: 6, minutes: 30));
      final student = _studentWithExpiry(
        plan: 'PRO',
        expiresAtUtc: exp,
        startedAtUtc: DateTime.now().toUtc().subtract(const Duration(days: 15)),
        subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith((_) => _StubStudentNotifier(student)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: ProfileSubscriptionCard(studentOverride: student),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.textContaining('15 kun'), findsWidgets);
      expect(find.textContaining('Keyingi yangilanish:'), findsOneWidget);
      expect(find.text("Max'ga o'tish"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DailyRewardsScreen renders MAX 5x banner and golden Day 7 card', (tester) async {
      tester.view.physicalSize = const Size(412, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final maxStudent = _studentWithExpiry(
        plan: 'MAX',
        expiresAtUtc: DateTime.now().toUtc().add(const Duration(days: 20)),
        status: 'PRO_ACTIVE',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith((_) => _StubStudentNotifier(maxStudent)),
          ],
          child: const MaterialApp(home: DailyRewardsScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('5x mukofotlar — MathCity MAX'), findsOneWidget);
      expect(find.text('7-kun • Katta mukofot'), findsOneWidget);
      expect(find.text('+1050 XP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

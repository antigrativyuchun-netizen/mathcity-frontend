import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/practice/exercise_screen.dart';
import 'package:mathcity_ai/features/pro_lessons/pro_lessons_screen.dart';
import 'package:mathcity_ai/features/profile/widgets/profile_subscription_card.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

StudentModel _buildStudent({
  String plan = 'FREE',
  String status = 'FREE_TRIAL_ACTIVE',
  bool isProActive = false,
  bool isMaxActive = false,
  int coinMultiplier = 1,
  int coinBalance = 100,
  int totalXP = 200,
  String? expiresAt,
  bool isGrandfatheredPro = false,
  String? grandfatheredUntil,
  String? subscriptionState,
  bool autoRenewing = true,
  String? planPeriod,
}) {
  return StudentModel(
    id: 'test-student-1',
    email: 'student@mathcity.uz',
    displayName: 'Aziza Test',
    age: 11,
    mode: 'KIDS',
    grade: 5,
    coinBalance: coinBalance,
    totalXP: totalXP,
    level: 2,
    cityLevel: 1,
    plan: plan,
    planExpiresAt: expiresAt,
    subscription: SubscriptionModel(
      status: status,
      trialDaysRemaining: plan == 'FREE' ? 30 : 0,
      isProActive: isProActive,
      isMaxActive: isMaxActive,
      plan: plan,
      planName: 'MathCity $plan',
      priceMonthlyUzs: plan == 'MAX' ? 56000 : 29000,
      proExpiresAt: expiresAt,
      proDaysRemaining: expiresAt != null ? 15 : 0,
      planPeriod: planPeriod ?? 'MONTHLY',
      totalDays: 30,
      coinMultiplier: coinMultiplier,
      xpMultiplier: coinMultiplier,
      rewardBaseCoins: coinMultiplier,
      rewardBaseXp: 10 * coinMultiplier,
      isGrandfatheredPro: isGrandfatheredPro,
      hasPremiumLessonsAccess:
          (plan == 'MAX' || isGrandfatheredPro) &&
          subscriptionState != 'SUBSCRIPTION_STATE_ON_HOLD' &&
          subscriptionState != 'SUBSCRIPTION_STATE_PAUSED' &&
          subscriptionState != 'SUBSCRIPTION_STATE_REVOKED' &&
          subscriptionState != 'SUBSCRIPTION_STATE_EXPIRED',
      premiumLessonsGrandfatheredUntil: grandfatheredUntil,
      subscriptionState: subscriptionState,
      autoRenewing: autoRenewing,
    ),
  );
}

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  group('1. Premium Darslar Entitlement & Max-Only UI Gates', () {
    test('StudentModel.hasPremiumLessonsAccess covers Free/Pro/Max/Grandfather/States', () {
      final future = DateTime.now().add(const Duration(days: 15)).toIso8601String();
      final past = DateTime.now().subtract(const Duration(days: 1)).toIso8601String();

      final free = _buildStudent(plan: 'FREE');
      expect(free.hasPremiumLessonsAccess, isFalse);

      final regularPro = _buildStudent(
        plan: 'PRO',
        status: 'PRO_ACTIVE',
        isProActive: true,
        coinMultiplier: 2,
        expiresAt: future,
      );
      expect(regularPro.isPro, isTrue);
      expect(regularPro.hasPremiumLessonsAccess, isFalse);

      final grandfatheredPro = _buildStudent(
        plan: 'PRO',
        status: 'PRO_ACTIVE',
        isProActive: true,
        coinMultiplier: 2,
        expiresAt: future,
        isGrandfatheredPro: true,
        grandfatheredUntil: future,
      );
      expect(grandfatheredPro.hasPremiumLessonsAccess, isTrue);

      final maxActive = _buildStudent(
        plan: 'MAX',
        status: 'PRO_ACTIVE',
        isProActive: true,
        isMaxActive: true,
        coinMultiplier: 5,
        expiresAt: future,
        subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
      );
      expect(maxActive.isMax, isTrue);
      expect(maxActive.hasPremiumLessonsAccess, isTrue);

      final maxGrace = _buildStudent(
        plan: 'MAX',
        status: 'IN_GRACE_PERIOD',
        isProActive: true,
        isMaxActive: true,
        coinMultiplier: 5,
        expiresAt: past,
        subscriptionState: 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD',
      );
      expect(maxGrace.hasPremiumLessonsAccess, isTrue);

      final maxOnHold = _buildStudent(
        plan: 'MAX',
        status: 'ON_HOLD',
        isProActive: true,
        isMaxActive: true,
        coinMultiplier: 5,
        expiresAt: future,
        subscriptionState: 'SUBSCRIPTION_STATE_ON_HOLD',
      );
      expect(maxOnHold.hasPremiumLessonsAccess, isFalse);

      final maxRevoked = _buildStudent(
        plan: 'MAX',
        status: 'PRO_EXPIRED',
        isProActive: true,
        isMaxActive: true,
        coinMultiplier: 5,
        expiresAt: future,
        subscriptionState: 'SUBSCRIPTION_STATE_REVOKED',
      );
      expect(maxRevoked.hasPremiumLessonsAccess, isFalse);
    });

    testWidgets('Pro (non-GF) user sees locked Premium darslar & calm Max upgrade dialog on tap',
        (tester) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final future = DateTime.now().add(const Duration(days: 10)).toIso8601String();
      final proStudent = _buildStudent(
        plan: 'PRO',
        status: 'PRO_ACTIVE',
        isProActive: true,
        coinMultiplier: 2,
        expiresAt: future,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(proStudent),
            ),
          ],
          child: const MaterialApp(home: ProLessonsScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Premium darslar'), findsOneWidget);
      expect(find.text('Qulflangan'), findsWidgets);

      // Tap a locked lesson CTA -> calm upgrade prompt
      await tester.tap(find.text('Max olish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Premium darslar Max tarifda mavjud'), findsOneWidget);
      expect(find.text("Max'ga o'tish"), findsOneWidget);
      expect(find.text('Keyinroq'), findsOneWidget);
    });

    testWidgets('Grandfathered Pro user retains access with honest grandfather banner',
        (tester) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final future = DateTime.now().add(const Duration(days: 10)).toIso8601String();
      final gfStudent = _buildStudent(
        plan: 'PRO',
        status: 'PRO_ACTIVE',
        isProActive: true,
        coinMultiplier: 2,
        expiresAt: future,
        isGrandfatheredPro: true,
        grandfatheredUntil: future,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(gfStudent),
            ),
          ],
          child: const MaterialApp(home: ProLessonsScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.text('MathCity Pro faol — Premium darslar muddat tugaguncha ochiq'),
        findsOneWidget,
      );
      expect(find.text('Ochiq'), findsWidgets);
    });
  });

  group('2. Redesigned ProfileSubscriptionCard (6 States + Play Guard + Responsive)', () {
    testWidgets('Renders all 6 states with no TextField card inputs or overflow', (tester) async {
      final future = DateTime.now().add(const Duration(days: 15)).toIso8601String();
      final past = DateTime.now().subtract(const Duration(days: 2)).toIso8601String();

      final cases = <(String, StudentModel, String)>[
        ('free', _buildStudent(plan: 'FREE'), 'MathCity Bepul tarif'),
        (
          'pro',
          _buildStudent(
            plan: 'PRO',
            status: 'PRO_ACTIVE',
            isProActive: true,
            coinMultiplier: 2,
            expiresAt: future,
            subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
          ),
          'MathCity Pro faol',
        ),
        (
          'max',
          _buildStudent(
            plan: 'MAX',
            status: 'PRO_ACTIVE',
            isProActive: true,
            isMaxActive: true,
            coinMultiplier: 5,
            expiresAt: future,
            subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
          ),
          'MathCity Max faol',
        ),
        (
          'grace',
          _buildStudent(
            plan: 'MAX',
            status: 'IN_GRACE_PERIOD',
            isProActive: true,
            isMaxActive: true,
            coinMultiplier: 5,
            expiresAt: future,
            subscriptionState: 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD',
          ),
          "To‘lovni Google Play’da yangilang",
        ),
        (
          'canceled',
          _buildStudent(
            plan: 'PRO',
            status: 'PRO_CANCELED',
            isProActive: true,
            coinMultiplier: 2,
            expiresAt: future,
            subscriptionState: 'SUBSCRIPTION_STATE_CANCELED',
            autoRenewing: false,
          ),
          'Avtomatik yangilanish o‘chirilgan',
        ),
        (
          'expired',
          _buildStudent(
            plan: 'FREE',
            status: 'PRO_EXPIRED',
            expiresAt: past,
            subscriptionState: 'SUBSCRIPTION_STATE_EXPIRED',
          ),
          'Obuna muddati tugagan',
        ),
      ];

      for (final (name, student, expectedText) in cases) {
        tester.view.physicalSize = const Size(768, 900);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: ProfileSubscriptionCard(studentOverride: student),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull, reason: 'No overflow in state $name');
        expect(find.text(expectedText), findsWidgets, reason: 'Expected text for $name');
        expect(find.byType(TextField), findsNothing, reason: 'No card TextField in $name');
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Play build without ProductDetails shows unavailable price & disables CTA',
        (tester) async {
      final free = _buildStudent(plan: 'FREE');

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ProfileSubscriptionCard(
                  studentOverride: free,
                  googlePlayBuildOverride: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Narx hozir mavjud emas'), findsOneWidget);
      final ctaFinder = find.widgetWithText(ElevatedButton, "Premium'ga o'tish");
      expect(ctaFinder, findsOneWidget);
      final button = tester.widget<ElevatedButton>(ctaFinder);
      expect(button.onPressed, isNull);
    });
  });

  group('3. Server-Authoritative Practice Coin System (StudentNotifier)', () {
    test('Wrong answer awards 0 coins and leaves balance unchanged', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(studentProvider.notifier);
      final student = _buildStudent(plan: 'MAX', isProActive: true, isMaxActive: true, coinBalance: 100);
      notifier.setStudentForTest(student);
      notifier.submitPracticeOverride = (qId, ans, attId, ms, diff) async => {
        'isCorrect': false,
        'coinsAwarded': 0,
        'xpAwarded': 0,
        'newCoinBalance': 100,
        'newTotalXP': 200,
        'newLevel': 2,
      };

      final res = await notifier.submitAnswer('q-1', '999', attemptId: 'att-wrong-1');
      expect(res['isCorrect'], isFalse);
      expect(res['coinsAwarded'], 0);
      expect(container.read(studentProvider).student?.coinBalance, 100);
    });

    test('Pro 2x and Max 5x coins update strictly from server response, replay gives 0',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(studentProvider.notifier);
      final maxStudent = _buildStudent(
        plan: 'MAX',
        isProActive: true,
        isMaxActive: true,
        coinMultiplier: 5,
        coinBalance: 50,
      );
      notifier.setStudentForTest(maxStudent);

      final seenAttempts = <String>{};
      int serverCoins = 50;
      notifier.submitPracticeOverride = (qId, ans, attId, ms, diff) async {
        final duplicate = !seenAttempts.add(attId);
        final awarded = duplicate ? 0 : 5;
        serverCoins += awarded;
        return {
          'isCorrect': true,
          'coinsAwarded': awarded,
          'xpAwarded': duplicate ? 0 : 50,
          'newCoinBalance': serverCoins,
          'newTotalXP': duplicate ? 250 : 250,
          'newLevel': 2,
          'alreadyRewarded': duplicate,
          'coinMultiplier': 5,
        };
      };

      final first = await notifier.submitAnswer('q-max-1', '12', attemptId: 'att-idemp-1');
      expect(first['coinsAwarded'], 5);
      expect(container.read(studentProvider).student?.coinBalance, 55);

      // Replay with exact same attemptId must add 0
      final replay = await notifier.submitAnswer('q-max-1', '12', attemptId: 'att-idemp-1');
      expect(replay['coinsAwarded'], 0);
      expect(replay['alreadyRewarded'], isTrue);
      expect(container.read(studentProvider).student?.coinBalance, 55);
    });

    test('Offline / server failure does NOT mutate balance or fake optimistic coins',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(studentProvider.notifier);
      notifier.setStudentForTest(_buildStudent(plan: 'FREE', coinBalance: 42, totalXP: 120));
      notifier.submitPracticeOverride = (qId, ans, attId, ms, diff) async => null;

      final offlineRes = await notifier.submitAnswer('q-off-1', '8', attemptId: 'att-off-1');
      expect(offlineRes['syncFailed'], isTrue);
      expect(offlineRes['offline'], isTrue);
      expect(offlineRes['coinsAwarded'], 0);
      expect(container.read(studentProvider).student?.coinBalance, 42);
      expect(container.read(studentProvider).student?.totalXP, 120);
    });

    testWidgets('ExerciseScreen does not fake coins on offline failure & shows warning',
        (tester) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final notifier = StudentNotifier()
        ..setStudentForTest(_buildStudent(plan: 'FREE', coinBalance: 77, totalXP: 100));
      notifier.submitPracticeOverride = (qId, ans, attId, ms, diff) async => null;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith((ref) => notifier),
          ],
          child: const MaterialApp(home: ExerciseScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // First question in test fallback is 6 + 2 = 8
      await tester.tap(find.text('8').first);
      await tester.pump();
      await tester.tap(find.text('Javobni tekshirish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(notifier.state.student?.coinBalance, 77);
      expect(find.textContaining('Internet ulanmagan'), findsOneWidget);
    });
  });
}

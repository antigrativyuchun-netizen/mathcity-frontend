import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/parental_gate_helper.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mathcity_ai/core/pricing/pricing_model.dart';
import 'package:mathcity_ai/features/payment/widgets/subscription_checkout_sheet.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

StudentModel _student({required String plan}) {
  final isMax = plan == 'MAX';
  final isPro = plan == 'PRO' || isMax;
  return StudentModel(
    id: 'u-test-$plan',
    email: '$plan@mathcity.uz',
    username: 'supermathhero',
    displayName: 'Test Student',
    age: 11,
    mode: 'KIDS',
    grade: 5,
    level: 6,
    cityLevel: 2,
    coinBalance: 780,
    totalXP: 1019,
    plan: plan,
    subscription: SubscriptionModel(
      status: isPro ? 'PRO_ACTIVE' : 'NONE',
      trialDaysRemaining: 0,
      isProActive: isPro,
      isMaxActive: isMax,
      plan: plan,
      planName: isMax ? 'MathCity Max' : (isPro ? 'MathCity Pro' : 'Free'),
      priceMonthlyUzs: isMax ? 80000 : 52000,
      coinMultiplier: isMax ? 5 : (isPro ? 2 : 1),
      proExpiresAt: isPro
          ? DateTime.now().add(const Duration(days: 19)).toIso8601String()
          : null,
    ),
  );
}

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  test('PricingData.fromJson parses backend New Year 20% campaign for Pro and Max', () {
    final now = DateTime.utc(2026, 12, 22, 6, 0, 0);
    final payload = <String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'currency': 'UZS',
        'campaignName': 'Yangi yil chegirmasi',
        'discountPercent': 20,
        'discountDays': 31,
        'eligible': true,
        'hasDiscount': true,
        'serverNow': now.toIso8601String(),
        'expiresAt': now.add(const Duration(days: 26)).toIso8601String(),
        'plans': [
          {
            'id': 'pro_monthly',
            'basePriceUzs': 52000,
            'discountedPriceUzs': 41600,
            'discountPercent': 20,
          },
          {
            'id': 'pro_yearly',
            'basePriceUzs': 624000,
            'discountedPriceUzs': 499200,
            'discountPercent': 20,
          },
          {
            'id': 'max_monthly',
            'basePriceUzs': 80000,
            'discountedPriceUzs': 64000,
            'discountPercent': 20,
          },
          {
            'id': 'max_yearly',
            'basePriceUzs': 960000,
            'discountedPriceUzs': 768000,
            'discountPercent': 20,
          },
        ],
      },
    };

    final pricing = PricingData.fromJson(payload, now);
    expect(pricing.isEligible, isTrue);
    expect(pricing.hasActiveDiscount, isTrue);
    expect(pricing.discountPercent, 20);
    expect(pricing.campaignName, 'Yangi yil chegirmasi');
    expect(pricing.monthlyPlan.basePrice, 52000);
    expect(pricing.monthlyPlan.finalPrice, 41600);
    expect(pricing.yearlyPlan.basePrice, 624000);
    expect(pricing.yearlyPlan.finalPrice, 499200);
    expect(pricing.maxMonthlyPlan.basePrice, 80000);
    expect(pricing.maxMonthlyPlan.finalPrice, 64000);
    expect(pricing.maxYearlyPlan.basePrice, 960000);
    expect(pricing.maxYearlyPlan.finalPrice, 768000);
  });

  testWidgets('Free user sees New Year 20% discount prices & Flip Countdown on Pro and Max (Oylik & Yillik)', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentProvider.overrideWith(
            (ref) => StudentNotifier()..setStudentForTest(_student(plan: 'FREE')),
          ),
        ],
        child: const MaterialApp(
          home: MathCityProScreen(googlePlayBuildOverride: false),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('YANGI YIL MEGA CHEGIRMASI'), findsOneWidget);
    expect(find.text('Aksiya tugashiga qoldi'), findsOneWidget);
    expect(find.text('MathCity Pro'), findsOneWidget);
    expect(find.text('MathCity Max'), findsOneWidget);
    expect(find.text('52 000 UZS'), findsOneWidget);
    expect(find.text('41 600 UZS'), findsOneWidget);
    expect(find.text('80 000 UZS'), findsOneWidget);
    expect(find.text('64 000 UZS'), findsOneWidget);
    expect(find.text('Max ga ulanish • 64 000 UZS'), findsOneWidget);

    await tester.ensureVisible(find.text('Yillik').first);
    await tester.tap(find.text('Yillik').first);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('624 000 UZS'), findsOneWidget);
    expect(find.text('499 200 UZS'), findsOneWidget);
    expect(find.text('960 000 UZS'), findsOneWidget);
    expect(find.text('768 000 UZS'), findsOneWidget);
    expect(find.text('Max ga ulanish • 768 000 UZS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PRO user upgrading to Max sees New Year 20% discount and Max ga o‘tish • 64 000 UZS', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentProvider.overrideWith(
            (ref) => StudentNotifier()..setStudentForTest(_student(plan: 'PRO')),
          ),
        ],
        child: const MaterialApp(
          home: MathCityProScreen(googlePlayBuildOverride: false),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('YANGI YIL MEGA CHEGIRMASI'), findsOneWidget);
    expect(find.text('Aksiya tugashiga qoldi'), findsOneWidget);
    expect(find.text('MathCity Max'), findsOneWidget);
    expect(find.text('80 000 UZS'), findsOneWidget);
    expect(find.text('64 000 UZS'), findsOneWidget);
    expect(find.text('Max ga o‘tish • 64 000 UZS'), findsOneWidget);

    await tester.ensureVisible(find.text('Max ga o‘tish • 64 000 UZS'));
    await tester.tap(find.text('Max ga o‘tish • 64 000 UZS'));
    await tester.pump(const Duration(milliseconds: 400));
    await solveParentalGateIfPresent(tester);

    expect(find.byType(SubscriptionCheckoutSheet), findsOneWidget);
    expect(find.byKey(const Key('checkout_price_breakdown')), findsOneWidget);
    expect(find.textContaining('64 000 UZS'), findsWidgets);
    final paymeImgs = find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == 'assets/images/payme_logo.png',
    );
    final clickImgs = find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == 'assets/images/click_logo.png',
    );
    expect(paymeImgs, findsOneWidget);
    expect(clickImgs, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
      priceMonthlyUzs: isMax ? 56000 : 29000,
      coinMultiplier: isMax ? 5 : (isPro ? 2 : 1),
      proExpiresAt: isPro
          ? DateTime.now().add(const Duration(days: 19)).toIso8601String()
          : null,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  test('PricingData.fromJson parses backend 31-day New Year 30% campaign for Pro and Max', () {
    final now = DateTime.utc(2026, 12, 17, 6, 0, 0);
    final payload = <String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'currency': 'UZS',
        'campaignName': 'Yangi yil chegirmasi',
        'discountPercent': 30,
        'discountDays': 31,
        'eligible': true,
        'hasDiscount': true,
        'serverNow': now.toIso8601String(),
        'expiresAt': now.add(const Duration(days: 31)).toIso8601String(),
        'plans': [
          {
            'id': 'pro_monthly',
            'basePriceUzs': 29000,
            'discountedPriceUzs': 20300,
            'discountPercent': 30,
          },
          {
            'id': 'pro_yearly',
            'basePriceUzs': 348000,
            'discountedPriceUzs': 243600,
            'discountPercent': 30,
          },
          {
            'id': 'max_monthly',
            'basePriceUzs': 56000,
            'discountedPriceUzs': 39200,
            'discountPercent': 30,
          },
          {
            'id': 'max_yearly',
            'basePriceUzs': 672000,
            'discountedPriceUzs': 470400,
            'discountPercent': 30,
          },
        ],
      },
    };

    final pricing = PricingData.fromJson(payload, now);
    expect(pricing.isEligible, isTrue);
    expect(pricing.hasActiveDiscount, isTrue);
    expect(pricing.discountDays, 31);
    expect(pricing.campaignName, 'Yangi yil chegirmasi');
    expect(pricing.monthlyPlan.basePrice, 29000);
    expect(pricing.monthlyPlan.finalPrice, 20300);
    expect(pricing.yearlyPlan.basePrice, 348000);
    expect(pricing.yearlyPlan.finalPrice, 243600);
    expect(pricing.maxMonthlyPlan.basePrice, 56000);
    expect(pricing.maxMonthlyPlan.finalPrice, 39200);
    expect(pricing.maxYearlyPlan.basePrice, 672000);
    expect(pricing.maxYearlyPlan.finalPrice, 470400);
  });

  testWidgets('Free user sees 31-day New Year 30% discount prices on Pro and Max (Oylik & Yillik) cleanly', (tester) async {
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

    expect(find.textContaining('Yangi yil chegirmasi'), findsOneWidget);
    expect(find.text('MathCity Pro'), findsOneWidget);
    expect(find.text('MathCity Max'), findsOneWidget);
    expect(find.text('29 000 UZS'), findsOneWidget);
    expect(find.text('20 300 UZS'), findsOneWidget);
    expect(find.text('56 000 UZS'), findsOneWidget);
    expect(find.text('39 200 UZS'), findsOneWidget);
    expect(find.text('Max ga ulanish • 39 200 UZS'), findsOneWidget);

    await tester.ensureVisible(find.text('Yillik').first);
    await tester.tap(find.text('Yillik').first);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('348 000 UZS'), findsOneWidget);
    expect(find.text('243 600 UZS'), findsOneWidget);
    expect(find.text('672 000 UZS'), findsOneWidget);
    expect(find.text('470 400 UZS'), findsOneWidget);
    expect(find.text('Max ga ulanish • 470 400 UZS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PRO user upgrading to Max sees New Year 30% discount and Max ga o‘tish • 39 200 UZS / 470 400 UZS', (tester) async {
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

    expect(find.textContaining('Yangi yil chegirmasi'), findsOneWidget);
    expect(find.text('MathCity Max'), findsOneWidget);
    expect(find.text('56 000 UZS'), findsOneWidget);
    expect(find.text('39 200 UZS'), findsOneWidget);
    expect(find.text('Max ga o‘tish • 39 200 UZS'), findsOneWidget);

    await tester.ensureVisible(find.text('Max ga o‘tish • 39 200 UZS'));
    await tester.tap(find.text('Max ga o‘tish • 39 200 UZS'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(SubscriptionCheckoutSheet), findsOneWidget);
    expect(find.textContaining('39 200 UZS'), findsWidgets);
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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/pricing/pricing_model.dart';
import 'package:mathcity_ai/core/widgets/flip_countdown_banner.dart';

PricingData _buildCampaignPricing({
  required Duration remaining,
  bool countdownEnabled = true,
  bool festiveThemeEnabled = true,
  bool isEligible = true,
  int discountPercent = 20,
}) {
  final now = DateTime.now();
  return PricingData(
    serverNow: now,
    serverOffset: Duration.zero,
    discountEndsAt: now.add(remaining),
    isEligible: isEligible,
    eligibilityReason: 'ACTIVE',
    discountPercent: discountPercent,
    countdownEnabled: countdownEnabled,
    festiveThemeEnabled: festiveThemeEnabled,
    bannerText: '🎄 YANGI YIL MEGA CHEGIRMASI!',
    description: 'Barcha PRO va MAX tariflariga $discountPercent% chegirma!',
    monthlyPlan: const PricingPlan(
      id: 'pro_monthly',
      name: '1 oylik',
      basePrice: 52000,
      finalPrice: 41600,
      discountPercent: 20,
      isDiscounted: true,
      savings: 10400,
      billingCycle: 'month',
    ),
    yearlyPlan: const PricingPlan(
      id: 'pro_yearly',
      name: '1 yillik',
      basePrice: 624000,
      finalPrice: 499200,
      discountPercent: 20,
      isDiscounted: true,
      savings: 124800,
      billingCycle: 'year',
    ),
    maxMonthlyPlan: const PricingPlan(
      id: 'max_monthly',
      name: 'Max 1 oylik',
      basePrice: 80000,
      finalPrice: 64000,
      discountPercent: 20,
      isDiscounted: true,
      savings: 16000,
      billingCycle: 'month',
    ),
    maxYearlyPlan: const PricingPlan(
      id: 'max_yearly',
      name: 'Max 1 yillik',
      basePrice: 960000,
      finalPrice: 768000,
      discountPercent: 20,
      isDiscounted: true,
      savings: 192000,
      billingCycle: 'year',
    ),
  );
}

void main() {
  group('Sequential 20% campaign + 5% promo code (effective 24%)', () {
    test('Exact UZS breakdown for PRO and MAX monthly & yearly', () {
      final proM = PricingPlan.calculateSequential(
        originalPrice: 52000,
        promotionPercent: 20,
        promoCodePercent: 5,
      );
      expect(proM.promoAmount, 10400);
      expect(proM.afterPromoPrice, 41600);
      expect(proM.codeAmount, 2080);
      expect(proM.finalPrice, 39520);
      expect(proM.totalSavings, 12480);
      expect(proM.effectivePercent, 24);

      final proY = PricingPlan.calculateSequential(
        originalPrice: 624000,
        promotionPercent: 20,
        promoCodePercent: 5,
      );
      expect(proY.promoAmount, 124800);
      expect(proY.afterPromoPrice, 499200);
      expect(proY.codeAmount, 24960);
      expect(proY.finalPrice, 474240);
      expect(proY.effectivePercent, 24);

      final maxM = PricingPlan.calculateSequential(
        originalPrice: 80000,
        promotionPercent: 20,
        promoCodePercent: 5,
      );
      expect(maxM.promoAmount, 16000);
      expect(maxM.afterPromoPrice, 64000);
      expect(maxM.codeAmount, 3200);
      expect(maxM.finalPrice, 60800);
      expect(maxM.effectivePercent, 24);

      final maxY = PricingPlan.calculateSequential(
        originalPrice: 960000,
        promotionPercent: 20,
        promoCodePercent: 5,
      );
      expect(maxY.promoAmount, 192000);
      expect(maxY.afterPromoPrice, 768000);
      expect(maxY.codeAmount, 38400);
      expect(maxY.finalPrice, 729600);
      expect(maxY.effectivePercent, 24);
    });

    test('Non-stackable promo replaces campaign discount', () {
      final res = PricingPlan.calculateSequential(
        originalPrice: 80000,
        promotionPercent: 20,
        promoCodePercent: 5,
        stackable: false,
      );
      expect(res.promoAmount, 0);
      expect(res.afterPromoPrice, 80000);
      expect(res.finalPrice, 76000);
      expect(res.effectivePercent, 5);
    });

    test('Expired campaign reverts effectivePlanFor to full base price', () {
      final expired = _buildCampaignPricing(
        remaining: const Duration(seconds: -5),
      );
      expect(expired.hasActiveDiscount, isFalse);
      expect(expired.remainingDiscountDuration, Duration.zero);
      expect(expired.effectivePlanFor('pro_monthly').finalPrice, 52000);
      expect(expired.effectivePlanFor('pro_yearly').finalPrice, 624000);
      expect(expired.effectivePlanFor('max_monthly').finalPrice, 80000);
      expect(expired.effectivePlanFor('max_yearly').finalPrice, 960000);
    });
  });

  group('FlipCountdownBanner widget states', () {
    testWidgets('Shows KUN/SOAT/DAQIQA/SONIYA when active', (tester) async {
      final pricing = _buildCampaignPricing(
        remaining: const Duration(days: 7, hours: 14, minutes: 35, seconds: 48),
      );
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: FlipCountdownBanner(pricing: pricing))),
      );
      expect(find.text('KUN'), findsOneWidget);
      expect(find.text('SOAT'), findsOneWidget);
      expect(find.text('DAQIQA'), findsOneWidget);
      expect(find.text('SONIYA'), findsOneWidget);
      expect(find.textContaining('So‘nggi 24 soat!'), findsNothing);
    });

    testWidgets('Shows last 24h urgent badge', (tester) async {
      final pricing = _buildCampaignPricing(remaining: const Duration(hours: 12));
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: FlipCountdownBanner(pricing: pricing))),
      );
      expect(find.text('🔥 So‘nggi 24 soat!'), findsOneWidget);
    });

    testWidgets('Shows last 1h urgent badge', (tester) async {
      final pricing = _buildCampaignPricing(remaining: const Duration(minutes: 25));
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: FlipCountdownBanner(pricing: pricing))),
      );
      expect(find.text('⚡ So‘nggi imkoniyat!'), findsOneWidget);
    });

    testWidgets('Auto-hides when expired or disabled', (tester) async {
      final expired = _buildCampaignPricing(remaining: const Duration(seconds: -1));
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: FlipCountdownBanner(pricing: expired))),
      );
      expect(find.text('Aksiya tugashiga qoldi'), findsNothing);

      final disabled = _buildCampaignPricing(
        remaining: const Duration(days: 5),
        countdownEnabled: false,
      );
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: FlipCountdownBanner(pricing: disabled))),
      );
      expect(find.text('Aksiya tugashiga qoldi'), findsNothing);
    });
  });
}

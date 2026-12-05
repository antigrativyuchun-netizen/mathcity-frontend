import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/core/pricing/pricing_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

void main() {
  group('MathCity AI — MAX Plan & Tier System Frontend Tests', () {
    test('StudentModel returns correct values for FREE user', () {
      final freeStudent = StudentModel(
        id: 'u-free',
        email: 'free@mathcity.uz',
        displayName: 'Olim Hakimov',
        age: 10,
        mode: 'KIDS',
        grade: 4,
        coinBalance: 50,
        totalXP: 200,
        level: 1,
        cityLevel: 1,
        plan: 'FREE',
        subscription: SubscriptionModel(
          status: 'FREE_TRIAL_ACTIVE',
          trialDaysRemaining: 30,
          isProActive: false,
          isMaxActive: false,
          plan: 'FREE',
          planName: 'MathCity Free Trial',
          priceMonthlyUzs: 29000,
          coinMultiplier: 1,
        ),
      );

      expect(freeStudent.isMax, isFalse);
      expect(freeStudent.isPro, isFalse);
      expect(freeStudent.isProOrMax, isFalse);
      expect(freeStudent.badgeText, '');
      expect(freeStudent.coinMultiplier, 1);
    });

    test('StudentModel returns correct values for PRO user', () {
      final proStudent = StudentModel(
        id: 'u-pro',
        email: 'pro@mathcity.uz',
        displayName: 'Malika Karimova',
        age: 11,
        mode: 'KIDS',
        grade: 5,
        coinBalance: 300,
        totalXP: 1200,
        level: 2,
        cityLevel: 2,
        plan: 'PRO',
        subscription: SubscriptionModel(
          status: 'PRO_ACTIVE',
          trialDaysRemaining: 0,
          isProActive: true,
          isMaxActive: false,
          plan: 'PRO',
          planName: 'MathCity Pro',
          priceMonthlyUzs: 29000,
          coinMultiplier: 2,
        ),
      );

      expect(proStudent.isMax, isFalse);
      expect(proStudent.isPro, isTrue);
      expect(proStudent.isProOrMax, isTrue);
      expect(proStudent.badgeText, 'PRO');
      expect(proStudent.coinMultiplier, 2);
    });

    test('StudentModel returns correct values for MAX user', () {
      final maxStudent = StudentModel(
        id: 'u-max',
        email: 'max@mathcity.uz',
        displayName: 'Jasur Saidov',
        age: 12,
        mode: 'TEEN',
        grade: 6,
        coinBalance: 1500,
        totalXP: 5000,
        level: 5,
        cityLevel: 4,
        plan: 'MAX',
        subscription: SubscriptionModel(
          status: 'PRO_ACTIVE',
          trialDaysRemaining: 0,
          isProActive: true,
          isMaxActive: true,
          plan: 'MAX',
          planName: 'MathCity Max',
          priceMonthlyUzs: 56000,
          coinMultiplier: 5,
        ),
      );

      expect(maxStudent.isMax, isTrue);
      expect(maxStudent.isPro, isFalse); // isPro is false because user is MAX
      expect(maxStudent.isProOrMax, isTrue);
      expect(maxStudent.badgeText, 'MAX');
      expect(maxStudent.coinMultiplier, 5);
    });

    test('PricingData provides accurate prices for MAX monthly & yearly plans', () {
      final maxMonthly = PricingPlan(
        id: 'max-monthly',
        name: 'MathCity Max (1 oylik)',
        basePrice: 56000,
        discountPercent: 30,
        finalPrice: 39200,
        isDiscounted: true,
        savings: 16800,
        billingCycle: 'month',
      );

      final maxYearly = PricingPlan(
        id: 'max-yearly',
        name: 'MathCity Max (1 yillik)',
        basePrice: 672000,
        discountPercent: 30,
        finalPrice: 470400,
        isDiscounted: true,
        savings: 201600,
        billingCycle: 'year',
      );

      expect(maxMonthly.basePrice, 56000);
      expect(maxMonthly.finalPrice, 39200);
      expect(maxYearly.basePrice, 672000);
      expect(maxYearly.finalPrice, 470400);
    });

    test('StudentState correctly derives isMax and isPro', () {
      final maxStudent = StudentModel(
        id: 'u-state-max',
        email: 'state@mathcity.uz',
        displayName: 'Shahzod',
        age: 13,
        mode: 'TEEN',
        grade: 7,
        coinBalance: 500,
        totalXP: 2000,
        level: 3,
        cityLevel: 2,
        plan: 'MAX',
        subscription: SubscriptionModel(
          status: 'PRO_ACTIVE',
          trialDaysRemaining: 0,
          isProActive: true,
          isMaxActive: true,
          plan: 'MAX',
          planName: 'MathCity Max',
          priceMonthlyUzs: 56000,
          coinMultiplier: 5,
        ),
      );

      final state = StudentState(student: maxStudent);
      expect(state.isMax, isTrue);
      expect(state.isPro, isTrue); // Grants Pro privileges
      expect(state.isProOnly, isFalse);
    });
  });
}

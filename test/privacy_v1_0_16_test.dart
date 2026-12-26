import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/billing/play_billing_service.dart';
import 'package:mathcity_ai/core/pricing/payment_policy.dart';
import 'package:mathcity_ai/features/payment/widgets/subscription_checkout_sheet.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  test('PaymentPolicy.isPlayBillingEnabled defaults to false (merchant pending)',
      () {
    expect(PaymentPolicy.isPlayBillingEnabled(), isFalse);
    expect(PaymentPolicy.isPlayBillingEnabled(override: true), isTrue);
    expect(
      PaymentPolicy.allowsExternalPayments(googlePlayOverride: true),
      isFalse,
    );
  });

  testWidgets(
      'SubscriptionCheckoutSheet disables Play checkout button when PLAY_BILLING_ENABLED is false',
      (tester) async {
    final student = StudentModel(
      id: 'adult-1',
      email: 'a@example.com',
      displayName: 'Test',
      username: 'testuser',
      profileCompleted: true,
      age: 22,
      mode: 'KIDS',
      grade: 11,
      coinBalance: 0,
      totalXP: 0,
      level: 1,
      cityLevel: 1,
      subscription: SubscriptionModel(
        status: 'FREE',
        trialDaysRemaining: 0,
        isProActive: false,
        isMaxActive: false,
        plan: 'FREE',
        planName: 'MathCity Free',
        priceMonthlyUzs: 0,
      ),
    );
    final billing = PlayBillingService(googlePlayOverride: true);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentProvider.overrideWith(
            (ref) => StudentNotifier()..setStudentForTest(student),
          ),
          playBillingProvider.overrideWith((ref) => billing),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SubscriptionCheckoutSheet(
              planId: 'pro_monthly',
              planTitle: 'MathCity Pro • 1 Oylik',
              isYearly: false,
              googlePlayBuildOverride: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('To‘lovlar tez kunda faollashtiriladi'), findsOneWidget);
    expect(find.textContaining('Click'), findsNothing);
    expect(find.textContaining('Payme'), findsNothing);
    final ctaButton = tester.widget<FilledButton>(
      find.byType(FilledButton).first,
    );
    expect(ctaButton.onPressed, isNull);
  });
}

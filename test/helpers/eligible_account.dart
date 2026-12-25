import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

/// Only fixtures for the authenticated UI should expose the media controls.
void useEligibleAccount(ProviderContainer container) {
  AccountAccess.accept(AgeCheckResult(
    outcome: AgeCheckOutcome.allowedForAccount,
    countryCode: 'UZ',
    dateOfBirth: DateTime(1990, 1, 1),
  ));
  AccountAccess.authenticated();
  addTearDown(AccountAccess.close);
  container.read(studentProvider.notifier).setStudentForTest(
    StudentModel.fromJson({
      'id': 'tutor-fixture', 'username': 'test', 'displayName': 'O‘quvchi',
      'age': 36, 'grade': 4, 'profileCompleted': true,
      'coinBalance': 100, 'totalXP': 10, 'level': 1, 'cityLevel': 1,
      'currentStreak': 1, 'longestStreak': 1, 'studyMinutes': 5,
      'subscription': {'status':'FREE_TRIAL_ACTIVE', 'trialDaysRemaining':30,
        'planName':'MathCity Free Trial','priceMonthlyUzs':52000},
      'dateOfBirth': '1990-01-01', 'mode': 'KIDS',
    }),
  );
}

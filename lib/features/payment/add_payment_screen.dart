import 'package:flutter/material.dart';
import '../settings/mathcity_pro_screen.dart';

/// Legacy `/payment/add` target retired in favor of the unified
/// Google Play / `SubscriptionCheckoutSheet` flow inside [MathCityProScreen].
class AddPaymentScreen extends StatelessWidget {
  final bool? googlePlayBuildOverride;
  final String? externalPaymentsModeOverride;
  final String? initialPlan;

  const AddPaymentScreen({
    super.key,
    this.googlePlayBuildOverride,
    this.externalPaymentsModeOverride,
    this.initialPlan,
  });

  @override
  Widget build(BuildContext context) {
    return MathCityProScreen(
      initialPlan: initialPlan,
      googlePlayBuildOverride: googlePlayBuildOverride,
      externalPaymentsModeOverride: externalPaymentsModeOverride,
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Centralized distribution & payment routing policy.
///
/// Enforces Google Play Payments Policy across every UI, deep-link, notification,
/// AI suggestion, and WebView path so Play-distributed Android builds never expose
/// external payment methods (Click, Payme, external card checkouts).
class PaymentPolicy {
  const PaymentPolicy._();

  /// Returns true when running an Android build compiled for the `play` flavor
  /// (or explicitly overridden in tests).
  static bool isGooglePlayDistribution({bool? googlePlayOverride}) {
    if (googlePlayOverride != null) return googlePlayOverride;
    return !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        appFlavor == 'play';
  }

  /// External Click/Payme payment flows are permitted only outside Google Play Android builds.
  static bool allowsExternalPayments({bool? googlePlayOverride}) =>
      !isGooglePlayDistribution(googlePlayOverride: googlePlayOverride);

  /// Sanitizes any internal route or deep link before navigation.
  /// Any attempt to open `/payment/add`, Click/Payme hosts, or external checkout links
  /// on a Google Play build is redirected to `/kids/pro` (Google Play Billing).
  static String sanitizeRoute(
    String? rawRoute, {
    bool? googlePlayOverride,
  }) {
    final route = (rawRoute ?? '').trim();
    if (route.isEmpty) return '/kids/pro';
    if (!isGooglePlayDistribution(googlePlayOverride: googlePlayOverride)) {
      return route;
    }

    final lower = route.toLowerCase();
    final uri = Uri.tryParse(route);
    final planParam = uri?.queryParameters['plan'];

    if (lower.startsWith('/payment/add') ||
        lower.contains('click') ||
        lower.contains('payme') ||
        lower.contains('paycom') ||
        lower.contains('external-payment')) {
      if (planParam != null && planParam.isNotEmpty) {
        return '/kids/pro?plan=${Uri.encodeComponent(planParam)}';
      }
      return '/kids/pro';
    }

    if (uri != null && uri.hasScheme && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return '/kids/pro';
    }

    return route;
  }

  /// Navigates cleanly to the active distribution's subscription/billing screen.
  static void openBilling(
    BuildContext context, {
    String? plan,
    bool? googlePlayOverride,
  }) {
    final normalizedPlan = (plan ?? '').trim().toUpperCase();
    final target = (normalizedPlan == 'PRO' || normalizedPlan == 'MAX')
        ? '/kids/pro?plan=$normalizedPlan'
        : '/kids/pro';
    context.push(sanitizeRoute(target, googlePlayOverride: googlePlayOverride));
  }

  /// Validates external WebView checkout URIs (strictly blocked on Play builds).
  static bool isAllowedCheckoutUri(
    Uri? uri, {
    bool? googlePlayOverride,
  }) {
    if (isGooglePlayDistribution(googlePlayOverride: googlePlayOverride)) {
      return false;
    }
    if (uri == null || uri.scheme != 'https') return false;
    return uri.host == 'click.uz' ||
        uri.host.endsWith('.click.uz') ||
        uri.host == 'paycom.uz' ||
        uri.host.endsWith('.paycom.uz');
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

enum ExternalPaymentsMode { comingSoon, enabled }

const String kExternalPaymentsModeRaw = String.fromEnvironment(
  'EXTERNAL_PAYMENTS_MODE',
  defaultValue: 'coming_soon',
);

const bool kPlayUiPreviewRaw = bool.fromEnvironment(
  'PLAY_UI_PREVIEW',
  defaultValue: false,
);

/// Master switch for Google Play Billing checkout actions.
/// Defaults to `false` until the merchant/bank account is connected in Play Console.
/// For development only. Restore the native plugin and review its data flows
/// before enabling checkout in a future release.
const bool kPlayBillingEnabledRaw = bool.fromEnvironment(
  'PLAY_BILLING_ENABLED',
  defaultValue: false,
);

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

  /// Returns true only when Google Play Billing checkout is explicitly enabled.
  /// Keeps Pro/Max plans & billing architecture intact while disabling broken
  /// purchase buttons until the merchant bank account is linked.
  static bool isPlayBillingEnabled({bool? override}) =>
      !kReleaseMode && (override ?? kPlayBillingEnabledRaw);

  /// Compile-time debug preview flag (`--dart-define=PLAY_UI_PREVIEW=true`).
  /// Disabled at compile/runtime in all release builds (`!kDebugMode`).
  static bool isPlayUiPreview({
    bool? previewOverride,
    bool? debugOverride,
  }) {
    final isDebug = debugOverride ?? kDebugMode;
    if (!isDebug) return false;
    return previewOverride ?? kPlayUiPreviewRaw;
  }

  /// Resolves `EXTERNAL_PAYMENTS_MODE` (`coming_soon` | `enabled`).
  /// On `play` flavor, external payments are ALWAYS `comingSoon` and hidden.
  static ExternalPaymentsMode resolveExternalPaymentsMode({
    bool? googlePlayOverride,
    String? modeOverride,
  }) {
    if (isGooglePlayDistribution(googlePlayOverride: googlePlayOverride)) {
      return ExternalPaymentsMode.comingSoon;
    }
    final raw = (modeOverride ?? kExternalPaymentsModeRaw).trim().toLowerCase();
    return raw == 'enabled'
        ? ExternalPaymentsMode.enabled
        : ExternalPaymentsMode.comingSoon;
  }

  /// Disabled "Payme — Tez kunda" & "Click — Tez kunda" cards appear
  /// outside `play` flavor inside [SubscriptionCheckoutSheet] regardless of
  /// legacy external payment flags. In `play` flavor, Click/Payme elements
  /// remain completely hidden.
  static bool shouldShowExternalComingSoon({
    bool? googlePlayOverride,
    String? modeOverride,
  }) =>
      !isGooglePlayDistribution(googlePlayOverride: googlePlayOverride);

  /// Active external Click/Payme checkout sheets are retired across all UI
  /// entry points; every payment action routes through the unified Google Play
  /// [SubscriptionCheckoutSheet]. Backend Click/Payme endpoints remain intact.
  static bool allowsExternalPayments({
    bool? googlePlayOverride,
    String? modeOverride,
  }) =>
      false;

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

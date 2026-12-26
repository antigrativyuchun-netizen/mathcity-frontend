import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Icons;
import '../pricing/payment_policy.dart';

/// Preview the old layout only in an explicitly opted-in local debug build.
/// Neither preview mode nor any server setting enables tutor traffic.
abstract final class FamiliesPolicy {
  static const previewTutor = kDebugMode && bool.fromEnvironment('PREVIEW_TUTOR_LAYOUT');
  static const tab = previewTutor ? '/kids/ai-tutor' : '/kids/ustoz-ai';
  static const teenTab = previewTutor ? '/teen/ai-tutor' : '/kids/ustoz-ai';
  static const label = previewTutor ? 'AI Ustoz' : 'Ustoz AI';
  static const icon = previewTutor ? Icons.smart_toy_rounded : Icons.auto_awesome_rounded;

  /// Home screen card opens Math Exercises ("Mashqlar") directly.
  static const homePracticeRoute = '/kids/exercise';
  static const homePracticeLabel = 'Mashqlar';
  static const homePracticeIcon = Icons.calculate_rounded;

  /// Test-only override so billing-enabled UI and lesson-lock tests stay active
  /// without changing default free Families behavior. Ignored in release builds.
  @visibleForTesting
  static bool? hidePurchasesOverride;

  /// Option 1 (Free Families build): hide all purchase CTAs, upgrade banners,
  /// and Google Play billing strings, and unlock all lessons freely.
  static bool get hidePurchases => kReleaseMode
      ? !PaymentPolicy.isPlayBillingEnabled()
      : (hidePurchasesOverride ?? !PaymentPolicy.isPlayBillingEnabled());

  static bool allowMission(dynamic item) {
    if (item is! Map) return false;
    final route = item['route']?.toString() ?? '';
    return !route.contains('ai-tutor') &&
        !item['key'].toString().contains('ask_ai') &&
        !item['id'].toString().contains('ask-ai') &&
        !RegExp(r'AI\s*Ustoz|Ziyo', caseSensitive: false)
            .hasMatch('${item["title"]} ${item["description"]}');
  }

  static bool blocksApi(Uri uri) => uri.pathSegments.contains('ai');
}

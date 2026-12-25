import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Icons;

/// Preview the old layout only in an explicitly opted-in local debug build.
/// Neither preview mode nor any server setting enables tutor traffic.
abstract final class FamiliesPolicy {
  static const previewTutor = kDebugMode && bool.fromEnvironment('PREVIEW_TUTOR_LAYOUT');
  static const tab = previewTutor ? '/kids/ai-tutor' : '/kids/practice';
  static const teenTab = previewTutor ? '/teen/ai-tutor' : '/kids/exercise';
  static const label = previewTutor ? 'AI Ustoz' : 'Mashqlar';
  static const icon = previewTutor ? Icons.smart_toy_rounded : Icons.calculate_rounded;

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

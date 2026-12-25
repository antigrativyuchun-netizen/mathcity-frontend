import 'package:flutter/foundation.dart';
import '../widgets/neutral_age_check_dialog.dart';

/// Admin campaigns have no approved content review process for this release.
/// A remote flag or a Play flavor override cannot turn them on.
class PromotionPolicy {
  PromotionPolicy._();

  static const enabled = kDebugMode && bool.fromEnvironment('PREVIEW_CAMPAIGNS');
  static bool get available =>
      enabled && AccountAccess.signedIn && !AccountAccess.profilePending;

  static bool isEndpoint(String path) =>
      const {'ads', 'announcements', 'notifications'}
          .contains(Uri.tryParse(path)?.pathSegments.firstOrNull);

  static String destination(String? value) {
    const routes = {'/kids/home', '/kids/lessons', '/kids/games', '/kids/leaderboard'};
    return routes.contains(value) ? value! : '/kids/home';
  }
}

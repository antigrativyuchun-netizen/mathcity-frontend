import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app/app.dart';
import 'core/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/widgets/neutral_age_check_dialog.dart';
import 'core/theme/seasonal_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (LiquidGlassMotion.limitedDevice) {
    PaintingBinding.instance.imageCache.maximumSizeBytes = 40 << 20;
  }
  if (kProfileMode && AppConfig.storageScope.isNotEmpty) {
    var total = 0;
    var overBudget = 0;
    final hz = PlatformDispatcher.instance.views.first.display.refreshRate;
    final micros = (1000000 / (hz > 0 ? hz : 60)).round();
    WidgetsBinding.instance.addTimingsCallback((batch) {
      for (final frame in batch) {
        total++;
        if (frame.buildDuration.inMicroseconds > micros ||
            frame.rasterDuration.inMicroseconds > micros) {
          overBudget++;
        }
      }
      debugPrint('FamiliesFrame samples=$total over=$overBudget budgetUs=$micros');
    });
  }
  // Privacy / Families Policy: never fetch fonts from external CDNs at runtime.
  GoogleFonts.config.allowRuntimeFetching = false;
  usePathUrlStrategy();

  AppConfig.logActiveBackend();
  if (AppConfig.storageScope.isNotEmpty) {
    SharedPreferences.setPrefix('flutter.${AppConfig.storageScope}');
  }
  await AccountAccess.restoreCooldown();

  // Central error handling to prevent uncaught promise or Dart runtime crashes
  FlutterError.onError = (FlutterErrorDetails details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    } else {
      debugPrint('[FlutterError] ${details.exception.runtimeType}');
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    if (kDebugMode) {
      debugPrint(
        '🚨 [PlatformDispatcher] Kutilmagan asinxron xato: $error\n$stack',
      );
    } else {
      debugPrint('[PlatformDispatcher] ${error.runtimeType}');
    }
    return true; // Mark as handled to prevent uncaught app termination
  };

  runApp(
    const ProviderScope(
      child: MathCityApp(),
    ),
  );
}

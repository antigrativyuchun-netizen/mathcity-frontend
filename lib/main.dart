import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app/app.dart';
import 'core/auth/auth_service.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/supabase/supabase_client_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Privacy / Families Policy: never fetch fonts from external CDNs at runtime.
  GoogleFonts.config.allowRuntimeFetching = false;
  usePathUrlStrategy();

  AppConfig.logActiveBackend();
  await SupabaseClientService.initializeIfConfigured();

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

  // Single global initialization of Google Sign-In singleton (safely guarded)
  try {
    await AuthService.init();
  } catch (e, stack) {
    if (kDebugMode) {
      debugPrint(
        '⚠️ [AuthService.init] Google Sign-In ogohlantirishi: $e\n$stack',
      );
    } else {
      debugPrint('[AuthService.init] ${e.runtimeType}');
    }
  }

  // Warm up backend in background (especially useful for Render free-tier instance cold start)
  if (AppConfig.backend == BackendProvider.render) {
    unawaited(ApiClient().warmUp());
  }

  runApp(
    const ProviderScope(
      child: MathCityApp(),
    ),
  );
}

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';

/// Secure session persistence backed by OS keychain/Keystore via FlutterSecureStorage
/// on mobile/desktop, falling back cleanly to SharedPreferences on Web.
class SecureSupabaseLocalStorage extends LocalStorage {
  static const String _sessionKey = 'supabase_auth_session_v1';
  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  const SecureSupabaseLocalStorage();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async {
    final val = await accessToken();
    return val != null && val.trim().isNotEmpty;
  }

  @override
  Future<String?> accessToken() async {
    if (!kIsWeb) {
      try {
        final secureVal = await _secure.read(key: _sessionKey);
        if (secureVal != null && secureVal.trim().isNotEmpty) {
          return secureVal;
        }
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_sessionKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    if (!kIsWeb) {
      try {
        await _secure.write(key: _sessionKey, value: persistSessionString);
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionKey, persistSessionString);
    } catch (_) {}
  }

  @override
  Future<void> removePersistedSession() async {
    if (!kIsWeb) {
      try {
        await _secure.delete(key: _sessionKey);
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    } catch (_) {}
  }
}

/// Central Supabase SDK coordinator for Auth, Realtime, and Private Storage.
class SupabaseClientService {
  static bool _initialized = false;

  static bool get isEnabled => AppConfig.backend == BackendProvider.supabase;

  static bool get isInitialized {
    if (!_initialized) return false;
    try {
      Supabase.instance;
      return true;
    } catch (_) {
      return false;
    }
  }

  static SupabaseClient? get clientOrNull =>
      isInitialized ? Supabase.instance.client : null;

  static Future<void> initializeIfConfigured() async {
    if (!isEnabled || _initialized) return;
    if (!AppConfig.hasSupabaseClientConfiguration) {
      throw UnsupportedError(
        'BACKEND=supabase tanlangan, lekin SUPABASE_URL yoki SUPABASE_ANON_KEY kiritilmagan.',
      );
    }
    AppConfig.assertClientSafeAnonKey(AppConfig.supabaseAnonKey);

    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        localStorage: SecureSupabaseLocalStorage(),
      ),
    );
    _initialized = true;
  }

  static String? get currentAccessToken =>
      clientOrNull?.auth.currentSession?.accessToken;

  static Future<String?> refreshAccessToken() async {
    final client = clientOrNull;
    if (client == null) return null;
    try {
      final res = await client.auth.refreshSession();
      return res.session?.accessToken;
    } catch (_) {
      return null;
    }
  }

  static Future<void> signOut() async {
    final client = clientOrNull;
    if (client == null) return;
    try {
      await client.auth.signOut();
    } catch (_) {}
  }

  static Future<String?> createSignedUrl({
    required String bucket,
    required String path,
    int expiresInSeconds = 3600,
  }) async {
    final client = clientOrNull;
    if (client == null) return null;
    try {
      return await client.storage
          .from(bucket)
          .createSignedUrl(path, expiresInSeconds);
    } catch (_) {
      return null;
    }
  }
}

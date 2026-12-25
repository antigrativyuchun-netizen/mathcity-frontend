import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../storage/session_credentials.dart';

/// Native sessions use secure storage. Browsers keep their own local session.
class SecureSupabaseLocalStorage extends LocalStorage {
  const SecureSupabaseLocalStorage();

  @override
  Future<void> initialize() => SessionCredential.migrateLegacySessions();

  @override
  Future<bool> hasAccessToken() async {
    final val = await accessToken();
    return val != null && val.trim().isNotEmpty;
  }

  @override
  Future<String?> accessToken() => SessionCredential.supabase.read();

  @override
  Future<void> persistSession(String persistSessionString) =>
      SessionCredential.supabase.save(persistSessionString);

  @override
  Future<void> removePersistedSession() => SessionCredential.supabase.remove();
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

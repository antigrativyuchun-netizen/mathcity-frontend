import 'dart:convert';
import 'package:flutter/foundation.dart';

enum BackendProvider {
  render,
  supabase;

  static BackendProvider parse(String value) {
    switch (value.trim().toLowerCase()) {
      case 'render':
        return BackendProvider.render;
      case 'supabase':
        return BackendProvider.supabase;
      default:
        throw ArgumentError.value(value, 'BACKEND', 'Use render or supabase.');
    }
  }
}

class AppConfig {
  static const String appName = 'MathCity AI';
  static const String appVersion = '1.0.19';
  static const int appBuildNumber = 20;

  static bool isVersionBelowMinimum(String currentVersion, String minVersion) {
    final curParts = currentVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final minParts = minVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final len = curParts.length > minParts.length ? curParts.length : minParts.length;
    for (int i = 0; i < len; i++) {
      final c = i < curParts.length ? curParts[i] : 0;
      final m = i < minParts.length ? minParts[i] : 0;
      if (c < m) return true;
      if (c > m) return false;
    }
    return false;
  }

  static const String _backendDefine = String.fromEnvironment(
    'BACKEND',
    defaultValue: 'supabase',
  );
  static const String _renderApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Client-safe configuration only. Never add a Supabase service-role key here.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://jorlwvnjbbzxtvhqcggo.supabase.co',
  );
  /// Keep a staging install with the Play package name isolated from existing
  /// production credentials and offline queues, including during upgrades.
  static String get storageScope =>
      Uri.tryParse(supabaseUrl)?.host == 'szloqepqhpaydjfjaedw.supabase.co'
          ? 'closed_staging.'
          : '';

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_Skm9Am9RWquzwIj6VNtLPA_5fD1WmLz',
  );

  /// Web OAuth Client ID from Google Cloud Console (Public ID, not a secret).
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: String.fromEnvironment(
      'GOOGLE_WEB_CLIENT_ID',
      defaultValue:
          '608766203356-d6oq3gvc5n199671ho1npgr240afkjup.apps.googleusercontent.com',
    ),
  );

  /// iOS OAuth Client ID from Google Cloud Console.
  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue:
        '608766203356-d6oq3gvc5n199671ho1npgr240afkjup.apps.googleusercontent.com',
  );

  static const String androidPackageName = 'com.mathcityai.mathcity_ai';

  static BackendProvider get backend => BackendProvider.parse(_backendDefine);

  static bool get hasSupabaseClientConfiguration =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  static void assertClientSafeAnonKey(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return;
    if (trimmed.startsWith('sb_secret_')) {
      throw StateError(
        'Security violation: SUPABASE_SERVICE_ROLE_KEY cannot be embedded in client builds.',
      );
    }
    final parts = trimmed.split('.');
    if (parts.length == 3) {
      try {
        final normalized = base64Url.normalize(parts[1]);
        final claims =
            jsonDecode(utf8.decode(base64Url.decode(normalized))) as Map?;
        if (claims != null && claims['role'] == 'service_role') {
          throw StateError(
            'Security violation: SUPABASE_SERVICE_ROLE_KEY cannot be embedded in client builds.',
          );
        }
      } catch (e) {
        if (e is StateError) rethrow;
      }
    }
  }

  static String? _overrideBaseUrl;

  /// Resolves the root API URL for OAuth callbacks across Render and Supabase.
  static String get productionApiUrl {
    if (backend == BackendProvider.supabase) {
      return _resolveApiBaseUrl(
        provider: BackendProvider.supabase,
        renderBaseUrl: '',
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );
    }
    return _renderApiBaseUrl;
  }

  static String get supabaseEdgeFunctionsUrl {
    final clean = _cleanRootUrl(supabaseUrl);
    return '$clean/functions/v1';
  }

  static String get supabaseStorageUrl {
    final clean = _cleanRootUrl(supabaseUrl);
    return '$clean/storage/v1';
  }

  static String get apiBaseUrl => baseUrl;

  /// Resolves active API base URL. Supabase mode fails closed if client config
  /// is absent and NEVER falls back to Render.
  static String get baseUrl {
    final override = _overrideBaseUrl;
    return _resolveApiBaseUrl(
      provider: backend,
      renderBaseUrl: override != null && override.isNotEmpty
          ? override
          : _renderApiBaseUrl,
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
    );
  }

  @visibleForTesting
  static String resolveApiBaseUrl({
    required BackendProvider provider,
    required String renderBaseUrl,
    String? supabaseUrl,
    String? supabaseAnonKey,
  }) =>
      _resolveApiBaseUrl(
        provider: provider,
        renderBaseUrl: renderBaseUrl,
        supabaseUrl: supabaseUrl,
        supabaseAnonKey: supabaseAnonKey,
      );

  static String _resolveApiBaseUrl({
    required BackendProvider provider,
    required String renderBaseUrl,
    String? supabaseUrl,
    String? supabaseAnonKey,
  }) {
    if (provider == BackendProvider.supabase) {
      final cleanSupa = _cleanRootUrl(supabaseUrl ?? '');
      final cleanAnon = (supabaseAnonKey ?? '').trim();
      if (cleanSupa.isEmpty || cleanAnon.isEmpty) {
        throw UnsupportedError(
          'Supabase client configuration missing (SUPABASE_URL / SUPABASE_ANON_KEY); Render fallback is disabled.',
        );
      }
      assertClientSafeAnonKey(cleanAnon);
      return '$cleanSupa/functions/v1/mathcity-v1';
    }
    if (renderBaseUrl.trim().isEmpty) {
      throw UnsupportedError(
        'Legacy Render backend URL is disabled; configure SUPABASE_URL and SUPABASE_ANON_KEY.',
      );
    }
    return _formatApiUrl(renderBaseUrl);
  }

  static String _cleanRootUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  static String _formatApiUrl(String rawUrl) {
    final clean = _cleanRootUrl(rawUrl);
    return clean.endsWith('/api') ? clean : '$clean/api';
  }

  static void logActiveBackend() {
    debugPrint('[MathCity AI] Active backend: ${backend.name}');
  }

  /// Allows setting or overriding the API URL at runtime for local tests.
  static void setBaseUrl(String url) {
    _overrideBaseUrl = url;
  }
}

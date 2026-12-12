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
  static const String appVersion = '1.0.1';

  static const String _backendDefine = String.fromEnvironment(
    'BACKEND',
    defaultValue: 'render',
  );
  static const String _renderApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://mathcity-ai-api.onrender.com',
  );

  /// Client-safe configuration only. Never add a Supabase service-role key here.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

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

  static String? _overrideBaseUrl;

  /// Apple callback is still served by the Render-compatible legacy API.
  static String get productionApiUrl {
    _requireRenderProvider();
    return _renderApiBaseUrl;
  }

  static String get apiBaseUrl => baseUrl;

  /// The legacy API remains the default until Supabase route/auth parity is verified.
  /// Supabase selection fails closed so an incomplete build cannot send traffic to Render.
  static String get baseUrl {
    final override = _overrideBaseUrl;
    return _resolveApiBaseUrl(
      provider: backend,
      renderBaseUrl: override != null && override.isNotEmpty
          ? override
          : _renderApiBaseUrl,
    );
  }

  @visibleForTesting
  static String resolveApiBaseUrl({
    required BackendProvider provider,
    required String renderBaseUrl,
  }) =>
      _resolveApiBaseUrl(provider: provider, renderBaseUrl: renderBaseUrl);

  static String _resolveApiBaseUrl({
    required BackendProvider provider,
    required String renderBaseUrl,
  }) {
    if (provider != BackendProvider.render) {
      throw UnsupportedError(
        'Supabase client routes are not enabled yet; Render fallback is disabled.',
      );
    }
    return _formatApiUrl(renderBaseUrl);
  }

  static String _formatApiUrl(String rawUrl) {
    final clean =
        rawUrl.endsWith('/') ? rawUrl.substring(0, rawUrl.length - 1) : rawUrl;
    return clean.endsWith('/api') ? clean : '$clean/api';
  }

  static void logActiveBackend() {
    debugPrint('[MathCity AI] Active backend: ${backend.name}');
  }

  static void _requireRenderProvider() {
    if (backend == BackendProvider.supabase) {
      throw UnsupportedError(
        'BACKEND=supabase is not ready; no unverified request will be sent to Render.',
      );
    }
  }

  /// Allows setting or overriding the API URL at runtime for Render/local tests.
  static void setBaseUrl(String url) {
    _overrideBaseUrl = url;
  }
}

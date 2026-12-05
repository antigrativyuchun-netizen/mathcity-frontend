/// Markaziy production API Base URL (Render.com)
const String kApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://mathcity-ai-api.onrender.com',
);

class AppConfig {
  static const String appName = 'MathCity AI';
  static const String appVersion = '1.0.1';

  /// Primary Production API Base URL on Render (Authoritative Default)
  static const String productionApiUrl = kApiBaseUrl;
  static const String localApiUrl = 'http://localhost:4000';
  static String get apiBaseUrl => baseUrl;

  /// Web OAuth Client ID from Google Cloud Console (Public ID, not a secret)
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: String.fromEnvironment(
      'GOOGLE_WEB_CLIENT_ID',
      defaultValue:
          '608766203356-d6oq3gvc5n199671ho1npgr240afkjup.apps.googleusercontent.com',
    ),
  );

  /// iOS OAuth Client ID from Google Cloud Console
  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue:
        '608766203356-d6oq3gvc5n199671ho1npgr240afkjup.apps.googleusercontent.com',
  );

  /// Android Application Package Name
  static const String androidPackageName = 'com.mathcityai.mathcity_ai';

  static String? _overrideBaseUrl;

  /// Returns active API base URL:
  /// - Defaults to 24/7 Render cloud: https://mathcity-ai-api.onrender.com
  /// - Can be overridden via --dart-define=API_BASE_URL=...
  static String get baseUrl {
    if (_overrideBaseUrl != null && _overrideBaseUrl!.isNotEmpty) {
      return _formatApiUrl(_overrideBaseUrl!);
    }
    return _formatApiUrl(kApiBaseUrl);
  }

  /// Helper to ensure URL does not end with trailing slash and ends with /api
  static String _formatApiUrl(String rawUrl) {
    final clean =
        rawUrl.endsWith('/') ? rawUrl.substring(0, rawUrl.length - 1) : rawUrl;
    return clean.endsWith('/api') ? clean : '$clean/api';
  }

  /// Allows setting or overriding API URL at runtime
  static void setBaseUrl(String url) {
    _overrideBaseUrl = url;
  }
}

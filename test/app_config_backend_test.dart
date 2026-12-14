import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/config/app_config.dart';

void main() {
  group('BackendProvider', () {
    test('uses Production Supabase as the active default with zero Render URL', () {
      expect(AppConfig.backend, BackendProvider.supabase);
      expect(
        AppConfig.baseUrl,
        'https://jorlwvnjbbzxtvhqcggo.supabase.co/functions/v1/mathcity-v1',
      );
      expect(AppConfig.baseUrl.contains('onrender.com'), isFalse);
    });

    test('rejects unknown provider values instead of silently selecting Render',
        () {
      expect(() => BackendProvider.parse('unknown'), throwsArgumentError);
    });

    test('fails closed when Render backend is explicitly requested without URL',
        () {
      expect(
        () => AppConfig.resolveApiBaseUrl(
          provider: BackendProvider.render,
          renderBaseUrl: '',
        ),
        throwsUnsupportedError,
      );
    });

    test('fails closed for Supabase if URL or anon key is empty', () {
      expect(
        () => AppConfig.resolveApiBaseUrl(
          provider: BackendProvider.supabase,
          renderBaseUrl: '',
          supabaseUrl: '',
          supabaseAnonKey: 'sb_publishable_example',
        ),
        throwsUnsupportedError,
      );
      expect(
        () => AppConfig.resolveApiBaseUrl(
          provider: BackendProvider.supabase,
          renderBaseUrl: '',
          supabaseUrl: 'https://jorlwvnjbbzxtvhqcggo.supabase.co',
          supabaseAnonKey: '',
        ),
        throwsUnsupportedError,
      );
    });
  });
}

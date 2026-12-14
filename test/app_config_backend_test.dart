import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/config/app_config.dart';

void main() {
  group('BackendProvider', () {
    test('keeps Render as the current default', () {
      expect(AppConfig.backend, BackendProvider.render);
      expect(AppConfig.baseUrl, 'https://mathcity-ai-api.onrender.com/api');
    });

    test('selected Supabase backend never falls back to Render', () {
      if (AppConfig.backend == BackendProvider.supabase) {
        expect(() => AppConfig.baseUrl, throwsUnsupportedError);
      } else {
        expect(AppConfig.baseUrl, 'https://mathcity-ai-api.onrender.com/api');
      }
    });

    test('parses explicit provider values', () {
      expect(BackendProvider.parse('render'), BackendProvider.render);
      expect(BackendProvider.parse('SUPABASE'), BackendProvider.supabase);
    });

    test('rejects unknown provider values instead of silently selecting Render',
        () {
      expect(() => BackendProvider.parse('unknown'), throwsArgumentError);
    });

    test('normalizes the Render API path', () {
      expect(
        AppConfig.resolveApiBaseUrl(
          provider: BackendProvider.render,
          renderBaseUrl: 'https://api.example.test/',
        ),
        'https://api.example.test/api',
      );
    });

    test('fails closed for Supabase until its route adapter is ready', () {
      expect(
        () => AppConfig.resolveApiBaseUrl(
          provider: BackendProvider.supabase,
          renderBaseUrl: 'https://mathcity-ai-api.onrender.com',
        ),
        throwsUnsupportedError,
      );
    });
  });
}

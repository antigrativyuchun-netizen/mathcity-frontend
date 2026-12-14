import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/config/app_config.dart';
import 'package:mathcity_ai/core/pricing/payment_policy.dart';
import 'package:mathcity_ai/core/supabase/supabase_client_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Supabase Cutover Config & Security Tests', () {
    test('resolves Edge Function URL for Supabase without touching Render', () {
      final resolved = AppConfig.resolveApiBaseUrl(
        provider: BackendProvider.supabase,
        renderBaseUrl: 'https://mathcity-ai-api.onrender.com',
        supabaseUrl: 'https://szloqepqhpaydjfjaedw.supabase.co/',
        supabaseAnonKey: 'public-anon-example-key',
      );
      expect(
        resolved,
        'https://szloqepqhpaydjfjaedw.supabase.co/functions/v1/mathcity-v1',
      );
      expect(resolved.contains('onrender.com'), isFalse);
    });

    test('fails closed when Supabase URL or Anon Key is missing', () {
      expect(
        () => AppConfig.resolveApiBaseUrl(
          provider: BackendProvider.supabase,
          renderBaseUrl: 'https://mathcity-ai-api.onrender.com',
          supabaseUrl: '',
          supabaseAnonKey: 'anon-key',
        ),
        throwsUnsupportedError,
      );
      expect(
        () => AppConfig.resolveApiBaseUrl(
          provider: BackendProvider.supabase,
          renderBaseUrl: 'https://mathcity-ai-api.onrender.com',
          supabaseUrl: 'https://szloqepqhpaydjfjaedw.supabase.co',
          supabaseAnonKey: '',
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects service_role JWT passed to client anon key guard', () {
      final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
      final payload =
          base64Url.encode(utf8.encode('{"role":"service_role","ref":"test"}'));
      final fakeServiceRoleJwt = '$header.$payload.sig';

      expect(
        () => AppConfig.assertClientSafeAnonKey(fakeServiceRoleJwt),
        throwsStateError,
      );
    });

    test('SecureSupabaseLocalStorage persists, reads, and clears sessions',
        () async {
      SharedPreferences.setMockInitialValues({});
      const storage = SecureSupabaseLocalStorage();
      await storage.initialize();
      expect(await storage.hasAccessToken(), isFalse);

      await storage.persistSession('{"access_token":"tok_123"}');
      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), '{"access_token":"tok_123"}');

      await storage.removePersistedSession();
      expect(await storage.hasAccessToken(), isFalse);
    });

    test('preserves Google Play billing policy separation', () {
      expect(
        PaymentPolicy.allowsExternalPayments(googlePlayOverride: true),
        isFalse,
      );
      expect(
        PaymentPolicy.shouldShowExternalComingSoon(googlePlayOverride: true),
        isFalse,
      );
    });
  });
}

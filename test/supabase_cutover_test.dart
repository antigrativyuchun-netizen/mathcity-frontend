import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/config/app_config.dart';
import 'package:mathcity_ai/core/pricing/payment_policy.dart';
import 'package:mathcity_ai/core/supabase/supabase_client_service.dart';
import 'package:mathcity_ai/features/support/support_screen.dart';
import 'package:mathcity_ai/shared/models/lesson_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Supabase Cutover Config & Security Tests', () {
    test('resolves Edge Function URL for Supabase without touching Render', () {
      final resolved = AppConfig.resolveApiBaseUrl(
        provider: BackendProvider.supabase,
        renderBaseUrl: '',
        supabaseUrl: 'https://jorlwvnjbbzxtvhqcggo.supabase.co/',
        supabaseAnonKey: 'sb_publishable_example_key',
      );
      expect(
        resolved,
        'https://jorlwvnjbbzxtvhqcggo.supabase.co/functions/v1/mathcity-v1',
      );
      expect(resolved.contains('onrender.com'), isFalse);
    });

    test('fails closed when Supabase URL or Anon Key is missing', () {
      expect(
        () => AppConfig.resolveApiBaseUrl(
          provider: BackendProvider.supabase,
          renderBaseUrl: '',
          supabaseUrl: '',
          supabaseAnonKey: 'anon-key',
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

    test('rejects service_role JWT or sb_secret_ passed to client anon key guard', () {
      final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
      final payload =
          base64Url.encode(utf8.encode('{"role":"service_role","ref":"test"}'));
      final fakeServiceRoleJwt = '$header.$payload.sig';

      expect(
        () => AppConfig.assertClientSafeAnonKey(fakeServiceRoleJwt),
        throwsStateError,
      );
      expect(
        () => AppConfig.assertClientSafeAnonKey('sb_secret_not_allowed_in_client'),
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

    test('detects legacy versions below Supabase minimum version', () {
      expect(AppConfig.appVersion, '1.0.19');
      expect(AppConfig.appBuildNumber, 20);
      expect(AppConfig.isVersionBelowMinimum('1.0.1', '1.0.3'), isTrue);
      expect(AppConfig.isVersionBelowMinimum('1.0.3', '1.0.3'), isFalse);
      expect(AppConfig.isVersionBelowMinimum('1.1.0', '1.0.3'), isFalse);
    });

    test('LessonModel.fromJson parses JSON-string encoded keyPoints and gallery',
        () {
      final model = LessonModel.fromJson({
        'id': 'lesson-g1-1',
        'courseId': 'course-g1',
        'grade': 1,
        'mode': 'kids',
        'title': 'Baland va past',
        'topicKey': 'baland_past',
        'description': 'Test dars',
        'keyPoints': '["Baland–past...","Kattaga kichik"]',
        'gallery': '["https://example.com/a.png"]',
      });

      expect(model.keyPoints, ['Baland–past...', 'Kattaga kichik']);
      expect(model.gallery, ['https://example.com/a.png']);
    });

    test('SupportMessageItem.fromJson decodes Supabase snake_case admin rows', () {
      final msg = SupportMessageItem.fromJson({
        'id': 'sm-1',
        'sender_role': 'ADMIN',
        'message': 'Salom, yordam beramiz!',
        'image_url': 'https://jorlwvnjbbzxtvhqcggo.supabase.co/storage/v1/object/sign/a.png',
        'created_at': '2026-12-17T05:00:00Z',
        'read_at': '2026-12-17T05:01:00Z',
      });

      expect(msg.isAdmin, isTrue);
      expect(msg.status, 'READ');
      expect(msg.attachmentUrl, contains('supabase.co'));
      expect(msg.text, 'Salom, yordam beramiz!');
    });

    test('QuestionModel.fromJson parses optionsJson from live lesson-g1-01 payload',
        () {
      final q = QuestionModel.fromJson({
        'id': 'q-lesson-g1-01-t1',
        'prompt': 'Quyidagilardan qaysi biri rang xossasini bildiradi?',
        'type': 'MULTIPLE_CHOICE',
        'optionsJson': '["Sariq","Katta","Dumaloq","Og‘ir"]',
        'orderIndex': 1,
      });

      expect(q.options, equals(['Sariq', 'Katta', 'Dumaloq', 'Og‘ir']));
      expect(q.options.length, 4);
    });
  });
}

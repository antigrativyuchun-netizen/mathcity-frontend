import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/privacy/consent_policy.dart';
import 'package:mathcity_ai/core/storage/storage_service.dart';
import 'package:mathcity_ai/features/onboarding/age_gate_screen.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient.setKidsGuestMode(false);
  });

  tearDown(() {
    ApiClient.setKidsGuestMode(false);
  });

  group('ConsentPolicy regional digital consent ages', () {
    test('enforces COPPA 13, GDPR 14-16, and conservative default 16', () {
      // US (COPPA 13)
      expect(ConsentPolicy.consentAgeForRegion('US'), 13);
      expect(ConsentPolicy.requiresParentalConsent(age: 12, countryCode: 'US'),
          isTrue);
      expect(ConsentPolicy.requiresParentalConsent(age: 13, countryCode: 'US'),
          isFalse);

      // Spain / Italy (GDPR 14)
      expect(ConsentPolicy.consentAgeForRegion('ES'), 14);
      expect(ConsentPolicy.requiresParentalConsent(age: 13, countryCode: 'ES'),
          isTrue);
      expect(ConsentPolicy.requiresParentalConsent(age: 14, countryCode: 'ES'),
          isFalse);

      // France (GDPR 15)
      expect(ConsentPolicy.consentAgeForRegion('FR'), 15);
      expect(ConsentPolicy.requiresParentalConsent(age: 14, countryCode: 'FR'),
          isTrue);
      expect(ConsentPolicy.requiresParentalConsent(age: 15, countryCode: 'FR'),
          isFalse);

      // Germany / Unknown (conservative 16)
      expect(ConsentPolicy.consentAgeForRegion('DE'), 16);
      expect(ConsentPolicy.consentAgeForRegion('OTHER'), 16);
      expect(ConsentPolicy.requiresParentalConsent(age: 13, countryCode: 'DE'),
          isTrue);
      expect(
          ConsentPolicy.requiresParentalConsent(age: 15, countryCode: 'OTHER'),
          isTrue);
      expect(ConsentPolicy.requiresParentalConsent(age: 16, countryCode: 'DE'),
          isFalse);
      expect(ConsentPolicy.requiresParentalConsent(age: 18, countryCode: 'UZ'),
          isFalse);
    });
  });

  group('Kids Guest Mode strict zero-PII network barrier', () {
    test('ApiClient rejects EVERY outgoing request when Guest Mode is active',
        () async {
      ApiClient.setKidsGuestMode(true);
      int adapterCalls = 0;
      final client = ApiClient();
      final originalAdapter = client.dio.httpClientAdapter;
      client.dio.httpClientAdapter = _CountingAdapter(() => adapterCalls++);
      addTearDown(() => client.dio.httpClientAdapter = originalAdapter);

      for (final path in [
        '/auth/login',
        '/auth/register',
        '/auth/google',
        '/students/me',
        '/ai/chat',
        '/ai/voice',
        '/support/messages',
        '/announcements/active',
        '/leaderboard',
        '/subscriptions/google-play/intent',
      ]) {
        await expectLater(
          () => client.dio.get(path),
          throwsA(predicate<DioException>(
            (e) =>
                e.type == DioExceptionType.cancel &&
                e.error == 'KIDS_GUEST_NETWORK_BLOCKED',
          )),
        );
      }
      expect(adapterCalls, 0);
    });

    test('StudentNotifier.enterKidsGuestMode creates zero-PII local guest',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container
          .read(studentProvider.notifier)
          .enterKidsGuestMode(age: 9, countryCode: 'DE');

      final st = container.read(studentProvider).student!;
      expect(st.isGuest, isTrue);
      expect(st.email, isEmpty);
      expect(st.id, 'local_guest');
      expect(st.age, 9);
      expect(st.mode, 'KIDS');
      expect(st.isBlockedByParentalConsent, isTrue);
      expect(ApiClient.isKidsGuestModeActive, isTrue);
      expect(await StorageService.isKidsGuestMode(), isTrue);
      expect(await StorageService.hasPassedAgeGate(), isTrue);
    });

    testWidgets('AgeGateScreen renders blank neutral DOB and region selector',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: AgeGateScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const Key('age_gate_day')), findsOneWidget);
      expect(find.byKey(const Key('age_gate_month')), findsOneWidget);
      expect(find.byKey(const Key('age_gate_year')), findsOneWidget);
      expect(find.byKey(const Key('age_gate_region')), findsOneWidget);
      expect(find.byKey(const Key('age_gate_continue')), findsOneWidget);
      // No pre-auth Google/Apple/email buttons on the neutral age gate!
      expect(find.textContaining('Google'), findsNothing);
      expect(find.textContaining('Email'), findsNothing);
    });
  });
}

class _CountingAdapter implements HttpClientAdapter {
  final VoidCallback onFetch;
  _CountingAdapter(this.onFetch);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    onFetch();
    throw StateError('Network MUST NOT be called in Kids Guest Mode!');
  }

  @override
  void close({bool force = false}) {}
}

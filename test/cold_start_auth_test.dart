import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mathcity_ai/core/auth/auth_service.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/core/storage/storage_service.dart';
import 'package:mathcity_ai/core/widgets/media_disclosure.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/features/auth/login_screen.dart';

class _ScriptedHttpClientAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options, int callIndex)
      handler;
  int calls = 0;

  _ScriptedHttpClientAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls += 1;
    return handler(options, calls);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json; charset=utf-8'],
    },
  );
}

ResponseBody _htmlBody(int statusCode, String html) {
  return ResponseBody.fromString(
    html,
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['text/html; charset=utf-8'],
    },
  );
}

Map<String, dynamic> _validLoginPayload() => {
      'success': true,
      'data': {
        'token': 'jwt-access-token',
        'refreshToken': 'jwt-refresh-token',
        'isNewUser': false,
        'profileCompleted': true,
        'user': {
          'id': 'stu-1',
          'email': 'ali@mathcity.uz',
          'username': 'ali_math',
          'displayName': 'Ali',
          'age': 11,
          'mode': 'KIDS',
          'grade': 5,
          'profileCompleted': true,
          'coinBalance': 50,
          'totalXP': 200,
          'level': 2,
          'cityLevel': 1,
          'subscription': {
            'status': 'FREE_TRIAL_ACTIVE',
            'plan': 'FREE',
            'planName': 'Bepul',
            'priceMonthlyUzs': 29000,
            'isProActive': false,
            'isMaxActive': false,
          },
        },
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AccountAccess.accept(AgeCheckResult(outcome: AgeCheckOutcome.allowedForAccount,
        dateOfBirth: DateTime(1990,1,1),countryCode: 'UZ'));
    SharedPreferences.setMockInitialValues({});
    ApiClient().resetWarmUpForTest();
    AuthService.configureForTest(
      authRetryDelays: const [
        Duration(milliseconds: 10),
        Duration(milliseconds: 20),
        Duration(milliseconds: 30),
      ],
    );
  });

  tearDown(() {
    AccountAccess.close();
    AuthService.configureForTest();
    ApiClient().resetWarmUpForTest();
  });

  group('Account changes during network requests', () {
    final api = ApiClient();
    late HttpClientAdapter previousAdapter;
    setUp(() {
      previousAdapter = api.dio.httpClientAdapter;
      api.clearAuthToken();
    });
    tearDown(() {
      api.dio.httpClientAdapter = previousAdapter;
      GuestSessionManager.instance.endSession();
      ApiClient.setGuestMode(false);
      api.clearAuthToken();
    });

    test('a late registration response cannot replace a guest', () async {
      final started = Completer<void>();
      final reply = Completer<ResponseBody>();
      api.dio.httpClientAdapter = _ScriptedHttpClientAdapter((request, _) {
        started.complete();
        return reply.future;
      });
      final pending = AuthService().register(
        name: 'Test',
        loginOrEmail: 'test_account',
        password: 'Synthetic123',
        dob: DateTime(1990),
        countryCode: 'UZ',
        acceptedTerms: true,
      );
      await started.future;
      ApiClient.setGuestMode(true);
      GuestSessionManager.instance.startSession();
      reply.complete(_jsonBody(201, _validLoginPayload()));
      expect((await pending).success, isFalse);
      expect(ApiClient.isGuestModeActive, isTrue);
      expect(GuestSessionManager.instance.isActive, isTrue);
      expect(api.authToken, isNull);
      expect(await StorageService.getAuthToken(), isNull);
      expect(await StorageService.getRefreshToken(), isNull);
      expect(await StorageService.getCachedStudent(), isNull);
    });

    test('switching sessions stops a delayed authentication retry', () async {
      var tries = 0;
      final pending = api.runIdempotentAuthRequest<void>(
        () async {
          tries++;
          throw TimeoutException('test');
        },
        retryDelays: const [Duration(milliseconds: 1)],
        onStatus: (_) => api.clearAuthToken(),
      );
      await expectLater(pending, throwsA(isA<DioException>().having(
          (e) => e.error, 'cancelled for a new session', 'SESSION_CHANGED')));
      expect(tries, 1);
    });

    test('login without refresh credentials cannot inherit a previous token',
        () async {
      await StorageService.saveRefreshToken('previous-account');
      final payload = _validLoginPayload();
      (payload['data'] as Map).remove('refreshToken');
      final adapter = _ScriptedHttpClientAdapter(
          (_, __) async => _jsonBody(200, payload));
      api.dio.httpClientAdapter = adapter;
      final revision = api.sessionRevision;
      final result = await AuthService().login(
          identifier: 'new-account', password: 'Synthetic123');
      expect(result.success, isTrue);
      expect(await StorageService.getRefreshToken(), isNull);
      expect(await StorageService.getAuthToken(), 'jwt-access-token');
      AccountAccess.authenticated();
      await expectLater(
        api.dio.post('/activity/heartbeat',
            options: Options(extra: {'sessionRevision': revision})),
        throwsA(isA<DioException>().having(
            (e) => e.error, 'previous account', 'SESSION_CHANGED')),
      );
      expect(adapter.calls, 1);
    });

    for (final status in [401, 403, 503]) {
      test('refresh HTTP $status only ends access for a rejected session',
          () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        AccountAccess.authenticated();
        api.setAuthToken('expired-token');
        await StorageService.saveAuthToken('expired-token');
        await StorageService.saveRefreshToken('test-refresh');
        await StorageService.saveCachedStudent({'id': 'student'});
        final paths = <String>[];
        api.dio.httpClientAdapter = _ScriptedHttpClientAdapter((request, _) async {
          paths.add(request.path);
          return _jsonBody(request.path == '/auth/refresh' ? status : 401,
              {'success': false});
        });
        expect(container.read(studentProvider).isAuthenticated, isTrue);
        expect(MediaDisclosure.available, isTrue);
        await expectLater(api.dio.get('/profile/summary'),
            throwsA(isA<DioException>()));
        expect(paths, ['/profile/summary', '/auth/refresh']);
        final retained = status == 503;
        expect(MediaDisclosure.available, retained);
        expect(AccountAccess.eligible, retained);
        expect(container.read(studentProvider).isAuthenticated, retained);
        expect(api.authToken != null, retained);
        expect(await StorageService.hasAuthToken(), retained);
        expect(await StorageService.getRefreshToken() != null, retained);
        expect(await StorageService.getCachedStudent() != null, retained);
      });
    }
  });

  group('1. Strict Auth Error Classification & Backoff Retry', () {
    test('401 INVALID_CREDENTIALS rejects immediately without retry and reports wrong credentials', () async {
      final adapter = _ScriptedHttpClientAdapter((options, callIndex) async {
        return _jsonBody(401, {
          'success': false,
          'code': 'INVALID_CREDENTIALS',
          'error': 'Login yoki parol noto‘g‘ri.',
        });
      });
      final dio = Dio(BaseOptions(baseUrl: 'https://mock.test/api'))
        ..httpClientAdapter = adapter;
      AuthService.configureForTest(
        dio: dio,
        authRetryDelays: const [
          Duration(milliseconds: 10),
          Duration(milliseconds: 20),
        ],
      );

      final result = await AuthService().login(
        identifier: 'ali_math',
        password: 'wrong',
      );

      expect(adapter.calls, 1);
      expect(result.success, isFalse);
      expect(result.isCredentialError, isTrue);
      expect(result.isServerUnavailable, isFalse);
      expect(result.errorMessage, 'Login yoki parol noto‘g‘ri.');
    });

    test('502 HTML gateway, 503 DB_UNAVAILABLE, timeout & HTTP null/connectionError NEVER say wrong password and retry with backoff', () async {
      for (final scenario in ['502_html', '503_db', 'timeout', 'conn_null']) {
        final adapter = _ScriptedHttpClientAdapter((options, callIndex) async {
          switch (scenario) {
            case '502_html':
              return _htmlBody(502, '<html><body>Bad Gateway</body></html>');
            case '503_db':
              return _jsonBody(503, {
                'success': false,
                'code': 'DB_UNAVAILABLE',
                'error': 'Server ma’lumotlar bazasi uyg‘onmoqda.',
              });
            case 'timeout':
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.receiveTimeout,
              );
            default:
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              );
          }
        });

        final dio = Dio(BaseOptions(baseUrl: 'https://mock.test/api'))
          ..httpClientAdapter = adapter;
        AuthService.configureForTest(
          dio: dio,
          authRetryDelays: const [
            Duration(milliseconds: 10),
            Duration(milliseconds: 20),
          ],
        );

        final statusUpdates = <String>[];
        final result = await AuthService().login(
          identifier: 'ali_math',
          password: 'CorrectPassword123!',
          onWarmUpStatus: statusUpdates.add,
        );

        // Initial attempt + 2 retries = 3 calls
        expect(adapter.calls, 3, reason: 'Expected retries for $scenario');
        expect(statusUpdates.length, 2, reason: 'Expected status updates for $scenario');
        expect(result.success, isFalse);
        expect(result.isCredentialError, isFalse);
        expect(result.isServerUnavailable, isTrue);
        expect(result.errorMessage, isNot(contains('noto‘g‘ri')));
        expect(result.errorMessage, contains('uyg‘onmoqda'));
      }
    });

    test('503 DB_UNAVAILABLE then 502 then 200 succeeds automatically on retry without user re-tapping', () async {
      final adapter = _ScriptedHttpClientAdapter((options, callIndex) async {
        if (callIndex == 1) {
          return _jsonBody(503, {
            'success': false,
            'code': 'DB_UNAVAILABLE',
            'error': 'DB waking up',
          });
        }
        if (callIndex == 2) {
          return _htmlBody(502, '<html>502 Bad Gateway</html>');
        }
        return _jsonBody(200, _validLoginPayload());
      });

      final dio = Dio(BaseOptions(baseUrl: 'https://mock.test/api'))
        ..httpClientAdapter = adapter;
      AuthService.configureForTest(
        dio: dio,
        authRetryDelays: const [
          Duration(milliseconds: 10),
          Duration(milliseconds: 20),
          Duration(milliseconds: 30),
        ],
      );

      final notices = <String>[];
      final result = await AuthService().login(
        identifier: 'ali_math',
        password: 'CorrectPassword123!',
        onWarmUpStatus: notices.add,
      );

      expect(adapter.calls, 3);
      expect(notices.length, 2);
      expect(result.success, isTrue);
      expect(result.student?.displayName, 'Ali');
    });

    test('register and forgot-password share cold-start classification and never blame password on 502/503', () async {
      final adapter = _ScriptedHttpClientAdapter((options, callIndex) async {
        if (options.path == '/auth/register') {
          if (callIndex == 1) {
            return _jsonBody(503, {'success': false, 'code': 'DB_UNAVAILABLE'});
          }
          return _jsonBody(201, _validLoginPayload());
        }
        return _htmlBody(502, '<html>Bad Gateway</html>');
      });

      final dio = Dio(BaseOptions(baseUrl: 'https://mock.test/api'))
        ..httpClientAdapter = adapter;
      AuthService.configureForTest(
        dio: dio,
        authRetryDelays: const [Duration(milliseconds: 10)],
      );

      final regResult = await AuthService().register(
        name: 'Ali',
        loginOrEmail: 'ali_new_12',
        acceptedTerms: true,
        password: 'Password123!',
        confirmPassword: 'Password123!',
        dob: DateTime(2005, 5, 15),
      );
      expect(regResult.success, isTrue);

      final resetRes = await AuthService().requestPasswordReset('ali_new_12');
      expect(resetRes['success'], isFalse);
      expect(resetRes['isServerUnavailable'], isTrue);
      expect(resetRes['message'].toString(), contains('uyg‘onmoqda'));
    });

    test('Payment verify POST is NEVER retried automatically in ApiClient global onError interceptor', () async {
      AccountAccess.authenticated();
      final originalAdapter = ApiClient().dio.httpClientAdapter;
      final adapter = _ScriptedHttpClientAdapter((options, callIndex) async {
        return _jsonBody(503, {'success': false, 'error': 'Busy'});
      });
      ApiClient().dio.httpClientAdapter = adapter;
      addTearDown(() => ApiClient().dio.httpClientAdapter = originalAdapter);

      await expectLater(
        () => ApiClient().dio.post('/subscriptions/google-play/verify', data: {'purchaseToken': 'tok'}),
        throwsA(isA<DioException>()),
      );
      expect(adapter.calls, 1);
    });
  });

  group('2. Background Warm-up & LoginScreen Queueing + Retry UI', () {
    test('warmUp polls /health and /health/db until DB returns 200 and updates warmUpStatus', () async {
      int dbPolls = 0;
      final adapter = _ScriptedHttpClientAdapter((options, callIndex) async {
        if (options.path.endsWith('/health/db')) {
          dbPolls += 1;
          if (dbPolls < 2) {
            return _jsonBody(503, {'ok': false, 'code': 'DB_UNAVAILABLE'});
          }
          return _jsonBody(200, {'ok': true, 'db': 'connected'});
        }
        return _jsonBody(200, {'ok': true, 'status': 'healthy'});
      });
      final probeDio = Dio(
        BaseOptions(
          baseUrl: 'https://mock.test',
          validateStatus: (s) => s != null && s < 500,
        ),
      )..httpClientAdapter = adapter;

      expect(ApiClient().warmUpStatus.value, ServerWarmUpStatus.idle);
      await ApiClient().warmUp(
        force: true,
        maxWait: const Duration(seconds: 5),
        pollDelays: const [Duration(milliseconds: 10), Duration(milliseconds: 10)],
        probeDio: probeDio,
      );

      expect(dbPolls, 2);
      expect(ApiClient().warmUpStatus.value, ServerWarmUpStatus.ready);
      expect(ApiClient().isServerWakingUp.value, isFalse);
    });

    testWidgets('LoginScreen shows warm-up notice while warming, queues login tap, and handles 401 vs 503 Retry UI cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Start an active warm-up that finishes after a controlled Completer
      final warmUpGate = Completer<ResponseBody>();
      final warmUpAdapter = _ScriptedHttpClientAdapter((options, callIndex) async {
        if (options.path.endsWith('/health/db')) {
          return _jsonBody(200, {'ok': true, 'db': 'connected'});
        }
        return warmUpGate.future;
      });
      final warmUpDio = Dio(BaseOptions(baseUrl: 'https://mock.test'))
        ..httpClientAdapter = warmUpAdapter;

      bool loginReject401 = false;
      final authAdapter = _ScriptedHttpClientAdapter((options, callIndex) async {
        if (loginReject401) {
          return _jsonBody(401, {
            'success': false,
            'code': 'INVALID_CREDENTIALS',
            'error': 'Login yoki parol noto‘g‘ri.',
          });
        }
        return _jsonBody(503, {
          'success': false,
          'code': 'DB_UNAVAILABLE',
          'error': 'DB starting',
        });
      });
      final authDio = Dio(BaseOptions(baseUrl: 'https://mock.test/api'))
        ..httpClientAdapter = authAdapter;

      AuthService.configureForTest(
        dio: authDio,
        authRetryDelays: const [Duration(milliseconds: 10)],
      );

      unawaited(
        ApiClient().warmUp(
          force: true,
          maxWait: const Duration(seconds: 5),
          pollDelays: const [Duration(milliseconds: 10)],
          probeDio: warmUpDio,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const LoginScreen(),
          ),
        ),
      );
      await tester.pump();

      // Warm-up banner visible immediately while warming
      expect(find.text('Server uyg‘onmoqda, taxminan 1 daqiqa'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Login yoki emailingizni kiriting'),
        'ali_math',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Parolingizni kiriting'),
        'Secret123!',
      );
      await tester.ensureVisible(find.text('Kirish'));
      await tester.tap(find.text('Kirish'));
      await tester.pump();

      // Queued behind warm-up: /auth/login should NOT fire until warmUpGate completes
      expect(authAdapter.calls, 0);
      expect(find.textContaining('navbatga qo‘yildi'), findsOneWidget);

      // Complete warm-up -> login runs automatically and retries 503
      warmUpGate.complete(_jsonBody(200, {'ok': true}));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 25));
      }

      expect(authAdapter.calls, 2); // initial + 1 retry
      expect(find.text('Login yoki parol noto‘g‘ri.'), findsNothing);
      expect(find.textContaining('uyg‘onmoqda'), findsWidgets);
      expect(find.text('Qayta urinish'), findsOneWidget);

      // Next, test real 401 -> shows wrong password and hides Qayta urinish
      loginReject401 = true;
      await tester.ensureVisible(find.text('Qayta urinish'));
      await tester.tap(find.text('Qayta urinish'));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 25));
      }

      expect(find.text('Login yoki parol noto‘g‘ri.'), findsOneWidget);
      expect(find.text('Qayta urinish'), findsNothing);
    });
  });
}

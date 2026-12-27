import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/auth/auth_service.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/core/storage/storage_service.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';
import 'package:mathcity_ai/features/auth/account_entry_screen.dart';
import 'package:mathcity_ai/features/auth/forgot_password_screen.dart';
import 'package:mathcity_ai/features/auth/mathcity_kirish_access.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:mathcity_kirish/mathcity_kirish.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json; charset=utf-8'],
    },
  );
}

Map<String, dynamic> _activeStudentJson({
  required String id,
  required String email,
  required String username,
  List<String> completedLessons = const ['lesson-g1-01', 'lesson-g1-02'],
}) =>
    {
      'id': id,
      'email': email,
      'username': username,
      'displayName': 'Sinov O‘quvchi',
      'dateOfBirth': '2000-06-15',
      'age': 26,
      'countryCode': 'UZ',
      'mode': 'KIDS',
      'grade': 6,
      'coinBalance': 120,
      'coins': 120,
      'totalXP': 350,
      'level': 3,
      'cityLevel': 2,
      'profileCompleted': true,
      'completedLessons': completedLessons,
      'completedLessonsCount': completedLessons.length,
    };

class _HarnessHost extends ConsumerStatefulWidget {
  const _HarnessHost({
    required this.ageGateRunner,
    required this.onGoHome,
    required this.onPushRoute,
    this.onSupport,
    this.onAdapterCreated,
    this.recoverySubmit,
    this.recoveryStatusCheck,
  });

  final AgeGateRunner ageGateRunner;
  final RouteNavigator onGoHome;
  final RouteNavigator onPushRoute;
  final Future<void> Function(BuildContext)? onSupport;
  final void Function(MathCityKirishAccess adapter)? onAdapterCreated;
  final RecoverySubmitRunner? recoverySubmit;
  final RecoveryStatusRunner? recoveryStatusCheck;

  @override
  ConsumerState<_HarnessHost> createState() => _HarnessHostState();
}

class _HarnessHostState extends ConsumerState<_HarnessHost> {
  late final MathCityKirishAccess _adapter;

  @override
  void initState() {
    super.initState();
    _adapter = MathCityKirishAccess(
      ref: ref,
      ageGateRunner: widget.ageGateRunner,
      goHome: widget.onGoHome,
      pushRoute: widget.onPushRoute,
      onSupport: widget.onSupport,
      recoverySubmit: widget.recoverySubmit,
      recoveryStatusCheck: widget.recoveryStatusCheck,
    );
    widget.onAdapterCreated?.call(_adapter);
  }

  @override
  void dispose() {
    _adapter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AccountEntryScreen(accessOverride: _adapter);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final adultUzSelection = AgeCheckResult(
    outcome: AgeCheckOutcome.allowedForAccount,
    dateOfBirth: DateTime(2000, 6, 15),
    countryCode: 'UZ',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient.setGuestMode(false);
    GuestSessionManager.instance.endSession();
    AccountAccess.close();
    AuthService.configureForTest(dio: null, authRetryDelays: const []);
  });

  tearDown(() {
    AuthService.configureForTest(dio: null, authRetryDelays: null);
    ApiClient.setGuestMode(false);
    GuestSessionManager.instance.endSession();
    AccountAccess.close();
  });

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
  }

  group('Item 1 — Unified REVERIFICATION_REQUIRED vs Genuine PENDING vs Restricted', () {
    test(
        'Legacy plain 403 REVERIFICATION_REQUIRED (no recoveryStatus) routes to needsReverification, NEVER pendingReview',
        () {
      final err = DioException(
        requestOptions: RequestOptions(path: '/auth/google'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/auth/google'),
          statusCode: 403,
          data: {
            'success': false,
            'recoveryProof': 'a' * 64,
            'error': {'code': 'REVERIFICATION_REQUIRED'},
          },
        ),
      );
      final res = AuthService.classifyAuthError(
        err,
        fallbackCredentialMsg: 'err',
        genericNetworkMsg: 'net',
      );
      expect(res.needsReverification, isTrue);
      expect(res.isPendingReview, isFalse);
      expect(res.recoveryStatus, 'REQUIRED');
      expect(res.recoveryProof, 'a' * 64);
    });

    test(
        '403 REVERIFICATION_REQUIRED with recoveryStatus=PENDING routes to isPendingReview; DENIED/REVOKED routes to restricted without proof',
        () {
      final pendingErr = DioException(
        requestOptions: RequestOptions(path: '/auth/google'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/auth/google'),
          statusCode: 403,
          data: {
            'success': false,
            'recoveryStatus': 'PENDING',
            'recoveryProof': 'b' * 64,
            'error': {'code': 'REVERIFICATION_REQUIRED'},
          },
        ),
      );
      final pRes = AuthService.classifyAuthError(
        pendingErr,
        fallbackCredentialMsg: 'err',
        genericNetworkMsg: 'net',
      );
      expect(pRes.isPendingReview, isTrue);
      expect(pRes.needsReverification, isFalse);
      expect(pRes.recoveryProof, 'b' * 64);

      final deniedErr = DioException(
        requestOptions: RequestOptions(path: '/auth/login'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/auth/login'),
          statusCode: 403,
          data: {
            'success': false,
            'recoveryStatus': 'DENIED',
            'error': {'code': 'ACCOUNT_RESTRICTED'},
          },
        ),
      );
      final dRes = AuthService.classifyAuthError(
        deniedErr,
        fallbackCredentialMsg: 'err',
        genericNetworkMsg: 'net',
      );
      expect(dRes.isPendingReview, isFalse);
      expect(dRes.needsReverification, isFalse);
      expect(dRes.isAgeDenied, isTrue);
      expect(dRes.recoveryProof, isNull);
    });

    testWidgets(
        'Legacy/REQUIRED 403 shows "Hisobingizni qayta tasdiqlash kerak" without Guest button, explicit submit opens genuine PENDING with read-only refresh and ZERO raw UUID',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        return _jsonResponse(403, {
          'success': false,
          'recoveryProof': 'c' * 64,
          'error': {'code': 'REVERIFICATION_REQUIRED'},
        });
      });
      AuthService.configureForTest(dio: dio, authRetryDelays: const []);

      int submitCalls = 0;
      int statusChecks = 0;
      final fakeCaseUuid = '12345678-1234-4123-8123-1234567890ab';
      MathCityKirishAccess? adapter;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: _HarnessHost(
              ageGateRunner: (_) async {
                AccountAccess.accept(adultUzSelection);
                return adultUzSelection;
              },
              onGoHome: (_, __) {},
              onPushRoute: (_, __) {},
              onAdapterCreated: (a) => adapter = a,
              recoverySubmit: (proof, dob, country) async {
                submitCalls++;
                return fakeCaseUuid;
              },
              recoveryStatusCheck: (proof) async {
                statusChecks++;
                return statusChecks == 1 ? 'PENDING' : 'ELIGIBLE';
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AccountAccess.accept(adultUzSelection);
      final ctx = tester.element(find.byType(AccountEntryScreen));
      await tester.runAsync(() => adapter!.password(ctx, 'legacy_user', 'Secret123!'));
      await tester.pumpAndSettle();

      // Must show ReverificationRequiredView, NOT false PendingReviewView, and ZERO Guest button!
      expect(find.text('Hisobingizni qayta tasdiqlash kerak'), findsOneWidget);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsNothing);
      expect(find.text('Mehmon sifatida davom etish'), findsNothing);
      expect(submitCalls, 0);

      // User explicitly taps "Tasdiqlashni boshlash"
      await tapVisible(tester, find.byKey(const ValueKey('start_reverification')));
      await tester.pumpAndSettle();
      expect(find.text('Yoshingizni qayta tasdiqlang'), findsOneWidget);
      expect(find.text('Mehmon sifatida davom etish'), findsNothing);

      // Select valid 18+ UZ DOB and submit explicitly
      final picker = tester
          .widget<ModernBirthDatePicker>(find.byType(ModernBirthDatePicker));
      picker.onDayChanged(12);
      picker.onMonthChanged(4);
      picker.onYearChanged(1999);
      tester
          .widget<DropdownButtonFormField<String>>(
              find.byType(DropdownButtonFormField<String>))
          .onChanged!('UZ');
      await tester.pump();
      await tapVisible(tester, find.text('Davom etish'));
      await tester.pumpAndSettle();

      // Exactly 1 explicit submit -> now in genuine PendingReviewView, ZERO raw UUID, ZERO Guest!
      expect(submitCalls, 1);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsOneWidget);
      expect(find.text('Mehmon sifatida davom etish'), findsNothing);
      expect(find.textContaining(fakeCaseUuid), findsNothing);
      expect(find.textContaining('cccccccc'), findsNothing);

      // Tap "Holatni yangilash" (read-only check 1 -> still PENDING, submitCalls stays 1)
      await tapVisible(
          tester, find.byKey(const ValueKey('refresh_pending_status')));
      await tester.pumpAndSettle();
      expect(statusChecks, 1);
      expect(submitCalls, 1);
      expect(find.textContaining('hali ko‘rib chiqilmoqda'), findsOneWidget);

      // Tap "Holatni yangilash" (read-only check 2 -> ELIGIBLE -> returns to Entry for fresh sign-in)
      await tapVisible(
          tester, find.byKey(const ValueKey('refresh_pending_status')));
      await tester.pumpAndSettle();
      expect(statusChecks, 2);
      expect(submitCalls, 1);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsNothing);
    });

    testWidgets(
        'Genuine server-confirmed recoveryStatus=PENDING opens PendingReviewView with refresh; DENIED revokes access',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        return _jsonResponse(403, {
          'success': false,
          'recoveryStatus': 'PENDING',
          'recoveryProof': 'd' * 64,
          'error': {'code': 'REVERIFICATION_REQUIRED'},
        });
      });
      AuthService.configureForTest(dio: dio, authRetryDelays: const []);

      final homeNavigations = <String>[];
      int supportCalls = 0;
      MathCityKirishAccess? adapter;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: _HarnessHost(
              ageGateRunner: (_) async {
                AccountAccess.accept(adultUzSelection);
                return adultUzSelection;
              },
              onGoHome: (_, loc) => homeNavigations.add(loc),
              onPushRoute: (_, __) {},
              onSupport: (_) async => supportCalls++,
              onAdapterCreated: (a) => adapter = a,
              recoveryStatusCheck: (_) async => 'DENIED',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AccountAccess.accept(adultUzSelection);
      final ctx = tester.element(find.byType(AccountEntryScreen));
      await tester.runAsync(() => adapter!.password(ctx, 'pending_user', 'Secret123!'));
      await tester.pumpAndSettle();

      expect(supportCalls, 0);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsOneWidget);
      expect(find.text('Mehmon sifatida davom etish'), findsNothing);
      expect(find.textContaining('dddddddd'), findsNothing);

      // Refresh returns DENIED -> blocks access, never opens Home
      await tapVisible(
          tester, find.byKey(const ValueKey('refresh_pending_status')));
      await tester.pumpAndSettle();
      expect(homeNavigations, isEmpty);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsNothing);
    });
  });

  group('Item 2 — Auth Error Classification, Resend & Password Reset Chain', () {
    test(
        'AuthService classifies 403 email_not_confirmed, 429 rate_limited, connectionError, and 5xx without mislabeling credentials',
        () {
      for (final scenario in [
        (403, {'error': {'code': 'email_not_confirmed'}}, 'verify'),
        (429, {'error': {'code': 'rate_limited'}}, 'rate'),
        (503, {'error': {'code': 'auth_unavailable'}}, 'unavailable'),
      ]) {
        final res = AuthService.classifyAuthError(
          DioException(
            requestOptions: RequestOptions(path: '/auth/login'),
            type: DioExceptionType.badResponse,
            response: Response(
              requestOptions: RequestOptions(path: '/auth/login'),
              statusCode: scenario.$1,
              data: scenario.$2,
            ),
          ),
          fallbackCredentialMsg: 'Login yoki parol noto‘g‘ri.',
          genericNetworkMsg: 'Server mavjud emas.',
        );
        expect(res.isCredentialError, isFalse,
            reason: 'Scenario ${scenario.$3} must never claim bad password');
        if (scenario.$3 == 'verify') expect(res.needsEmailVerification, isTrue);
        if (scenario.$3 == 'rate') expect(res.isRateLimited, isTrue);
        if (scenario.$3 == 'unavailable') expect(res.isServerUnavailable, isTrue);
      }

      final net = AuthService.classifyAuthError(
        DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          type: DioExceptionType.connectionError,
        ),
        fallbackCredentialMsg: 'Login yoki parol noto‘g‘ri.',
        genericNetworkMsg: 'Server mavjud emas.',
      );
      expect(net.isNetworkError, isTrue);
      expect(net.isCredentialError, isFalse);
    });

    testWidgets(
        'ForgotPasswordScreen supports deep-link recoveryAccessToken reset, preserves password bytes, and rejects expired token (410)',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      String? sentAccessToken;
      String? sentNewPassword;
      int resetCalls = 0;

      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path == '/auth/reset-password') {
          resetCalls++;
          final map = Map<String, dynamic>.from(options.data as Map);
          sentAccessToken = map['accessToken']?.toString();
          sentNewPassword = map['newPassword']?.toString();
          if (resetCalls == 1) {
            return _jsonResponse(410, {
              'success': false,
              'error': {
                'code': 'recovery_token_invalid',
                'message': 'Tiklash havolasi eskirgan.',
              },
            });
          }
          return _jsonResponse(200, {
            'success': true,
            'message': 'Parol muvaffaqiyatli yangilandi.',
          });
        }
        return _jsonResponse(404, {'success': false});
      });
      AuthService.configureForTest(dio: dio, authRetryDelays: const []);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ForgotPasswordScreen(
              recoveryAccessToken: 'recovery-jwt-fixture',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Yangi parol o‘rnatish'), findsOneWidget);
      await tester.enterText(
          find.byKey(const Key('reset_password_new')), ' NewP@ss 2026 ');
      await tester.enterText(
          find.byKey(const Key('reset_password_confirm')), ' NewP@ss 2026 ');
      await tapVisible(tester, find.byKey(const Key('reset_password_submit')));
      await tester.pumpAndSettle();

      expect(sentAccessToken, 'recovery-jwt-fixture');
      expect(sentNewPassword, ' NewP@ss 2026 ');
      expect(find.text('Tiklash havolasi eskirgan.'), findsOneWidget);

      await tapVisible(tester, find.byKey(const Key('reset_password_submit')));
      await tester.pumpAndSettle();
      expect(resetCalls, 2);
    });
  });

  group('Item 3 — Social Entry Screen (Image 1), Legal Links & Session Guard', () {
    testWidgets(
        'Social entry shows Telegram, Phone, Google G, Apple, Privacy/Terms, honest coming-soon notices, and ZERO Guest/password UI',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final pushedRoutes = <String>[];

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: _HarnessHost(
              ageGateRunner: (_) async => adultUzSelection,
              onGoHome: (_, __) {},
              onPushRoute: (_, loc) => pushedRoutes.add(loc),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TELEGRAM'), findsOneWidget);
      expect(find.text('TELEFON RAQAM'), findsOneWidget);
      expect(find.byKey(const Key('social_google_button')), findsOneWidget);
      expect(find.byKey(const Key('social_apple_button')), findsOneWidget);
      expect(find.text('Mehmon sifatida boshlash'), findsNothing);
      expect(find.text('Mehmon sifatida davom etish'), findsNothing);
      expect(find.text('Hisobga kirish'), findsNothing);
      expect(find.byType(TextField), findsNothing);

      // Telegram, Phone, and Apple show honest coming-soon notices
      await tapVisible(tester, find.byKey(const Key('social_telegram_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Telegram orqali kirish tez orada'), findsOneWidget);

      await tapVisible(tester, find.byKey(const Key('social_phone_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Telefon raqam orqali kirish tez orada'), findsOneWidget);

      await tapVisible(tester, find.byKey(const Key('social_apple_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Apple orqali kirish tez orada'), findsOneWidget);

      // Legal links work
      await tapVisible(tester, find.byKey(const ValueKey('privacy')));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const ValueKey('terms')));
      await tester.pumpAndSettle();
      expect(pushedRoutes, ['/privacy-policy', '/terms']);
    });

    testWidgets(
        'Google button skips age dialog -> runs Google auth directly -> opens Home ONCE',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int ageChecks = 0;
      int googleCalls = 0;
      int homeOpens = 0;

      final fakeAccess = _FakeSocialAccess(
        onCheckAge: () async {
          ageChecks++;
          return GateResult.allowed;
        },
        onGoogle: () async {
          googleCalls++;
          return LoginResult.ready;
        },
        onEnterHome: () async {
          homeOpens++;
          return true;
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: AccountEntryScreen(accessOverride: fakeAccess),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapVisible(tester, find.byKey(const Key('social_google_button')));
      await tester.pumpAndSettle();

      expect(ageChecks, 0);
      expect(googleCalls, 1);
      expect(homeOpens, 1);
      expect(find.text('Sana va hudud'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    test(
        'ApiClient permits directOAuth POST /auth/google when AccountAccess.eligible is false (never CLOUD_ACCESS_BLOCKED)',
        () async {
      AccountAccess.close();
      ApiClient.setGuestMode(false);
      expect(AccountAccess.eligible, isFalse);

      final client = ApiClient();
      final prevAdapter = client.dio.httpClientAdapter;
      bool reachedServer = false;
      client.dio.httpClientAdapter = _ScriptedAdapter((options) async {
        reachedServer = true;
        return _jsonResponse(200, {'success': true});
      });
      try {
        final res = await client.dio.post(
          '/auth/google',
          data: const {'idToken': 'probe'},
          options: Options(extra: const {'directOAuth': true}),
        );
        expect(reachedServer, isTrue);
        expect(res.statusCode, 200);
      } finally {
        client.dio.httpClientAdapter = prevAdapter;
      }
    });

    testWidgets(
        'Revoked / stale login attempt cannot open Home via EntrySessionGuard',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final completer = Completer<ResponseBody>();
      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = _ScriptedAdapter((_) => completer.future);
      AuthService.configureForTest(dio: dio, authRetryDelays: const []);

      final homeNavigations = <String>[];
      MathCityKirishAccess? adapter;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: _HarnessHost(
              ageGateRunner: (_) async {
                AccountAccess.accept(adultUzSelection);
                return adultUzSelection;
              },
              onGoHome: (_, loc) => homeNavigations.add(loc),
              onPushRoute: (_, __) {},
              onAdapterCreated: (a) => adapter = a,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AccountAccess.accept(adultUzSelection);
      final ctx = tester.element(find.byType(AccountEntryScreen));
      final outcome = await tester.runAsync(() async {
        final future = adapter!.password(ctx, 'demo_user', 'Secret123!');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        // Revoke mid-flight (simulating logout/account switch) before response arrives
        adapter!.revoke();
        completer.complete(_jsonResponse(200, {
          'success': true,
          'data': {
            'token': 'stale-tok',
            'refreshToken': 'stale-ref',
            'profileCompleted': true,
            'user': _activeStudentJson(
              id: 'student-stale-1',
              email: 'stale@example.invalid',
              username: 'stale_u',
            ),
          },
        }));
        return future;
      });
      await tester.pumpAndSettle();

      expect(outcome, LoginResult.cancelled);
      expect(homeNavigations, isEmpty);
      await StorageService.clearAuthToken();
    });

    testWidgets(
        'Verified session opens Home once and preserves completed lessons',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = _ScriptedAdapter((_) async {
        return _jsonResponse(200, {
          'success': true,
          'data': {
            'token': 'tok-active-1',
            'refreshToken': 'ref-active-1',
            'profileCompleted': true,
            'user': _activeStudentJson(
              id: 'student-active-99',
              email: 'active@example.invalid',
              username: 'active_u',
              completedLessons: const ['lesson-g1-01', 'lesson-g1-02', 'lesson-g1-03'],
            ),
          },
        });
      });
      AuthService.configureForTest(dio: dio, authRetryDelays: const []);

      final homeNavigations = <String>[];
      final container = ProviderContainer();
      addTearDown(container.dispose);
      MathCityKirishAccess? adapter;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: _HarnessHost(
              ageGateRunner: (_) async {
                AccountAccess.accept(adultUzSelection);
                return adultUzSelection;
              },
              onGoHome: (_, loc) => homeNavigations.add(loc),
              onPushRoute: (_, __) {},
              onAdapterCreated: (a) => adapter = a,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AccountAccess.accept(adultUzSelection);
      final ctx = tester.element(find.byType(AccountEntryScreen));
      final res =
          await tester.runAsync(() => adapter!.password(ctx, 'active_u', 'Secret123!'));
      expect(res, LoginResult.ready);

      final firstOpen = await adapter!.enterHome(ctx);
      final secondOpen = await adapter!.enterHome(ctx);
      expect(firstOpen, isTrue);
      expect(secondOpen, isFalse);
      expect(homeNavigations, ['/kids/home']);
      expect(
        container.read(studentProvider).student?.completedLessons.length,
        3,
      );
      await tester.runAsync(StorageService.clearAuthToken);
    });
  });
}

class _FakeSocialAccess implements MathCityAccess {
  _FakeSocialAccess({
    required this.onCheckAge,
    required this.onGoogle,
    required this.onEnterHome,
  });

  final Future<GateResult> Function() onCheckAge;
  final Future<LoginResult> Function() onGoogle;
  final Future<bool> Function() onEnterHome;

  @override
  Future<GateResult> checkAge(BuildContext context) => onCheckAge();

  @override
  Future<LoginResult> google(BuildContext context) => onGoogle();

  @override
  Future<LoginResult> password(
          BuildContext context, String login, String password) async =>
      LoginResult.unavailable;

  @override
  Future<bool> enterHome(BuildContext context) => onEnterHome();

  @override
  Future<void> guest(BuildContext context) async {}

  @override
  Future<void> forgotPassword(BuildContext context) async {}

  @override
  Future<void> support(BuildContext context) async {}

  @override
  Future<void> privacy(BuildContext context) async {}

  @override
  Future<void> terms(BuildContext context) async {}
}

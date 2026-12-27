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
import 'package:mathcity_ai/features/profile/hudud_session_provider.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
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
    this.resendConfirmation,
  });

  final AgeGateRunner ageGateRunner;
  final RouteNavigator onGoHome;
  final RouteNavigator onPushRoute;
  final Future<void> Function(BuildContext)? onSupport;
  final void Function(MathCityKirishAccess adapter)? onAdapterCreated;
  final RecoverySubmitRunner? recoverySubmit;
  final RecoveryStatusRunner? recoveryStatusCheck;
  final ResendConfirmationRunner? resendConfirmation;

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
      resendConfirmation: widget.resendConfirmation,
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
        'Legacy/REQUIRED 403 shows "Hisobingizni qayta tasdiqlash kerak", never auto-submits, explicit submit opens genuine PENDING with read-only refresh and ZERO raw UUID',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        // Legacy server plain 403 REVERIFICATION_REQUIRED without recoveryStatus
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

      await tapVisible(tester, find.byKey(const ValueKey('start')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('id')), 'legacy_user');
      await tester.enterText(find.byKey(const ValueKey('pass')), 'Secret123!');
      await tapVisible(tester, find.byKey(const ValueKey('password')));
      await tester.pumpAndSettle();

      // Must show ReverificationRequiredView, NOT false PendingReviewView!
      expect(find.text('Hisobingizni qayta tasdiqlash kerak'), findsOneWidget);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsNothing);
      expect(submitCalls, 0);

      // User explicitly taps "Tasdiqlashni boshlash"
      await tapVisible(tester, find.byKey(const ValueKey('start_reverification')));
      await tester.pumpAndSettle();
      expect(find.text('Yoshingizni qayta tasdiqlang'), findsOneWidget);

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

      // Exactly 1 explicit submit -> now in genuine PendingReviewView, ZERO raw UUID!
      expect(submitCalls, 1);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsOneWidget);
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
              recoveryStatusCheck: (_) async => 'DENIED',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapVisible(tester, find.byKey(const ValueKey('start')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('id')), 'pending_user');
      await tester.enterText(find.byKey(const ValueKey('pass')), 'Secret123!');
      await tapVisible(tester, find.byKey(const ValueKey('password')));
      await tester.pumpAndSettle();

      expect(supportCalls, 0);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsOneWidget);
      expect(find.textContaining('dddddddd'), findsNothing);

      // Refresh returns DENIED -> blocks access, never opens Home
      await tapVisible(
          tester, find.byKey(const ValueKey('refresh_pending_status')));
      await tester.pumpAndSettle();
      expect(homeNavigations, isEmpty);
      expect(find.text('So‘rov ko‘rib chiqilmoqda'), findsNothing);
    });
  });

  group('Item 2 — Email, Username, Confirmation Resend & Password Reset Chain', () {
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
        'Email+password and username+password reach same account with verbatim password; 403 email_not_confirmed offers working resend button',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final capturedPayloads = <Map<String, dynamic>>[];
      bool emailConfirmed = false;
      int resendCalls = 0;

      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = _ScriptedAdapter((options) async {
        if (options.path == '/auth/login') {
          final map = Map<String, dynamic>.from(options.data as Map);
          capturedPayloads.add(map);
          if (!emailConfirmed) {
            return _jsonResponse(403, {
              'success': false,
              'error': {'code': 'email_not_confirmed'},
            });
          }
          return _jsonResponse(200, {
            'success': true,
            'data': {
              'token': 'tok-valid-1',
              'refreshToken': 'ref-valid-1',
              'isNewUser': false,
              'profileCompleted': true,
              'user': _activeStudentJson(
                id: 'student-same-01',
                email: 'demo@example.invalid',
                username: 'Demo_User1',
              ),
            },
          });
        }
        return _jsonResponse(404, {'success': false});
      });
      AuthService.configureForTest(dio: dio, authRetryDelays: const []);

      final homeNavigations = <String>[];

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
              resendConfirmation: (id) async {
                resendCalls++;
                expect(id, 'demo@example.invalid');
                return {
                  'success': true,
                  'message': 'Yangi tasdiqlash xati yuborildi.',
                };
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapVisible(tester, find.byKey(const ValueKey('start')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('id')),
        '  demo@example.invalid  ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('pass')),
        ' P@ss word! ',
      );
      await tapVisible(tester, find.byKey(const ValueKey('password')));
      await tester.pumpAndSettle();

      // Unconfirmed -> shows EmailVerificationNeededView with resend button
      expect(find.text('Email manzilini tasdiqlang'), findsOneWidget);
      await tapVisible(
          tester, find.byKey(const ValueKey('resend_confirmation')));
      await tester.pumpAndSettle();
      expect(resendCalls, 1);
      expect(find.text('Yangi tasdiqlash xati yuborildi.'), findsOneWidget);

      // Confirm email, return to login, sign in with email+password -> opens Home ONCE
      emailConfirmed = true;
      await tapVisible(tester, find.byKey(const ValueKey('email_verify_back')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('id')),
        '  demo@example.invalid  ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('pass')),
        ' P@ss word! ',
      );
      await tapVisible(tester, find.byKey(const ValueKey('password')));
      await tester.pumpAndSettle();

      expect(capturedPayloads.last['identifier'], 'demo@example.invalid');
      expect(capturedPayloads.last['password'], ' P@ss word! ');
      expect(homeNavigations, ['/kids/home']);

      // Logout cleanly & sign in with USERNAME + exact same password -> SAME account
      homeNavigations.clear();
      await StorageService.clearAuthToken();
      ApiClient().clearAuthToken();
      AccountAccess.close();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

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
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapVisible(tester, find.byKey(const ValueKey('start')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('id')), '  Demo_User1  ');
      await tester.enterText(find.byKey(const ValueKey('pass')), ' P@ss word! ');
      await tapVisible(tester, find.byKey(const ValueKey('password')));
      await tester.pumpAndSettle();

      expect(capturedPayloads.last['identifier'], 'Demo_User1');
      expect(capturedPayloads.last['password'], ' P@ss word! ');
      expect(homeNavigations, ['/kids/home']);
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

      // Retry with fresh valid server response -> succeeds cleanly
      await tapVisible(tester, find.byKey(const Key('reset_password_submit')));
      await tester.pumpAndSettle();
      expect(resetCalls, 2);
    });
  });

  group('Entry UX — Guest, Back, Legal, 429/5xx & Stale Session Guard', () {
    testWidgets(
        'Welcome -> Guest clears Hududim; Privacy/Terms/Forgot work; Back wipes credentials',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final homeNavigations = <String>[];
      final pushedRoutes = <String>[];
      final container = ProviderContainer();
      addTearDown(container.dispose);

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
              onPushRoute: (_, loc) => pushedRoutes.add(loc),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapVisible(tester, find.byKey(const ValueKey('privacy')));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const ValueKey('terms')));
      await tester.pumpAndSettle();
      expect(pushedRoutes, ['/privacy-policy', '/terms']);

      await tapVisible(tester, find.byKey(const ValueKey('start')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('pass')), 'TempPass1!');
      await tapVisible(tester, find.byKey(const ValueKey('forgot')));
      await tester.pumpAndSettle();
      expect(pushedRoutes.last, '/auth/forgot-password');

      await tapVisible(tester, find.byKey(const ValueKey('back')));
      await tester.pumpAndSettle();
      expect(find.text('Mehmon sifatida boshlash'), findsOneWidget);

      await tapVisible(tester, find.byKey(const ValueKey('guest')));
      await tester.pumpAndSettle();
      expect(container.read(studentProvider).isGuest, isTrue);
      expect(container.read(hududSessionProvider).session, isNull);
      expect(container.read(hududSessionProvider).isEligible, isFalse);
      expect(homeNavigations, ['/kids/home']);
    });

    testWidgets(
        '429 and 503 never claim bad credentials or open Home/pendingReview',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int step = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = _ScriptedAdapter((_) async {
        step++;
        if (step == 1) {
          return _jsonResponse(429, {
            'success': false,
            'error': {'code': 'rate_limited'},
          });
        }
        return _jsonResponse(503, {
          'success': false,
          'error': {'code': 'auth_unavailable'},
        });
      });
      AuthService.configureForTest(dio: dio, authRetryDelays: const []);

      final homeNavigations = <String>[];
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
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tapVisible(tester, find.byKey(const ValueKey('start')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('id')), 'demo_user');
      await tester.enterText(find.byKey(const ValueKey('pass')), 'Secret123!');

      await tapVisible(tester, find.byKey(const ValueKey('password')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Urinishlar soni ko‘paydi'), findsOneWidget);
      expect(find.textContaining('Login yoki parolni tekshiring'), findsNothing);

      await tapVisible(tester, find.byKey(const ValueKey('password')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Xizmatga ulanib bo‘lmadi'), findsOneWidget);
      expect(find.textContaining('Login yoki parolni tekshiring'), findsNothing);
      expect(homeNavigations, isEmpty);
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

      await tapVisible(tester, find.byKey(const ValueKey('start')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('id')), 'demo_user');
      await tester.enterText(find.byKey(const ValueKey('pass')), 'Secret123!');
      await tapVisible(tester, find.byKey(const ValueKey('password')));
      await tester.pump();

      // Revoke mid-flight (simulating logout/account switch) before response arrives
      adapter!.revoke();
      completer.complete(_jsonResponse(200, {
        'success': true,
        'data': {
          'token': 'tok-stale',
          'profileCompleted': true,
          'user': _activeStudentJson(
            id: 'student-stale',
            email: 'stale@example.invalid',
            username: 'stale_user',
          ),
        },
      }));
      await tester.pumpAndSettle();

      expect(homeNavigations, isEmpty);
    });
  });
}

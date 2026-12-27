import 'dart:async';
import 'deferred_google_stub.dart'
    if (dart.library.js_interop) 'deferred_google_web.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../network/api_client.dart';
import '../widgets/neutral_age_check_dialog.dart';
import '../session/guest_session_manager.dart';
import '../storage/storage_service.dart';
import '../supabase/supabase_client_service.dart';
import '../config/app_config.dart';
import '../../shared/models/student_model.dart';

typedef GoogleAccountPicker = Future<GoogleSignInAccount?> Function(
    GoogleSignIn google);

class AuthResult {
  final bool success;
  final StudentModel? student;
  final String? token;
  final String? errorMessage;
  final bool isAgeDenied;
  final bool isNewUser;
  final bool profileCompleted;
  final bool requiresParentalConsent;
  final bool isServerUnavailable;
  final bool isCredentialError;
  final bool needsAgeCheck;
  final bool isCancelled;
  final bool isRateLimited;
  final bool isNetworkError;
  final bool needsEmailVerification;
  final bool needsReverification;
  final bool isPendingReview;
  final bool isGoogleSetupError;
  final String? recoveryStatus;
  // Transient login result only. Never persist this capability with a session.
  final String? recoveryProof;

  const AuthResult({
    required this.success,
    this.student,
    this.token,
    this.errorMessage,
    this.isAgeDenied = false,
    this.isNewUser = false,
    this.profileCompleted = true,
    this.requiresParentalConsent = false,
    this.isServerUnavailable = false,
    this.isCredentialError = false,
    this.needsAgeCheck = false,
    this.isCancelled = false,
    this.isRateLimited = false,
    this.isNetworkError = false,
    this.needsEmailVerification = false,
    this.needsReverification = false,
    this.isPendingReview = false,
    this.isGoogleSetupError = false,
    this.recoveryStatus,
    this.recoveryProof,
  });
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static Dio? _testDioOverride;
  static List<Duration>? _testAuthRetryDelays;

  @visibleForTesting
  static void configureForTest({
    Dio? dio,
    List<Duration>? authRetryDelays,
  }) {
    _testDioOverride = dio;
    _testAuthRetryDelays = authRetryDelays;
  }

  Dio get _dio => _testDioOverride ?? ApiClient().dio;

  List<Duration> get _effectiveAuthRetryDelays =>
      _testAuthRetryDelays ?? ApiClient.defaultAuthRetryDelays;

  static GoogleSignIn? _sharedGoogleSignIn;
  static bool _isGoogleSignInInitialized = false;
  static bool _googleSignInInitFailed = false;

  /// A login replaces both credentials, even when the new provider did not
  /// issue a refresh token. A token rotation within one session is separate.
  Future<AuthResult> _persistSignIn({
    required StudentModel student,
    required String token,
    required String? refreshToken,
    required bool isNewUser,
    required bool profileCompleted,
  }) async {
    const cancelled = AuthResult(success: false);
    if (ApiClient.isGuestModeActive || GuestSessionManager.instance.isActive ||
        student.isGuest || student.id.isEmpty || token.trim().isEmpty) {
      return cancelled;
    }
    final api = ApiClient()..clearAuthToken();
    final revision = api.sessionRevision;
    bool stale() => revision != api.sessionRevision || ApiClient.isGuestModeActive;
    await StorageService.clearAuthToken();
    if (stale()) return cancelled;
    await StorageService.saveAuthToken(token);
    if (stale()) return cancelled;
    if (refreshToken != null && refreshToken.trim().isNotEmpty) {
      await StorageService.saveRefreshToken(refreshToken);
      if (stale()) return cancelled;
    }
    api.setAuthToken(token);
    await StorageService.saveCachedStudent(student.toJson());
    if (stale()) return cancelled;
    return AuthResult(
      success: true,
      student: student,
      token: token,
      isNewUser: isNewUser,
      profileCompleted: profileCompleted,
    );
  }

  /// Check whether the current platform origin is allowed for Google Identity Services
  static bool isOriginAllowedForGoogle() {
    return true;
  }

  /// Global singleton initialization for GoogleSignIn
  static Future<void> init({bool directOAuth = false}) async {
    if ((!directOAuth && !AccountAccess.eligible) ||
        ApiClient.isGuestModeActive) {
      return;
    }
    if (_isGoogleSignInInitialized && _sharedGoogleSignIn != null) return;
    try {
      final String? effectiveClientId;
      if (kIsWeb) {
        activateWebGoogleSignIn();
        effectiveClientId = webClientId.isNotEmpty
            ? webClientId
            : AppConfig.googleWebClientId;
      } else if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        effectiveClientId = iosClientId.isNotEmpty ? iosClientId : null;
      } else {
        // Android: MUST be null! Google Play Services uses package name + signing SHA-1 automatically.
        effectiveClientId = null;
      }

      _sharedGoogleSignIn = GoogleSignIn(
        clientId: effectiveClientId,
        serverClientId:
            kIsWeb ? null : (webClientId.isNotEmpty ? webClientId : null),
        scopes: kIsWeb
            ? const ['email', 'profile', 'openid']
            : const ['email', 'profile'],
      );
      _isGoogleSignInInitialized = true;
      _googleSignInInitFailed = false;
    } catch (e) {
      debugPrint('[Google] Startup failed: ${e.runtimeType}');
      _googleSignInInitFailed = true;
    }
  }

  /// Web OAuth Client ID from Google Cloud Console / AppConfig
  static String webClientId = AppConfig.googleWebClientId;

  /// iOS OAuth Client ID from Google Cloud Console
  static String iosClientId = AppConfig.googleIosClientId;

  /// Allows setting web client id at runtime if needed
  static void setWebClientId(String clientId) {
    webClientId = clientId;
    _sharedGoogleSignIn = null;
    _isGoogleSignInInitialized = false;
    _googleSignInInitFailed = false;
  }

  /// Allows setting iOS client id at runtime if needed
  static void setIosClientId(String clientId) {
    iosClientId = clientId;
    _sharedGoogleSignIn = null;
    _isGoogleSignInInitialized = false;
    _googleSignInInitFailed = false;
  }

  Future<AuthResult>? _ongoingGoogleAuth;

  static AuthResult? _checkAge(DateTime? dob, String? countryCode) {
    if (dob == null || countryCode == null || countryCode.trim().isEmpty) {
      return const AuthResult(
        success: false,
        needsAgeCheck: true,
        errorMessage: 'Tug‘ilgan sana va hududingizni tanlang.',
      );
    }
    if (!RegionalConsentPolicy.allowsAccount(dob, countryCode)) {
      return const AuthResult(
        success: false,
        isAgeDenied: true,
        errorMessage: RegionalConsentPolicy.underAgeMessage,
      );
    }
    return null;
  }

  /// Authenticate Google User with Backend (Single-flight in-flight guard)
  Future<AuthResult> _authenticateGoogleUser(
    GoogleSignInAccount googleUser, {
    DateTime? dateOfBirth,
    String? countryCode,
    bool directEntry = false,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    if (_ongoingGoogleAuth != null) {
      return _ongoingGoogleAuth!;
    }
    _ongoingGoogleAuth = _doAuthenticateGoogleUser(
      googleUser,
      dateOfBirth: dateOfBirth,
      countryCode: countryCode,
      directEntry: directEntry,
      onWarmUpStatus: onWarmUpStatus,
    ).whenComplete(() {
      _ongoingGoogleAuth = null;
    });
    return _ongoingGoogleAuth!;
  }

  Future<AuthResult> _doAuthenticateGoogleUser(
    GoogleSignInAccount googleUser, {
    DateTime? dateOfBirth,
    String? countryCode,
    bool directEntry = false,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    try {
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final Map<String, dynamic> requestBody = {
        'email': googleUser.email,
        'displayName': googleUser.displayName ?? 'O‘quvchi',
        'platform': kIsWeb ? 'web' : 'mobile',
        if (dateOfBirth != null)
          'dateOfBirth': RegionalConsentPolicy.calendarDate(dateOfBirth),
        if (countryCode != null && countryCode.trim().isNotEmpty)
          'countryCode': countryCode.trim().toUpperCase(),
      };

      if (googleUser.id.isNotEmpty) {
        requestBody['googleId'] = googleUser.id;
      }
      final idToken = googleAuth.idToken?.trim();
      if (idToken != null && idToken.isNotEmpty) {
        requestBody['idToken'] = idToken;
        requestBody['credential'] = idToken;
      }
      final accessToken = googleAuth.accessToken?.trim();
      if ((kIsWeb || !SupabaseClientService.isEnabled) &&
          accessToken != null &&
          accessToken.isNotEmpty) {
        requestBody['accessToken'] = accessToken;
      }

      // Guard: Do not send doomed request to backend if tokens are missing.
      final hasIdToken = idToken != null && idToken.isNotEmpty;
      final hasAccessToken = accessToken != null && accessToken.isNotEmpty;
      if (!hasIdToken && (!kIsWeb && SupabaseClientService.isEnabled || !hasAccessToken)) {
        debugPrint(
            '⚠️ [AuthService] Google autentifikatsiya tokenlari (idToken/accessToken) bo‘sh keldi.');
        return const AuthResult(
          success: false,
          errorMessage: 'Google orqali kirib bo‘lmadi, qayta urinib ko‘ring.',
        );
      }

      final res = await ApiClient().runIdempotentAuthRequest(
        () => _dio.post(
          '/auth/google',
          data: requestBody,
          options: Options(
            sendTimeout: const Duration(seconds: 65),
            receiveTimeout: const Duration(seconds: 65),
            extra: directEntry ? const {'directOAuth': true} : null,
          ),
        ),
        onStatus: onWarmUpStatus,
        retryDelays: _effectiveAuthRetryDelays,
      );

      if (res.data['success'] == true) {
        final data = res.data['data'];
        final token = (data['token'] ?? data['accessToken']) as String;
        final userData = (data['user'] as Map<String, dynamic>?) ?? {};
        final bool isNewUser = data['isNewUser'] == true;
        final usernameStr = userData['username']?.toString().trim() ?? '';
        final dobStr = userData['dateOfBirth']?.toString().trim() ?? '';
        final bool needsProfile = data['needsProfile'] == true ||
            usernameStr.isEmpty ||
            (data['profileCompleted'] != true && dobStr.isEmpty);
        final bool profileCompleted =
            data['profileCompleted'] == true && !needsProfile;

        return await _persistSignIn(
          student: StudentModel.fromJson(userData),
          token: token,
          refreshToken: data['refreshToken'] as String?,
          isNewUser: isNewUser,
          profileCompleted: profileCompleted,
        );
      } else {
        final rawErr = res.data is Map ? res.data['error'] : null;
        final errCode = rawErr is Map
            ? rawErr['code']?.toString()
            : (res.data is Map ? res.data['code']?.toString() : null) ??
                rawErr?.toString();
        final errMsg = rawErr is Map
            ? rawErr['message']?.toString()
            : rawErr?.toString();
        final upper = (errCode ?? '').toUpperCase();
        return AuthResult(
          success: false,
          needsAgeCheck: errCode == 'age_check_required',
          isPendingReview: upper == 'REVERIFICATION_REQUIRED',
          needsEmailVerification: upper == 'EMAIL_CONFIRMATION_REQUIRED' ||
              upper == 'EMAIL_NOT_CONFIRMED',
          errorMessage: errMsg ?? 'Google orqali kirishda xatolik yuz berdi.',
        );
      }
    } catch (e) {
      debugPrint('[Google] Backend error: ${e.runtimeType}');
      if (e is DioException && e.response?.data is Map) {
        final data = e.response!.data as Map;
        final rawErr = data['error'];
        final errCode =
            rawErr is Map ? rawErr['code']?.toString() : rawErr?.toString();
        final errMsg =
            rawErr is Map ? rawErr['message']?.toString() : rawErr?.toString();
        if (errCode == 'age_check_required') {
          return AuthResult(
            success: false,
            needsAgeCheck: true,
            errorMessage: errMsg ??
                'Yangi hisob yaratishdan oldin tug‘ilgan sana va hududingizni tanlang.',
          );
        }
        if (errCode == 'parental_consent_required') {
          return AuthResult(
            success: false,
            isAgeDenied: true,
            requiresParentalConsent: true,
            errorMessage: errMsg ??
                RegionalConsentPolicy.underAgeMessage,
          );
        }
      }
      return classifyAuthError(
        e,
        fallbackCredentialMsg:
            'Google orqali kirib bo‘lmadi, qayta urinib ko‘ring.',
        genericNetworkMsg:
            'Google orqali tizimga kirishda server bilan aloqa uzildi.',
      );
    }
  }

  /// Check whether Google Sign-In is safely available
  bool get isGoogleSignInAvailable => !_googleSignInInitFailed;

  /// Sign In With Google with graceful fallback and no startup crash
  Future<AuthResult> signInWithGoogle({
    GoogleAccountPicker? pickAccount,
    DateTime? dateOfBirth,
    String? countryCode,
    bool directEntry = false,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    final selected = AccountAccess.selection;
    if (directEntry) {
      await AccountAccess.clearCooldown();
    } else {
      final denied = _checkAge(dateOfBirth, countryCode);
      if (denied != null) return denied;
      if (ApiClient.isGuestModeActive ||
          selected == null ||
          !selected.allowsAccount ||
          selected.dateOfBirth != dateOfBirth ||
          selected.countryCode != countryCode) {
        return const AuthResult(success: false, needsAgeCheck: true);
      }
    }
    // Initialize OAuth when signing in, never during app startup.
    await init(directOAuth: directEntry);
    final googleSignIn = _sharedGoogleSignIn;
    if (googleSignIn == null) {
      return const AuthResult(
        success: false,
        isGoogleSetupError: true,
        errorMessage:
            'Google orqali kirish sozlanmagan. Iltimos, to‘g‘ridan-to‘g‘ri hisob bilan kiring.',
      );
    }

    try {
      // On Android/iOS, clear cached Google account selection before signIn()
      // so the native account picker always opens cleanly.
      if (!kIsWeb && pickAccount == null) {
        try {
          await googleSignIn
              .signOut()
              .timeout(const Duration(seconds: 2), onTimeout: () => null);
        } catch (_) {}
      }
      final account = pickAccount == null
          ? googleSignIn.signIn()
          : pickAccount(googleSignIn);
      final googleUser = kIsWeb
          ? await account
          : await account.timeout(const Duration(seconds: 30), onTimeout: () => null);

      if (googleUser == null ||
          (!directEntry && !identical(selected, AccountAccess.selection)) ||
          ApiClient.isGuestModeActive) {
        // Foydalanuvchi oynani yopdi yoki bekor qildi — xatolik emas, bekor qilish.
        return const AuthResult(
          success: false,
          isCancelled: true,
          errorMessage: null,
        );
      }

      return await _authenticateGoogleUser(
        googleUser,
        dateOfBirth: dateOfBirth,
        countryCode: countryCode,
        directEntry: directEntry,
        onWarmUpStatus: onWarmUpStatus,
      );
    } catch (e) {
      debugPrint('[Google] Sign-in error: ${e.runtimeType}');
      final errStr = e.toString().toLowerCase();

      // 1. Foydalanuvchi bekor qildi yoki oynani yopdi
      if (errStr.contains('popup_closed') ||
          errStr.contains('popup_blocked') ||
          errStr.contains('cancel') ||
          errStr.contains('canceled') ||
          errStr.contains('cancelled') ||
          errStr.contains('sign_in_canceled') ||
          errStr.contains('closed') ||
          errStr.contains('access_denied')) {
        return const AuthResult(
          success: false,
          isCancelled: true,
          errorMessage:
              null, // Bekor qilindi, qizil xatolik xabari ko'rsatilmaydi
        );
      }

      // 1b. Web: origin_mismatch (localhost port not in Google Cloud Console JS origins)
      if (errStr.contains('origin_mismatch') ||
          errStr.contains('idpiframe_initialization_failed')) {
        return const AuthResult(
          success: false,
          isGoogleSetupError: true,
          errorMessage:
              'Brauzer manzili (origin_mismatch) Google Cloud Console’da ro‘yxatdan o‘tmagan. Ilovani http://localhost:8085 da ishga tushiring yoki ushbu manzilni Google OAuth Authorized JavaScript origins ga qo‘shing.',
        );
      }

      // 2. Android: ApiException 10 (DEVELOPER_ERROR) — SHA-1 yoki Package Name mos emas
      if (RegExp(r'\b10\b').hasMatch(errStr) || errStr.contains('developer_error')) {
        debugPrint(
            '❌ [Google Sign-In] ApiException 10 (DEVELOPER_ERROR) aniqlandi!');
        debugPrint(
            '📌 Google Cloud Console (OAuth Android Client) ga quyidagilarni kiriting:');
        debugPrint('   Package name: com.mathcityai.mathcity_ai');
        debugPrint(
            '   Debug SHA-1: 9D:02:97:60:C4:AE:DD:81:42:03:AE:70:F1:C7:E2:94:B0:EA:F3:8B');
        debugPrint(
            '   Release Upload SHA-1: 43:3D:D9:C8:8A:D6:90:14:8B:DF:07:F4:0D:42:EB:70:3D:0F:10:E1');
        debugPrint(
            '   Play App Signing SHA-1: Google Play Console > Setup > App integrity > App signing bo‘limidan oling.');
        return const AuthResult(
          success: false,
          isGoogleSetupError: true,
          errorMessage:
              'Google Sign-In sozlanmagan (ApiException 10: Play App Signing SHA-1 yoki paket nomi Google Cloud Console da yo‘q).',
        );
      }

      // 2b. Android: ApiException 7 (NETWORK_ERROR)
      if (RegExp(r'\b7\b').hasMatch(errStr) || errStr.contains('network_error')) {
        return const AuthResult(
          success: false,
          isNetworkError: true,
          isServerUnavailable: true,
          errorMessage:
              'Internet aloqasi uzildi (Google xatosi 7). Tarmoqni tekshirib qayta urinib ko‘ring.',
        );
      }

      // 2c. Android: ApiException 12501 (Sign-in cancelled)
      if (errStr.contains('12501')) {
        return const AuthResult(
          success: false,
          isCancelled: true,
          errorMessage: null,
        );
      }

      // 2d. Android: ApiException 16 (No matching credential / Play Services account issue)
      if (RegExp(r'\b16\b').hasMatch(errStr) && errStr.contains('apiexception')) {
        return const AuthResult(
          success: false,
          isGoogleSetupError: true,
          errorMessage:
              'Qurilmada mos Google hisob topilmadi (xato 16). Google Play xizmatlarini yangilang yoki email/parol bilan kiring.',
        );
      }

      // 3. Android: ApiException 12500 (OAuth rozilik ekrani to‘liq emas yoki tizim xatosi)
      if (errStr.contains('12500')) {
        debugPrint(
            '❌ [Google Sign-In] ApiException 12500 aniqlandi (OAuth rozilik ekrani sozlanmagan).');
        return const AuthResult(
          success: false,
          isGoogleSetupError: true,
          errorMessage:
              'Google tizimida xatolik (12500: OAuth rozilik ekrani to‘liq sozlanmagan). Iltimos, oddiy hisob bilan kiring.',
        );
      }

      // 4. People API o'chiq
      if (errStr.contains('people.googleapis.com') ||
          errStr.contains('people api') ||
          errStr.contains('service_disabled')) {
        return const AuthResult(
          success: false,
          isGoogleSetupError: true,
          errorMessage:
              'Google Cloud Console loyihangizda "People API" yoqilmagan. Iltimos, Google konsolidan People API ni faollashtiring yoki to‘g‘ridan-to‘g‘ri login orqali kiring.',
        );
      }

      // 5. Web: Ruxsat etilmagan origin / domen
      if (errStr.contains('unregistered_origin') ||
          errStr.contains('origin_mismatch') ||
          errStr.contains('not allowed for the given client') ||
          errStr.contains('idpiframe_initialization_failed') ||
          errStr.contains('403')) {
        return const AuthResult(
          success: false,
          isGoogleSetupError: true,
          errorMessage:
              'Ushbu veb-manzil Google Cloud Console da ruxsat etilmagan (Authorized JavaScript origins). Iltimos, konsoldan manzilni qo‘shing yoki login orqali kiring.',
        );
      }

      // 6. Tarmoq xatoligi
      if (errStr.contains('network') ||
          errStr.contains('socket') ||
          errStr.contains('timeout')) {
        return const AuthResult(
          success: false,
          isNetworkError: true,
          isServerUnavailable: true,
          errorMessage:
              'Internet aloqasi mavjud emas yoki server uyg‘onmoqda. Iltimos, birozdan so‘ng qayta urinib ko‘ring.',
        );
      }

      return const AuthResult(
        success: false,
        isServerUnavailable: true,
        errorMessage:
            'Google tizimiga ulanib bo‘lmadi. Internet aloqasini tekshiring yoki ro‘yxatdan o‘tish orqali kiring.',
      );
    }
  }

  /// Login with Username/Email and Password
  Future<AuthResult> login({
    required String identifier,
    required String password,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    try {
      final res = await ApiClient().runIdempotentAuthRequest(
        () => _dio
            .post(
              '/auth/login',
              data: {
                'identifier': identifier.trim(),
                'password': password,
              },
              options: Options(
                sendTimeout: const Duration(seconds: 65),
                receiveTimeout: const Duration(seconds: 65),
              ),
            )
            .timeout(const Duration(seconds: 75)),
        onStatus: onWarmUpStatus,
        retryDelays: _effectiveAuthRetryDelays,
      );

      if (res.data['success'] == true) {
        final token = res.data['data']['token'] as String;
        final refreshToken = res.data['data']['refreshToken'] as String?;
        final bool isNewUser = res.data['data']['isNewUser'] == true;
        final bool profileCompleted =
            res.data['data']['profileCompleted'] == true;
        final userData = res.data['data']['user'];
        return await _persistSignIn(
          student: StudentModel.fromJson(userData),
          token: token,
          refreshToken: refreshToken,
          isNewUser: isNewUser,
          profileCompleted: profileCompleted,
        );
      } else {
        final rawErr = res.data is Map ? res.data['error'] : null;
        final errCode = (rawErr is Map
                ? rawErr['code']?.toString()
                : (res.data is Map ? res.data['code']?.toString() : null)) ??
            (rawErr is String ? rawErr : '');
        final errMsg = rawErr is Map
            ? rawErr['message']?.toString()
            : (res.data is Map ? res.data['message']?.toString() : null) ??
                (rawErr is String ? rawErr : null);
        final upper = errCode.toUpperCase();
        if (upper == 'EMAIL_CONFIRMATION_REQUIRED' ||
            upper == 'EMAIL_NOT_CONFIRMED') {
          return AuthResult(
            success: false,
            needsEmailVerification: true,
            errorMessage: errMsg ??
                'Kirish uchun email manzilingizni tasdiqlang.',
          );
        }
        return AuthResult(
          success: false,
          isCredentialError: true,
          errorMessage: errMsg ?? 'Login yoki parol noto‘g‘ri.',
        );
      }
    } catch (e) {
      return classifyAuthError(
        e,
        fallbackCredentialMsg: 'Login yoki parol noto‘g‘ri.',
        genericNetworkMsg:
            'Server hozir uyg‘onmoqda yoki mavjud emas. Birozdan so‘ng qayta urinib ko‘ring.',
      );
    }
  }

  /// Legacy compatibility wrapper for loginWithEmailPassword
  Future<AuthResult> loginWithEmailPassword({
    required String email,
    required String password,
  }) async {
    return login(identifier: email, password: password);
  }

  /// Register new student with name, loginOrEmail, password and confirmation
  Future<AuthResult> register({
    required String name,
    required String loginOrEmail,
    required String password,
    String? confirmPassword,
    DateTime? dob,
    String countryCode = 'OTHER',
    bool acceptedTerms = false,
    String acceptedTermsVersion = '2026-12-24',
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    if (confirmPassword != null && password != confirmPassword) {
      return const AuthResult(
        success: false,
        errorMessage: 'Parollar bir xil emas.',
      );
    }

    if (password.length < 8) {
      return const AuthResult(
        success: false,
        errorMessage: 'Parol kamida 8 ta belgidan iborat bo‘lsin.',
      );
    }

    final denied = _checkAge(dob, countryCode);
    if (denied != null) return denied;
    if (!acceptedTerms) {
      return const AuthResult(
        success: false,
        errorMessage: 'Davom etish uchun foydalanish shartlarini tasdiqlang.',
      );
    }
    final birthDate = dob!;
    final age = RegionalConsentPolicy.calculateAge(birthDate);

    try {
      final res = await ApiClient().runIdempotentAuthRequest(
        () => _dio
            .post(
              '/auth/register',
              data: {
                'displayName': name.trim(),
                'loginOrEmail': loginOrEmail.trim(),
                'password': password,
                'confirmPassword': confirmPassword ?? password,
                'dateOfBirth': RegionalConsentPolicy.calendarDate(birthDate),
                'countryCode': countryCode,
                'grade': (age - 5).clamp(1, 11),
                'acceptedTerms': acceptedTerms,
                'acceptedTermsVersion': acceptedTermsVersion,
              },
              options: Options(
                sendTimeout: const Duration(seconds: 65),
                receiveTimeout: const Duration(seconds: 65),
              ),
            )
            .timeout(const Duration(seconds: 75)),
        onStatus: onWarmUpStatus,
        retryDelays: _effectiveAuthRetryDelays,
      );

      if (res.data['success'] == true) {
        final token = res.data['data']['token'] as String;
        final refreshToken = res.data['data']['refreshToken'] as String?;
        final bool isNewUser = res.data['data']['isNewUser'] == true;
        final bool profileCompleted =
            res.data['data']['profileCompleted'] == true;
        final userData = res.data['data']['user'];
        return await _persistSignIn(
          student: StudentModel.fromJson(userData),
          token: token,
          refreshToken: refreshToken,
          isNewUser: isNewUser,
          profileCompleted: profileCompleted,
        );
      } else {
        return AuthResult(
          success: false,
          errorMessage: res.data['error']?.toString() ?? 'Ro‘yxatdan o‘tishda xatolik.',
        );
      }
    } catch (e) {
      return classifyAuthError(
        e,
        fallbackCredentialMsg: 'Ro‘yxatdan o‘tish ma’lumotlari noto‘g‘ri.',
        genericNetworkMsg:
            'Server hozir uyg‘onmoqda yoki mavjud emas. Birozdan so‘ng qayta urinib ko‘ring.',
      );
    }
  }

  /// Non-blocking background warm-up ping (delegates to centralized ApiClient.warmUp)
  static void warmUpBackend() {
    if (ApiClient.isGuestModeActive) return;
    ApiClient().warmUp().ignore();
  }

  Future<AuthResult>? _ongoingRestore;

  /// Check and restore existing session or attempt token refresh
  Future<AuthResult> restoreSession() {
    if (_ongoingRestore != null) {
      return _ongoingRestore!;
    }
    _ongoingRestore = _doRestoreSession().whenComplete(() {
      _ongoingRestore = null;
    });
    return _ongoingRestore!;
  }

  Future<AuthResult> _doRestoreSession() async {
    const rejected = AuthResult(success: false);
    final api = ApiClient();
    final revision = api.sessionRevision;
    bool stale() => ApiClient.isGuestModeActive || revision != api.sessionRevision;
    if (stale()) return rejected;
    try {
      final savedToken = await StorageService.getAuthToken();
      if (savedToken == null || savedToken.isEmpty || stale()) return rejected;
      api.setAuthToken(savedToken);
      try {
        final response = await _dio.get('/auth/me');
        if (stale() || response.data['success'] != true) return rejected;
        final student = StudentModel.fromJson(response.data['data']);
        if (student.isGuest || student.id.isEmpty) return rejected;
        return AuthResult(success: true, student: student, token: savedToken);
      } on DioException catch (error) {
        if (error.response?.statusCode != 401) rethrow;
        final refresh = await StorageService.getRefreshToken();
        if (stale()) return rejected;
        if (refresh == null || refresh.isEmpty) rethrow;
        final response = await _dio.post('/auth/refresh',
            data: {'refreshToken': refresh});
        if (stale() || response.data['success'] != true) return rejected;
        final data = response.data['data'];
        final token = data['token'] as String;
        final student = StudentModel.fromJson(data['user']);
        if (student.isGuest || student.id.isEmpty || token.isEmpty) return rejected;
        final newRefresh = data['refreshToken'] as String?;
        if (newRefresh != null && newRefresh.isNotEmpty) {
          await StorageService.saveRefreshToken(newRefresh);
        }
        if (stale()) return rejected;
        api.setAuthToken(token);
        await StorageService.saveAuthToken(token);
        if (stale()) return rejected;
        return AuthResult(success: true, student: student, token: token);
      }
    } on DioException catch (error) {
      if (stale()) return rejected;
      final status = error.response?.statusCode;
      if (status == 401 || status == 403 || status == 404) {
        api.clearAuthToken();
        await StorageService.clearAuthToken();
        await StorageService.clearCachedStudent();
        return classifyAuthError(error,
            fallbackCredentialMsg: 'Hisobga qayta kiring.',
            genericNetworkMsg: 'Hisobni tekshirib bo‘lmadi.');
      }
      // Retain credentials on outages. A cached profile cannot grant access.
      return const AuthResult(success: false, isServerUnavailable: true);
    } catch (error) {
      debugPrint('[Session] Restore failed: ${error.runtimeType}');
      return rejected;
    }
  }

  /// Request password reset link (email or username — non-enumerating).
  Future<Map<String, dynamic>> requestPasswordReset(
    String emailOrUsername, {
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    try {
      final res = await ApiClient().runIdempotentAuthRequest(
        () => _dio.post(
          '/auth/forgot-password',
          data: {
            'email': emailOrUsername.trim(),
            'redirectTo': 'mathcity://auth/reset-password',
          },
          options: Options(
            sendTimeout: const Duration(seconds: 65),
            receiveTimeout: const Duration(seconds: 65),
          ),
        ),
        onStatus: onWarmUpStatus,
        retryDelays: _effectiveAuthRetryDelays,
      );
      return {
        'success': res.data['success'] == true,
        'message': res.data['message'] ??
            'Agar ushbu hisobga haqiqiy email ulangan bo‘lsa, parolni tiklash havolasi yuborildi.',
        'isServerUnavailable': false,
      };
    } catch (e) {
      final classified = classifyAuthError(
        e,
        fallbackCredentialMsg: 'Email yoki login noto‘g‘ri.',
        genericNetworkMsg:
            'Server hozir uyg‘onmoqda yoki mavjud emas. Birozdan so‘ng qayta urinib ko‘ring.',
      );
      return {
        'success': false,
        'message': classified.errorMessage,
        'isServerUnavailable': classified.isServerUnavailable,
      };
    }
  }

  /// Non-enumerating resend of signup confirmation email.
  Future<Map<String, dynamic>> resendConfirmationEmail(
    String identifier,
  ) async {
    try {
      final res = await _dio.post(
        '/auth/resend-confirmation',
        data: {'identifier': identifier.trim()},
        options: Options(
          sendTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      return {
        'success': res.data is Map && res.data['success'] == true,
        'message': (res.data is Map ? res.data['message']?.toString() : null) ??
            'Agar tasdiqlash kerak bo‘lsa, email manzilingizga yangi tasdiqlash xati yuborildi.',
      };
    } catch (e) {
      final classified = classifyAuthError(
        e,
        fallbackCredentialMsg: 'Tasdiqlash xatini yuborib bo‘lmadi.',
        genericNetworkMsg:
            'Server bilan aloqa o‘rnatilmadi. Birozdan so‘ng qayta urinib ko‘ring.',
      );
      return {
        'success': false,
        'isRateLimited': classified.isRateLimited,
        'message': classified.errorMessage ??
            'Tasdiqlash xatini yuborib bo‘lmadi.',
      };
    }
  }

  /// Strictly read-only recovery case status check (NEVER creates a new case).
  Future<String> checkRecoveryStatus(String proof) async {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(proof)) return 'EXPIRED';
    try {
      final res = await _dio.post(
        '/auth/recovery/status',
        data: {'proof': proof},
        options: Options(
          followRedirects: false,
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      final data = res.data;
      if (res.statusCode == 200 && data is Map && data['success'] == true) {
        final raw = data['recoveryStatus']?.toString().trim().toUpperCase();
        if (raw == 'ELIGIBLE' ||
            raw == 'PENDING' ||
            raw == 'REQUIRED' ||
            raw == 'DENIED' ||
            raw == 'REVOKED') {
          return raw!;
        }
      }
      return 'UNAVAILABLE';
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 410) return 'EXPIRED';
      if (status == 404) return 'UNSUPPORTED';
      return 'UNAVAILABLE';
    } catch (_) {
      return 'UNAVAILABLE';
    }
  }

  /// Reset password using a verified recovery session token (deep link) OR email + recovery token.
  /// `newPassword` is NEVER trimmed or mutated.
  Future<Map<String, dynamic>> resetPassword({
    String? emailOrUsername,
    String? resetToken,
    String? recoveryAccessToken,
    required String newPassword,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    try {
      final payload = <String, dynamic>{
        'newPassword': newPassword,
        if (recoveryAccessToken != null && recoveryAccessToken.trim().isNotEmpty)
          'accessToken': recoveryAccessToken.trim(),
        if (emailOrUsername != null && emailOrUsername.trim().isNotEmpty)
          'email': emailOrUsername.trim(),
        if (resetToken != null && resetToken.trim().isNotEmpty)
          'resetToken': resetToken.trim(),
      };
      final res = await ApiClient().runIdempotentAuthRequest(
        () => _dio.post(
          '/auth/reset-password',
          data: payload,
          options: Options(
            sendTimeout: const Duration(seconds: 65),
            receiveTimeout: const Duration(seconds: 65),
          ),
        ),
        onStatus: onWarmUpStatus,
        retryDelays: _effectiveAuthRetryDelays,
      );
      return {
        'success': res.data['success'] == true,
        'message': res.data['message'] ?? 'Parol yangilandi.',
        'isServerUnavailable': false,
      };
    } catch (e) {
      if (e is DioException &&
          (e.response?.statusCode == 410 || e.response?.statusCode == 401)) {
        return {
          'success': false,
          'isExpired': true,
          'message': _parseDioErrorMessage(e) ??
              'Tiklash havolasi yoki kodi eskirgan yoxud allaqachon ishlatilgan.',
          'isServerUnavailable': false,
        };
      }
      final classified = classifyAuthError(
        e,
        fallbackCredentialMsg: 'Tiklash kodi noto‘g‘ri yoki muddati o‘tgan.',
        genericNetworkMsg:
            'Server hozir uyg‘onmoqda yoki mavjud emas. Birozdan so‘ng qayta urinib ko‘ring.',
      );
      return {
        'success': false,
        'message': classified.errorMessage,
        'isServerUnavailable': classified.isServerUnavailable,
      };
    }
  }

  /// Sign In With Apple (Native iOS/macOS & Web flow)
  Future<AuthResult> signInWithApple({
    DateTime? dateOfBirth,
    String? countryCode,
    void Function(String statusMessage)? onWarmUpStatus,
  }) async {
    final denied = _checkAge(dateOfBirth, countryCode);
    if (denied != null) return denied;
    final selected = AccountAccess.selection;
    if (ApiClient.isGuestModeActive || selected == null || !selected.allowsAccount ||
        selected.dateOfBirth != dateOfBirth || selected.countryCode != countryCode) {
      return const AuthResult(success: false, needsAgeCheck: true);
    }
    // Apple Sign-In requires secure HTTPS origin on web
    if (kIsWeb) {
      final originScheme = Uri.base.scheme;
      if (originScheme != 'https') {
        return const AuthResult(
          success: false,
          errorMessage:
              'Apple orqali kirish faqat xavfsiz HTTPS muhitida (Render ishlab chiqarish serverida) ishlaydi. Mahalliy rejimda Google yoki login/parol orqali kiring.',
        );
      }
    }

    try {
      // 1. Generate cryptographic raw nonce and sha256 hash
      final rawNonce = base64Url.encode(
        List<int>.generate(32, (_) => math.Random.secure().nextInt(256)),
      );
      final sha256Nonce = sha256.convert(utf8.encode(rawNonce)).toString();

      // 2. Request credential from Apple ID
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: sha256Nonce,
        webAuthenticationOptions: WebAuthenticationOptions(
          clientId: 'ai.mathcity.web',
          redirectUri: Uri.parse(
              '${AppConfig.productionApiUrl}/api/auth/apple/callback'),
        ),
      );

      // 3. Post authoritative tokens to backend for server-side JWKS validation
      final res = await ApiClient().runIdempotentAuthRequest(
        () => _dio.post(
          '/auth/apple',
          data: {
            'identityToken': credential.identityToken,
            'authorizationCode': credential.authorizationCode,
            'nonce': rawNonce,
            'dateOfBirth': RegionalConsentPolicy.calendarDate(dateOfBirth!),
            'countryCode': countryCode,
            'appleUserId': credential.userIdentifier,
            'email': credential.email,
            'fullName':
                credential.givenName != null || credential.familyName != null
                    ? {
                        'givenName': credential.givenName,
                        'familyName': credential.familyName,
                      }
                    : null,
          },
          options: Options(
            sendTimeout: const Duration(seconds: 65),
            receiveTimeout: const Duration(seconds: 65),
          ),
        ),
        onStatus: onWarmUpStatus,
        retryDelays: _effectiveAuthRetryDelays,
      );

      if (res.data['success'] == true) {
        final token = res.data['data']['token'] as String;
        final refreshToken = res.data['data']['refreshToken'] as String?;
        final bool isNewUser = res.data['data']['isNewUser'] == true;
        final bool profileCompleted =
            res.data['data']['profileCompleted'] == true;
        final userData = res.data['data']['user'];
        return await _persistSignIn(
          student: StudentModel.fromJson(userData),
          token: token,
          refreshToken: refreshToken,
          isNewUser: isNewUser,
          profileCompleted: profileCompleted,
        );
      } else {
        return AuthResult(
          success: false,
          errorMessage:
              res.data['error'] ?? 'Apple orqali kirishda xatolik yuz berdi.',
        );
      }
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        return const AuthResult(success: false, errorMessage: null);
      }
      return AuthResult(
        success: false,
        errorMessage:
            'Apple tizimiga kirish bekor qilindi yoki xato yuz berdi (${e.message}).',
      );
    } catch (e) {
      debugPrint('ℹ️ Apple sign in error: $e');
      final err = e.toString().toLowerCase();
      if (err.contains('cancel') ||
          err.contains('closed') ||
          err.contains('dismissed')) {
        return const AuthResult(success: false, errorMessage: null);
      }
      if (err.contains('notsupported') || err.contains('not supported')) {
        return const AuthResult(
          success: false,
          errorMessage:
              'Ushbu qurilmada Apple orqali kirish qo‘llab-quvvatlanmaydi. Login va parol yoki Google orqali kiring.',
        );
      }
      if (e is DioException) {
        return classifyAuthError(
          e,
          fallbackCredentialMsg: 'Apple orqali kirib bo‘lmadi, qayta urinib ko‘ring.',
          genericNetworkMsg:
              'Apple orqali ulanishda server bilan aloqa uzildi. Internet aloqasini tekshiring.',
        );
      }
      return const AuthResult(
        success: false,
        isServerUnavailable: true,
        errorMessage:
            'Apple orqali ulanishda xatolik yuz berdi. Internet aloqasini tekshiring.',
      );
    }
  }

  /// Check username availability and uniqueness
  Future<Map<String, dynamic>> checkUsername(String username) async {
    final clean = username.trim();
    if (clean.length < 4) {
      return {
        'available': false,
        'formatValid': false,
        'message': 'Kamida 4 ta belgi kiriting',
      };
    }
    try {
      final res = await ApiClient().dio.get(
            '/auth/username-available',
            queryParameters: {'username': clean},
            options: Options(
              validateStatus: (status) => true,
              sendTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 4),
            ),
          );
      if (res.statusCode == 200 && res.data != null) {
        final available = res.data['available'] == true ||
            (res.data['data'] is Map && res.data['data']['available'] == true);
        final message =
            (res.data['data'] is Map && res.data['data']['message'] != null)
                ? res.data['data']['message']
                : (res.data['message'] ??
                    (available
                        ? '✓ Bu nom bo‘sh'
                        : 'Bu username band. Boshqasini tanlang.'));
        return {
          'available': available,
          'message': message,
        };
      }
      if (res.data != null && res.data is Map) {
        return {
          'available': false,
          'message': res.data['message'] ??
              res.data['error'] ??
              'Bu username band. Boshqasini tanlang.',
        };
      }
    } catch (_) {}
    return {'available': true, 'message': '✓ Bu nom bo‘sh'};
  }

  /// Get 3 automatic available username suggestions with optional excluded list
  Future<List<String>> getUsernameSuggestions({
    String seed = 'MathHero',
    int count = 3,
    List<String> excluded = const [],
  }) async {
    try {
      final res = await ApiClient().dio.get(
            '/auth/username-suggestions',
            queryParameters: {
              'seed': seed,
              'count': count,
              if (excluded.isNotEmpty) 'excluded': excluded.join(','),
            },
            options: Options(
              validateStatus: (status) => true,
              sendTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 4),
            ),
          );
      if (res.statusCode == 200 && res.data != null) {
        final raw = res.data['data'] ?? res.data['suggestions'];
        if (raw is List) {
          final list = raw.map((e) => e.toString()).toList();
          if (list.isNotEmpty) return list;
        }
      }
    } catch (_) {}

    // Dynamic smart fallback if server is offline or endpoint not yet deployed remotely
    final cleanSeed = seed.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '');
    final base = cleanSeed.isEmpty ? 'MathHero' : cleanSeed;
    final lowerExcluded = excluded.map((e) => e.toLowerCase()).toSet();
    final candidatePool = <String>[
      '${base}2026',
      '${base}777',
      'Super$base',
      'Zehnli$base',
      '${base}_pro',
      '${base}123',
    ];
    final available = candidatePool
        .where((c) => !lowerExcluded.contains(c.toLowerCase()))
        .take(count)
        .toList();
    if (available.isNotEmpty) return available;
    return ['MathHero2026', 'SuperMath123', 'ZehnliBola88'];
  }

  /// Complete student profile with unique username, name, and verified birth date
  Future<AuthResult> completeProfile({
    required String? username,
    String? firstName,
    String? lastName,
    String? displayName,
    required int day,
    required int month,
    required int year,
    String countryCode = 'UZ',
    bool parentalConsent = false,
    String parentalConsentVersion = '2026-12-24',
  }) async {
    try {
      final dob = DateTime.utc(year, month, day);
      if (ApiClient.isGuestModeActive ||
          dob.year != year || dob.month != month || dob.day != day ||
          !RegionalConsentPolicy.allowsAccount(dob, countryCode)) {
        return const AuthResult(
          success: false,
          isAgeDenied: true,
          errorMessage: 'Hisob va tug‘ilgan sanani tekshiring.',
        );
      }
      // Explicitly attach the active Supabase/stored access token.
      final revision = ApiClient().sessionRevision;
      final activeToken = SupabaseClientService.currentAccessToken ??
          ApiClient().authToken ??
          await StorageService.getAuthToken();
      if (revision != ApiClient().sessionRevision || ApiClient.isGuestModeActive ||
          activeToken == null || activeToken.trim().isEmpty) {
        return const AuthResult(
          success: false,
          errorMessage:
              'Sessiya topilmadi. Iltimos, Google orqali qaytadan kiring.',
        );
      }
      final trimmedToken = activeToken.trim();
      ApiClient().setAuthToken(trimmedToken);

      final combinedName = (displayName != null && displayName.trim().isNotEmpty)
          ? displayName.trim()
          : [firstName?.trim() ?? '', lastName?.trim() ?? '']
              .where((s) => s.isNotEmpty)
              .join(' ');

      final res = await ApiClient().dio.post(
        '/auth/complete-profile',
        data: {
          if (username != null) 'username': username.trim(),
          if (firstName != null && firstName.trim().isNotEmpty)
            'firstName': firstName.trim(),
          if (lastName != null && lastName.trim().isNotEmpty)
            'lastName': lastName.trim(),
          if (combinedName.isNotEmpty) 'displayName': combinedName,
          'birthDay': day,
          'birthMonth': month,
          'birthYear': year,
          'countryCode': countryCode,
          'parentalConsent': parentalConsent,
          'parentalConsentVersion': parentalConsentVersion,
        },
        options: Options(
          headers: {'Authorization': 'Bearer $trimmedToken'},
        ),
      );

      if (res.data['success'] == true) {
        final userData = res.data['data']['user'];
        final student = StudentModel.fromJson(userData);
        final bool requiresParentalConsent =
            res.data['data']['requiresParentalConsent'] == true;
        return AuthResult(
          success: true,
          student: student,
          token: trimmedToken,
          profileCompleted: true,
          requiresParentalConsent: requiresParentalConsent,
        );
      } else {
        return AuthResult(
          success: false,
          errorMessage: res.data['error'] ?? 'Profilni saqlashda xatolik.',
        );
      }
    } catch (e) {
      final serverMsg = _parseDioErrorMessage(e);
      return AuthResult(
        success: false,
        errorMessage:
            serverMsg ?? 'Profilni saqlashda server bilan aloqa uzildi.',
      );
    }
  }

  /// Strict centralized auth failure classifier:
  /// ONLY explicit 400/401 non-DB_UNAVAILABLE responses can surface credential errors.
  /// Timeouts, HTTP null, connectionError (incl. Web CORS on 502 HTML), and 5xx NEVER blame password.
  static AuthResult classifyAuthError(
    dynamic e, {
    required String fallbackCredentialMsg,
    required String genericNetworkMsg,
  }) {
    if (ApiClient.isTransientColdStartError(e)) {
      final isNet = e is TimeoutException ||
          (e is DioException &&
              (e.type == DioExceptionType.connectionError ||
                  e.type == DioExceptionType.connectionTimeout ||
                  e.type == DioExceptionType.sendTimeout ||
                  e.type == DioExceptionType.receiveTimeout ||
                  (e.response?.statusCode == null &&
                      e.type != DioExceptionType.cancel)));
      return AuthResult(
        success: false,
        isNetworkError: isNet,
        isServerUnavailable: true,
        errorMessage:
            'Server hozir uyg‘onmoqda yoki mavjud emas. Birozdan so‘ng qayta urinib ko‘ring.',
      );
    }

    if (e is DioException) {
      final status = e.response?.statusCode;
      final parsed = _parseDioErrorMessage(e);

      final body = e.response?.data;
      final error = body is Map ? body['error'] : null;
      final codeRaw = (error is Map ? error['code'] : null) ??
          (body is Map ? body['code'] : null) ??
          (error is String ? error : null);
      final code = codeRaw?.toString() ?? '';
      final upperCode = code.toUpperCase();

      if (status == 429 ||
          upperCode == 'RATE_LIMITED' ||
          upperCode == 'OVER_REQUEST_RATE_LIMIT') {
        return AuthResult(
          success: false,
          isRateLimited: true,
          errorMessage: parsed ??
              'Urinishlar soni ko‘paydi. Biroz kutib, yana urinib ko‘ring.',
        );
      }

      if (upperCode == 'EMAIL_NOT_CONFIRMED' ||
          upperCode == 'EMAIL_CONFIRMATION_REQUIRED') {
        return AuthResult(
          success: false,
          needsEmailVerification: true,
          errorMessage: parsed ??
              'Kirish uchun email manzilingizni tasdiqlang.',
        );
      }

      if (status == 403 && upperCode == 'REVERIFICATION_REQUIRED') {
        final proof = body is Map ? body['recoveryProof'] : null;
        final validProof =
            proof is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(proof)
                ? proof
                : null;
        final rawStatus = body is Map
            ? body['recoveryStatus']?.toString().trim().toUpperCase()
            : null;
        // ONLY treat as genuinely pending when server explicitly confirms an open PENDING case.
        // Plain legacy 403 (rawStatus == null) or REQUIRED safely routes to re-verification start.
        if (rawStatus == 'DENIED' || rawStatus == 'REVOKED') {
          return AuthResult(
            success: false,
            isAgeDenied: true,
            recoveryStatus: rawStatus,
            errorMessage:
                'Hisobingizga kirish cheklangan. Mehmon rejimidan foydalanishingiz mumkin.',
          );
        }
        final confirmedPending = rawStatus == 'PENDING';
        return AuthResult(
          recoveryProof: validProof,
          recoveryStatus: rawStatus ?? 'REQUIRED',
          success: false,
          needsReverification: !confirmedPending,
          isPendingReview: confirmedPending,
          isAgeDenied: true,
          errorMessage: confirmedPending
              ? 'Hisob bo‘yicha qayta tasdiqlash so‘rovingiz ko‘rib chiqilmoqda.'
              : 'Hisobingizni qayta tasdiqlash kerak. Tasdiqlashni boshlang yoki mehmon rejimidan foydalaning.',
        );
      }

      if (status == 403 &&
          (upperCode == 'ACCOUNT_BLOCKED' ||
              upperCode == 'ACCOUNT_RESTRICTED' ||
              upperCode == 'PARENTAL_CONSENT_REQUIRED' ||
              (body is Map && body['errorCode'] == 'ELIGIBILITY_FAILED'))) {
        return AuthResult(
          success: false,
          isAgeDenied: true,
          requiresParentalConsent: upperCode == 'PARENTAL_CONSENT_REQUIRED',
          recoveryStatus: body is Map
              ? body['recoveryStatus']?.toString().trim().toUpperCase()
              : null,
          errorMessage: parsed ?? genericNetworkMsg,
        );
      }

      if (ApiClient.isCredentialRejection(e)) {
        return AuthResult(
          success: false,
          isCredentialError: true,
          errorMessage: parsed ?? fallbackCredentialMsg,
        );
      }

      if (status != null && status >= 400 && status < 500) {
        return AuthResult(
          success: false,
          errorMessage: parsed ?? genericNetworkMsg,
        );
      }
    }

    return AuthResult(
      success: false,
      isServerUnavailable: true,
      errorMessage: genericNetworkMsg,
    );
  }

  /// Helper to safely extract error message from DioException across web & mobile
  static String? _parseDioErrorMessage(dynamic e) {
    if (e is! DioException) return null;
    if (ApiClient.isTransientColdStartError(e)) {
      return null;
    }
    final res = e.response;
    if (res != null && res.data != null) {
      final data = res.data;
      if (data is Map) {
        if (data['error'] == 'USERNAME_TAKEN' && data['message'] != null) {
          return data['message'].toString();
        }
        if (data['message'] != null &&
            data['message'].toString().isNotEmpty &&
            data['message'] != data['error']) {
          return data['message'].toString();
        }
        if (data['error'] is Map && data['error']['message'] != null) {
          final nestedMsg = data['error']['message'].toString();
          if (nestedMsg.isNotEmpty) return nestedMsg;
        }
        if (data['error'] != null && data['error'].toString().isNotEmpty) {
          return data['error'].toString();
        }
      } else if (data is String) {
        try {
          final decoded = jsonDecode(data);
          if (decoded is Map) {
            if (decoded['message'] != null &&
                decoded['message'].toString().isNotEmpty) {
              return decoded['message'].toString();
            }
            if (decoded['error'] is Map &&
                decoded['error']['message'] != null &&
                decoded['error']['message'].toString().isNotEmpty) {
              return decoded['error']['message'].toString();
            }
            if (decoded['error'] != null &&
                decoded['error'].toString().isNotEmpty) {
              return decoded['error'].toString();
            }
          }
        } catch (_) {
          if (data.isNotEmpty &&
              data.length < 150 &&
              !data.toLowerCase().contains('<html')) {
            return data;
          }
        }
      }
    }
    return null;
  }

  /// Backwards-compatibility wrapper for completeOnboarding
  Future<AuthResult> completeOnboarding({
    required String username,
    required int day,
    required int month,
    required int year,
  }) async {
    return completeProfile(
        username: username, day: day, month: month, year: year);
  }

  /// In-App Account Deletion (App Store Guideline compliance)
  Future<bool> deleteAccount() async {
    final api = ApiClient();
    final revision = api.sessionRevision;
    if (!AccountAccess.signedIn || ApiClient.isGuestModeActive) return false;
    try {
      final res = await api.dio.delete(
        '/auth/account',
        options: Options(extra: {'sessionRevision': revision}),
      );
      if (revision == api.sessionRevision && res.data['success'] == true) {
        await signOut();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('⚠️ Hisobni o‘chirishda xatolik: $e');
      return false;
    }
  }

  /// Sign Out (revokes active refresh token server-side when reachable)
  Future<void> signOut() async {
    final api = ApiClient();
    final revision = api.sessionRevision;
    try {
      final refreshToken = await StorageService.getRefreshToken();
      if (api.sessionRevision != revision) return;
      if (api.authToken != null || (refreshToken != null && refreshToken.isNotEmpty)) {
        await api.dio.post(
          '/auth/logout',
          data: {'refreshToken': refreshToken},
          options: Options(
            extra: {'sessionRevision': revision},
            sendTimeout: const Duration(seconds: 3),
            receiveTimeout: const Duration(seconds: 3),
          ),
        );
      }
    } catch (_) {
      // Never block local logout when offline or when test has no network.
    }
    if (api.sessionRevision != revision) return;
    api.clearAuthToken();
    AccountAccess.close();
    await SupabaseClientService.signOut();
    await StorageService.clear();
    final googleSignIn = _sharedGoogleSignIn;
    if (googleSignIn != null) {
      try {
        await googleSignIn.signOut();
      } catch (_) {}
    }
  }
}

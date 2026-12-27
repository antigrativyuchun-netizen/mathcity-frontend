import 'package:mathcity_ai/core/config/families_policy.dart';
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../config/app_config.dart';
import '../config/promotion_policy.dart';
import '../pricing/payment_policy.dart';
import '../storage/storage_service.dart';
import '../widgets/neutral_age_check_dialog.dart';
import '../supabase/supabase_client_service.dart';

enum ServerWarmUpStatus {
  idle,
  warming,
  ready,
  unavailable,
}

class ApiClient {
  // Screens with a bundled catalog can render it immediately on transport
  // failure. Do not hold the lesson behind the 2 + 4 + 8 second backoff.
  static const bundledRead = {'bundledFallback': true};

  @visibleForTesting
  static bool shouldRetryRead(DioException error) {
    final request = error.requestOptions;
    if (request.method.toUpperCase() != 'GET' ||
        request.path.contains('/auth/')) {
      return false;
    }
    if (request.extra['bundledFallback'] == true && error.response == null) {
      return false;
    }
    return isTransientColdStartError(error);
  }

  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  late final Dio dio;
  String? _authToken;

  /// Global notifiers when server is sleeping/waking up on Render free tier
  final ValueNotifier<bool> isServerWakingUp = ValueNotifier<bool>(false);

  /// No cloud traffic before age selection, or while playing as a guest.
  static bool _guestMode = false;
  static bool get isGuestModeActive => _guestMode;
  int _sessionRevision = 0;
  int get sessionRevision => _sessionRevision;
  final _sessionExpired = ValueNotifier<int>(0);
  ValueListenable<int> get sessionExpired => _sessionExpired;

  static DioException _sessionChanged(RequestOptions request) => DioException(
        requestOptions: request,
        type: DioExceptionType.cancel,
        error: 'SESSION_CHANGED',
      );

  static void setGuestMode(bool active) {
    if (_guestMode != active) _instance.clearAuthToken();
    _guestMode = active;
    if (active) {
      AccountAccess.close();
      unawaited(SupabaseClientService.signOut());
    }
  }

  static bool _publicAuth(RequestOptions options) {
    if (options.method == 'POST') {
      return const {
        '/auth/login',
        '/auth/recovery',
        '/auth/recovery/status',
        '/auth/resend-confirmation',
        '/auth/register',
        '/auth/google',
        '/auth/apple',
        '/auth/forgot-password',
        '/auth/reset-password',
      }.contains(options.path);
    }
    return options.method == 'GET' &&
        const {
          '/auth/username-available',
          '/auth/username-suggestions',
        }.contains(options.path);
  }

  final ValueNotifier<String?> serverStatusMessage =
      ValueNotifier<String?>(null);
  final ValueNotifier<ServerWarmUpStatus> warmUpStatus =
      ValueNotifier<ServerWarmUpStatus>(ServerWarmUpStatus.idle);
  final ValueNotifier<double?> warmUpProgress = ValueNotifier<double?>(null);

  static const List<Duration> defaultAuthRetryDelays = [
    Duration(seconds: 3),
    Duration(seconds: 6),
    Duration(seconds: 12),
    Duration(seconds: 24),
    Duration(seconds: 30),
  ];

  @visibleForTesting
  static Map<String, String> buildDefaultHeaders({
    bool? googlePlayOverride,
    bool? debugOverride,
  }) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final isDebug = debugOverride ?? kDebugMode;
    if (PaymentPolicy.isGooglePlayDistribution(
          googlePlayOverride: googlePlayOverride,
        ) &&
        !isDebug) {
      headers['X-App-Flavor'] = 'play';
    }
    return headers;
  }

  ApiClient._internal() {
    // Always allow auth-check & network failures to be diagnosed cleanly.
    // On Supabase Edge Functions, use faster timeouts so drops never hang for 65s.
    final isSupabase = AppConfig.backend == BackendProvider.supabase;
    dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        followRedirects: false,
        connectTimeout: Duration(seconds: isSupabase ? 18 : 65),
        receiveTimeout: Duration(seconds: isSupabase ? 25 : 65),
        sendTimeout: Duration(seconds: isSupabase ? 20 : 40),
        headers: buildDefaultHeaders(),
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final revision = _sessionRevision;
          final expected = options.extra['sessionRevision'];
          if (expected != null && expected != revision) {
            return handler.reject(_sessionChanged(options));
          }
          final isPublicAuth = _publicAuth(options);
          final isDirectGoogleAuth = options.method == 'POST' &&
              options.path == '/auth/google' &&
              options.extra['directOAuth'] == true;
          final restoring = (options.method == 'GET' && options.path == '/auth/me') ||
              (options.method == 'POST' && options.path == '/auth/refresh');
          final isStoredRestore =
              restoring && _authToken != null && _authToken!.isNotEmpty;
          final path = Uri.tryParse(options.path);
          final completing = AccountAccess.profilePending && options.method == 'POST' &&
              const {'/auth/complete-profile','/auth/logout'}.contains(options.path);
          if (!isGuestModeActive && path != null && FamiliesPolicy.blocksApi(path)) {
            return handler.reject(DioException(requestOptions: options,
                type: DioExceptionType.cancel, error: 'TUTOR_DISABLED'));
          }
          if (isGuestModeActive ||
              (!AccountAccess.eligible && !isDirectGoogleAuth && !isStoredRestore) ||
              (!PromotionPolicy.available && PromotionPolicy.isEndpoint(options.path)) ||
              (AccountAccess.profilePending && !isPublicAuth && !completing && !restoring &&
                !(options.method == 'DELETE' && options.path == '/auth/account')) ||
              (!AccountAccess.signedIn && !isPublicAuth && !restoring) ||
              path == null || path.hasScheme || path.hasAuthority ||
              !options.path.startsWith('/')) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.cancel,
                error: isGuestModeActive ? 'GUEST_PERSISTENCE_BLOCKED' : 'CLOUD_ACCESS_BLOCKED',
                message:
                    'Mehmon rejimida ma’lumotlar serverga saqlanmaydi.',
              ),
            );
          }

          // Dynamically ensure options.baseUrl matches AppConfig.baseUrl
          options.baseUrl = AppConfig.baseUrl;

          if (AppConfig.backend == BackendProvider.supabase &&
              AppConfig.supabaseAnonKey.trim().isNotEmpty) {
            options.headers['apikey'] = AppConfig.supabaseAnonKey;
          }

          if (isPublicAuth) {
            options.headers.removeWhere((k, _) => k.toLowerCase() == 'authorization');
          } else {
            final sdkToken = SupabaseClientService.currentAccessToken;
            if (sdkToken != null && sdkToken.isNotEmpty) {
              _authToken = sdkToken;
            }
            // If token not in memory, restore from storage
            if (_authToken == null || _authToken!.isEmpty) {
              final stored = await StorageService.getAuthToken();
              if (revision != _sessionRevision) {
                return handler.reject(DioException(
                  requestOptions: options,
                  type: DioExceptionType.cancel,
                  error: 'SESSION_CHANGED',
                ));
              }
              _authToken = stored;
            }

            if (_authToken != null && _authToken!.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $_authToken';
            }
          }
          options.extra['sessionRevision'] = revision;
          return handler.next(options);
        },
        onResponse: (response, handler) {
          final request = response.requestOptions;
          if (isGuestModeActive ||
              request.extra['sessionRevision'] != _sessionRevision) {
            return handler.reject(_sessionChanged(request));
          }
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          final statusCode = error.response?.statusCode;
          final reqOptions = error.requestOptions;

          if (kDebugMode &&
              reqOptions.path.contains('/auth/') &&
              (statusCode == null || statusCode >= 500)) {
            debugPrint(
              '[API Client] Auth so‘rovi xatosi: ${reqOptions.path} (HTTP $statusCode)',
            );
          }

          if (isGuestModeActive ||
              reqOptions.extra['sessionRevision'] != _sessionRevision) {
            return handler.next(error);
          }

          // Automatic Token Refresh on 401 (strictly once per request — prevents 429 loops!)
          if (statusCode == 401 &&
              !reqOptions.path.contains('/auth/') &&
              reqOptions.extra['authRetried'] != true) {
            final isRefreshed = await _attemptTokenRefresh();
            if (isRefreshed && _authToken != null &&
                reqOptions.extra['sessionRevision'] == _sessionRevision) {
              reqOptions.extra['authRetried'] = true;
              reqOptions.headers['Authorization'] = 'Bearer $_authToken';
              try {
                final retriedResponse = await dio.fetch(reqOptions);
                return handler.resolve(retriedResponse);
              } catch (_) {}
            }
          }

          // Cold Start Retry Logic (STRICTLY idempotent GET requests only):
          // Mutating requests (payments, coins, test submissions) are NEVER blindly retried here.
          // Auth POST requests use explicit runIdempotentAuthRequest() with warm-up & backoff.
          final isAuthRoute = reqOptions.path.contains('/auth/');
          final isColdStartError = shouldRetryRead(error);
          final retryCount = (reqOptions.extra['retryCount'] as int?) ?? 0;
          const maxRetries = 3;

          if (isColdStartError && retryCount < maxRetries) {
            final nextRetry = retryCount + 1;
            reqOptions.extra['retryCount'] = nextRetry;

            final isSupabase = AppConfig.backend == BackendProvider.supabase;
            if (!isSupabase) {
              isServerWakingUp.value = true;
              serverStatusMessage.value =
                  'Server uyg‘onmoqda, 1 daqiqagacha kuting... ($nextRetry/$maxRetries)';
            }
            if (kDebugMode) {
              debugPrint(
                isSupabase
                    ? '[API Client] Vaqtincha tarmoq xatosi, GET qayta urinish ($nextRetry/$maxRetries): ${reqOptions.path}'
                    : '⏳ [API Client] Server uyg‘onmoqda... GET qayta urinish: $nextRetry/$maxRetries',
              );
            }

            // Exponential backoff: 2s, 4s, 8s
            final delaySeconds = 2 * (1 << retryCount);
            await Future.delayed(Duration(seconds: delaySeconds));
            if (reqOptions.extra['sessionRevision'] != _sessionRevision) {
              return handler.next(error);
            }

            try {
              final response = await dio.fetch(reqOptions);
              isServerWakingUp.value = false;
              serverStatusMessage.value = null;
              return handler.resolve(response);
            } catch (retryErr) {
              if (retryErr is DioException) {
                return handler.next(retryErr);
              }
            }
          } else if (!isAuthRoute) {
            isServerWakingUp.value = false;
            serverStatusMessage.value = null;
          }

          return handler.next(error);
        },
      ),
    );
  }

  Completer<bool>? _refreshCompleter;

  Future<void> _expireSession() async {
    clearAuthToken();
    AccountAccess.close();
    final cleanup = Future.wait([
      StorageService.clearAuthToken(),
      StorageService.clearCachedStudent(),
      SupabaseClientService.signOut(),
    ]);
    _sessionExpired.value++;
    try {
      await cleanup;
    } catch (error) {
      debugPrint('[Session] Cleanup failed: ${error.runtimeType}');
    }
  }

  Future<bool> _attemptTokenRefresh() async {
    if (isGuestModeActive) return false;
    if (_refreshCompleter != null) return _refreshCompleter!.future;
    final completer = _refreshCompleter = Completer<bool>();
    final revision = _sessionRevision;
    bool stale() => isGuestModeActive || _sessionRevision != revision;
    var refreshed = false;
    try {
      final refreshToken = await StorageService.getRefreshToken();
      if (stale()) return false;
      if (refreshToken == null || refreshToken.trim().isEmpty) {
        if (AccountAccess.signedIn) await _expireSession();
        return false;
      }
      // Reuse the same client, project headers and guest/session guards.
      // Auth endpoints never recurse through the automatic refresh interceptor.
      final response = await dio.post('/auth/refresh',
          data: {'refreshToken': refreshToken});
      if (stale() || response.data['success'] != true) return false;
      final data = response.data['data'];
      final newToken = data['token'] as String;
      final newRefresh = data['refreshToken'] as String?;
      if (newToken.isEmpty) return false;
      setAuthToken(newToken);
      await StorageService.saveAuthToken(newToken);
      if (!stale() && newRefresh != null && newRefresh.isNotEmpty) {
        await StorageService.saveRefreshToken(newRefresh);
      }
      refreshed = !stale();
      return refreshed;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (!stale() && (status == 401 || status == 403)) {
        await _expireSession();
      }
      return false;
    } catch (error) {
      debugPrint('[Session] Refresh failed: ${error.runtimeType}');
      return false;
    } finally {
      completer.complete(refreshed);
      if (identical(_refreshCompleter, completer)) _refreshCompleter = null;
    }
  }

  static bool _hasWarmedUp = false;
  static Future<void>? _inFlightWarmUp;

  @visibleForTesting
  void resetWarmUpForTest() {
    _hasWarmedUp = false;
    _inFlightWarmUp = null;
    isServerWakingUp.value = false;
    serverStatusMessage.value = null;
    warmUpStatus.value = ServerWarmUpStatus.idle;
    warmUpProgress.value = null;
  }

  /// Strict classifier: true ONLY when backend explicitly rejected credentials
  /// or returned a structured 400/401 validation response (never 5xx/timeout/HTML/null/DB_UNAVAILABLE).
  static bool isCredentialRejection(dynamic error) {
    if (error is! DioException) return false;
    if (error.type != DioExceptionType.badResponse) return false;
    final status = error.response?.statusCode;
    if (status != 400 && status != 401) return false;
    final data = error.response?.data;
    if (data is String && data.toLowerCase().contains('<html')) return false;
    if (data is Map) {
      final rawErr = data['error'];
      final nestedCode = rawErr is Map ? rawErr['code']?.toString() : null;
      final code =
          (data['code'] ?? nestedCode ?? (rawErr is String ? rawErr : ''))
              .toString()
              .toUpperCase();
      if (code == 'DB_UNAVAILABLE' ||
          code == 'SERVICE_UNAVAILABLE' ||
          code == 'EMAIL_NOT_CONFIRMED' ||
          code == 'EMAIL_CONFIRMATION_REQUIRED' ||
          code == 'RATE_LIMITED' ||
          code == 'OVER_REQUEST_RATE_LIMIT' ||
          code == 'ACCOUNT_RESTRICTED' ||
          code == 'ACCOUNT_BLOCKED' ||
          code == 'RECOVERY_TOKEN_INVALID') {
        return false;
      }
      return true;
    }
    return data == null;
  }

  /// Strict classifier: true for Render cold-start, DB unavailable, gateway 5xx,
  /// CORS/preflight network drops (`connectionError`/`statusCode == null`), HTML proxy pages, and timeouts.
  static bool isTransientColdStartError(dynamic error) {
    if (error is TimeoutException) return true;
    if (error is! DioException) return false;

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.connectionError) {
      return true;
    }

    final status = error.response?.statusCode;
    if (status == null) {
      return error.type != DioExceptionType.cancel;
    }
    if (status >= 500 && status < 600) {
      return true;
    }

    final data = error.response?.data;
    if (data is String && data.toLowerCase().contains('<html')) {
      return true;
    }
    if (data is Map) {
      final code = data['code']?.toString().toUpperCase() ?? '';
      if (code == 'DB_UNAVAILABLE' || code == 'SERVICE_UNAVAILABLE') {
        return true;
      }
    }
    return false;
  }

  /// Waits for an already running warm-up ping before issuing user-triggered auth requests.
  Future<void> awaitWarmUpIfActive({
    Duration timeout = const Duration(seconds: 95),
  }) async {
    final active = _inFlightWarmUp;
    if (active == null) return;
    try {
      await active.timeout(timeout);
    } catch (_) {}
  }

  /// Sends background warm-up pings to `/health` and `/health/db` (up to 95s)
  /// so Render + PostgreSQL finish waking before/during login.
  Future<void> warmUp({
    bool force = false,
    Duration maxWait = const Duration(seconds: 95),
    List<Duration> pollDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 6),
      Duration(seconds: 8),
      Duration(seconds: 10),
    ],
    Dio? probeDio,
  }) async {
    if (isGuestModeActive || !AccountAccess.eligible) return;
    if (_inFlightWarmUp != null) {
      await _inFlightWarmUp;
      return;
    }
    if (AppConfig.backend == BackendProvider.supabase && probeDio == null) {
      _hasWarmedUp = true;
      warmUpStatus.value = ServerWarmUpStatus.ready;
      isServerWakingUp.value = false;
      serverStatusMessage.value = null;
      warmUpProgress.value = 1.0;
      return;
    }
    final isTestBinding = probeDio == null &&
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (isTestBinding) {
      _hasWarmedUp = true;
      warmUpStatus.value = ServerWarmUpStatus.ready;
      return;
    }
    if (_hasWarmedUp && !force) return;
    _inFlightWarmUp = _performWarmUp(
      maxWait: maxWait,
      pollDelays: pollDelays,
      probeDio: probeDio,
    ).whenComplete(() {
      _inFlightWarmUp = null;
    });
    await _inFlightWarmUp;
  }

  Future<void> _performWarmUp({
    required Duration maxWait,
    required List<Duration> pollDelays,
    Dio? probeDio,
  }) async {
    final stopwatch = Stopwatch()..start();
    warmUpStatus.value = ServerWarmUpStatus.warming;
    isServerWakingUp.value = true;
    serverStatusMessage.value = 'Server uyg‘onmoqda, taxminan 1 daqiqa...';
    warmUpProgress.value = 0.12;

    final client = probeDio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 25),
            receiveTimeout: const Duration(seconds: 25),
            validateStatus: (status) => status != null && status < 500,
          ),
        );
    final rootUrl = AppConfig.baseUrl.replaceAll(RegExp(r'/api/?$'), '');
    int attempt = 0;

    while (stopwatch.elapsed < maxWait && !isGuestModeActive && AccountAccess.eligible) {
      attempt += 1;
      final elapsedRatio =
          (stopwatch.elapsedMilliseconds / maxWait.inMilliseconds).clamp(0.12, 0.92);
      warmUpProgress.value = elapsedRatio;

      try {
        final healthRes = await client.get(
          probeDio != null ? '/health' : '$rootUrl/health',
        );
        if (healthRes.statusCode == 200) {
          // Verify /health/db readiness too if available (404 falls back gracefully on older builds)
          try {
            final dbRes = await client.get(
              probeDio != null ? '/health/db' : '$rootUrl/health/db',
            );
            final dbReady = dbRes.statusCode == 200 || dbRes.statusCode == 404;
            if (dbReady) {
              _hasWarmedUp = true;
              warmUpStatus.value = ServerWarmUpStatus.ready;
              isServerWakingUp.value = false;
              serverStatusMessage.value = null;
              warmUpProgress.value = 1.0;
              if (kDebugMode) {
                debugPrint('☀️ [API Client] Server va DB tayyor ($attempt-urinish).');
              }
              return;
            }
          } catch (_) {
            // /health was 200 but DB probe transiently failed — continue polling
          }
        }
      } catch (_) {}

      final delay = pollDelays[(attempt - 1).clamp(0, pollDelays.length - 1)];
      final remaining = maxWait - stopwatch.elapsed;
      if (remaining <= Duration.zero) break;
      await Future.delayed(delay < remaining ? delay : remaining);
    }

    warmUpStatus.value = ServerWarmUpStatus.unavailable;
    isServerWakingUp.value = false;
    serverStatusMessage.value =
        'Server hozir uyg‘onmoqda yoki mavjud emas. Birozdan so‘ng qayta urinib ko‘ring.';
    warmUpProgress.value = null;
    if (kDebugMode) {
      debugPrint('ℹ️ [API Client] Serverni isitish limiti tugadi.');
    }
  }

  /// Runs an idempotent auth request with optional warm-up wait and exponential backoff
  /// (~2 min total) strictly on transient network / cold-start / 5xx / DB_UNAVAILABLE errors.
  Future<Response<T>> runIdempotentAuthRequest<T>(
    Future<Response<T>> Function() execute, {
    void Function(String statusMessage)? onStatus,
    Duration maxTotalDuration = const Duration(seconds: 120),
    List<Duration> retryDelays = defaultAuthRetryDelays,
    bool waitForWarmUp = true,
  }) async {
    final revision = _sessionRevision;
    void checkSession() {
      if (revision != _sessionRevision || isGuestModeActive) {
        throw _sessionChanged(RequestOptions(path: '/auth/'));
      }
    }
    final stopwatch = Stopwatch()..start();

    if (waitForWarmUp && _inFlightWarmUp != null) {
      const queuedMsg =
          'Server uyg‘onmoqda, so‘rov navbatga qo‘yildi va avtomatik yuboriladi...';
      isServerWakingUp.value = true;
      serverStatusMessage.value = queuedMsg;
      onStatus?.call(queuedMsg);
      await awaitWarmUpIfActive();
    }

    int attempt = 0;
    final totalAttempts = retryDelays.length + 1;

    while (true) {
      try {
        checkSession();
        final response = await execute();
        checkSession();
        _hasWarmedUp = true;
        warmUpStatus.value = ServerWarmUpStatus.ready;
        isServerWakingUp.value = false;
        serverStatusMessage.value = null;
        return response;
      } catch (err) {
        if (!isTransientColdStartError(err) || attempt >= retryDelays.length) {
          isServerWakingUp.value = false;
          if (!isTransientColdStartError(err)) {
            serverStatusMessage.value = null;
          }
          rethrow;
        }

        final delay = retryDelays[attempt];
        final remaining = maxTotalDuration - stopwatch.elapsed;
        if (remaining <= Duration.zero) {
          isServerWakingUp.value = false;
          rethrow;
        }

        attempt += 1;
        final waitDuration = delay < remaining ? delay : remaining;
        final msg =
            'Server hozir uyg‘onmoqda yoki mavjud emas. Avtomatik qayta urinilmoqda ($attempt/${totalAttempts - 1})...';
        warmUpStatus.value = ServerWarmUpStatus.warming;
        isServerWakingUp.value = true;
        serverStatusMessage.value = msg;
        onStatus?.call(msg);

        await Future.delayed(waitDuration);
      }
    }
  }

  /// User-friendly error message in Uzbek for UI snackbars and dialogues
  static String getErrorMessage(dynamic error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return 'Server bilan aloqa vaqti tugadi. Internetni tekshirib, qayta urinib ko‘ring.';
        case DioExceptionType.connectionError:
          return 'Tarmoqqa ulanib bo‘lmadi. Internet aloqasini tekshiring.';
        case DioExceptionType.badResponse:
          final status = error.response?.statusCode;
          final data = error.response?.data;
          if (data is Map && data['error'] is String) {
            return data['error'] as String;
          }
          if (status == 401) {
            return 'Sessiya muddati tugadi. Iltimos, qaytadan kiring.';
          }
          if (status == 403) {
            return 'Ushbu amalni bajarishga ruxsat yo‘q.';
          }
          if (status == 404) {
            return 'So‘ralgan ma’lumot topilmadi.';
          }
          if (status == 502 || status == 503 || status == 504) {
            final reqPath = error.requestOptions.path;
            if (reqPath.contains('payment') ||
                reqPath.contains('click') ||
                reqPath.contains('payme')) {
              return 'To‘lov tizimi hozircha ishlamayapti, keyinroq urinib ko‘ring.';
            }
            return 'Server vaqtincha band. Birozdan so‘ng qayta urinib ko‘ring.';
          }
          return 'Server xatoligi yuz berdi (HTTP $status).';
        default:
          return 'Tarmoqqa ulanishda kutilmagan xatolik yuz berdi.';
      }
    }
    return error?.toString() ?? 'Noma’lum xatolik yuz berdi.';
  }

  Future<Map<String, dynamic>?> fetchAppVersionPolicy() async {
    try {
      final res = await dio.get('/app-version');
      final data = res.data;
      if (data is Map && data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
    } catch (_) {}
    return null;
  }

  void setAuthToken(String token) {
    _authToken = token;
    unawaited(SupabaseClientService.authorizeRealtime(token));
  }

  void clearAuthToken() {
    _sessionRevision++;
    _refreshCompleter = null;
    _authToken = null;
  }

  String? get authToken => _authToken;
}

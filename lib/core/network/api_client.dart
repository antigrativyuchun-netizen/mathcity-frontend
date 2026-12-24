import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../config/app_config.dart';
import '../pricing/payment_policy.dart';
import '../storage/storage_service.dart';
import '../supabase/supabase_client_service.dart';

enum ServerWarmUpStatus {
  idle,
  warming,
  ready,
  unavailable,
}

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  late final Dio dio;
  String? _authToken;

  /// Global notifiers when server is sleeping/waking up on Render free tier
  final ValueNotifier<bool> isServerWakingUp = ValueNotifier<bool>(false);

  /// In-memory session flag for Guest Mode.
  /// When true, ApiClient blocks ALL cloud persistence/mutation calls and
  /// strips any stale bearer token so guest progress, history, coins, tests,
  /// and profile data are NEVER saved to Supabase/backend.
  /// Public catalog reads (modules/lessons/health) and auth sign-in routes
  /// remain accessible so guests can browse and upgrade to an account anytime.
  static bool isGuestModeActive = false;

  static void setGuestMode(bool active) {
    isGuestModeActive = active;
  }

  static bool _isAllowedForGuest(RequestOptions options) {
    final method = options.method.toUpperCase();
    final path = options.path;

    // Auth upgrade routes are always allowed so guests can sign in anytime.
    const authUpgradePaths = [
      '/auth/login',
      '/auth/register',
      '/auth/google',
      '/auth/apple',
      '/auth/complete-profile',
      '/auth/username-available',
      '/auth/username-suggestions',
      '/auth/forgot-password',
      '/auth/reset-password',
      '/auth/check-username',
      '/health',
      '/app-version',
    ];
    if (authUpgradePaths.any((p) => path.contains(p))) return true;

    // Read-only public curriculum browsing is allowed for guests.
    if (method == 'GET') {
      const publicReadPrefixes = [
        '/modules',
        '/lessons',
        '/courses',
        '/leaderboard',
        '/plans',
      ];
      if (publicReadPrefixes.any((p) => path.startsWith(p) || path.contains(p))) {
        return true;
      }
    }

    return false;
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
        connectTimeout: Duration(seconds: isSupabase ? 18 : 65),
        receiveTimeout: Duration(seconds: isSupabase ? 25 : 65),
        sendTimeout: Duration(seconds: isSupabase ? 20 : 40),
        headers: buildDefaultHeaders(),
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Strict guest isolation: block all cloud persistence & private calls.
          if (isGuestModeActive && !_isAllowedForGuest(options)) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.cancel,
                error: 'GUEST_PERSISTENCE_BLOCKED',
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

          // Do not send Authorization header for public auth routes or guests
          final publicAuthPaths = [
            '/auth/login',
            '/auth/register',
            '/auth/google',
            '/auth/apple',
            '/auth/forgot-password',
            '/auth/reset-password',
            '/health',
          ];
          final isPublicAuth =
              publicAuthPaths.any((p) => options.path.contains(p));

          if (!isPublicAuth && !isGuestModeActive) {
            final sdkToken = SupabaseClientService.currentAccessToken;
            if (sdkToken != null && sdkToken.isNotEmpty) {
              _authToken = sdkToken;
            }
            // If token not in memory, restore from storage
            if (_authToken == null || _authToken!.isEmpty) {
              _authToken = await StorageService.getAuthToken();
            }

            if (_authToken != null && _authToken!.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $_authToken';
            }
          }
          return handler.next(options);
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

          // If 401 Unauthorized occurs on token refresh, clear stored session
          if (statusCode == 401 && reqOptions.path.contains('/auth/refresh')) {
            _authToken = null;
            await StorageService.clearAuthToken();
            return handler.next(error);
          }

          // Automatic Token Refresh on 401 (strictly once per request — prevents 429 loops!)
          if (statusCode == 401 &&
              !reqOptions.path.contains('/auth/') &&
              reqOptions.extra['authRetried'] != true) {
            final isRefreshed = await _attemptTokenRefresh();
            if (isRefreshed && _authToken != null) {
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
          final isIdempotentGet =
              reqOptions.method.toUpperCase() == 'GET';
          final isAuthRoute = reqOptions.path.contains('/auth/');
          final isColdStartError = isIdempotentGet &&
              !isAuthRoute &&
              isTransientColdStartError(error);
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

  Future<bool> _attemptTokenRefresh() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }
    _refreshCompleter = Completer<bool>();

    try {
      final sdkRefreshed = await SupabaseClientService.refreshAccessToken();
      if (sdkRefreshed != null && sdkRefreshed.isNotEmpty) {
        setAuthToken(sdkRefreshed);
        await StorageService.saveAuthToken(sdkRefreshed);
        _refreshCompleter!.complete(true);
        _refreshCompleter = null;
        return true;
      }

      final refreshToken = await StorageService.getRefreshToken();
      final currentToken = _authToken ?? await StorageService.getAuthToken();

      // Guard: Do not attempt refresh if no tokens are stored
      if ((refreshToken == null || refreshToken.trim().isEmpty) &&
          (currentToken == null || currentToken.trim().isEmpty)) {
        _refreshCompleter!.complete(false);
        _refreshCompleter = null;
        return false;
      }

      final refreshDio = Dio(
        BaseOptions(
          baseUrl: AppConfig.baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          headers: {
            'Content-Type': 'application/json',
            if (currentToken != null && currentToken.isNotEmpty)
              'Authorization': 'Bearer $currentToken',
          },
        ),
      );

      final res = await refreshDio.post('/auth/refresh', data: {
        if (refreshToken != null && refreshToken.isNotEmpty)
          'refreshToken': refreshToken,
      });

      if (res.data['success'] == true && res.data['data'] != null) {
        final newToken = res.data['data']['token'] as String;
        final newRefresh = res.data['data']['refreshToken'] as String?;
        setAuthToken(newToken);
        await StorageService.saveAuthToken(newToken);
        if (newRefresh != null && newRefresh.isNotEmpty) {
          await StorageService.saveRefreshToken(newRefresh);
        }
        _refreshCompleter!.complete(true);
        _refreshCompleter = null;
        return true;
      }
    } catch (e) {
      _authToken = null;
      await StorageService.clearAuthToken();
      if (kDebugMode && (e is! DioException || e.response?.statusCode != 401)) {
        final statusCode = e is DioException ? e.response?.statusCode : null;
        debugPrint(
          '[API Client] Token yangilanmadi (HTTP $statusCode).',
        );
      }
    }

    _refreshCompleter!.complete(false);
    _refreshCompleter = null;
    return false;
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
      final code = data['code']?.toString().toUpperCase() ?? '';
      if (code == 'DB_UNAVAILABLE' || code == 'SERVICE_UNAVAILABLE') {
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

    while (stopwatch.elapsed < maxWait) {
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
        final response = await execute();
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
  }

  void clearAuthToken() {
    _authToken = null;
  }

  String? get authToken => _authToken;
}

import '../config/promotion_policy.dart';
import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/router.dart';
import '../network/api_client.dart';
import '../../shared/providers/student_provider.dart';
import 'ad_platform_bridge.dart';
import 'ad_scheduler.dart';
import 'announcement_popup.dart';
import 'new_user_discount_dialog.dart';
import 'urgent_announcement_dialog.dart';

/// Centralized session-aware PopupManager for MathCity AI.
/// Enforces:
/// - Fetch active announcements from backend on session start
/// - Initial delay + 15-min (configurable) repeat interval up to maxShowsPerSession (default 2)
/// - Defer during active lessons/exercises/tests until returning to idle screen
/// - Pause active timers when backgrounded or browser tab is hidden
/// - Priority arbitration so strictly 1 popup shows at a time


class PopupManager with WidgetsBindingObserver {
  PopupManager._();

  static final PopupManager _instance = PopupManager._();
  static final AdSessionScheduler scheduler = AdSessionScheduler();

  static Timer? _tickerTimer;
  static Timer? _fetchTimer;
  static VoidCallback? _webVisibilityUnsub;
  static VoidCallback? _routerListener;
  static bool _lifecycleBound = false;

  static BuildContext? _latestContext;
  static WidgetRef? _latestRef;

  static List<AnnouncementItem> _cachedAds = const [];
  static DateTime? _lastFetchAt;
  static DateTime? _backgroundedAt;
  static bool _isEvaluating = false;
  static bool _newUserOfferShownThisSession = false;

  static const Duration _sessionResetBgThreshold = Duration(minutes: 3);

  static bool get _isFlutterTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// Called when dashboard loads (fresh app session).
  static Future<void> onDashboardLoaded(
    BuildContext context,
    WidgetRef ref,
  ) async {
    if (!PromotionPolicy.available) return;
    _latestContext = context;
    _latestRef = ref;

    if (_isFlutterTestEnv || ApiClient.isGuestModeActive) return;
    if (ref.read(studentProvider).student?.isGuest == true) return;

    _ensureLifecycleAttached();
    await _refreshActiveAds(ref, force: true);
    await _tryShowReadyAd();
  }

  /// Triggered immediately when backend broadcasts `ads:updated` over WebSocket.
  static Future<void> forceRefreshAndEvaluate() async {
    if (!PromotionPolicy.available || _isFlutterTestEnv) return;
    final ref = _latestRef;
    if (ref == null) return;
    _lastFetchAt = null;
    await _refreshActiveAds(ref, force: true);
    await _tryShowReadyAd();
  }

  /// Starts active-time 1s scheduler tick + periodic backend ad refresh.
  static void startLivePolling(BuildContext context, WidgetRef ref) {
    if (!PromotionPolicy.available) return;
    _latestContext = context;
    _latestRef = ref;

    if (_isFlutterTestEnv || ApiClient.isGuestModeActive) return;
    if (ref.read(studentProvider).student?.isGuest == true) return;

    _ensureLifecycleAttached();

    _tickerTimer?.cancel();
    _tickerTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      scheduler.tickSecond(1);
      if (scheduler.activeElapsedSeconds % 2 == 0) {
        _tryShowReadyAd();
      }
    });

    _fetchTimer?.cancel();
    _fetchTimer = Timer.periodic(const Duration(seconds: 60), (_) async {
      final r = _latestRef;
      if (r != null) {
        await _refreshActiveAds(r);
        await _tryShowReadyAd();
      }
    });
  }

  static void stopLivePolling() {
    _tickerTimer?.cancel();
    _tickerTimer = null;
    _fetchTimer?.cancel();
    _fetchTimer = null;
  }

  static void _handleVisibilityTransition(bool visible) {
    if (!visible) {
      _backgroundedAt ??= DateTime.now();
      scheduler.isPaused = true;
      return;
    }
    scheduler.isPaused = false;
    final bgAt = _backgroundedAt;
    _backgroundedAt = null;
    if (bgAt != null &&
        DateTime.now().difference(bgAt) >= _sessionResetBgThreshold) {
      scheduler.resetSession();
      unawaited(forceRefreshAndEvaluate());
    } else {
      _tryShowReadyAd();
    }
  }

  static void _ensureLifecycleAttached() {
    if (_lifecycleBound) return;
    _lifecycleBound = true;

    WidgetsBinding.instance.addObserver(_instance);
    scheduler.isPaused = !isWebTabVisible();

    _webVisibilityUnsub?.call();
    _webVisibilityUnsub = subscribeWebVisibilityChange(_handleVisibilityTransition);

    _routerListener = () {
      _tryShowReadyAd();
    };
    appRouter.routerDelegate.addListener(_routerListener!);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed && isWebTabVisible();
    _handleVisibilityTransition(visible);
  }

  static String _currentRoutePath() {
    try {
      return appRouter.routeInformationProvider.value.uri.path;
    } catch (_) {
      return '';
    }
  }

  static Future<void> _refreshActiveAds(
    WidgetRef ref, {
    bool force = false,
  }) async {
    if (!PromotionPolicy.available) return;
    final now = DateTime.now();
    if (!force &&
        _lastFetchAt != null &&
        now.difference(_lastFetchAt!).inSeconds < 20 &&
        _cachedAds.isNotEmpty) {
      return;
    }

    try {
      final student = ref.read(studentProvider).student;
      final queryParams = <String, dynamic>{};
      if (student?.createdAt != null) {
        queryParams['userCreatedAt'] = student!.createdAt;
      }
      if (student?.plan != null) {
        queryParams['userPlan'] = student!.plan;
      }

      final resp = await ApiClient().dio.get(
            '/announcements/active',
            queryParameters: queryParams,
          );
      if (resp.statusCode == 200 && resp.data is Map) {
        final body = resp.data as Map;
        final rawList = (body['data'] as List?) ?? const [];
        _cachedAds = rawList
            .map((e) => AnnouncementItem.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ))
            .toList();
        _lastFetchAt = now;

        // Also handle legacy newUserDiscount flag if no SPECIAL_OFFER popup fired yet.
        // Families Policy: never show pressure discount dialogs to under-13 children.
        final isChild = student != null && student.age < 13;
        final meta = body['meta'] as Map?;
        final hasNewUserDiscount = meta?['hasNewUserDiscount'] == true;
        if (!isChild &&
            hasNewUserDiscount &&
            !_newUserOfferShownThisSession &&
            _cachedAds.every((a) =>
                a.type.toUpperCase() != 'SPECIAL_OFFER' &&
                !a.type.toLowerCase().contains('special_offer')) &&
            !(student?.isPro ?? false)) {
          _newUserOfferShownThisSession = true;
          final ctx = _latestContext;
          if (ctx != null && ctx.mounted && !scheduler.isPopupShowing) {
            scheduler.isPopupShowing = true;
            await NewUserDiscountDialog.show(
              ctx,
              expiresAt: DateTime.now().add(const Duration(days: 7)),
            );
            scheduler.isPopupShowing = false;
          }
        }
      }
    } catch (_) {
      // Keep existing cached ads on transient network issues
    }
  }

  static Future<void> _tryShowReadyAd() async {
    if (!PromotionPolicy.available) return;
    if (_isEvaluating || scheduler.isPopupShowing || scheduler.isPaused) return;
    final ctx = _latestContext;
    final ref = _latestRef;
    if (ctx == null || !ctx.mounted || ref == null) return;
    if (_cachedAds.isEmpty) return;

    _isEvaluating = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final student = ref.read(studentProvider).student;
      final userId = student?.id ?? 'guest';
      final plan = (student?.plan ?? '').toUpperCase();
      final isMax = plan == 'MAX';
      final isPro = (student?.isPro ?? false) || plan == 'PRO' || isMax;
      bool? isNew;
      if (student?.createdAt != null) {
        final dt = DateTime.tryParse(student!.createdAt!);
        if (dt != null) {
          isNew = DateTime.now().difference(dt).inDays <= 7;
        }
      }
      final routePath = _currentRoutePath();

      final isChild = student != null && student.age < 13;
      final eligibleCandidates = isChild
          ? _cachedAds
              .where((a) =>
                  a.type.toLowerCase() != 'urgent' &&
                  a.type.toUpperCase() != 'URGENT_ANNOUNCEMENT' &&
                  a.type.toLowerCase() != 'special_offer' &&
                  a.frequency.toLowerCase() != 'every_open')
              .toList()
          : _cachedAds;
      if (eligibleCandidates.isEmpty) return;

      final ad = scheduler.selectReadyAd(
        candidates: eligibleCandidates,
        userId: userId,
        isUserPro: isPro,
        isUserMax: isMax,
        isUserKid: isChild,
        isUserNew: isNew,
        prefs: prefs,
        dateStr: dateStr,
        currentRoute: routePath,
      );

      if (ad == null || !ctx.mounted) return;

      scheduler.isPopupShowing = true;
      await scheduler.markAdShown(
        ad: ad,
        userId: userId,
        prefs: prefs,
        dateStr: dateStr,
      );
      AnnouncementManager.recordView(ad.id);

      final navCtx = appRouter.routerDelegate.navigatorKey.currentContext ?? ctx;
      if (!navCtx.mounted) {
        scheduler.isPopupShowing = false;
        return;
      }

      if (ad.type.toUpperCase() == 'URGENT_ANNOUNCEMENT' &&
          (ad.rewards?.isNotEmpty ?? false)) {
        await UrgentAnnouncementDialog.show(navCtx, ad);
      } else {
        await showDynamicAdPopupDialog(
          navCtx,
          ad,
          onDismissed: () => scheduler.markDismissed(ad.id),
        );
      }
    } catch (_) {
      // Fallback safely
    } finally {
      scheduler.isPopupShowing = false;
      _isEvaluating = false;
    }
  }
}

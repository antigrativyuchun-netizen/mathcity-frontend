import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show ImageFilter;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../branding/app_branding.dart';
import '../network/api_client.dart';
import '../config/promotion_policy.dart';
import '../pricing/pricing_provider.dart';
import '../supabase/supabase_client_service.dart';
import '../theme/seasonal_theme.dart';
import '../../shared/providers/student_provider.dart';
import 'ad_effects_renderer.dart';
import 'liquid_glass/liquid_glass.dart';
import 'urgent_announcement_dialog.dart';

class AnnouncementButtonConfig {
  final String text;
  final String? color;
  final String? style;
  final String? action;
  final String? route;

  AnnouncementButtonConfig({
    required this.text,
    this.color,
    this.style,
    this.action,
    this.route,
  });

  factory AnnouncementButtonConfig.fromJson(Map<String, dynamic> json) {
    return AnnouncementButtonConfig(
      text: (json['text'] ?? '').toString(),
      color: json['color'] as String?,
      style: json['style'] as String?,
      action: json['action'] as String?,
      route: json['route'] as String?,
    );
  }
}

class AnnouncementDesign {
  final String layout; // popup, bottom_sheet, full_screen, top_banner
  final String? theme;
  final String? badgeText;
  final String? body;
  final String? backgroundType;
  final String? backgroundValue;
  final String? textColor;
  final String? accentColor;
  final bool showTimer;
  final bool livePricing;
  final List<AnnouncementButtonConfig> buttons;
  final Map<String, dynamic> backgroundImage;
  final Map<String, String> textColors;
  final Map<String, dynamic> effects;
  final Map<String, dynamic> animations;
  final Map<String, dynamic> timer;
  final Map<String, dynamic> price;
  final List<Map<String, dynamic>> layers;

  AnnouncementDesign({
    this.layout = 'popup',
    this.theme,
    this.badgeText,
    this.body,
    this.backgroundType,
    this.backgroundValue,
    this.textColor,
    this.accentColor,
    this.showTimer = true,
    this.livePricing = true,
    this.buttons = const [],
    this.backgroundImage = const {},
    this.textColors = const {},
    this.effects = const {},
    this.animations = const {},
    this.timer = const {},
    this.price = const {},
    this.layers = const [],
  });

  factory AnnouncementDesign.fromJson(Map<String, dynamic> json) {
    final btns = (json['buttons'] as List?)
            ?.map((b) =>
                AnnouncementButtonConfig.fromJson(b as Map<String, dynamic>))
            .toList() ??
        [];
    final bg = json['background'] as Map<String, dynamic>?;
    final rawColors = json['textColors'];
    final parsedColors = <String, String>{};
    if (rawColors is Map) {
      rawColors.forEach((k, v) {
        if (v != null && v.toString().trim().isNotEmpty) {
          parsedColors[k.toString()] = v.toString();
        }
      });
    }
    final priceMap = json['price'] is Map
        ? Map<String, dynamic>.from(json['price'] as Map)
        : const <String, dynamic>{};
    final timerMap = json['timer'] is Map
        ? Map<String, dynamic>.from(json['timer'] as Map)
        : const <String, dynamic>{};

    return AnnouncementDesign(
      layout: (json['layout'] ?? 'popup').toString(),
      theme: (json['theme'] ?? bg?['value'])?.toString(),
      badgeText: json['badgeText'] as String?,
      body: json['body'] as String?,
      backgroundType: bg?['type'] as String?,
      backgroundValue: bg?['value'] as String?,
      textColor: bg?['textColor'] as String?,
      accentColor: bg?['accentColor'] as String?,
      showTimer: timerMap.containsKey('show')
          ? timerMap['show'] == true
          : json['showTimer'] != false,
      livePricing: priceMap.containsKey('show')
          ? priceMap['show'] == true
          : json['livePricing'] == true,
      buttons: btns,
      backgroundImage: json['backgroundImage'] is Map
          ? Map<String, dynamic>.from(json['backgroundImage'] as Map)
          : const {},
      textColors: parsedColors,
      effects: json['effects'] is Map
          ? Map<String, dynamic>.from(json['effects'] as Map)
          : const {},
      animations: json['animations'] is Map
          ? Map<String, dynamic>.from(json['animations'] as Map)
          : const {},
      timer: timerMap,
      price: priceMap,
      layers: (json['layers'] is List)
          ? (json['layers'] as List)
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList()
          : const [],
    );
  }
}

/// Renders custom Canva-style positioned layers created in the Admin Visual Canvas.
class AnnouncementCustomLayersOverlay extends StatelessWidget {
  final List<Map<String, dynamic>> layers;
  final VoidCallback? onButtonTap;

  const AnnouncementCustomLayersOverlay({
    super.key,
    required this.layers,
    this.onButtonTap,
  });

  Color _parseHex(dynamic raw, Color fallback) {
    final s = (raw ?? '').toString().trim();
    if (!s.startsWith('#') || (s.length != 7 && s.length != 9)) return fallback;
    final hex = s.length == 7 ? 'FF${s.substring(1)}' : s.substring(1);
    final v = int.tryParse(hex, radix: 16);
    return v == null ? fallback : Color(v);
  }

  @override
  Widget build(BuildContext context) {
    final visible = layers.where((l) => l['visible'] != false).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Stack(
      children: visible.map((l) {
        final type = (l['type'] ?? 'text').toString();
        final x = (l['x'] as num?)?.toDouble() ?? 0;
        final y = (l['y'] as num?)?.toDouble() ?? 0;
        final w = (l['width'] as num?)?.toDouble() ?? 120;
        final h = (l['height'] as num?)?.toDouble() ?? 32;
        final opacity = (((l['opacity'] as num?)?.toDouble() ?? 100) / 100).clamp(0.0, 1.0);
        final radius = (l['borderRadius'] as num?)?.toDouble() ?? 8;
        final fontSize = ((l['fontSize'] as num?)?.toDouble() ?? 12).clamp(10.0, 72.0);
        final fg = _parseHex(l['color'], Colors.white);
        final bgRaw = (l['bgColor'] ?? '').toString();
        final bg = bgRaw == 'transparent' ? Colors.transparent : _parseHex(bgRaw, Colors.transparent);
        final alignStr = (l['align'] ?? 'center').toString();
        final textAlign = alignStr == 'left'
            ? TextAlign.left
            : (alignStr == 'right' ? TextAlign.right : TextAlign.center);
        final alignment = alignStr == 'left'
            ? Alignment.centerLeft
            : (alignStr == 'right' ? Alignment.centerRight : Alignment.center);
        final hasShadow = l['shadow'] == true;
        final text = (l['text'] ?? '').toString();
        final src = resolveAdMediaUrl((l['src'] ?? '').toString());

        Widget child;
        if (type == 'image' && src.isNotEmpty) {
          child = ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Image.network(src, fit: BoxFit.cover, width: w, height: h, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          );
        } else if (type == 'shape' || type == 'divider') {
          child = const SizedBox.expand();
        } else {
          child = Text(
            text,
            textAlign: textAlign,
            overflow: TextOverflow.ellipsis,
            maxLines: 3,
            style: TextStyle(
              color: fg,
              fontSize: fontSize,
              fontWeight: (type == 'heading' || type == 'badge' || type == 'button')
                  ? FontWeight.w900
                  : FontWeight.w600,
            ),
          );
        }

        final box = Opacity(
          opacity: opacity,
          child: Container(
            width: w,
            height: h,
            alignment: alignment,
            padding: EdgeInsets.all((l['padding'] as num?)?.toDouble() ?? 0),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(radius),
              boxShadow: hasShadow
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.32),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: child,
          ),
        );

        return Positioned(
          left: x,
          top: y,
          child: type == 'button'
              ? GestureDetector(onTap: onButtonTap, child: box)
              : box,
        );
      }).toList(),
    );
  }
}

class AnnouncementItem {
  final String id;
  final String
      type; // URGENT_ANNOUNCEMENT, SPECIAL_OFFER, COMPETITION, NEWS, WARNING, AD
  final String title;
  final String text;
  final String? imageUrl;
  final String? buttonText;
  final String? buttonAction;
  final String? buttonRoute;
  final int delaySeconds;
  final int? autoCloseSeconds;
  final int priority;
  final String frequency; // once, every_open, once_per_day
  final String audience;
  final bool showCloseButton;
  final int maxShowsPerSession;
  final int sessionGapSec;
  final int repeatIntervalMinutes;
  final int? maxDailyShows;
  final int? totalLimit;
  final bool isDraft;
  final String animationType;
  final int? discountPercent;
  final int? discountPrice;
  final int? originalPrice;
  final AnnouncementDesign? design;
  final List<Map<String, dynamic>>? rewards;
  final String? competitionStartDate;
  final int? competitionTotalDays;
  final int? daysElapsed;
  final int likesCount;
  final bool likedByMe;
  final String? storagePath;
  final String? logoUrl;
  final String? bannerUrl;
  final String? primaryImageUrl;
  final int schemaVersion;

  AnnouncementItem({
    required this.id,
    required this.type,
    required this.title,
    required this.text,
    this.imageUrl,
    this.buttonText,
    this.buttonAction,
    this.buttonRoute,
    this.delaySeconds = 0,
    this.autoCloseSeconds,
    this.priority = 0,
    this.frequency = 'every_open',
    this.audience = 'all',
    this.showCloseButton = true,
    this.maxShowsPerSession = 2,
    this.sessionGapSec = 120,
    this.repeatIntervalMinutes = 15,
    this.maxDailyShows,
    this.totalLimit,
    this.isDraft = false,
    this.animationType = 'zoom_in',
    this.discountPercent,
    this.discountPrice,
    this.originalPrice,
    this.design,
    this.rewards,
    this.competitionStartDate,
    this.competitionTotalDays,
    this.daysElapsed,
    this.likesCount = 0,
    this.likedByMe = false,
    this.storagePath,
    this.logoUrl,
    this.bannerUrl,
    this.primaryImageUrl,
    this.schemaVersion = 2,
  });

  factory AnnouncementItem.fromJson(Map<String, dynamic> json) {
    final act = (json['buttonAction'] ?? json['buttonRoute']) as String?;
    final delay =
        (json['showDelaySeconds'] ?? json['delaySeconds'] as num?)?.toInt() ??
            0;
    final rewardsRaw = json['rewards'] as List?;
    final parsedRewards =
        rewardsRaw?.map((r) => Map<String, dynamic>.from(r as Map)).toList();
    final designMap = json['design'] as Map<String, dynamic>?;
    final parsedDesign =
        designMap != null ? AnnouncementDesign.fromJson(designMap) : null;
    final dismissOpts = designMap?['dismissOptions'] as Map<String, dynamic>?;

    final rawAnim = (parsedDesign?.animations['enter'] ??
            json['animationType'] ??
            designMap?['animationType'] ??
            (parsedDesign?.layout == 'bottom_sheet'
                ? 'slide_up'
                : (parsedDesign?.layout == 'top_banner'
                    ? 'slide_down'
                    : 'zoom_in')))
        .toString();

    return AnnouncementItem(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'NEWS').toString(),
      title: (json['title'] ?? '').toString(),
      text: (json['text'] ?? parsedDesign?.body ?? '').toString(),
      imageUrl: (json['imageUrl'] as String?) ??
          (parsedDesign?.backgroundImage['url'] as String?),
      buttonText: json['buttonText'] as String?,
      buttonAction: act,
      buttonRoute: act,
      delaySeconds: delay,
      autoCloseSeconds: (json['autoCloseSeconds'] as num?)?.toInt(),
      priority: (json['priority'] as num?)?.toInt() ?? 0,
      frequency: (json['frequency'] ?? 'every_open').toString(),
      audience:
          (json['audience'] ?? designMap?['audience'] ?? 'all').toString(),
      showCloseButton: (json['showCloseButton'] as bool?) ??
          (dismissOpts?['showCloseButton'] as bool?) ??
          true,
      maxShowsPerSession: ((json['maxShowsPerSession'] ??
              dismissOpts?['maxShowsPerSession'] ??
              2) as num)
          .toInt()
          .clamp(1, 20),
      sessionGapSec: ((json['sessionGapSec'] ??
              dismissOpts?['sessionGapSec'] ??
              120) as num)
          .toInt()
          .clamp(0, 86400),
      repeatIntervalMinutes: ((json['repeatIntervalMinutes'] ??
              dismissOpts?['repeatIntervalMinutes'] ??
              15) as num)
          .toInt()
          .clamp(0, 1440),
      maxDailyShows:
          ((json['maxDailyShows'] ?? dismissOpts?['maxDailyShows']) as num?)
              ?.toInt(),
      totalLimit:
          ((json['totalLimit'] ?? dismissOpts?['totalLimit']) as num?)?.toInt(),
      isDraft: (json['isDraft'] as bool?) ??
          (designMap?['isDraft'] as bool?) ??
          false,
      animationType: rawAnim,
      discountPercent: (json['discountPercent'] as num?)?.toInt() ??
          (parsedDesign?.price['discountPercent'] as num?)?.toInt(),
      discountPrice: (json['discountPrice'] as num?)?.toInt() ??
          (parsedDesign?.price['newPrice'] as num?)?.toInt(),
      originalPrice: (json['originalPrice'] as num?)?.toInt() ??
          (parsedDesign?.price['oldPrice'] as num?)?.toInt(),
      design: parsedDesign,
      rewards: parsedRewards,
      competitionStartDate: json['competitionStartDate'] as String?,
      competitionTotalDays: (json['competitionTotalDays'] as num?)?.toInt(),
      daysElapsed: (json['daysElapsed'] as num?)?.toInt(),
      likesCount: (json['likesCount'] ?? json['likes_count'] as num?)?.toInt() ?? 0,
      likedByMe: json['likedByMe'] == true,
      storagePath: (json['storagePath'] ?? json['storage_path']) as String?,
      logoUrl: json['logoUrl'] as String?,
      bannerUrl: json['bannerUrl'] as String?,
      primaryImageUrl: json['primaryImageUrl'] as String?,
      schemaVersion: (json['schemaVersion'] ?? json['schema_version'] as num?)?.toInt() ?? 2,
    );
  }
}

class AnnouncementManager {
  static final Set<String> _dismissedAnnouncementIds = {};
  static final Set<String> _shownThisSessionIds = {};
  static final List<AnnouncementItem> _activeQueue = [];
  static String? _currentlyOpenAdId;
  static VoidCallback? _closeActiveDialog;
  static DateTime? _openStartedAt;
  static bool _isForeground = true;
  static int _activeForegroundSeconds = 0;
  static Timer? _foregroundTicker;
  static Timer? _pollingTimer;
  static RealtimeChannel? _realtimeChannel;
  static DateTime? _lastFailedCheckAt;
  static DateTime? _lastShownAt;
  static const String _lastPopupShownAtKey = 'mc_last_popup_shown_at_utc';
  static const int _minPopupCooldownSec = 300;

  static String? get currentlyOpenAdId => _currentlyOpenAdId;
  static int get activeForegroundSeconds => _activeForegroundSeconds;
  static List<AnnouncementItem> get cachedActiveAds =>
      List.unmodifiable(_activeQueue);

  static void setForegroundState(bool isForeground) {
    _isForeground = isForeground;
  }

  static void registerOpenDialog(String adId, VoidCallback closeFn) {
    _currentlyOpenAdId = adId;
    _closeActiveDialog = closeFn;
    final now = DateTime.now().toUtc();
    _openStartedAt = now;
    _lastShownAt = now;
    SharedPreferences.getInstance().then(
      (prefs) => prefs.setString(_lastPopupShownAtKey, now.toIso8601String()),
    ).catchError((_) => false);
  }

  static void unregisterOpenDialog(String adId) {
    if (_currentlyOpenAdId == adId) {
      if (_openStartedAt != null) {
        final durMs = DateTime.now().difference(_openStartedAt!).inMilliseconds;
        recordDuration(adId, durMs);
      }
      _currentlyOpenAdId = null;
      _closeActiveDialog = null;
      _openStartedAt = null;
    }
  }

  static void markDismissed(String id) {
    _dismissedAnnouncementIds.add(id);
    _activeQueue.removeWhere((e) => e.id == id);
  }

  static void removeFromCacheAndCloseIfOpen(String id) {
    _dismissedAnnouncementIds.remove(id);
    _activeQueue.removeWhere((e) => e.id == id);
    if (_currentlyOpenAdId == id && _closeActiveDialog != null) {
      final close = _closeActiveDialog;
      _currentlyOpenAdId = null;
      _closeActiveDialog = null;
      close?.call();
    }
  }

  static bool get _isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  static void recordView(String id) {
    if (!PromotionPolicy.available || _isFlutterTest) return;
    try {
      ApiClient().dio.post('/announcements/$id/view', data: {
        'sessionId': DateTime.now().toIso8601String().substring(0, 16),
      }).ignore();
    } catch (_) {}
  }

  static void recordClick(String id) {
    if (!PromotionPolicy.available || _isFlutterTest) return;
    try {
      ApiClient().dio.post('/announcements/$id/click', data: {
        'sessionId': DateTime.now().toIso8601String().substring(0, 16),
      }).ignore();
    } catch (_) {}
  }

  static void recordDuration(String id, int durationMs) {
    if (!PromotionPolicy.available || _isFlutterTest || durationMs <= 0) return;
    try {
      ApiClient().dio.post('/announcements/$id/duration', data: {
        'durationMs': durationMs,
      }).ignore();
    } catch (_) {}
  }

  static Future<({bool liked, int likesCount})?> toggleLike(String id) async {
    if (!PromotionPolicy.available || _isFlutterTest) return null;
    try {
      final res = await ApiClient().dio.post('/announcements/$id/like');
      if (res.statusCode == 200 &&
          res.data is Map &&
          res.data['success'] == true &&
          res.data['data'] is Map) {
        final d = res.data['data'] as Map;
        return (
          liked: d['liked'] == true,
          likesCount: (d['likesCount'] as num?)?.toInt() ?? 0,
        );
      }
    } catch (_) {}
    return null;
  }

  /// Pure rule evaluator — safe for unit tests (checks frequency, daily limit, min interval, foreground seconds).
  static bool isEligibleByDisplayRules({
    required AnnouncementItem item,
    required SharedPreferences prefs,
    required int activeForegroundSec,
    required DateTime now,
    bool ignoreSessionShown = false,
  }) {
    if (_dismissedAnnouncementIds.contains(item.id)) return false;
    if (!ignoreSessionShown &&
        item.frequency == 'once_per_session' &&
        _shownThisSessionIds.contains(item.id)) {
      return false;
    }
    final todayStr = now.toIso8601String().substring(0, 10);
    if (item.frequency == 'once') {
      if (prefs.getBool('announcement_viewed_${item.id}') == true) return false;
    } else if (item.frequency == 'once_per_day') {
      if (prefs.getString('announcement_last_viewed_date_${item.id}') ==
          todayStr) {
        return false;
      }
    } else if (item.frequency == 'twice_per_day' ||
        item.frequency == 'thrice_per_day' ||
        item.maxDailyShows != null) {
      final cap = item.maxDailyShows ??
          (item.frequency == 'twice_per_day'
              ? 2
              : (item.frequency == 'thrice_per_day' ? 3 : 99));
      final shownToday =
          prefs.getInt('announcement_count_${item.id}_$todayStr') ?? 0;
      if (shownToday >= cap) return false;
    }
    if (item.delaySeconds > 0 && activeForegroundSec < item.delaySeconds) {
      return false;
    }
    // Enforce minimum 5-minute cooldown across ALL popups, persisted across app restarts.
    final persistedRaw = prefs.getString(_lastPopupShownAtKey);
    final persistedLast = persistedRaw != null ? DateTime.tryParse(persistedRaw)?.toUtc() : null;
    final effectiveLast = (_lastShownAt != null && persistedLast != null)
        ? (_lastShownAt!.isAfter(persistedLast) ? _lastShownAt : persistedLast)
        : (_lastShownAt ?? persistedLast);
    final requiredGapSec = item.sessionGapSec > _minPopupCooldownSec
        ? item.sessionGapSec
        : _minPopupCooldownSec;
    if (effectiveLast != null &&
        now.toUtc().difference(effectiveLast).inSeconds < requiredGapSec) {
      return false;
    }
    return true;
  }

  static void startLivePolling(BuildContext context, WidgetRef ref) {
    if (!PromotionPolicy.available) return;
    _pollingTimer?.cancel();
    _foregroundTicker?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (context.mounted && _isForeground) {
        checkAndShowAnnouncements(context, ref);
      }
    });
    _foregroundTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isForeground) {
        _activeForegroundSeconds++;
      }
      if (context.mounted && _isForeground && _currentlyOpenAdId == null) {
        _tryShowEligibleFromQueue(context, ref);
      }
    });
    _attachRealtime(context, ref);
  }

  static void _attachRealtime(BuildContext context, WidgetRef ref) {
    if (!PromotionPolicy.available || _isFlutterTest) return;
    if (_realtimeChannel != null) return;
    final client = SupabaseClientService.clientOrNull;
    if (client == null) return;
    try {
      final ch = client.channel('mathcity-announcements-live');
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'announcements',
        callback: (payload) {
          final rec = payload.newRecord;
          final oldRec = payload.oldRecord;
          final adId = (rec['id'] ?? oldRec['id'] ?? '').toString();
          if (payload.eventType == PostgresChangeEvent.delete ||
              rec['is_active'] == false ||
              rec['archived_at'] != null ||
              rec['is_draft'] == true) {
            if (adId.isNotEmpty) {
              removeFromCacheAndCloseIfOpen(adId);
            }
          } else {
            _lastFailedCheckAt = null;
            if (context.mounted) {
              checkAndShowAnnouncements(context, ref, forceRefresh: true);
            }
          }
        },
      );
      ch.subscribe();
      _realtimeChannel = ch;
    } catch (_) {
      _realtimeChannel = null;
    }
  }

  static void stopLivePolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _foregroundTicker?.cancel();
    _foregroundTicker = null;
    if (_realtimeChannel != null) {
      unawaited(
        SupabaseClientService.clientOrNull
                ?.removeChannel(_realtimeChannel!) ??
            Future.value(),
      );
      _realtimeChannel = null;
    }
  }

  static Future<void> _tryShowEligibleFromQueue(
    BuildContext context,
    WidgetRef ref,
  ) async {
    if (_currentlyOpenAdId != null || _activeQueue.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayStr = now.toIso8601String().substring(0, 10);

    for (final item in List<AnnouncementItem>.from(_activeQueue)) {
      if (!isEligibleByDisplayRules(
        item: item,
        prefs: prefs,
        activeForegroundSec: _activeForegroundSeconds,
        now: now,
      )) {
        continue;
      }
      if (!context.mounted || _currentlyOpenAdId != null) return;
      _shownThisSessionIds.add(item.id);
      if (item.frequency == 'once') {
        await prefs.setBool('announcement_viewed_${item.id}', true);
      } else if (item.frequency == 'once_per_day') {
        await prefs.setString(
            'announcement_last_viewed_date_${item.id}', todayStr);
      }
      final cntKey = 'announcement_count_${item.id}_$todayStr';
      await prefs.setInt(cntKey, (prefs.getInt(cntKey) ?? 0) + 1);
      recordView(item.id);

      if (!context.mounted) return;
      final isSpecial = item.type == 'special_offer' ||
          item.type == 'SPECIAL_OFFER' ||
          item.type == 'PROMO';
      if (isSpecial) {
        showSpecialOfferDialog(context, item);
      } else {
        showUrgentAnnouncementDialog(context, item);
      }
      return;
    }
  }

  /// Fetch active announcements from backend on startup, resume, or Realtime event.
  static Future<void> checkAndShowAnnouncements(
    BuildContext context,
    WidgetRef ref, {
    bool forceRefresh = false,
  }) async {
    if (!PromotionPolicy.available || _isFlutterTest) return;
    if (ApiClient.isGuestModeActive) return;
    final st = ref.read(studentProvider).student;
    if (st != null && st.isGuest) return;
    if (!forceRefresh &&
        _lastFailedCheckAt != null &&
        DateTime.now().isBefore(_lastFailedCheckAt!)) {
      return;
    }
    try {
      dynamic responseData;
      try {
        final res = await ApiClient().dio.get(
              '/announcements/active',
              options: Options(
                validateStatus: (status) => true,
                sendTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 6),
              ),
            );
        if (res.statusCode == 200 && res.data != null) {
          responseData = res.data;
          _lastFailedCheckAt = null;
        } else if (res.statusCode == 404) {
          _lastFailedCheckAt = DateTime.now().add(const Duration(minutes: 30));
        } else {
          _lastFailedCheckAt = DateTime.now().add(const Duration(minutes: 2));
        }
      } catch (_) {
        _lastFailedCheckAt = DateTime.now().add(const Duration(minutes: 2));
      }

      if (responseData == null ||
          responseData['success'] != true ||
          responseData['data'] is! List) {
        return;
      }

      final rawList = responseData['data'] as List;
      final student = ref.read(studentProvider).student;
      final isChildAccount = student != null && student.age < 13;
      final announcements = rawList
          .whereType<Map<String, dynamic>>()
          .map(AnnouncementItem.fromJson)
          .where((a) => !a.isDraft)
          // Google Play Families Policy: suppress pressure/urgent/every-open
          // promo popups for children under 13.
          .where((a) =>
              !isChildAccount ||
              (a.type.toLowerCase() != 'urgent' &&
                  a.type.toUpperCase() != 'URGENT_ANNOUNCEMENT' &&
                  a.type.toLowerCase() != 'special_offer' &&
                  a.frequency.toLowerCase() != 'every_open'))
          .toList()
        ..sort((a, b) => b.priority.compareTo(a.priority));

      // Remove any ad from local queue / close open dialog if backend no longer returns it
      final liveIds = announcements.map((e) => e.id).toSet();
      if (_currentlyOpenAdId != null && !liveIds.contains(_currentlyOpenAdId)) {
        removeFromCacheAndCloseIfOpen(_currentlyOpenAdId!);
      }
      _activeQueue
        ..clear()
        ..addAll(announcements);

      if (context.mounted && _currentlyOpenAdId == null) {
        await _tryShowEligibleFromQueue(context, ref);
      }
    } catch (_) {
      // Graceful fallback — never crash app on bad ad JSON
    }
  }
}

/// Optional reusable "Yoqdi" Like button for any announcement card/dialog.
class AdLikeButton extends StatefulWidget {
  final String adId;
  final int initialCount;
  final bool initialLiked;
  final Color? textColor;

  const AdLikeButton({
    super.key,
    required this.adId,
    this.initialCount = 0,
    this.initialLiked = false,
    this.textColor,
  });

  @override
  State<AdLikeButton> createState() => _AdLikeButtonState();
}

class _AdLikeButtonState extends State<AdLikeButton> {
  late bool _liked;
  late int _count;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _liked = widget.initialLiked;
    _count = widget.initialCount;
  }

  Future<void> _onTap() async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _liked = !_liked;
      _count = (_count + (_liked ? 1 : -1)).clamp(0, 99999999);
    });
    final res = await AnnouncementManager.toggleLike(widget.adId);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res != null) {
        _liked = res.liked;
        _count = res.likesCount;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = _liked
        ? const Color(0xFFEF4444)
        : (widget.textColor ?? Colors.white70);
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: _onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: _liked ? 0.16 : 0.08),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: _liked
                ? const Color(0xFFEF4444).withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 15,
              color: color,
            ),
            const SizedBox(width: 4),
            Text(
              _count > 0 ? '$_count' : 'Yoqdi',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 1. SHOSHILINCH E'LON POPUP DIALOG
/// ---------------------------------------------------------------------------
void showUrgentAnnouncementDialog(BuildContext context, AnnouncementItem item) {
  UrgentAnnouncementDialog.show(context, item);
}

class _UrgentAnnouncementDialog extends StatefulWidget {
  final AnnouncementItem item;

  const _UrgentAnnouncementDialog({required this.item});

  @override
  State<_UrgentAnnouncementDialog> createState() =>
      _UrgentAnnouncementDialogState();
}

class _UrgentAnnouncementDialogState extends State<_UrgentAnnouncementDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressController;
  Timer? _autoCloseTimer;

  void _dismissDialog() {
    AnnouncementManager.markDismissed(widget.item.id);
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  @override
  void initState() {
    super.initState();
    final autoCloseSec = widget.item.autoCloseSeconds ?? 6;

    _progressController = AnimationController(
      vsync: this,
      duration: Duration(seconds: autoCloseSec),
    );

    _progressController.forward();

    _autoCloseTimer = Timer(Duration(seconds: autoCloseSec), () {
      _dismissDialog();
    });
  }

  @override
  void dispose() {
    _autoCloseTimer?.cancel();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.item.buttonRoute ?? '/kids/leaderboard';

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E1035), Color(0xFF130924)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                    color: const Color(0xFFEF4444).withOpacity(0.4),
                    width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFEF4444).withOpacity(0.3),
                    blurRadius: 32,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFEF4444).withOpacity(0.4),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: const Text(
                            '🚨 SHOSHILINCH E‘LON',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Title
                        Text(
                          widget.item.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Text
                        Text(
                          widget.item.text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withOpacity(0.85),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Action Button
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFEF4444), Color(0xFFF97316)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color(0xFFEF4444).withOpacity(0.35),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  AnnouncementManager.recordClick(
                                      widget.item.id);
                                  _dismissDialog();
                                  context.push(PromotionPolicy.destination(route));
                                },
                                child: Center(
                                  child: Text(
                                    widget.item.buttonText ?? 'Batafsil',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Close button
                  Positioned(
                    top: 10,
                    right: 10,
                    child: IconButton(
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 44),
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white60, size: 22),
                      onPressed: _dismissDialog,
                    ),
                  ),

                  // Auto close progress bar
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(28)),
                      child: AnimatedBuilder(
                        animation: _progressController,
                        builder: (context, child) {
                          return LinearProgressIndicator(
                            value: 1.0 - _progressController.value,
                            backgroundColor: Colors.white.withOpacity(0.08),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFFEF4444)),
                            minHeight: 4,
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 2. MAXSUS TAKLIF POPUP DIALOG (30% DISCOUNT WITH MATHCITY MASCOT)
/// ---------------------------------------------------------------------------
void showSpecialOfferDialog(BuildContext context, AnnouncementItem item) {
  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _SpecialOfferDialog(item: item),
  );
}

class _SpecialOfferDialog extends ConsumerStatefulWidget {
  final AnnouncementItem item;

  const _SpecialOfferDialog({required this.item});

  @override
  ConsumerState<_SpecialOfferDialog> createState() =>
      _SpecialOfferDialogState();
}

class _SpecialOfferDialogState extends ConsumerState<_SpecialOfferDialog>
    with TickerProviderStateMixin {
  late AnimationController _springController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  late AnimationController _floatingController;
  late Animation<double> _floatingOffset;

  void _dismissDialog() {
    AnnouncementManager.markDismissed(widget.item.id);
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  @override
  void initState() {
    super.initState();

    // 1. Spring entrance animation (scale + fade-in)
    _springController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _scaleAnimation = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(parent: _springController, curve: Curves.easeOutBack),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _springController, curve: Curves.easeOut),
    );
    _springController.forward();

    // 2. Subtle floating animation for math symbols
    _floatingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _floatingOffset = Tween<double>(begin: -3.0, end: 4.0).animate(
      CurvedAnimation(parent: _floatingController, curve: Curves.easeInOutSine),
    );
    AnnouncementManager.registerOpenDialog(widget.item.id, () {
      if (mounted) Navigator.of(context, rootNavigator: true).maybePop();
    });
  }

  @override
  void dispose() {
    AnnouncementManager.unregisterOpenDialog(widget.item.id);
    _springController.dispose();
    _floatingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Read live pricing data synchronized with authoritative server time
    final pricingState = ref.watch(pricingProvider);
    final pricing = pricingState.data;

    final route = widget.item.buttonRoute ?? '/kids/pro';
    final hasActiveDiscount = pricing.hasActiveDiscount;
    final discountPrice = hasActiveDiscount
        ? pricing.monthlyPlan.finalPrice
        : (widget.item.discountPrice ?? 41600);
    final originalPrice = pricing.monthlyPlan.basePrice > 0
        ? pricing.monthlyPlan.basePrice
        : (widget.item.originalPrice ?? 52000);
    final savings = originalPrice - discountPrice;

    // Remaining duration based on authoritative server clock offset
    final remaining = pricing.remainingDiscountDuration;
    final totalSec =
        remaining.inSeconds > 0 ? remaining.inSeconds : (6 * 86400 + 7200);

    final days = (totalSec ~/ 86400).toString().padLeft(2, '0');
    final hours = ((totalSec % 86400) ~/ 3600).toString().padLeft(2, '0');
    final mins = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E0E38), Color(0xFF110724)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: const Color(0xFFFFD700).withOpacity(0.5),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C3AED).withOpacity(0.35),
                        blurRadius: 36,
                        spreadRadius: 2,
                        offset: const Offset(0, 10),
                      ),
                      BoxShadow(
                        color: const Color(0xFFFFD700).withOpacity(0.12),
                        blurRadius: 20,
                        spreadRadius: -4,
                      ),
                    ],
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // 1. MathCity Brand Mascot with Floating Math Symbols
                            _buildMascotSection(),
                            const SizedBox(height: 12),

                            // 2. Badge: -30% Chegirma
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFFD700),
                                    Color(0xFFF59E0B)
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFFD700)
                                        .withOpacity(0.4),
                                    blurRadius: 12,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '⚡ YANGI O‘QUVCHILARGA -30%',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF3B1700),
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),

                            // 3. Title & Subtitle
                            Text(
                              widget.item.title.isNotEmpty
                                  ? widget.item.title
                                  : 'MathCity PRO taklifi',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.item.text.isNotEmpty
                                  ? widget.item.text
                                  : 'Barcha cheksiz sun‘iy intellekt darslari va premium shaharni 30% tejab oching!',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withOpacity(0.8),
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // 4. Tabular Figures Countdown Box (Server Synchronized)
                            _buildCountdownBox(days, hours, mins, secs),
                            const SizedBox(height: 16),

                            // 5. Price Block with Strikethrough & Savings
                            _buildPriceBlock(
                                originalPrice, discountPrice, savings),
                            const SizedBox(height: 18),

                            // 6. Primary Action CTA Button
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF8B5CF6),
                                      Color(0xFF6366F1)
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF8B5CF6)
                                          .withOpacity(0.45),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () {
                                      HapticFeedback.mediumImpact();
                                      AnnouncementManager.recordClick(
                                          widget.item.id);
                                      _dismissDialog();
                                      context.push(PromotionPolicy.destination(route));
                                    },
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.stars_rounded,
                                              color: Color(0xFFFFD700),
                                              size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            widget.item.buttonText ??
                                                'PRO sotib olish',
                                            style: const TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              letterSpacing: 0.3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Accessible Top Right Close Button (Touch target >= 44x44px)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              _dismissDialog();
                            },
                            child: Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white70,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// MathCity Mascot with subtle floating math symbols
  Widget _buildMascotSection() {
    return AnimatedBuilder(
      animation: _floatingOffset,
      builder: (context, child) {
        return SizedBox(
          height: 84,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Floating Math Symbols around the mascot
              Positioned(
                left: 60,
                top: 8 + _floatingOffset.value,
                child: _buildFloatingSymbol('+', const Color(0xFF60A5FA), 16),
              ),
              Positioned(
                right: 64,
                top: 4 - _floatingOffset.value,
                child: _buildFloatingSymbol('×', const Color(0xFFF472B6), 18),
              ),
              Positioned(
                left: 88,
                bottom: 4 - _floatingOffset.value * 0.7,
                child: _buildFloatingSymbol('√', const Color(0xFF34D399), 16),
              ),
              Positioned(
                right: 88,
                bottom: 6 + _floatingOffset.value * 0.7,
                child: _buildFloatingSymbol('π', const Color(0xFFFBBF24), 16),
              ),

              // Glowing Circle Avatar containing the MathCity Logo Mascot
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: [Color(0xFF4C1D95), Color(0xFF2E1065)],
                  ),
                  border: Border.all(
                    color: const Color(0xFFFFD700).withOpacity(0.6),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF8B5CF6).withOpacity(0.4),
                      blurRadius: 18,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(8),
                child: ClipOval(
                  child: Image.asset(
                    AppBranding.logo,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Text('🎓', style: TextStyle(fontSize: 32)),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFloatingSymbol(String symbol, Color color, double size) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.4), width: 1),
      ),
      child: Text(
        symbol,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  /// Clean Tabular Figure Countdown with separate tiles
  Widget _buildCountdownBox(
      String days, String hours, String mins, String secs) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.32),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.timer_outlined,
                  size: 14, color: Colors.white.withOpacity(0.7)),
              const SizedBox(width: 5),
              Text(
                'Taklif tugashiga qoldi:',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withOpacity(0.75),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildTimeTile(days, 'kun'),
              _buildTimeSeparator(),
              _buildTimeTile(hours, 'soat'),
              _buildTimeSeparator(),
              _buildTimeTile(mins, 'daq'),
              _buildTimeSeparator(),
              _buildTimeTile(secs, 'son'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimeTile(String value, String label) {
    return Column(
      children: [
        Container(
          constraints: const BoxConstraints(minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF28144E),
            borderRadius: BorderRadius.circular(8),
            border:
                Border.all(color: const Color(0xFFFFD700).withOpacity(0.35)),
          ),
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: Color(0xFFFFD700),
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: Colors.white.withOpacity(0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeSeparator() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Text(
        ':',
        style: TextStyle(
          color: Color(0xFFFFD700),
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  /// Price Block with original strikethrough, large discounted amount and savings
  Widget _buildPriceBlock(int original, int discounted, int savings) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '$original so‘m',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white.withOpacity(0.5),
                decoration: TextDecoration.lineThrough,
                decorationColor: const Color(0xFFEF4444),
                decorationThickness: 2.2,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '$discounted so‘m',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFD700),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '/oy',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white.withOpacity(0.7),
              ),
            ),
          ],
        ),
        if (savings > 0) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: const Color(0xFF10B981).withOpacity(0.4)),
            ),
            child: Text(
              'Siz $savings so‘m tejaysiz • Faqat 1-to‘lov uchun',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF6EE7B7),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// ---------------------------------------------------------------------------
/// 3. UNIFIED ADAPTIVE AD POPUP DIALOG (Studio 1:1 Fidelity Renderer)
/// ---------------------------------------------------------------------------
Future<bool?> showDynamicAdPopupDialog(
  BuildContext context,
  AnnouncementItem item, {
  VoidCallback? onDismissed,
  VoidCallback? onClicked,
}) async {
  final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Reklama yopish',
    barrierColor: Colors.black.withValues(alpha: 0.56),
    transitionDuration:
        disableAnim ? Duration.zero : const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) => DynamicAdPopupDialog(
      item: item,
      onClicked: onClicked,
      onDismissed: onDismissed,
    ),
    transitionBuilder: (ctx, animation, _, child) {
      if (disableAnim) return child;
      return FadeTransition(
        opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
        child: child,
      );
    },
  );
  if (result != true) {
    onDismissed?.call();
  }
  return result;
}

class DynamicAdPopupDialog extends StatefulWidget {
  final AnnouncementItem item;
  final VoidCallback? onClicked;
  final VoidCallback? onDismissed;

  const DynamicAdPopupDialog({
    super.key,
    required this.item,
    this.onClicked,
    this.onDismissed,
  });

  @override
  State<DynamicAdPopupDialog> createState() => _DynamicAdPopupDialogState();
}

class _DynamicAdPopupDialogState extends State<DynamicAdPopupDialog>
    with SingleTickerProviderStateMixin {
  AnimationController? _autoCloseController;
  Timer? _countdownTick;
  int _remainingAutoCloseSec = 0;
  DateTime? _timerTarget;
  Duration _timerRemaining = const Duration(days: 7);
  bool _isClosing = false;

  @override
  void initState() {
    super.initState();
    _initTimerTarget();
    final autoSec = widget.item.autoCloseSeconds ?? 0;
    if (autoSec > 0) {
      _remainingAutoCloseSec = autoSec;
      _autoCloseController = AnimationController(
        vsync: this,
        duration: Duration(seconds: autoSec),
      )..forward();
      _autoCloseController!.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _closeSelf(clicked: false);
        }
      });
    }
    AnnouncementManager.registerOpenDialog(widget.item.id, () {
      _closeSelf(clicked: false);
    });

    if (autoSec > 0 || _isTimerEnabled) {
      _countdownTick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          if (_remainingAutoCloseSec > 0) _remainingAutoCloseSec--;
          if (_timerTarget != null) {
            final diff = _timerTarget!.difference(DateTime.now());
            if (diff.isNegative || diff == Duration.zero) {
              _timerRemaining = Duration.zero;
              if (_timerMode == 'exact') {
                _closeSelf(clicked: false);
              } else if (_timerMode == 'daily_reset') {
                _timerTarget = _endOfToday();
              }
            } else {
              _timerRemaining = diff;
            }
          }
        });
      });
    }
  }

  bool get _isTimerEnabled {
    final tm = widget.item.design?.timer;
    if (tm != null && tm.containsKey('show')) return tm['show'] == true;
    return widget.item.design?.showTimer ?? false;
  }

  String get _timerMode =>
      (widget.item.design?.timer['mode'] ?? 'user_duration').toString();

  DateTime _endOfToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, 23, 59, 59);
  }

  void _initTimerTarget() {
    if (!_isTimerEnabled) return;
    final tm = widget.item.design?.timer ?? const {};
    final mode = _timerMode;
    if (mode == 'exact' && tm['endAt'] != null) {
      final parsed = DateTime.tryParse(tm['endAt'].toString());
      if (parsed != null) {
        _timerTarget = parsed.toLocal();
        final diff = _timerTarget!.difference(DateTime.now());
        _timerRemaining = diff.isNegative ? Duration.zero : diff;
        if (diff.isNegative) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _closeSelf(clicked: false);
          });
        }
        return;
      }
    }
    if (mode == 'daily_reset') {
      _timerTarget = _endOfToday();
      _timerRemaining = _timerTarget!.difference(DateTime.now());
      return;
    }
    final days = ((tm['durationDays'] as num?)?.toInt() ?? 7).clamp(1, 365);
    _timerTarget = DateTime.now().add(Duration(days: days));
    _timerRemaining = Duration(days: days);
    _syncUserDurationPrefs(days);
  }

  Future<void> _syncUserDurationPrefs(int days) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'ad_timer_start_${widget.item.id}';
      var startedMs = prefs.getInt(key);
      if (startedMs == null) {
        startedMs = DateTime.now().millisecondsSinceEpoch;
        await prefs.setInt(key, startedMs);
      }
      final target = DateTime.fromMillisecondsSinceEpoch(startedMs)
          .add(Duration(days: days));
      if (!mounted) return;
      final diff = target.difference(DateTime.now());
      setState(() {
        _timerTarget = target;
        _timerRemaining = diff.isNegative ? Duration.zero : diff;
      });
    } catch (_) {
      // Safe fallback in test environments without SharedPreferences plugin.
    }
  }

  @override
  void dispose() {
    AnnouncementManager.unregisterOpenDialog(widget.item.id);
    _countdownTick?.cancel();
    _autoCloseController?.dispose();
    super.dispose();
  }

  void _closeSelf({bool clicked = false}) {
    if (_isClosing || !mounted) return;
    _isClosing = true;
    Navigator.of(context).maybePop(clicked);
  }

  void _handleRoute(String? route) {
    final target = (route ?? '').trim();
    widget.onClicked?.call();
    _closeSelf(clicked: true);
    if (target.isEmpty || target == 'dismiss') return;
    final safeTarget = PromotionPolicy.destination(target);
    if (safeTarget.startsWith('/')) {
      try {
        context.push(safeTarget);
      } catch (_) {}
    }
  }

  String _formatMoney(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final rem = s.length - i;
      buf.write(s[i]);
      if (rem > 1 && rem % 3 == 1) buf.write(' ');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final d = item.design;
    final layout = (d?.layout ?? 'popup').toLowerCase();
    final isBottom =
        layout == 'bottom_sheet' || item.animationType == 'bottom_sheet';
    final isTop = layout == 'top_banner' || item.animationType == 'top_slide';
    final isFullScreen = layout == 'full_screen';

    final normType = item.type.toUpperCase();
    final isOffer = normType == 'SPECIAL_OFFER';
    final isUrgent = normType == 'URGENT_ANNOUNCEMENT' || normType == 'URGENT';
    final isComp = normType == 'COMPETITION';

    final themeKey =
        (d?.theme ?? d?.backgroundValue ?? 'theme-neon').toLowerCase();
    final isLightTheme = themeKey == 'theme-light';

    List<Color> gradColors;
    Color accentColor;

    if (themeKey == 'theme-light') {
      gradColors = const [Color(0xFFF8FAFC), Color(0xFFE2E8F0)];
      accentColor = const Color(0xFF4F46E5);
    } else if (themeKey == 'theme-dark') {
      gradColors = const [Color(0xFF0F172A), Color(0xFF020617)];
      accentColor = const Color(0xFF818CF8);
    } else if (themeKey == 'theme-fire' || isUrgent) {
      gradColors = const [Color(0xFF7C2D12), Color(0xFF450A0A)];
      accentColor = const Color(0xFFFB7185);
    } else if (themeKey == 'theme-blue') {
      gradColors = const [Color(0xFF1E3A8A), Color(0xFF0F172A)];
      accentColor = const Color(0xFF60A5FA);
    } else if (themeKey == 'theme-emerald') {
      gradColors = const [Color(0xFF065F46), Color(0xFF064E3B)];
      accentColor = const Color(0xFF34D399);
    } else if (themeKey == 'custom' || d?.backgroundType == 'solid') {
      final parsed = parseAdHexColor(
        d?.backgroundValue,
        const Color(0xFF261245),
      );
      gradColors = [parsed, parsed.withValues(alpha: 0.92)];
      accentColor = const Color(0xFFFACC15);
    } else {
      gradColors = const [Color(0xFF2E1065), Color(0xFF170834)];
      accentColor = isOffer ? const Color(0xFFFACC15) : const Color(0xFFA78BFA);
    }

    final tc = d?.textColors ?? const <String, String>{};
    Color col(String key, Color def) => parseAdHexColor(tc[key], def);

    final defaultTitleColor =
        isLightTheme ? const Color(0xFF0F172A) : Colors.white;
    final defaultBodyColor = isLightTheme
        ? const Color(0xFF334155)
        : Colors.white.withValues(alpha: 0.88);
    final titleColor = col('title', defaultTitleColor);
    final bodyColor = col('body', defaultBodyColor);
    final badgeTextColor = col(
      'badge',
      isOffer ? const Color(0xFF1E1B4B) : Colors.white,
    );
    final oldPriceColor = col('oldPrice', const Color(0xFF94A3B8));
    final newPriceColor = col('newPrice', const Color(0xFFFACC15));
    final timerDigitsColor = col('timerDigits', defaultTitleColor);
    final timerLabelColor = col('timerLabel', const Color(0xFFFDE68A));
    final primaryBtnColor = col('primaryBtn', Colors.white);
    final secondaryBtnColor = col('secondaryBtn', defaultBodyColor);
    final savingsTextColor = col('savingsText', const Color(0xFF34D399));
    final closeBtnColor = col('closeBtn', defaultTitleColor);

    final bgImgCfg = d?.backgroundImage ?? const <String, dynamic>{};
    final rawBgUrl = (bgImgCfg['url'] ?? item.imageUrl ?? '').toString().trim();
    String? apiBase;
    try {
      apiBase = ApiClient().dio.options.baseUrl;
    } catch (_) {}
    final resolvedImgUrl = resolveAdMediaUrl(rawBgUrl, baseUrl: apiBase);
    final bgBlur =
        ((bgImgCfg['blur'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 20.0);
    final bgOverlayPct =
        ((bgImgCfg['overlayOpacity'] as num?)?.toDouble() ?? 45.0)
            .clamp(0.0, 100.0);
    final bgVisPct = ((bgImgCfg['visibility'] as num?)?.toDouble() ?? 100.0)
        .clamp(0.0, 100.0);
    final autoOverlay = bgImgCfg['autoOverlay'] != false;
    final effectiveOverlayAlpha = (resolvedImgUrl.isEmpty
            ? 0.0
            : (autoOverlay ? bgOverlayPct.clamp(30.0, 100.0) : bgOverlayPct) /
                100.0)
        .clamp(0.0, 0.92);
    final bgFit = bgImgCfg['fit'] == 'contain' ? BoxFit.contain : BoxFit.cover;
    final bgPos = bgImgCfg['position'] == 'top'
        ? Alignment.topCenter
        : (bgImgCfg['position'] == 'bottom'
            ? Alignment.bottomCenter
            : Alignment.center);

    final showPrice = d != null
        ? (d.price.containsKey('show')
            ? d.price['show'] == true
            : d.livePricing)
        : (isOffer && item.discountPrice != null);
    final oldPriceVal =
        (d?.price['oldPrice'] as num?)?.toInt() ?? item.originalPrice ?? 52000;
    final newPriceVal =
        (d?.price['newPrice'] as num?)?.toInt() ?? item.discountPrice ?? 41600;
    final discPct = (d?.price['discountPercent'] as num?)?.toInt() ??
        item.discountPercent ??
        30;
    final savingsVal = (oldPriceVal - newPriceVal).clamp(0, 99999999);

    final btns = d?.buttons ?? const <AnnouncementButtonConfig>[];
    final primaryBtnText = btns.isNotEmpty && btns.first.text.isNotEmpty
        ? btns.first.text
        : (item.buttonText ?? 'Batafsil');
    final primaryBtnRoute =
        btns.isNotEmpty && (btns.first.route?.isNotEmpty ?? false)
            ? btns.first.route
            : (item.buttonRoute ?? item.buttonAction);
    final secondaryBtn = btns.length > 1 ? btns[1] : null;

    final badgeLabel = (d?.badgeText != null && d!.badgeText!.trim().isNotEmpty)
        ? d.badgeText!.trim()
        : (isOffer
            ? 'MAXSUS CHEGIRMA -$discPct%'
            : (isComp
                ? 'MUSOBAQA'
                : (isUrgent ? 'SHOSHILINCH E‘LON' : 'MATHCITY AI')));

    final enterAnim = (d?.animations['enter'] ?? item.animationType).toString();
    final animSpeed = ((d?.animations['speedMs'] as num?)?.toInt() ?? 420);
    final animDelay = ((d?.animations['delayMs'] as num?)?.toInt() ?? 0);
    final btnAnim = (d?.animations['button'] ?? 'none').toString();

    final Alignment align = isBottom
        ? Alignment.bottomCenter
        : (isTop ? Alignment.topCenter : Alignment.center);

    final BorderRadius radius = isBottom
        ? const BorderRadius.vertical(top: Radius.circular(28))
        : (isTop
            ? const BorderRadius.vertical(bottom: Radius.circular(28))
            : BorderRadius.circular(28));
    final cardRadiusValue = 28.0;

    final screenSize = MediaQuery.of(context).size;
    final maxCardHeight =
        isFullScreen ? screenSize.height * 0.88 : screenSize.height * 0.78;

    // Render upgraded Liquid Glass + New Year 2027 festive dialog when seasonal
    // mode is active for centered popups without a custom admin backdrop photo.
    final useNewYearGlassShell = SeasonalTheme.isNewYear &&
        !isBottom &&
        !isTop &&
        resolvedImgUrl.isEmpty;

    Widget dialogCore;
    if (useNewYearGlassShell) {
      final parsedRewards = _extractPodiumRewards(d, item);
      final showFestivePodium = isComp || parsedRewards != null;
      final festiveBadge =
          (d?.badgeText != null && d!.badgeText!.trim().isNotEmpty)
              ? d.badgeText!.trim()
              : (isComp ? '✨ YANGI YIL 2027' : badgeLabel);

      Widget? timerWidget;
      if (_isTimerEnabled) {
        timerWidget = _buildTimerBox(
          label: (d?.timer['label'] ?? 'Taklif tugashiga qoldi:').toString(),
          labelColor: d?.textColors.containsKey('timerLabel') == true
              ? timerLabelColor
              : const Color(0xFFFDE68A),
          digitsColor: d?.textColors.containsKey('timerDigits') == true
              ? timerDigitsColor
              : Colors.white,
        );
      }

      Widget? priceWidget;
      if (showPrice) {
        priceWidget = Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    '${_formatMoney(oldPriceVal)} so‘m',
                    style: TextStyle(
                      color: oldPriceColor,
                      fontSize: 12.5,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  Text(
                    '${_formatMoney(newPriceVal)} so‘m',
                    style: TextStyle(
                      color: d?.textColors.containsKey('newPrice') == true
                          ? newPriceColor
                          : LiquidGlassPalette.gold,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              if (savingsVal > 0) ...[
                const SizedBox(height: 3),
                Text(
                  'Siz ${_formatMoney(savingsVal)} so‘m tejaysiz',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: d?.textColors.containsKey('savingsText') == true
                        ? savingsTextColor
                        : LiquidGlassPalette.emerald,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        );
      }

      dialogCore = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          color: Colors.black.withValues(alpha: 0.28),
          child: NewYearAdvertisementDialog(
            badgeLabel: festiveBadge,
            title: item.title,
            subtitle: item.text,
            titleColor:
                d?.textColors.containsKey('title') == true ? titleColor : null,
            subtitleColor:
                d?.textColors.containsKey('body') == true ? bodyColor : null,
            podiumEntries:
                parsedRewards ?? PodiumRewardEntry.defaultNewYear2027,
            showPodium: showFestivePodium,
            primaryButtonLabel: primaryBtnText,
            onPrimaryPressed: () {
              AnnouncementManager.recordClick(item.id);
              _handleRoute(primaryBtnRoute);
            },
            secondaryButtonLabel: secondaryBtn?.text,
            onSecondaryPressed: secondaryBtn == null
                ? null
                : () => _handleRoute(secondaryBtn.route),
            showCloseButton: true,
            onClose: () => _closeSelf(clicked: false),
            timerWidget: timerWidget,
            priceWidget: priceWidget,
            effectsOverlay: (d?.effects.isNotEmpty ?? false)
                ? AdEffectsOverlay(
                    effects: d!.effects,
                    borderRadius: 27,
                  )
                : null,
            autoCloseCaption: _autoCloseController == null
                ? null
                : Text(
                    'Avtomatik yopilish: ${_remainingAutoCloseSec}s',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            autoCloseProgressBar: _autoCloseController == null
                ? null
                : AnimatedBuilder(
                    animation: _autoCloseController!,
                    builder: (context, _) {
                      return LinearProgressIndicator(
                        value:
                            (1.0 - _autoCloseController!.value).clamp(0.0, 1.0),
                        minHeight: 4,
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          LiquidGlassPalette.gold,
                        ),
                      );
                    },
                  ),
            maxWidth: isFullScreen ? 460 : 420,
          ),
        ),
      );
    } else {
      dialogCore = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: SafeArea(
          child: Align(
            alignment: align,
            child: Padding(
              padding: isBottom || isTop
                  ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                  : const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: AdEntranceAnimator(
                animationType: enterAnim,
                speedMs: animSpeed,
                delayMs: animDelay,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isFullScreen ? 460 : 420,
                    maxHeight: maxCardHeight,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: gradColors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: radius,
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.55),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: radius,
                        child: Stack(
                          children: [
                            if (resolvedImgUrl.isNotEmpty)
                              Positioned.fill(
                                child: Opacity(
                                  opacity: (bgVisPct / 100.0).clamp(0.0, 1.0),
                                  child: ImageFiltered(
                                    imageFilter: ImageFilter.blur(
                                      sigmaX: bgBlur,
                                      sigmaY: bgBlur,
                                    ),
                                    child: Image.network(
                                      resolvedImgUrl,
                                      fit: bgFit,
                                      alignment: bgPos,
                                      errorBuilder: (_, __, ___) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                                ),
                              ),
                            if (effectiveOverlayAlpha > 0)
                              Positioned.fill(
                                child: Container(
                                  color: Colors.black.withValues(
                                    alpha: effectiveOverlayAlpha,
                                  ),
                                ),
                              ),
                            if (d?.effects.isNotEmpty ?? false)
                              Positioned.fill(
                                child: AdEffectsOverlay(
                                  effects: d!.effects,
                                  borderRadius: cardRadiusValue,
                                ),
                              ),
                            if (d?.layers.isNotEmpty ?? false)
                              Positioned.fill(
                                child: AnnouncementCustomLayersOverlay(
                                  layers: d!.layers,
                                  onButtonTap: () => _handleRoute(
                                    widget.item.buttonAction,
                                  ),
                                ),
                              ),
                            SingleChildScrollView(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 22, 20, 20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (resolvedImgUrl.isEmpty) ...[
                                    Container(
                                      width: 52,
                                      height: 52,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color:
                                            accentColor.withValues(alpha: 0.16),
                                        border: Border.all(
                                          color: accentColor.withValues(
                                              alpha: 0.6),
                                          width: 1.4,
                                        ),
                                      ),
                                      child: Icon(
                                        isOffer
                                            ? Icons.bolt_rounded
                                            : (isComp
                                                ? Icons.emoji_events_rounded
                                                : (isUrgent
                                                    ? Icons.campaign_rounded
                                                    : Icons
                                                        .auto_awesome_rounded)),
                                        color: accentColor,
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: accentColor,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      badgeLabel,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: badgeTextColor,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    item.title,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      color: titleColor,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w900,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    item.text,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      color: bodyColor,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      height: 1.4,
                                    ),
                                  ),
                                  if (_isTimerEnabled) ...[
                                    const SizedBox(height: 12),
                                    _buildTimerBox(
                                      label: (d?.timer['label'] ??
                                              'Taklif tugashiga qoldi:')
                                          .toString(),
                                      labelColor: timerLabelColor,
                                      digitsColor: timerDigitsColor,
                                    ),
                                  ],
                                  if (showPrice) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.1),
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              Text(
                                                '${_formatMoney(oldPriceVal)} so‘m',
                                                style: TextStyle(
                                                  color: oldPriceColor,
                                                  fontSize: 12.5,
                                                  decoration: TextDecoration
                                                      .lineThrough,
                                                ),
                                              ),
                                              Text(
                                                '${_formatMoney(newPriceVal)} so‘m',
                                                style: TextStyle(
                                                  color: newPriceColor,
                                                  fontSize: 19,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (savingsVal > 0) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              'Siz ${_formatMoney(savingsVal)} so‘m tejaysiz',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: savingsTextColor,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  AdButtonAnimator(
                                    animationType: btnAnim,
                                    child: SizedBox(
                                      width: double.infinity,
                                      height: 46,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF6D28D9),
                                          foregroundColor: primaryBtnColor,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(16),
                                          ),
                                        ),
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
                                          AnnouncementManager.recordClick(
                                              item.id);
                                          _handleRoute(primaryBtnRoute);
                                        },
                                        child: Text(
                                          primaryBtnText,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Nunito',
                                            color: primaryBtnColor,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (secondaryBtn != null) ...[
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 40,
                                      child: TextButton(
                                        onPressed: () =>
                                            _handleRoute(secondaryBtn.route),
                                        child: Text(
                                          secondaryBtn.text,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: secondaryBtnColor,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (_autoCloseController != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      'Avtomatik yopilish: ${_remainingAutoCloseSec}s',
                                      style: TextStyle(
                                        color:
                                            bodyColor.withValues(alpha: 0.72),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Positioned(
                                top: 6,
                                right: 6,
                                child: IconButton(
                                  tooltip: 'Yopish',
                                  constraints: const BoxConstraints(
                                      minWidth: 40, minHeight: 40),
                                  style: IconButton.styleFrom(
                                    backgroundColor:
                                        Colors.black.withValues(alpha: 0.24),
                                  ),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: closeBtnColor,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    _closeSelf(clicked: false);
                                  },
                                ),
                              ),
                            if (_autoCloseController != null)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: AnimatedBuilder(
                                  animation: _autoCloseController!,
                                  builder: (context, _) {
                                    return LinearProgressIndicator(
                                      value: (1.0 - _autoCloseController!.value)
                                          .clamp(0.0, 1.0),
                                      minHeight: 4,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.14),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                          accentColor),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (screenSize.width < 600) return dialogCore;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          _closeSelf(clicked: false);
        },
      },
      child: Focus(autofocus: true, child: dialogCore),
    );
  }

  Widget _buildTimerBox({
    required String label,
    required Color labelColor,
    required Color digitsColor,
  }) {
    final days = _timerRemaining.inDays;
    final hours = _timerRemaining.inHours.remainder(24);
    final mins = _timerRemaining.inMinutes.remainder(60);
    final secs = _timerRemaining.inSeconds.remainder(60);
    String p(int n) => n.toString().padLeft(2, '0');

    Widget pill(String val, String unit) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            children: [
              Text(
                val,
                style: TextStyle(
                  color: digitsColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                unit,
                style: TextStyle(
                  color: digitsColor.withValues(alpha: 0.7),
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );

    return Column(
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: labelColor,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          children: [
            pill(p(days), 'kun'),
            pill(p(hours), 'soat'),
            pill(p(mins), 'daq'),
            pill(p(secs), 'son'),
          ],
        ),
      ],
    );
  }

  /// Dynamically extracts Top-3 contest coin rewards from admin design/text if
  /// specified (e.g. `1-o'rin 500 coin, 2-o'rin 250, 3-o'rin 150`), or null.
  List<PodiumRewardEntry>? _extractPodiumRewards(
    AnnouncementDesign? design,
    AnnouncementItem item,
  ) {
    final rewardsRaw = design?.price['rewards'];
    if (rewardsRaw is List && rewardsRaw.length >= 3) {
      return List.generate(3, (i) {
        final raw = rewardsRaw[i];
        final coins = raw is num
            ? raw.toInt()
            : (raw is Map ? ((raw['coins'] as num?)?.toInt() ?? 0) : 0);
        return PodiumRewardEntry(
          rank: i + 1,
          rankLabel: '${i + 1}-O‘RIN',
          coinReward: coins > 0
              ? coins
              : PodiumRewardEntry.defaultNewYear2027[i].coinReward,
        );
      });
    }
    final matches = RegExp(r'\b(5\d{2}|[1-9]\d{2,3})\s*(?:coin|COIN)\b')
        .allMatches('${item.title} ${item.text}')
        .map((m) => int.tryParse(m.group(1) ?? '') ?? 0)
        .where((v) => v >= 50)
        .toList();
    if (matches.length >= 3) {
      return [
        PodiumRewardEntry(
            rank: 1, rankLabel: '1-O‘RIN', coinReward: matches[0]),
        PodiumRewardEntry(
            rank: 2, rankLabel: '2-O‘RIN', coinReward: matches[1]),
        PodiumRewardEntry(
            rank: 3, rankLabel: '3-O‘RIN', coinReward: matches[2]),
      ];
    }
    return null;
  }
}

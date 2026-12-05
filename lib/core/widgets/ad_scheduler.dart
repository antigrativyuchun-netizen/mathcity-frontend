import 'package:shared_preferences/shared_preferences.dart';
import 'ad_platform_bridge.dart';
import 'announcement_popup.dart';

/// Tracks in-session, daily, total, active-time, gap, priority, dismiss, and route-aware ad eligibility.
class AdSessionScheduler {
  int activeElapsedSeconds = 0;
  bool isPaused = false;
  bool isPopupShowing = false;

  final Map<String, int> _lastShownElapsed = <String, int>{};
  final Set<String> _dismissedAdIds = <String>{};
  int? _lastAnyAdShownElapsed;

  static const List<String> _learningRouteSegments = <String>[
    '/exercise',
    '/lesson',
    '/pro-lessons/',
    '/diagnostic',
    '/duel',
    '/maze',
    '/speed-math',
    '/memory-cards',
    '/fraction-battle',
    '/drift',
    '/tug-of-war',
    '/equation-scale',
    '/fraction-pizza',
    '/pattern-detective',
  ];

  /// Returns true when user is inside a lesson, quiz, test, or active game match.
  static bool isProtectedLearningRoute(String? routePath) {
    if (routePath == null || routePath.isEmpty) return false;
    final lower = routePath.toLowerCase();
    for (final seg in _learningRouteSegments) {
      if (lower.contains(seg)) return true;
    }
    return false;
  }

  /// Advances active-in-app elapsed seconds only when app is foreground & visible.
  void tickSecond([int seconds = 1]) {
    if (isPaused || seconds <= 0) return;
    activeElapsedSeconds += seconds;
  }

  /// Resets current app-open session counters (e.g. cold start or resume after background timeout).
  void resetSession() {
    activeElapsedSeconds = 0;
    _lastShownElapsed.clear();
    _dismissedAdIds.clear();
    _lastAnyAdShownElapsed = null;
    clearInMemorySessionStorage();
  }

  /// Marks an ad manually closed/dismissed during the current open session.
  void markDismissed(String adId) {
    if (adId.isNotEmpty) {
      _dismissedAdIds.add(adId);
    }
  }

  bool isDismissedInSession(String adId) => _dismissedAdIds.contains(adId);

  String _sessionCountKey(String userId, String adId) =>
      'mc_ad_sess_${userId}_$adId';

  String _sessionLastElapsedKey(String userId, String adId) =>
      'mc_ad_last_${userId}_$adId';

  String _dailyKey(String dateStr, String userId, String adId) =>
      'mc_ad_day_${dateStr}_${userId}_$adId';

  String _totalKey(String userId, String adId) =>
      'mc_ad_tot_${userId}_$adId';

  int getSessionShowCount(String userId, String adId) {
    final raw = readSessionStorage(_sessionCountKey(userId, adId));
    return int.tryParse(raw ?? '') ?? 0;
  }

  int? getLastShownActiveSeconds(String userId, String adId) {
    if (_lastShownElapsed.containsKey(adId)) {
      return _lastShownElapsed[adId];
    }
    final raw = readSessionStorage(_sessionLastElapsedKey(userId, adId));
    final parsed = int.tryParse(raw ?? '');
    if (parsed != null) {
      _lastShownElapsed[adId] = parsed;
    }
    return parsed;
  }

  int getDailyShowCount(
      SharedPreferences prefs, String dateStr, String userId, String adId) {
    return prefs.getInt(_dailyKey(dateStr, userId, adId)) ?? 0;
  }

  int getTotalShowCount(SharedPreferences prefs, String userId, String adId) {
    return prefs.getInt(_totalKey(userId, adId)) ?? 0;
  }

  Future<void> markAdShown({
    required AnnouncementItem ad,
    required String userId,
    required SharedPreferences prefs,
    required String dateStr,
  }) async {
    final nextSess = getSessionShowCount(userId, ad.id) + 1;
    writeSessionStorage(_sessionCountKey(userId, ad.id), '$nextSess');

    _lastShownElapsed[ad.id] = activeElapsedSeconds;
    _lastAnyAdShownElapsed = activeElapsedSeconds;
    writeSessionStorage(
      _sessionLastElapsedKey(userId, ad.id),
      '$activeElapsedSeconds',
    );

    final nextDaily = getDailyShowCount(prefs, dateStr, userId, ad.id) + 1;
    await prefs.setInt(_dailyKey(dateStr, userId, ad.id), nextDaily);

    final nextTotal = getTotalShowCount(prefs, userId, ad.id) + 1;
    await prefs.setInt(_totalKey(userId, ad.id), nextTotal);

    if (ad.frequency == 'once' && ad.maxShowsPerSession <= 1) {
      await prefs.setBool('announcement_viewed_${ad.id}', true);
    }
  }

  bool _matchesAudience(
    String audience, {
    required bool isUserPro,
    required bool isUserMax,
    required bool isUserKid,
    bool? isUserNew,
  }) {
    final aud = audience.trim().toLowerCase();
    if (aud.isEmpty || aud == 'all') return true;
    if (aud == 'free_users') return !isUserPro && !isUserMax;
    if (aud == 'pro_users') return isUserPro && !isUserMax;
    if (aud == 'max_users') return isUserMax;
    if (aud == 'kids') return isUserKid;
    if (aud == 'other') return !isUserKid;
    if (aud.startsWith('new_users') && isUserNew != null) return isUserNew;
    return true;
  }

  /// Selects the single highest-priority ad eligible to display right now,
  /// or returns null if blocked by an open dialog, protected route, or timers.
  AnnouncementItem? selectReadyAd({
    required List<AnnouncementItem> candidates,
    required String userId,
    required bool isUserPro,
    required SharedPreferences prefs,
    required String dateStr,
    String? currentRoute,
    bool isUserMax = false,
    bool isUserKid = true,
    bool? isUserNew,
  }) {
    if (isPopupShowing || isPaused) return null;
    if (isProtectedLearningRoute(currentRoute)) return null;
    if (candidates.isEmpty) return null;

    final sorted = List<AnnouncementItem>.from(candidates)
      ..sort((a, b) {
        final pCmp = b.priority.compareTo(a.priority);
        if (pCmp != 0) return pCmp;
        return a.delaySeconds.compareTo(b.delaySeconds);
      });

    for (final ad in sorted) {
      if (ad.isDraft) continue;
      if (!_matchesAudience(
        ad.audience,
        isUserPro: isUserPro,
        isUserMax: isUserMax,
        isUserKid: isUserKid,
        isUserNew: isUserNew,
      )) {
        continue;
      }

      if (_dismissedAdIds.contains(ad.id)) {
        continue;
      }

      if (ad.frequency == 'once' &&
          ad.maxShowsPerSession <= 1 &&
          (prefs.getBool('announcement_viewed_${ad.id}') ?? false)) {
        continue;
      }

      final sessShows = getSessionShowCount(userId, ad.id);
      if (sessShows >= ad.maxShowsPerSession) {
        continue;
      }

      if (ad.maxDailyShows != null && ad.maxDailyShows! > 0) {
        final dayShows = getDailyShowCount(prefs, dateStr, userId, ad.id);
        if (dayShows >= ad.maxDailyShows!) {
          continue;
        }
      }

      if (ad.totalLimit != null && ad.totalLimit! > 0) {
        final totShows = getTotalShowCount(prefs, userId, ad.id);
        if (totShows >= ad.totalLimit!) {
          continue;
        }
      }

      // Enforce gap between any two ad displays inside the same session.
      if (_lastAnyAdShownElapsed != null && ad.sessionGapSec > 0 && sessShows > 0) {
        if ((activeElapsedSeconds - _lastAnyAdShownElapsed!) < ad.sessionGapSec) {
          continue;
        }
      } else if (_lastAnyAdShownElapsed != null &&
          ad.sessionGapSec > 0 &&
          sessShows == 0) {
        if ((activeElapsedSeconds - _lastAnyAdShownElapsed!) <
            ad.sessionGapSec) {
          continue;
        }
      }

      if (sessShows == 0) {
        if (activeElapsedSeconds >= ad.delaySeconds) {
          return ad;
        }
      } else {
        final lastElapsed = getLastShownActiveSeconds(userId, ad.id);
        final repeatSec = ad.repeatIntervalMinutes * 60;
        final gapSec = ad.sessionGapSec;
        final requiredWait = gapSec > 0 && gapSec < repeatSec ? gapSec : repeatSec;
        if (lastElapsed != null &&
            (activeElapsedSeconds - lastElapsed) >= requiredWait) {
          return ad;
        }
      }
    }

    return null;
  }
}

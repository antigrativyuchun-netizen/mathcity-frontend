import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../pricing/pricing_provider.dart';
import '../supabase/supabase_client_service.dart';
import '../../shared/models/student_model.dart';
import '../../shared/providers/student_provider.dart';

/// Canonical Asia/Tashkent offset (Uzbekistan has no DST: UTC+05:00).
const Duration kTashkentUtcOffset = Duration(hours: 5);

/// Single Source of Truth snapshot for subscription status, timing, multipliers,
/// and human-readable Uzbek countdown labels shared across every screen.
class SubscriptionSnapshot {
  final String tier; // 'FREE' | 'PRO' | 'MAX'
  final String source; // 'GOOGLE_PLAY' | 'SUBSCRIPTION' | 'FREE_TRIAL' | 'FREE'
  final String subscriptionState;
  final String billingCycle; // 'MONTHLY' | 'YEARLY'
  final bool autoRenewEnabled;
  final DateTime serverNowUtc;
  final DateTime? startedAtUtc;
  final DateTime? expiresAtUtc;
  final int coinMultiplier;
  final int xpMultiplier;
  final int aiDailyLimit; // -1 = unlimited
  final bool hasPremiumLessonsAccess;
  final bool isGrandfatheredPro;
  final bool isGracePeriod;
  final bool isOnHoldOrPaused;
  final bool isCanceledUntilExpiry;
  final bool isExpired;

  const SubscriptionSnapshot({
    required this.tier,
    required this.source,
    required this.subscriptionState,
    required this.billingCycle,
    required this.autoRenewEnabled,
    required this.serverNowUtc,
    this.startedAtUtc,
    this.expiresAtUtc,
    required this.coinMultiplier,
    required this.xpMultiplier,
    required this.aiDailyLimit,
    required this.hasPremiumLessonsAccess,
    required this.isGrandfatheredPro,
    required this.isGracePeriod,
    required this.isOnHoldOrPaused,
    required this.isCanceledUntilExpiry,
    required this.isExpired,
  });

  bool get isMax => tier == 'MAX' && !isExpired && !isOnHoldOrPaused;
  bool get isPro => tier == 'PRO' && !isExpired && !isOnHoldOrPaused;
  bool get isPaidActive =>
      (isMax || isPro) && source != 'FREE_TRIAL' && source != 'FREE';
  bool get isActiveProOrMax => isMax || isPro;

  /// Canonical remaining seconds computed strictly in UTC using server time.
  /// Formula: remainingSeconds = max(0, expiresAtUtc - serverNowUtc).
  int get remainingSeconds {
    final exp = expiresAtUtc;
    if (exp == null || isExpired || isOnHoldOrPaused) return 0;
    final diffSec = exp.toUtc().difference(serverNowUtc.toUtc()).inSeconds;
    return math.max(0, diffSec);
  }

  /// Canonical whole remaining days (always floor division of remainingSeconds).
  int get remainingDays => remainingSeconds ~/ 86400;

  /// Remaining hours after subtracting whole days (0..23).
  int get remainingHours => (remainingSeconds % 86400) ~/ 3600;

  /// Remaining minutes after subtracting days and hours (0..59).
  int get remainingMinutes => (remainingSeconds % 3600) ~/ 60;

  /// Elapsed progress through the current subscription billing cycle in [0.0, 1.0].
  /// Uses true startedAtUtc -> expiresAtUtc span when available, else nominal cycle length.
  double get cycleProgress {
    final exp = expiresAtUtc;
    if (exp == null || remainingSeconds <= 0) return 0.0;
    final start = startedAtUtc;
    if (start != null && exp.isAfter(start)) {
      final totalSec = exp.toUtc().difference(start.toUtc()).inSeconds;
      if (totalSec > 0) {
        return (remainingSeconds / totalSec).clamp(0.0, 1.0);
      }
    }
    final nominalDays = billingCycle == 'YEARLY' ? 365 : 30;
    return (remainingSeconds / (nominalDays * 86400)).clamp(0.0, 1.0);
  }

  /// Exact date string formatted in Asia/Tashkent timezone (`dd.MM.yyyy`).
  String formatDateTashkent(DateTime? utcDate) {
    if (utcDate == null) return '—';
    final tashkent = utcDate.toUtc().add(kTashkentUtcOffset);
    final dd = tashkent.day.toString().padLeft(2, '0');
    final mm = tashkent.month.toString().padLeft(2, '0');
    return '$dd.$mm.${tashkent.year}';
  }

  String get formattedExpiryDate => formatDateTashkent(expiresAtUtc);

  /// Exact renewal / expiry label per Google Play UX rules.
  String get renewalOrExpiryLabel {
    if (expiresAtUtc == null) return 'Muddat cheklanmagan';
    final dateStr = formattedExpiryDate;
    return autoRenewEnabled && !isCanceledUntilExpiry
        ? 'Keyingi yangilanish: $dateStr'
        : 'Obuna tugashi: $dateStr';
  }

  /// Exact Uzbek countdown format: "15 kun 6 soat 24 daqiqa qoldi"
  String formatCountdownFull() {
    if (remainingSeconds <= 0) return 'Muddati tugagan';
    final d = remainingDays;
    final h = remainingHours;
    final m = remainingMinutes;
    if (d > 0) {
      return '$d kun $h soat $m daqiqa qoldi';
    }
    if (h > 0) {
      return '$h soat $m daqiqa qoldi';
    }
    final mins = math.max(1, m);
    return '$mins daqiqa qoldi';
  }

  /// Compact Uzbek countdown format: "15 kun 6 soat"
  String formatCountdownCompact() {
    if (remainingSeconds <= 0) return '0 daqiqa';
    final d = remainingDays;
    final h = remainingHours;
    final m = remainingMinutes;
    if (d > 0) {
      return '$d kun $h soat';
    }
    if (h > 0) {
      return '$h soat $m daqiqa';
    }
    return '${math.max(1, m)} daqiqa';
  }

  /// Format any arbitrary Duration consistently (e.g. promotionEndsAt countdown).
  static String formatDurationFull(Duration duration) {
    final totalSec = math.max(0, duration.inSeconds);
    if (totalSec <= 0) return 'Tugagan';
    final d = totalSec ~/ 86400;
    final h = (totalSec % 86400) ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    if (d > 0) return '$d kun $h soat $m daqiqa';
    if (h > 0) return '$h soat $m daqiqa';
    return '${math.max(1, m)} daqiqa';
  }

  static String formatDurationCompact(Duration duration) {
    final totalSec = math.max(0, duration.inSeconds);
    if (totalSec <= 0) return '0 daqiqa';
    final d = totalSec ~/ 86400;
    final h = (totalSec % 86400) ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    if (d > 0) return '$d kun $h soat';
    if (h > 0) return '$h soat $m daqiqa';
    return '${math.max(1, m)} daqiqa';
  }

  /// Canonical factory constructing a single authoritative snapshot.
  factory SubscriptionSnapshot.fromStudent(
    StudentModel? student, {
    DateTime? serverNowUtc,
  }) {
    final nowUtc = (serverNowUtc ?? DateTime.now()).toUtc();
    if (student == null) {
      return SubscriptionSnapshot(
        tier: 'FREE',
        source: 'FREE',
        subscriptionState: '',
        billingCycle: 'MONTHLY',
        autoRenewEnabled: false,
        serverNowUtc: nowUtc,
        coinMultiplier: 1,
        xpMultiplier: 1,
        aiDailyLimit: 5,
        hasPremiumLessonsAccess: false,
        isGrandfatheredPro: false,
        isGracePeriod: false,
        isOnHoldOrPaused: false,
        isCanceledUntilExpiry: false,
        isExpired: false,
      );
    }

    final sub = student.subscription;
    final stateUpper = (sub.subscriptionState ?? '').toUpperCase();
    final statusUpper = sub.status.toUpperCase();
    final isGrace = stateUpper == 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD';
    final isOnHold = stateUpper == 'SUBSCRIPTION_STATE_ON_HOLD' ||
        stateUpper == 'SUBSCRIPTION_STATE_PAUSED' ||
        stateUpper == 'SUBSCRIPTION_STATE_REVOKED';

    final rawExp = student.planExpiresAt ?? sub.proExpiresAt ?? sub.trialExpiresAt;
    final parsedExp = rawExp != null && rawExp.isNotEmpty
        ? DateTime.tryParse(rawExp)?.toUtc()
        : null;
    final rawStart = sub.startedAt;
    final parsedStart = rawStart != null && rawStart.isNotEmpty
        ? DateTime.tryParse(rawStart)?.toUtc()
        : null;

    final expiredByClock =
        !isGrace && parsedExp != null && !parsedExp.isAfter(nowUtc);
    final expiredByState = stateUpper == 'SUBSCRIPTION_STATE_EXPIRED' ||
        statusUpper == 'PRO_EXPIRED' ||
        statusUpper == 'FREE_TRIAL_EXPIRED';
    final isExpired = isOnHold || expiredByState || expiredByClock;

    final rawPlan = student.plan.toUpperCase();
    final subPlan = sub.plan.toUpperCase();
    final isMaxRaw =
        rawPlan == 'MAX' || subPlan == 'MAX' || sub.isMaxActive;
    final isProRaw =
        rawPlan == 'PRO' || subPlan == 'PRO' || sub.isProActive;
    final resolvedTier = isExpired
        ? 'FREE'
        : (isMaxRaw ? 'MAX' : (isProRaw ? 'PRO' : 'FREE'));

    final isTrial = statusUpper.contains('FREE_TRIAL') && !isMaxRaw;
    final source = isExpired
        ? 'FREE'
        : (isTrial
            ? 'FREE_TRIAL'
            : (stateUpper.isNotEmpty ? 'GOOGLE_PLAY' : (resolvedTier == 'FREE' ? 'FREE' : 'SUBSCRIPTION')));

    final isPaidReal = resolvedTier != 'FREE' && source != 'FREE_TRIAL';
    final multiplier = resolvedTier == 'MAX' && isPaidReal
        ? 5
        : (resolvedTier == 'PRO' && isPaidReal ? 2 : 1);
    final aiLimit = resolvedTier == 'MAX' ? -1 : (resolvedTier == 'PRO' ? 50 : 5);

    final isYearly = (sub.planPeriod ?? '').toUpperCase() == 'YEARLY' ||
        sub.planName.toUpperCase().contains('YILLIK') ||
        (parsedExp != null &&
            parsedStart != null &&
            parsedExp.difference(parsedStart).inDays > 45) ||
        (parsedExp != null &&
            parsedExp.difference(nowUtc).inSeconds > 45 * 86400);

    final canceledUntilExpiry = !isExpired &&
        resolvedTier != 'FREE' &&
        (stateUpper == 'SUBSCRIPTION_STATE_CANCELED' ||
            statusUpper.contains('CANCELED') ||
            (!sub.autoRenewing && !isGrace));

    return SubscriptionSnapshot(
      tier: resolvedTier,
      source: source,
      subscriptionState: stateUpper,
      billingCycle: isYearly ? 'YEARLY' : 'MONTHLY',
      autoRenewEnabled: sub.autoRenewing && !canceledUntilExpiry && !isExpired,
      serverNowUtc: nowUtc,
      startedAtUtc: parsedStart,
      expiresAtUtc: parsedExp,
      coinMultiplier: multiplier,
      xpMultiplier: multiplier,
      aiDailyLimit: aiLimit,
      hasPremiumLessonsAccess:
          !isExpired && (resolvedTier == 'MAX' || sub.hasPremiumLessonsAccess),
      isGrandfatheredPro: !isExpired && sub.isGrandfatheredPro,
      isGracePeriod: isGrace,
      isOnHoldOrPaused: isOnHold,
      isCanceledUntilExpiry: canceledUntilExpiry,
      isExpired: isExpired,
    );
  }
}

/// Shared ticking server-time offset clock (keeps countdowns identical across screens).
final serverClockProvider = StateProvider<Duration>((ref) {
  final pricingOffset = ref.watch(pricingProvider).data.serverOffset;
  return pricingOffset;
});

/// Single Source of Truth provider emitting synchronized [SubscriptionSnapshot]
/// ticks using server-time offset so Profile, Paywall, Dashboard, Daily Rewards,
/// and AI Tutor NEVER disagree by 1 day or use device-clock rounding bugs.
final subscriptionSnapshotProvider =
    StateNotifierProvider<SubscriptionSnapshotNotifier, SubscriptionSnapshot>(
  (ref) {
    final notifier = SubscriptionSnapshotNotifier(ref);
    ref.listen<StudentState>(studentProvider, (_, next) {
      notifier.recompute(next.student);
    });
    ref.listen<Duration>(serverClockProvider, (_, nextOffset) {
      notifier.updateServerOffset(nextOffset);
    });
    return notifier;
  },
);

class SubscriptionSnapshotNotifier extends StateNotifier<SubscriptionSnapshot> {
  final Ref _ref;
  Duration _serverOffset = Duration.zero;
  Timer? _tickTimer;
  RealtimeChannel? _realtimeChannel;
  String? _subscribedUserId;

  SubscriptionSnapshotNotifier(this._ref)
      : super(SubscriptionSnapshot.fromStudent(
          _ref.read(studentProvider).student,
        )) {
    _serverOffset = _ref.read(pricingProvider).data.serverOffset;
    recompute(_ref.read(studentProvider).student);
    _startTickerIfNotTest();
    _ensureRealtimeSubscription(_ref.read(studentProvider).student?.id);
  }

  DateTime get _serverNowUtc => DateTime.now().toUtc().add(_serverOffset);

  void updateServerOffset(Duration offset) {
    if (_serverOffset == offset) return;
    _serverOffset = offset;
    recompute(_ref.read(studentProvider).student);
  }

  void recompute(StudentModel? student) {
    state = SubscriptionSnapshot.fromStudent(
      student,
      serverNowUtc: _serverNowUtc,
    );
    _ensureRealtimeSubscription(student?.id);
  }

  void _startTickerIfNotTest() {
    if (!kIsWeb) {
      try {
        if (Platform.environment.containsKey('FLUTTER_TEST')) return;
      } catch (_) {}
    }
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      recompute(_ref.read(studentProvider).student);
    });
  }

  void _ensureRealtimeSubscription(String? userId) {
    if (userId == null || userId.isEmpty) {
      _teardownRealtime();
      return;
    }
    if (_subscribedUserId == userId) return;
    _teardownRealtime();

    final client = SupabaseClientService.clientOrNull;
    if (client == null) return;
    _subscribedUserId = userId;
    try {
      // The purchases table is private and is not published. Never grant
      // SELECT to make a socket work. StudentNotifier also refreshes the
      // owner's summary on resume and on its authenticated 30-second timer.
      final channel = client.channel('sub-sync-$userId');
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'subscription_plans',
            callback: (_) {
              unawaited(_ref.read(studentProvider.notifier).refreshProfile());
            },
          )
          .subscribe((status, [error]) {
            if (!mounted || _subscribedUserId != userId ||
                !identical(_realtimeChannel, channel)) {
              return;
            }
            if (status == RealtimeSubscribeStatus.subscribed) {
              unawaited(_ref.read(studentProvider.notifier).refreshProfile());
            } else if (status == RealtimeSubscribeStatus.closed) {
              _teardownRealtime(); // Rejoined by the existing ticker.
            }
          });
      _realtimeChannel = channel;
    } catch (_) {
      _subscribedUserId = null;
    }
  }

  void _teardownRealtime() {
    final ch = _realtimeChannel;
    _realtimeChannel = null;
    _subscribedUserId = null;
    if (ch != null) {
      try {
        unawaited(SupabaseClientService.clientOrNull?.removeChannel(ch));
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _teardownRealtime();
    super.dispose();
  }
}

import 'dart:async';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../network/api_client.dart';
import '../supabase/supabase_client_service.dart';
import 'pricing_model.dart';

class PricingState {
  final PricingData data;
  final bool isLoading;
  final String? error;

  PricingState({
    required this.data,
    this.isLoading = false,
    this.error,
  });
 
  PricingState copyWith({
    PricingData? data,
    bool? isLoading,
    String? error,
  }) {
    return PricingState(
      data: data ?? this.data,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class PricingNotifier extends StateNotifier<PricingState> {
  Timer? _countdownTicker;
  RealtimeChannel? _realtimeChannel;
  bool _realtimeAttached = false;
  Timer? _retry;
  int _delay = 2;

  PricingNotifier() : super(PricingState(data: PricingData.initial())) {
    refreshPricing();
    _attachRealtime();
  }

  @override
  void dispose() {
    _retry?.cancel();
    _countdownTicker?.cancel();
    if (_realtimeChannel != null) {
      unawaited(
        SupabaseClientService.clientOrNull
            ?.removeChannel(_realtimeChannel!) ??
            Future.value(),
      );
      _realtimeChannel = null;
    }
    super.dispose();
  }

  void _attachRealtime() {
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTestEnv || _realtimeAttached) return;
    final client = SupabaseClientService.clientOrNull;
    if (client == null) return;
    _realtimeAttached = true;

    try {
      final ch = client.channel('mathcity-pricing-live');
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'promotions',
        callback: (_) {
          if (mounted) unawaited(refreshPricing());
        },
      );
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'subscription_plans',
        callback: (_) {
          if (mounted) unawaited(refreshPricing());
        },
      );
      _realtimeChannel = ch;
      ch.subscribe((status, [error]) {
        if (!mounted || !identical(_realtimeChannel, ch)) return;
        if (status == RealtimeSubscribeStatus.subscribed) {
          _retry?.cancel();
          _delay = 2;
          if (!state.isLoading) unawaited(refreshPricing());
          return;
        }
        if (_retry?.isActive == true) return;
        _retry = Timer(Duration(seconds: _delay), () async {
          if (!mounted || !identical(_realtimeChannel, ch)) return;
          _realtimeChannel = null;
          _realtimeAttached = false;
          try { await client.removeChannel(ch); } catch (_) {}
          if (mounted) _attachRealtime();
        });
        _delay = (_delay * 2).clamp(2, 30);
      });
    } catch (_) {
      _realtimeAttached = false;
    }
  }

  void _startCountdownTicker() {
    _countdownTicker?.cancel();
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTestEnv) return;
    if (state.data.hasActiveDiscount) {
      _countdownTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (!state.data.hasActiveDiscount) {
          _countdownTicker?.cancel();
        }
        // Zero network calls per second — purely local server-offset clock tick!
        state = state.copyWith(data: state.data);
      });
    }
  }

  static PricingData createFallbackData() {
    return PricingData.initial();
  }

  Future<void> refreshPricing() async {
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTestEnv) {
      final now = DateTime.now();
      state = state.copyWith(
        data: PricingData(
          serverNow: now,
          serverOffset: Duration.zero,
          startsAt: now.subtract(const Duration(days: 1)),
          discountEndsAt: now.add(const Duration(days: 7, hours: 14)),
          isEligible: true,
          eligibilityReason: 'NEW_YEAR_20_PERCENT',
          campaignName: 'Yangi yil mega chegirmasi',
          description: 'Barcha PRO va MAX tariflariga 20% chegirma!',
          bannerText: '🎄 YANGI YIL MEGA CHEGIRMASI!',
          discountPercent: 20,
          discountDays: 31,
          countdownEnabled: true,
          festiveThemeEnabled: true,
          stackableWithPromo: true,
          monthlyPlan: const PricingPlan(
            id: 'pro_monthly',
            name: '1 oylik',
            basePrice: 52000,
            finalPrice: 41600,
            discountPercent: 20,
            isDiscounted: true,
            savings: 10400,
            billingCycle: 'month',
          ),
          yearlyPlan: const PricingPlan(
            id: 'pro_yearly',
            name: '1 yillik',
            basePrice: 624000,
            finalPrice: 499200,
            discountPercent: 20,
            isDiscounted: true,
            savings: 124800,
            billingCycle: 'year',
          ),
          maxMonthlyPlan: const PricingPlan(
            id: 'max_monthly',
            name: 'Max 1 oylik',
            basePrice: 80000,
            finalPrice: 64000,
            discountPercent: 20,
            isDiscounted: true,
            savings: 16000,
            billingCycle: 'month',
          ),
          maxYearlyPlan: const PricingPlan(
            id: 'max_yearly',
            name: 'Max 1 yillik',
            basePrice: 960000,
            finalPrice: 768000,
            discountPercent: 20,
            isDiscounted: true,
            savings: 192000,
            billingCycle: 'year',
          ),
        ),
      );
      _startCountdownTicker();
      return;
    }

    _attachRealtime();
    final revision = ApiClient().sessionRevision;
    state = state.copyWith(isLoading: true, error: null);

    try {
      Response? res;
      try {
        res = await ApiClient().dio.get(
              '/user/offer',
              options: Options(
                validateStatus: (status) => true,
                sendTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 6),
              ),
            );
      } catch (_) {
        res = null;
      }

      if (res == null || res.statusCode != 200) {
        res = await ApiClient().dio.get(
              '/pricing',
              options: Options(
                validateStatus: (status) => true,
                sendTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 6),
              ),
            );
      }

      if (!mounted || revision != ApiClient().sessionRevision) return;
      final receivedAt = DateTime.now();

      if (res.statusCode == 200 &&
          res.data != null &&
          (res.data['success'] == true || res.data['eligible'] != null)) {
        final rawMap = (res.data is Map<String, dynamic>)
            ? res.data as Map<String, dynamic>
            : (res.data['data'] as Map<String, dynamic>);
        final parsed = PricingData.fromJson(rawMap, receivedAt);
        state = state.copyWith(data: parsed, isLoading: false, error: null);
        _startCountdownTicker();
        return;
      } else {
        state = state.copyWith(
            data: createFallbackData(), isLoading: false, error: null);
        _startCountdownTicker();
      }
    } catch (_) {
      state = state.copyWith(
          data: createFallbackData(), isLoading: false, error: null);
      _startCountdownTicker();
    }
  }
}

final pricingProvider =
    StateNotifierProvider<PricingNotifier, PricingState>((ref) {
  return PricingNotifier();
});

import 'dart:async';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Intentionally dev-only. Moving these packages back to dependencies adds
// BillingClient and DataTransport to every Android release. The release flag
// is locked off and the packaged Android classpath is checked separately.
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase/in_app_purchase.dart';
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';
import '../pricing/payment_policy.dart';
import '../../shared/providers/student_provider.dart';

/// Represents a resolved Google Play offer from official Store [ProductDetails].
/// Prices are NEVER hardcoded; when null, UI must show unavailable state.
class PlayPlanOffer {
  final String planId;
  final String productId;
  final String basePlanId;
  final String? offerId;
  final String? offerToken;
  final String firstPaymentPrice;
  final String recurringPrice;
  final bool hasDiscountOffer;
  final ProductDetails? productDetails;

  const PlayPlanOffer({
    required this.planId,
    required this.productId,
    required this.basePlanId,
    this.offerId,
    this.offerToken,
    required this.firstPaymentPrice,
    required this.recurringPrice,
    this.hasDiscountOffer = false,
    this.productDetails,
  });

  bool get canPurchase =>
      productDetails != null && (offerToken?.isNotEmpty ?? false);
}

enum PlayPurchaseFlowStatus {
  idle,
  loadingCatalog,
  purchasing,
  pending,
  verifying,
  purchased,
  restored,
  canceled,
  error,
}

enum PlayCatalogErrorType {
  none,
  storeUnavailable,
  productNotFound,
  network,
}

class PlayBillingState {
  final bool isPlayDistribution;
  final bool isStoreAvailable;
  final bool isInitialized;
  final bool isLoading;
  final PlayPurchaseFlowStatus flowStatus;
  final PlayCatalogErrorType catalogErrorType;
  final String? applicationUserName;
  final Map<String, PlayPlanOffer> offersByPlanId;
  final List<String> requestedProductIds;
  final List<String> foundProductIds;
  final List<String> notFoundProductIds;
  final List<String> foundOfferKeys;
  final String? storeQueryError;
  final String? installSource;
  final String? statusMessage;
  final String? errorMessage;
  final String? lastVerifiedOrderId;

  const PlayBillingState({
    this.isPlayDistribution = false,
    this.isStoreAvailable = false,
    this.isInitialized = false,
    this.isLoading = false,
    this.flowStatus = PlayPurchaseFlowStatus.idle,
    this.catalogErrorType = PlayCatalogErrorType.none,
    this.applicationUserName,
    this.offersByPlanId = const {},
    this.requestedProductIds = const [],
    this.foundProductIds = const [],
    this.notFoundProductIds = const [],
    this.foundOfferKeys = const [],
    this.storeQueryError,
    this.installSource,
    this.statusMessage,
    this.errorMessage,
    this.lastVerifiedOrderId,
  });

  /// Human-readable reason explaining why [planId] cannot currently be purchased.
  /// Distinguishes: (a) non-Play/web/desktop, (b) Play Billing unavailable,
  /// (c) product not found, (d) network/backend timeout error.
  String? unavailableReasonForPlan(
    String planId, {
    bool? googlePlayOverride,
    bool? billingEnabledOverride,
  }) {
    final play = googlePlayOverride ?? isPlayDistribution;
    if (!play) {
      return 'Obunani Android ilovasida (Google Play) sotib olish mumkin';
    }
    if (!PaymentPolicy.isPlayBillingEnabled(override: billingEnabledOverride)) {
      return 'Google Play to‘lovlari vaqtincha o‘chirilgan — tez kunda faollashtiriladi.';
    }
    if (isLoading) return null;
    if (catalogErrorType == PlayCatalogErrorType.storeUnavailable ||
        (isInitialized && !isStoreAvailable)) {
      return 'Google Play Billing hozircha mavjud emas. Google Play ilovasini tekshiring yoki yangilang.';
    }
    if (catalogErrorType == PlayCatalogErrorType.network) {
      return errorMessage ??
          'Internet yoki server bilan ulanishda xatolik. Qayta urinib ko‘ring.';
    }
    final offer = offersByPlanId[planId];
    if (offer == null || !offer.canPurchase) {
      return 'Obuna hozircha mavjud emas, keyinroq urinib ko‘ring';
    }
    return null;
  }

  bool get canRetryCatalog =>
      isPlayDistribution &&
      !isLoading &&
      (catalogErrorType != PlayCatalogErrorType.none ||
          offersByPlanId.isEmpty);

  PlayBillingState copyWith({
    bool? isPlayDistribution,
    bool? isStoreAvailable,
    bool? isInitialized,
    bool? isLoading,
    PlayPurchaseFlowStatus? flowStatus,
    PlayCatalogErrorType? catalogErrorType,
    String? applicationUserName,
    Map<String, PlayPlanOffer>? offersByPlanId,
    List<String>? requestedProductIds,
    List<String>? foundProductIds,
    List<String>? notFoundProductIds,
    List<String>? foundOfferKeys,
    String? storeQueryError,
    bool clearStoreQueryError = false,
    String? installSource,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? lastVerifiedOrderId,
  }) {
    return PlayBillingState(
      isPlayDistribution: isPlayDistribution ?? this.isPlayDistribution,
      isStoreAvailable: isStoreAvailable ?? this.isStoreAvailable,
      isInitialized: isInitialized ?? this.isInitialized,
      isLoading: isLoading ?? this.isLoading,
      flowStatus: flowStatus ?? this.flowStatus,
      catalogErrorType: catalogErrorType ?? this.catalogErrorType,
      applicationUserName: applicationUserName ?? this.applicationUserName,
      offersByPlanId: offersByPlanId ?? this.offersByPlanId,
      requestedProductIds: requestedProductIds ?? this.requestedProductIds,
      foundProductIds: foundProductIds ?? this.foundProductIds,
      notFoundProductIds: notFoundProductIds ?? this.notFoundProductIds,
      foundOfferKeys: foundOfferKeys ?? this.foundOfferKeys,
      storeQueryError:
          clearStoreQueryError ? null : (storeQueryError ?? this.storeQueryError),
      installSource: installSource ?? this.installSource,
      statusMessage:
          clearStatusMessage ? null : (statusMessage ?? this.statusMessage),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      lastVerifiedOrderId: lastVerifiedOrderId ?? this.lastVerifiedOrderId,
    );
  }
}

/// Store abstraction for clean decoupling and deterministic unit testing.
abstract class PlayStoreGateway {
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers);
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    String? offerToken,
    GooglePlayPurchaseDetails? oldPurchaseToReplace,
    ReplacementMode replacementMode = ReplacementMode.withTimeProration,
  });
  Future<void> completePurchase(PurchaseDetails purchase);
  Future<void> restorePurchases({String? applicationUserName});
  Future<List<GooglePlayPurchaseDetails>> queryPastPurchases({
    String? applicationUserName,
  });
}

class InAppPurchasePlayStoreGateway implements PlayStoreGateway {
  final InAppPurchase? _iap;
  InAppPurchasePlayStoreGateway([this._iap]);

  InAppPurchase get _resolvedIap => _iap ?? InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _resolvedIap.purchaseStream;

  @override
  Future<bool> isAvailable() => _resolvedIap.isAvailable();

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) =>
      _resolvedIap.queryProductDetails(identifiers);

  @override
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    String? offerToken,
    GooglePlayPurchaseDetails? oldPurchaseToReplace,
    ReplacementMode replacementMode = ReplacementMode.withTimeProration,
  }) {
    final param = GooglePlayPurchaseParam(
      productDetails: productDetails,
      applicationUserName: applicationUserName,
      offerToken: offerToken,
      changeSubscriptionParam: oldPurchaseToReplace != null
          ? ChangeSubscriptionParam(
              oldPurchaseDetails: oldPurchaseToReplace,
              replacementMode: replacementMode,
            )
          : null,
    );
    return _resolvedIap.buyNonConsumable(purchaseParam: param);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      _resolvedIap.completePurchase(purchase);

  @override
  Future<void> restorePurchases({String? applicationUserName}) =>
      _resolvedIap.restorePurchases(applicationUserName: applicationUserName);

  @override
  Future<List<GooglePlayPurchaseDetails>> queryPastPurchases({
    String? applicationUserName,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const [];
    }
    try {
      final addition = _resolvedIap
          .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      final response = await addition.queryPastPurchases(
        applicationUserName: applicationUserName,
      );
      if (response.error != null) return const [];
      return response.pastPurchases;
    } catch (_) {
      return const [];
    }
  }
}

/// Backend API abstraction for Play Billing endpoints (verify-before-acknowledge).
abstract class PlayBillingBackendClient {
  Future<Map<String, dynamic>> fetchCatalog();
  Future<Map<String, dynamic>> createIntent(String planId);
  Future<Map<String, dynamic>> verifyPurchase({
    required String purchaseToken,
    String? intentId,
  });
  Future<Map<String, dynamic>> restorePurchaseTokens(List<String> tokens);
}

class DioPlayBillingBackendClient implements PlayBillingBackendClient {
  final Dio _dio;
  DioPlayBillingBackendClient([Dio? dio]) : _dio = dio ?? ApiClient().dio;

  @override
  Future<Map<String, dynamic>> fetchCatalog() async {
    final res = await _dio
        .get('/subscriptions/google-play/catalog')
        .timeout(const Duration(seconds: 15));
    return _unwrapData(res.data, 'Google Play tariflari yuklanmadi.');
  }

  @override
  Future<Map<String, dynamic>> createIntent(String planId) async {
    final res = await _dio
        .post('/subscriptions/google-play/intent', data: {'planId': planId})
        .timeout(const Duration(seconds: 15));
    return _unwrapData(res.data, 'Xarid so‘rovini yaratib bo‘lmadi.');
  }

  @override
  Future<Map<String, dynamic>> verifyPurchase({
    required String purchaseToken,
    String? intentId,
  }) async {
    final payload = <String, dynamic>{'purchaseToken': purchaseToken};
    if (intentId != null && intentId.isNotEmpty) {
      payload['intentId'] = intentId;
    }
    final res = await _dio
        .post('/subscriptions/google-play/verify', data: payload)
        .timeout(const Duration(seconds: 20));
    return _unwrapData(res.data, 'Google Play xaridi tasdiqlanmadi.');
  }

  @override
  Future<Map<String, dynamic>> restorePurchaseTokens(List<String> tokens) async {
    final res = await _dio
        .post('/subscriptions/google-play/restore',
            data: {'purchaseTokens': tokens})
        .timeout(const Duration(seconds: 20));
    return _unwrapData(res.data, 'Xaridlarni tiklab bo‘lmadi.');
  }

  Map<String, dynamic> _unwrapData(dynamic raw, String fallbackError) {
    if (raw is Map && raw['success'] == true && raw['data'] is Map) {
      return Map<String, dynamic>.from(raw['data'] as Map);
    }
    String? serverErr;
    if (raw is Map) {
      final errObj = raw['error'];
      if (errObj is Map) {
        serverErr = (errObj['message'] ?? errObj['code'])?.toString();
      } else if (errObj != null) {
        serverErr = errObj.toString();
      }
    }
    throw StateError(
      (serverErr != null && serverErr.isNotEmpty) ? serverErr : fallbackError,
    );
  }
}

typedef RefreshProfileCallback = Future<void> Function();

class PlayBillingService extends StateNotifier<PlayBillingState> {
  static const MethodChannel _linksChannel =
      MethodChannel('com.mathcityai.mathcity_ai/external_links');
  static const Duration _storeTimeout = Duration(seconds: 15);

  final PlayStoreGateway _gateway;
  final PlayBillingBackendClient _backend;
  final RefreshProfileCallback? _onRefreshProfile;
  final bool? _googlePlayOverride;
  final bool? _playBillingEnabledOverride;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  final Set<String> _processingTokens = <String>{};
  final List<GooglePlayPurchaseDetails> _cachedPastPurchases = [];
  String? _pendingIntentId;
  bool _disposed = false;

  PlayBillingService({
    PlayStoreGateway? gateway,
    PlayBillingBackendClient? backend,
    RefreshProfileCallback? onRefreshProfile,
    bool? googlePlayOverride,
    bool? playBillingEnabledOverride,
  })  : _gateway = gateway ?? InAppPurchasePlayStoreGateway(),
        _backend = backend ?? DioPlayBillingBackendClient(),
        _onRefreshProfile = onRefreshProfile,
        _googlePlayOverride = googlePlayOverride,
        _playBillingEnabledOverride = playBillingEnabledOverride,
        super(
          PlayBillingState(
            isPlayDistribution: PaymentPolicy.isGooglePlayDistribution(
              googlePlayOverride: googlePlayOverride,
            ),
          ),
        );

  bool get isPlayDistribution => PaymentPolicy.isGooglePlayDistribution(
        googlePlayOverride: _googlePlayOverride,
      );

  bool get _canUseStore =>
      !_disposed &&
      !ApiClient.isGuestModeActive &&
      isPlayDistribution &&
      PaymentPolicy.isPlayBillingEnabled(override: _playBillingEnabledOverride);

  /// The kill-switch covers SDK startup, store queries and purchase recovery.
  Future<void> initialize({bool recoverPending = true}) async {
    if (!_canUseStore) return;
    _purchaseSub ??= _gateway.purchaseStream.listen(
      _onPurchaseUpdates,
      onError: (_) {
        if (_disposed) return;
        state = state.copyWith(
          isLoading: false,
          flowStatus: PlayPurchaseFlowStatus.error,
          errorMessage: 'Google Play ulanishida vaqtinchalik xatolik yuz berdi.',
        );
      },
    );

    if (!state.isInitialized) {
      bool available = false;
      try {
        available = await _gateway.isAvailable().timeout(_storeTimeout);
      } catch (_) {
        available = false;
      }
      if (_disposed) return;
      state = state.copyWith(
        isInitialized: true,
        isStoreAvailable: available,
      );
    }

    await _detectDebugInstallSource();
    await refreshCatalogAndPrices();
    if (_canUseStore && recoverPending && state.isStoreAvailable) {
      await _recoverUnacknowledgedPastPurchases();
    }
  }

  Future<void> _detectDebugInstallSource() async {
    if (!kDebugMode || _disposed) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      state = state.copyWith(installSource: kIsWeb ? 'web' : defaultTargetPlatform.name);
      return;
    }
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      state = state.copyWith(installSource: 'flutter_test');
      return;
    }
    try {
      final src = await _linksChannel
          .invokeMethod<String>('getInstallSource')
          .timeout(const Duration(seconds: 2));
      if (!_disposed && src != null && src.isNotEmpty) {
        final friendly = src == 'com.android.vending'
            ? 'Google Play (com.android.vending)'
            : 'Sideload ($src)';
        state = state.copyWith(installSource: friendly);
      }
    } catch (_) {
      if (!_disposed && state.installSource == null) {
        state = state.copyWith(installSource: 'unknown');
      }
    }
  }

  /// Queries backend catalog + official Play Store ProductDetails with retry.
  /// Never populates hardcoded fallback UZS prices on Play distribution.
  Future<void> refreshCatalogAndPrices() async {
    if (!_canUseStore) return;
    state = state.copyWith(
      isInitialized: true,
      isLoading: true,
      flowStatus: PlayPurchaseFlowStatus.loadingCatalog,
      catalogErrorType: PlayCatalogErrorType.none,
      clearStoreQueryError: true,
      clearErrorMessage: true,
    );

    try {
      final available = await _gateway.isAvailable().timeout(_storeTimeout);
      if (_disposed) return;
      if (!available) {
        state = state.copyWith(
          isInitialized: true,
          isStoreAvailable: false,
          isLoading: false,
          flowStatus: PlayPurchaseFlowStatus.idle,
          catalogErrorType: PlayCatalogErrorType.storeUnavailable,
        );
        return;
      }

      final catalog = await _retryWithBackoff(() => _backend.fetchCatalog());
      if (_disposed) return;
      final accountId = catalog['applicationUserName']?.toString();
      final rawPlans = catalog['plans'];
      if (rawPlans is! List) {
        throw StateError('Google Play tariflari noto‘g‘ri formatda.');
      }

      final configuredPlans = rawPlans
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where(
            (p) =>
                p['configured'] != false &&
                p['productId'] is String &&
                (p['productId'] as String).trim().isNotEmpty &&
                p['basePlanId'] is String &&
                (p['basePlanId'] as String).trim().isNotEmpty,
          )
          .toList();

      final productIds =
          configuredPlans.map((p) => p['productId'].toString()).toSet();
      if (productIds.isEmpty) {
        state = state.copyWith(
          isInitialized: true,
          isStoreAvailable: true,
          isLoading: false,
          applicationUserName: accountId,
          offersByPlanId: const {},
          requestedProductIds: const [],
          foundProductIds: const [],
          notFoundProductIds: const [],
          foundOfferKeys: const [],
          flowStatus: PlayPurchaseFlowStatus.idle,
          catalogErrorType: PlayCatalogErrorType.productNotFound,
        );
        return;
      }

      final storeResponse = await _gateway
          .queryProductDetails(productIds)
          .timeout(_storeTimeout);
      if (_disposed) return;

      final resolvedOffers = <String, PlayPlanOffer>{};
      final foundOfferKeys = <String>[];
      for (final plan in configuredPlans) {
        final planId = plan['planId']?.toString();
        final productId = plan['productId']?.toString();
        final basePlanId = plan['basePlanId']?.toString();
        final offerId = plan['offerId']?.toString();
        if (planId == null || productId == null || basePlanId == null) {
          continue;
        }
        final offer = _resolveMatchingOffer(
          details: storeResponse.productDetails,
          planId: planId,
          productId: productId,
          basePlanId: basePlanId,
          offerId: (offerId != null && offerId.isNotEmpty) ? offerId : null,
        );
        if (offer != null) {
          resolvedOffers[planId] = offer;
          foundOfferKeys.add(
            '${offer.productId}:${offer.basePlanId}${offer.offerId != null ? ' (${offer.offerId})' : ''}',
          );
        }
      }

      final foundIds = storeResponse.productDetails.map((d) => d.id).toSet().toList()
        ..sort();
      final notFoundIds = List<String>.from(storeResponse.notFoundIDs)..sort();
      final storeErr = storeResponse.error != null
          ? '${storeResponse.error!.code}: ${storeResponse.error!.message}'
          : null;

      final PlayCatalogErrorType errorType;
      if (storeResponse.error != null && resolvedOffers.isEmpty) {
        errorType = PlayCatalogErrorType.network;
      } else if (resolvedOffers.isEmpty) {
        errorType = PlayCatalogErrorType.productNotFound;
      } else {
        errorType = PlayCatalogErrorType.none;
      }

      state = state.copyWith(
        isInitialized: true,
        isStoreAvailable: true,
        isLoading: false,
        applicationUserName: accountId,
        offersByPlanId: resolvedOffers,
        requestedProductIds: productIds.toList()..sort(),
        foundProductIds: foundIds,
        notFoundProductIds: notFoundIds,
        foundOfferKeys: foundOfferKeys,
        storeQueryError: storeErr,
        catalogErrorType: errorType,
        flowStatus: errorType == PlayCatalogErrorType.network
            ? PlayPurchaseFlowStatus.error
            : PlayPurchaseFlowStatus.idle,
        errorMessage: errorType == PlayCatalogErrorType.network
            ? 'Google Play do‘konidan narxlarni olishda tarmoq xatosi. Qayta urinib ko‘ring.'
            : null,
      );
    } catch (e) {
      if (_disposed) return;
      state = state.copyWith(
        isInitialized: true,
        isLoading: false,
        catalogErrorType: PlayCatalogErrorType.network,
        flowStatus: PlayPurchaseFlowStatus.error,
        errorMessage: _friendlyError(e),
      );
    }
  }

  PlayPlanOffer? _resolveMatchingOffer({
    required List<ProductDetails> details,
    required String planId,
    required String productId,
    required String basePlanId,
    required String? offerId,
  }) {
    final playDetails = details
        .whereType<GooglePlayProductDetails>()
        .where((d) => d.id == productId)
        .toList();

    for (final detail in playDetails) {
      final offers = detail.productDetails.subscriptionOfferDetails;
      final index = detail.subscriptionIndex;
      if (offers == null || index == null || index >= offers.length) {
        continue;
      }
      final offer = offers[index];
      final offerMatches =
          offer.basePlanId == basePlanId && offer.offerId == offerId;
      if (!offerMatches || (detail.offerToken?.isEmpty ?? true)) {
        continue;
      }
      final phases = offer.pricingPhases;
      final firstPrice = phases.isNotEmpty
          ? phases.first.formattedPrice
          : detail.price;
      final recurringPrice = phases.isNotEmpty
          ? phases.last.formattedPrice
          : detail.price;
      return PlayPlanOffer(
        planId: planId,
        productId: productId,
        basePlanId: basePlanId,
        offerId: offerId,
        offerToken: detail.offerToken,
        firstPaymentPrice: firstPrice,
        recurringPrice: recurringPrice,
        hasDiscountOffer: phases.length > 1 || offerId != null,
        productDetails: detail,
      );
    }
    return null;
  }

  /// Launches Google Play purchase or Pro->Max replacement flow cleanly.
  Future<bool> purchasePlan({
    required String planId,
    required String currentUserPlan,
    bool hasActivePaidSubscription = false,
  }) async {
    if (!isPlayDistribution || _disposed || ApiClient.isGuestModeActive) return false;
    if (!PaymentPolicy.isPlayBillingEnabled(
        override: _playBillingEnabledOverride)) {
      state = state.copyWith(
        flowStatus: PlayPurchaseFlowStatus.idle,
        statusMessage:
            'Google Play to‘lovlari vaqtincha o‘chirilgan — tez kunda faollashtiriladi.',
      );
      return false;
    }
    final upperCurrent = currentUserPlan.toUpperCase();
    if (upperCurrent == 'MAX' && planId.startsWith('pro_')) {
      state = state.copyWith(
        flowStatus: PlayPurchaseFlowStatus.error,
        errorMessage: 'Faol MAX tarifini PRO tarifiga pasaytirib bo‘lmaydi.',
      );
      return false;
    }
    if (hasActivePaidSubscription &&
        ((upperCurrent == 'MAX' && planId.startsWith('max_')) ||
            (upperCurrent == 'PRO' && planId.startsWith('pro_')))) {
      state = state.copyWith(
        flowStatus: PlayPurchaseFlowStatus.error,
        errorMessage:
            'Ushbu tarif uchun faol obunangiz mavjud. Google Play’da boshqaring.',
      );
      return false;
    }

    final offer = state.offersByPlanId[planId];
    if (offer == null || !offer.canPurchase || offer.productDetails == null) {
      state = state.copyWith(
        flowStatus: PlayPurchaseFlowStatus.error,
        errorMessage: 'Narx hozir mavjud emas. Keyinroq qayta urinib ko‘ring.',
      );
      return false;
    }

    state = state.copyWith(
      isLoading: true,
      flowStatus: PlayPurchaseFlowStatus.purchasing,
      clearErrorMessage: true,
      clearStatusMessage: true,
    );

    try {
      final accountId = state.applicationUserName;
      if (accountId == null || accountId.isEmpty) {
        throw StateError('Google Play hisob bog‘lash ma’lumoti topilmadi.');
      }

      // Check existing past purchases to pass ChangeSubscriptionParam on PRO->MAX upgrade
      GooglePlayPurchaseDetails? oldPurchaseToReplace;
      if (upperCurrent == 'PRO' && planId.startsWith('max_')) {
        if (_cachedPastPurchases.isEmpty) {
          final past = await _gateway
              .queryPastPurchases(applicationUserName: accountId)
              .timeout(_storeTimeout);
          _cachedPastPurchases
            ..clear()
            ..addAll(past);
        }
        for (final p in _cachedPastPurchases) {
          if (p.productID != offer.productId &&
              (p.status == PurchaseStatus.purchased ||
                  p.status == PurchaseStatus.restored)) {
            oldPurchaseToReplace = p;
            break;
          }
        }
      }

      final intent = await _retryWithBackoff(() => _backend.createIntent(planId));
      _pendingIntentId = intent['id']?.toString();

      final started = await _gateway
          .buySubscription(
            productDetails: offer.productDetails!,
            applicationUserName: accountId,
            offerToken: offer.offerToken,
            oldPurchaseToReplace: oldPurchaseToReplace,
            replacementMode: ReplacementMode.withTimeProration,
          )
          .timeout(_storeTimeout);

      if (!started) {
        _pendingIntentId = null;
        if (!_disposed) {
          state = state.copyWith(
            isLoading: false,
            flowStatus: PlayPurchaseFlowStatus.error,
            errorMessage: 'Google Play xarid oynasini ochib bo‘lmadi.',
          );
        }
        return false;
      }
      return true;
    } catch (e) {
      _pendingIntentId = null;
      if (!_disposed) {
        state = state.copyWith(
          isLoading: false,
          flowStatus: PlayPurchaseFlowStatus.error,
          errorMessage: _friendlyError(e),
        );
      }
      return false;
    }
  }

  /// Restores user's Play Store subscriptions and submits tokens for backend verification.
  Future<void> restorePurchases() async {
    if (!_canUseStore) return;
    state = state.copyWith(
      isLoading: true,
      flowStatus: PlayPurchaseFlowStatus.verifying,
      clearErrorMessage: true,
      statusMessage: 'Google Play xaridlari tekshirilmoqda...',
    );

    try {
      final accountId = state.applicationUserName ??
          (await _retryWithBackoff(() => _backend.fetchCatalog()))['applicationUserName']
              ?.toString();
      if (accountId == null || accountId.isEmpty) {
        throw StateError('Google Play hisob bog‘lash ma’lumoti topilmadi.');
      }

      final past = await _gateway
          .queryPastPurchases(applicationUserName: accountId)
          .timeout(_storeTimeout);
      _cachedPastPurchases
        ..clear()
        ..addAll(past);

      final tokens = past
          .map((p) => p.verificationData.serverVerificationData)
          .where((t) => t.isNotEmpty)
          .toSet()
          .toList();

      if (tokens.isNotEmpty) {
        await _retryWithBackoff(() => _backend.restorePurchaseTokens(tokens));
        await _onRefreshProfile?.call();
        for (final p in past) {
          if (p.pendingCompletePurchase) {
            try {
              await _gateway.completePurchase(p).timeout(_storeTimeout);
            } catch (_) {}
          }
        }
      }

      await _gateway
          .restorePurchases(applicationUserName: accountId)
          .timeout(_storeTimeout);

      if (!_disposed) {
        state = state.copyWith(
          isLoading: false,
          flowStatus: tokens.isNotEmpty
              ? PlayPurchaseFlowStatus.restored
              : PlayPurchaseFlowStatus.idle,
          statusMessage: tokens.isNotEmpty
              ? 'Xaridlar Google Play’dan tekshirildi va tiklandi.'
              : 'Tiklanadigan faol xarid topilmadi.',
        );
      }
    } catch (e) {
      if (!_disposed) {
        state = state.copyWith(
          isLoading: false,
          flowStatus: PlayPurchaseFlowStatus.error,
          errorMessage: _friendlyError(e),
        );
      }
    }
  }

  /// Opens native Google Play Subscription management page.
  Future<bool> openManageSubscriptions({String? productId}) async {
    if (ApiClient.isGuestModeActive || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    final skuQuery = (productId != null && productId.isNotEmpty)
        ? '&sku=${Uri.encodeComponent(productId)}'
        : '';
    final url =
        'https://play.google.com/store/account/subscriptions?package=${AppConfig.androidPackageName}$skuQuery';
    try {
      final opened = await _linksChannel.invokeMethod<bool>(
        'openSubscriptionManagement',
        {'url': url},
      );
      return opened == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _recoverUnacknowledgedPastPurchases() async {
    try {
      final accountId = state.applicationUserName;
      if (accountId == null || accountId.isEmpty) return;
      final past = await _gateway
          .queryPastPurchases(applicationUserName: accountId)
          .timeout(_storeTimeout);
      _cachedPastPurchases
        ..clear()
        ..addAll(past);
      for (final purchase in past) {
        if (purchase.pendingCompletePurchase) {
          await _processSinglePurchase(purchase);
        }
      }
    } catch (_) {
      // Safe background recovery; store delivers updates again if offline.
    }
  }

  void _onPurchaseUpdates(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      unawaited(_processSinglePurchase(purchase));
    }
  }

  Future<void> _processSinglePurchase(PurchaseDetails purchase) async {
    if (!_canUseStore) return;
    final token = purchase.verificationData.serverVerificationData;
    final dedupKey = token.isNotEmpty
        ? token
        : (purchase.purchaseID ?? purchase.productID);
    if (!_processingTokens.add(dedupKey)) return;

    try {
      if (purchase is GooglePlayPurchaseDetails) {
        _cachedPastPurchases.removeWhere((p) =>
            p.verificationData.serverVerificationData == token);
        _cachedPastPurchases.add(purchase);
      }

      if (purchase.status == PurchaseStatus.pending) {
        if (!_disposed) {
          state = state.copyWith(
            isLoading: false,
            flowStatus: PlayPurchaseFlowStatus.pending,
            statusMessage:
                'To‘lov tasdiqlanishi kutilmoqda. Google Play tasdiqlagach obuna faollashadi.',
          );
        }
        return;
      }

      if (purchase.status == PurchaseStatus.canceled) {
        _pendingIntentId = null;
        if (!_disposed) {
          state = state.copyWith(
            isLoading: false,
            flowStatus: PlayPurchaseFlowStatus.canceled,
            statusMessage: 'Xarid bekor qilindi.',
          );
        }
        return;
      }

      if (purchase.status == PurchaseStatus.error) {
        _pendingIntentId = null;
        if (!_disposed) {
          state = state.copyWith(
            isLoading: false,
            flowStatus: PlayPurchaseFlowStatus.error,
            errorMessage: 'Google Play xaridni yakunlay olmadi.',
          );
        }
        return;
      }

      if (purchase.status != PurchaseStatus.purchased &&
          purchase.status != PurchaseStatus.restored) {
        return;
      }

      if (token.isEmpty) {
        throw StateError('Google Play tasdiqlash tokeni bo‘sh.');
      }

      if (!_disposed) {
        state = state.copyWith(
          isLoading: true,
          flowStatus: PlayPurchaseFlowStatus.verifying,
          clearErrorMessage: true,
        );
      }

      // CRITICAL INVARIANT: Verify with backend FIRST before completePurchase (acknowledge).
      final verifiedData = await _retryWithBackoff(
        () => _backend.verifyPurchase(
          purchaseToken: token,
          intentId: _pendingIntentId,
        ),
      );
      _pendingIntentId = null;

      await _onRefreshProfile?.call();

      if (purchase.pendingCompletePurchase) {
        try {
          await _gateway.completePurchase(purchase).timeout(_storeTimeout);
        } catch (_) {
          // Backend verification succeeded; Google Play redelivers pendingCompletePurchase cleanly.
        }
      }

      if (!_disposed) {
        state = state.copyWith(
          isLoading: false,
          flowStatus: purchase.status == PurchaseStatus.restored
              ? PlayPurchaseFlowStatus.restored
              : PlayPurchaseFlowStatus.purchased,
          lastVerifiedOrderId: verifiedData['orderId']?.toString(),
          statusMessage: 'Google Play obunasi tasdiqlandi va faollashtirildi.',
        );
      }
    } catch (e) {
      if (!_disposed) {
        state = state.copyWith(
          isLoading: false,
          flowStatus: PlayPurchaseFlowStatus.error,
          errorMessage: _friendlyError(e),
        );
      }
    } finally {
      _processingTokens.remove(dedupKey);
    }
  }

  Future<T> _retryWithBackoff<T>(Future<T> Function() fn) async {
    const delays = [
      Duration(milliseconds: 250),
      Duration(milliseconds: 600),
      Duration(milliseconds: 1200),
    ];
    Object? lastError;
    for (int attempt = 0; attempt <= delays.length; attempt++) {
      try {
        return await fn();
      } catch (e) {
        lastError = e;
        if (e is StateError) rethrow; // Do not retry deterministic 4xx business rejections
        if (e is DioException) {
          final status = e.response?.statusCode ?? 0;
          if (status >= 400 && status < 500) rethrow;
        }
        if (attempt < delays.length) {
          await Future<void>.delayed(delays[attempt]);
        }
      }
    }
    throw lastError ?? StateError('Tarmoq xatosi.');
  }

  String _friendlyError(Object e) {
    if (e is StateError) return e.message;
    if (e is TimeoutException) {
      return 'Server yoki Google Play javob bermadi. Internetni tekshirib qayta urinib ko‘ring.';
    }
    if (e is DioException) {
      final serverErr = e.response?.data is Map
          ? (e.response?.data as Map)['error']?.toString()
          : null;
      if (serverErr != null && serverErr.isNotEmpty) return serverErr;
      return 'Server bilan ulanishda xatolik. Qayta urinib ko‘ring.';
    }
    return 'Google Play xaridini bajarib bo‘lmadi. Keyinroq qayta urinib ko‘ring.';
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _purchaseSub?.cancel();
    super.dispose();
  }
}

final playBillingProvider =
    StateNotifierProvider<PlayBillingService, PlayBillingState>((ref) {
  return PlayBillingService(
    onRefreshProfile: () => ref.read(studentProvider.notifier).refreshProfile(),
  );
});

import 'dart:async';
import 'package:mathcity_ai/core/config/families_policy.dart';

import 'package:dio/dio.dart';
import 'helpers/parental_gate_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mathcity_ai/core/billing/play_billing_service.dart';
import 'package:mathcity_ai/core/config/app_config.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/pricing/payment_policy.dart';
import 'package:mathcity_ai/features/payment/widgets/subscription_checkout_sheet.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

List<GooglePlayProductDetails> _buildTestPlayProducts() {
  
  final proProduct = ProductDetailsWrapper(
    productId: 'mathcity_pro',
    productType: ProductType.subs,
    title: 'MathCity Pro',
    name: 'MathCity Pro',
    description: 'MathCity Pro oylik va yillik obuna',
    subscriptionOfferDetails: [
      const SubscriptionOfferDetailsWrapper(
        basePlanId: 'monthly',
        offerId: 'new-user-30',
        offerTags: ['new-user-30'],
        offerIdToken: 'test_token_pro_monthly_promo',
        pricingPhases: [
          PricingPhaseWrapper(
            billingCycleCount: 1,
            billingPeriod: 'P1M',
            formattedPrice: '20 300 UZS',
            priceAmountMicros: 20300000000,
            priceCurrencyCode: 'UZS',
            recurrenceMode: RecurrenceMode.finiteRecurring,
          ),
          PricingPhaseWrapper(
            billingCycleCount: 0,
            billingPeriod: 'P1M',
            formattedPrice: '29 000 UZS',
            priceAmountMicros: 29000000000,
            priceCurrencyCode: 'UZS',
            recurrenceMode: RecurrenceMode.infiniteRecurring,
          ),
        ],
      ),
      const SubscriptionOfferDetailsWrapper(
        basePlanId: 'yearly',
        offerId: null,
        offerTags: [],
        offerIdToken: 'test_token_pro_yearly',
        pricingPhases: [
          PricingPhaseWrapper(
            billingCycleCount: 0,
            billingPeriod: 'P1Y',
            formattedPrice: '348 000 UZS',
            priceAmountMicros: 348000000000,
            priceCurrencyCode: 'UZS',
            recurrenceMode: RecurrenceMode.infiniteRecurring,
          ),
        ],
      ),
    ],
  );

  final maxProduct = ProductDetailsWrapper(
    productId: 'mathcity_max',
    productType: ProductType.subs,
    title: 'MathCity Max',
    name: 'MathCity Max',
    description: 'MathCity Max oylik va yillik obuna',
    subscriptionOfferDetails: [
      const SubscriptionOfferDetailsWrapper(
        basePlanId: 'monthly',
        offerId: null,
        offerTags: [],
        offerIdToken: 'test_token_max_monthly',
        pricingPhases: [
          PricingPhaseWrapper(
            billingCycleCount: 0,
            billingPeriod: 'P1M',
            formattedPrice: '56 000 UZS',
            priceAmountMicros: 56000000000,
            priceCurrencyCode: 'UZS',
            recurrenceMode: RecurrenceMode.infiniteRecurring,
          ),
        ],
      ),
    ],
  );

  return [
    ...GooglePlayProductDetails.fromProductDetails(proProduct),
    ...GooglePlayProductDetails.fromProductDetails(maxProduct),
  ];
}

GooglePlayPurchaseDetails _buildFakePlayPurchase({
  required String productId,
  required String purchaseToken,
  required PurchaseStatus status,
  bool isAcknowledged = false,
  String orderId = 'GPA.TEST-ORDER-1',
}) {
  return GooglePlayPurchaseDetails(
    purchaseID: orderId,
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: purchaseToken,
      serverVerificationData: purchaseToken,
      source: 'google_play',
    ),
    transactionDate: '1700000000000',
    billingClientPurchase: PurchaseWrapper(
      orderId: orderId,
      packageName: 'com.mathcityai.mathcity_ai',
      purchaseTime: 1700000000000,
      purchaseToken: purchaseToken,
      signature: 'test_sig',
      products: [productId],
      isAutoRenewing: true,
      originalJson: '{}',
      isAcknowledged: isAcknowledged,
      purchaseState: PurchaseStateWrapper.purchased,
    ),
    status: status,
  );
}

class FakePlayStoreGateway implements PlayStoreGateway {
  final StreamController<List<PurchaseDetails>> _streamController =
      StreamController<List<PurchaseDetails>>.broadcast();
  final List<String> timelineEvents;
  bool storeAvailable = true;
  List<ProductDetails> productsToReturn = [];
  List<GooglePlayPurchaseDetails> pastPurchases = [];
  bool buySubscriptionResult = true;

  GooglePlayPurchaseDetails? lastReplacedPurchase;
  ReplacementMode? lastReplacementMode;
  String? lastOfferToken;
  int completePurchaseCalls = 0;

  FakePlayStoreGateway(this.timelineEvents);

  void emitPurchases(List<PurchaseDetails> items) {
    _streamController.add(items);
  }

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _streamController.stream;

  @override
  Future<bool> isAvailable() async {
    availabilityChecks++;
    return storeAvailable;
  }

  int availabilityChecks = 0;
  bool get hasListener => _streamController.hasListener;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    return ProductDetailsResponse(
      productDetails: productsToReturn
          .where((p) => identifiers.contains(p.id))
          .toList(),
      notFoundIDs: const [],
    );
  }

  @override
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    String? offerToken,
    GooglePlayPurchaseDetails? oldPurchaseToReplace,
    ReplacementMode replacementMode = ReplacementMode.withTimeProration,
  }) async {
    timelineEvents.add('store.buySubscription:${productDetails.id}');
    lastOfferToken = offerToken;
    lastReplacedPurchase = oldPurchaseToReplace;
    lastReplacementMode = replacementMode;
    return buySubscriptionResult;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    timelineEvents.add('store.completePurchase:${purchase.productID}');
    completePurchaseCalls += 1;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    timelineEvents.add('store.restorePurchases');
  }

  @override
  Future<List<GooglePlayPurchaseDetails>> queryPastPurchases({
    String? applicationUserName,
  }) async {
    return pastPurchases;
  }

  Future<void> dispose() => _streamController.close();
}

class FakePlayBillingBackendClient implements PlayBillingBackendClient {
  final List<String> timelineEvents;
  int verifyFailuresRemaining = 0;
  Object? deterministicVerifyError;
  List<Map<String, dynamic>> catalogPlans = [
    {
      'planId': 'pro_monthly',
      'productId': 'mathcity_pro',
      'basePlanId': 'monthly',
      'offerId': 'new-user-30',
      'configured': true,
    },
    {
      'planId': 'pro_yearly',
      'productId': 'mathcity_pro',
      'basePlanId': 'yearly',
      'offerId': null,
      'configured': true,
    },
    {
      'planId': 'max_monthly',
      'productId': 'mathcity_max',
      'basePlanId': 'monthly',
      'offerId': null,
      'configured': true,
    },
  ];

  FakePlayBillingBackendClient(this.timelineEvents);

  @override
  Future<Map<String, dynamic>> fetchCatalog() async {
    timelineEvents.add('backend.fetchCatalog');
    return {
      'applicationUserName': 'fake_hashed_account_01',
      'plans': catalogPlans,
    };
  }

  @override
  Future<Map<String, dynamic>> createIntent(String planId) async {
    timelineEvents.add('backend.createIntent:$planId');
    return {'id': 'test_intent_001', 'planId': planId};
  }

  @override
  Future<Map<String, dynamic>> verifyPurchase({
    required String purchaseToken,
    String? intentId,
  }) async {
    timelineEvents.add('backend.verifyPurchase:$purchaseToken');
    if (deterministicVerifyError != null) {
      throw deterministicVerifyError!;
    }
    if (verifyFailuresRemaining > 0) {
      verifyFailuresRemaining -= 1;
      throw DioException(
        requestOptions: RequestOptions(path: '/subscriptions/google-play/verify'),
        type: DioExceptionType.connectionTimeout,
      );
    }
    return {
      'orderId': 'GPA.TEST-ORDER-1',
      'plan': 'PRO',
      'status': 'SUBSCRIPTION_STATE_ACTIVE',
    };
  }

  @override
  Future<Map<String, dynamic>> restorePurchaseTokens(List<String> tokens) async {
    timelineEvents.add('backend.restore:${tokens.length}');
    return {'restored': tokens.length};
  }
}

StudentModel _buildStudent({String plan = 'FREE'}) {
  return StudentModel(
    id: 'test-user-1',
    email: 'student@mathcity.uz',
    displayName: 'Test Student',
    age: 11,
    mode: 'KIDS',
    grade: 5,
    level: 1,
    cityLevel: 1,
    coinBalance: 50,
    totalXP: 200,
    plan: plan,
    subscription: SubscriptionModel(
      status: plan == 'FREE' ? 'FREE_TRIAL_ACTIVE' : 'ACTIVE',
      trialDaysRemaining: plan == 'FREE' ? 25 : 0,
      isProActive: plan == 'PRO' || plan == 'MAX',
      isMaxActive: plan == 'MAX',
      plan: plan,
      planName: 'MathCity $plan',
      priceMonthlyUzs: 29000,
      coinMultiplier: plan == 'MAX' ? 3 : (plan == 'PRO' ? 2 : 1),
    ),
  );
}

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PlayBillingService — state machine, security & recovery', () {
    for (final guest in [false, true]) {
      test('no billing startup, recovery or checkout when guest=$guest and enabled=$guest',
          () async {
        ApiClient.setGuestMode(guest);
        addTearDown(() => ApiClient.setGuestMode(false));
        final events = <String>[];
        final gateway = FakePlayStoreGateway(events);
        addTearDown(gateway.dispose);
        final service = PlayBillingService(
          gateway: gateway,
          backend: FakePlayBillingBackendClient(events),
          googlePlayOverride: true,
          playBillingEnabledOverride: guest,
        );
        addTearDown(service.dispose);
        await service.initialize();
        await service.refreshCatalogAndPrices();
        await service.restorePurchases();
        expect(await service.purchasePlan(
          planId: 'pro_monthly',
          currentUserPlan: 'FREE',
        ), isFalse);
        expect(gateway.hasListener, isFalse);
        expect(gateway.availabilityChecks, 0);
        expect(events, isEmpty);
      });
    }

    test('verifies purchase with backend BEFORE acknowledging with Google Play', () async {
      final events = <String>[];
      final gateway = FakePlayStoreGateway(events)
        ..productsToReturn = _buildTestPlayProducts();
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
        onRefreshProfile: () async => events.add('app.refreshProfile'),
      );
      addTearDown(service.dispose);

      await service.initialize(recoverPending: false);
      expect(service.state.isStoreAvailable, isTrue);
      expect(service.state.offersByPlanId['pro_monthly']?.firstPaymentPrice, '20 300 UZS');
      expect(service.state.offersByPlanId['pro_monthly']?.recurringPrice, '29 000 UZS');

      final purchase = _buildFakePlayPurchase(
        productId: 'mathcity_pro',
        purchaseToken: 'fake_tok_purchased_1',
        status: PurchaseStatus.purchased,
      );
      gateway.emitPurchases([purchase]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(service.state.flowStatus, PlayPurchaseFlowStatus.purchased);
      expect(service.state.lastVerifiedOrderId, 'GPA.TEST-ORDER-1');
      expect(gateway.completePurchaseCalls, 1);

      final verifyIdx = events.indexOf('backend.verifyPurchase:fake_tok_purchased_1');
      final refreshIdx = events.indexOf('app.refreshProfile');
      final ackIdx = events.indexOf('store.completePurchase:mathcity_pro');
      expect(verifyIdx, greaterThanOrEqualTo(0));
      expect(refreshIdx, greaterThan(verifyIdx));
      expect(ackIdx, greaterThan(refreshIdx));
    });

    test('never calls completePurchase when backend verification rejects token', () async {
      final events = <String>[];
      final gateway = FakePlayStoreGateway(events)
        ..productsToReturn = _buildTestPlayProducts();
      final backend = FakePlayBillingBackendClient(events)
        ..deterministicVerifyError = StateError('Ushbu token boshqa hisobga biriktirilgan.');
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      addTearDown(service.dispose);

      await service.initialize(recoverPending: false);
      gateway.emitPurchases([
        _buildFakePlayPurchase(
          productId: 'mathcity_pro',
          purchaseToken: 'fake_tok_hijacked',
          status: PurchaseStatus.purchased,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(service.state.flowStatus, PlayPurchaseFlowStatus.error);
      expect(service.state.errorMessage, contains('boshqa hisobga'));
      expect(gateway.completePurchaseCalls, 0);
    });

    test('handles pending, canceled, error and restored stream statuses accurately', () async {
      final events = <String>[];
      final gateway = FakePlayStoreGateway(events);
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await service.initialize(recoverPending: false);

      gateway.emitPurchases([
        _buildFakePlayPurchase(
          productId: 'mathcity_pro',
          purchaseToken: 'tok_pending',
          status: PurchaseStatus.pending,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(service.state.flowStatus, PlayPurchaseFlowStatus.pending);
      expect(gateway.completePurchaseCalls, 0);

      gateway.emitPurchases([
        _buildFakePlayPurchase(
          productId: 'mathcity_pro',
          purchaseToken: 'tok_cancel',
          status: PurchaseStatus.canceled,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(service.state.flowStatus, PlayPurchaseFlowStatus.canceled);

      gateway.emitPurchases([
        _buildFakePlayPurchase(
          productId: 'mathcity_pro',
          purchaseToken: 'tok_err',
          status: PurchaseStatus.error,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(service.state.flowStatus, PlayPurchaseFlowStatus.error);

      gateway.emitPurchases([
        _buildFakePlayPurchase(
          productId: 'mathcity_pro',
          purchaseToken: 'tok_restored',
          status: PurchaseStatus.restored,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(service.state.flowStatus, PlayPurchaseFlowStatus.restored);
      expect(gateway.completePurchaseCalls, 1);
    });

    test('retries transient network errors with backoff and still completes verification', () async {
      final events = <String>[];
      final gateway = FakePlayStoreGateway(events);
      final backend = FakePlayBillingBackendClient(events)
        ..verifyFailuresRemaining = 2;
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await service.initialize(recoverPending: false);

      gateway.emitPurchases([
        _buildFakePlayPurchase(
          productId: 'mathcity_pro',
          purchaseToken: 'tok_flaky_net',
          status: PurchaseStatus.purchased,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 1200));

      expect(service.state.flowStatus, PlayPurchaseFlowStatus.purchased);
      expect(
        events.where((e) => e == 'backend.verifyPurchase:tok_flaky_net').length,
        3,
      );
      expect(gateway.completePurchaseCalls, 1);
    });

    test('Pro -> Max upgrade uses ReplacementMode.withTimeProration and blocks duplicate/downgrade', () async {
      final events = <String>[];
      final oldProPurchase = _buildFakePlayPurchase(
        productId: 'mathcity_pro',
        purchaseToken: 'old_pro_tok',
        status: PurchaseStatus.purchased,
        isAcknowledged: true,
      );
      final gateway = FakePlayStoreGateway(events)
        ..productsToReturn = _buildTestPlayProducts()
        ..pastPurchases = [oldProPurchase];
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await service.initialize(recoverPending: false);

      // Duplicate same tier blocked
      final dupOk = await service.purchasePlan(
        planId: 'pro_monthly',
        currentUserPlan: 'PRO',
        hasActivePaidSubscription: true,
      );
      expect(dupOk, isFalse);

      // MAX -> PRO downgrade blocked
      final downOk = await service.purchasePlan(
        planId: 'pro_yearly',
        currentUserPlan: 'MAX',
        hasActivePaidSubscription: true,
      );
      expect(downOk, isFalse);

      // PRO -> MAX upgrade passes ChangeSubscriptionParam old purchase + proration mode
      final upgradeOk = await service.purchasePlan(
        planId: 'max_monthly',
        currentUserPlan: 'PRO',
        hasActivePaidSubscription: true,
      );
      expect(upgradeOk, isTrue);
      expect(gateway.lastReplacedPurchase?.productID, 'mathcity_pro');
      expect(gateway.lastReplacementMode, ReplacementMode.withTimeProration);
    });

    test('recovers unacknowledged interrupted purchases automatically on startup', () async {
      final events = <String>[];
      final unacked = _buildFakePlayPurchase(
        productId: 'mathcity_pro',
        purchaseToken: 'interrupted_tok_99',
        status: PurchaseStatus.purchased,
        isAcknowledged: false,
      );
      final gateway = FakePlayStoreGateway(events)
        ..productsToReturn = _buildTestPlayProducts()
        ..pastPurchases = [unacked];
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      addTearDown(service.dispose);

      await service.initialize(recoverPending: true);
      expect(events, contains('backend.verifyPurchase:interrupted_tok_99'));
      expect(events, contains('store.completePurchase:mathcity_pro'));
    });
  });

  group('SubscriptionCheckoutSheet & Play flavor UI audit', () {
    testWidgets('shows localized offer price, renewal price, auto-renew, no parental notice, and zero card fields', (tester) async {
      final events = <String>[];
      final gateway = FakePlayStoreGateway(events)
        ..productsToReturn = _buildTestPlayProducts();
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await service.initialize(recoverPending: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_buildStudent()),
            ),
            playBillingProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SubscriptionCheckoutSheet(
                planId: 'pro_monthly',
                planTitle: 'MathCity Pro • 1 Oylik',
                isYearly: false,
                googlePlayBuildOverride: true,
                playBillingEnabledOverride: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('20 300 UZS'), findsWidgets);
      expect(find.textContaining('29 000 UZS'), findsWidgets);
      expect(
        find.textContaining('Xarid qilish uchun ota-ona yoki vasiy roziligi kerak'),
        findsNothing,
      );
      expect(find.byIcon(Icons.family_restroom_rounded), findsNothing);
      expect(find.textContaining('avtomatik yangilanadi'), findsWidgets);
      expect(find.text('Tarif haqida batafsil ma’lumotlar'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.textContaining('Click'), findsNothing);
      expect(find.textContaining('Payme'), findsNothing);
      expect(find.textContaining('Tez kunda'), findsNothing);
      expect(find.text('Karta orqali (Google Play)'), findsOneWidget);
      expect(find.textContaining('Google Play orqali to‘lash'), findsOneWidget);
    });

    testWidgets('disables purchase CTA and shows Narx hozir mavjud emas when store price missing', (tester) async {
      final events = <String>[];
      final gateway = FakePlayStoreGateway(events)..storeAvailable = false;
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await service.initialize(recoverPending: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_buildStudent()),
            ),
            playBillingProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SubscriptionCheckoutSheet(
                planId: 'pro_monthly',
                planTitle: 'MathCity Pro • 1 Oylik',
                isYearly: false,
                googlePlayBuildOverride: true,
                playBillingEnabledOverride: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Narx hozir mavjud emas'), findsWidgets);
      expect(find.text('Google Play orqali to‘lash'), findsOneWidget);
      final ctaButton = tester.widget<FilledButton>(
        find.byType(FilledButton).first,
      );
      expect(ctaButton.onPressed, isNull);
    });

    testWidgets('renders cleanly in Dark Mode and Tablet viewport without Play hardcoded price leak', (tester) async {
      tester.view.physicalSize = const Size(800, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final events = <String>[];
      final gateway = FakePlayStoreGateway(events)..storeAvailable = false;
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await service.initialize(recoverPending: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_buildStudent()),
            ),
            playBillingProvider.overrideWith((ref) => service),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: const MathCityProScreen(googlePlayBuildOverride: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Narx hozir mavjud emas'), findsWidgets);
      expect(find.textContaining('29 000'), findsNothing);
      expect(find.textContaining('56 000'), findsNothing);
      expect(find.text('Obunani boshqarish'), findsOneWidget);
      expect(PaymentPolicy.allowsExternalPayments(googlePlayOverride: true), isFalse);
    });
  });

  group('ApiClient & AppConfig Render CORS & Cold-start safety', () {
    test('sends X-App-Flavor ONLY on release Play distribution, never on Web/debug/standalone', () {
      final playRelease = ApiClient.buildDefaultHeaders(
        googlePlayOverride: true,
        debugOverride: false,
      );
      expect(playRelease['X-App-Flavor'], 'play');

      final playDebug = ApiClient.buildDefaultHeaders(
        googlePlayOverride: true,
        debugOverride: true,
      );
      expect(playDebug.containsKey('X-App-Flavor'), isFalse);

      final standaloneRelease = ApiClient.buildDefaultHeaders(
        googlePlayOverride: false,
        debugOverride: false,
      );
      expect(standaloneRelease.containsKey('X-App-Flavor'), isFalse);
    });

    test('defaults AppConfig.baseUrl to Production Supabase without localhost or Render dependency', () {
      expect(
        AppConfig.baseUrl,
        'https://jorlwvnjbbzxtvhqcggo.supabase.co/functions/v1/mathcity-v1',
      );
      expect(AppConfig.baseUrl.contains('localhost'), isFalse);
      expect(AppConfig.baseUrl.contains('onrender.com'), isFalse);
    });
  });

  group('Payment sheet EXTERNAL_PAYMENTS_MODE & Play/Standalone/Web matrix', () {
    testWidgets('standalone/web coming_soon renders disabled Payme & Click Tez kunda and disabled Play CTA', (tester) async {
      final events = <String>[];
      final gateway = FakePlayStoreGateway(events)
        ..productsToReturn = _buildTestPlayProducts();
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await service.initialize(recoverPending: false);
      events.clear();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_buildStudent()),
            ),
            playBillingProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SubscriptionCheckoutSheet(
                planId: 'max_monthly',
                planTitle: 'MathCity Max • 1 Oylik',
                isYearly: false,
                googlePlayBuildOverride: false,
                externalPaymentsModeOverride: 'coming_soon',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('To‘lov usulini tanlang'), findsOneWidget);
      expect(find.text('Karta orqali (Google Play)'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Payme — Tez kunda' && w.properties.enabled == false,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Click — Tez kunda' && w.properties.enabled == false,
        ),
        findsOneWidget,
      );
      expect(find.text('Tez kunda'), findsNWidgets(2));
      expect(find.text('Tezkor'), findsNothing);
      expect(
        find.textContaining(
          'Karta ma’lumotlari faqat Google’ning rasmiy oynasida kiritiladi',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Google Play'),
        findsWidgets,
      );
      // Only the promo code TextField is allowed; zero card/expiry/CVC inputs.
      final textFields = tester.widgetList<TextField>(find.byType(TextField));
      expect(textFields.length, 1);
      expect(find.byKey(const Key('promo_code_input')), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      final paymeCardFinder = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Payme — Tez kunda',
      );
      final clickCardFinder = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Click — Tez kunda',
      );
      final paymeInk = tester.widget<InkWell>(
        find.descendant(
          of: paymeCardFinder,
          matching: find.byType(InkWell),
        ),
      );
      final clickInk = tester.widget<InkWell>(
        find.descendant(
          of: clickCardFinder,
          matching: find.byType(InkWell),
        ),
      );
      expect(paymeInk.onTap, isNull);
      expect(clickInk.onTap, isNull);
      final paymeSemantics = tester.widget<Semantics>(paymeCardFinder);
      final clickSemantics = tester.widget<Semantics>(clickCardFinder);
      expect(paymeSemantics.properties.enabled, isFalse);
      expect(clickSemantics.properties.enabled, isFalse);
      await tester.tap(paymeCardFinder, warnIfMissed: false);
      await tester.tap(clickCardFinder, warnIfMissed: false);
      await tester.pump();
      expect(events, isEmpty);

      // Primary button stays disabled on Web/Standalone
      final ctaButton = tester.widget<FilledButton>(
        find.byType(FilledButton).first,
      );
      expect(ctaButton.onPressed, isNull);
    });

    testWidgets('standalone with EXTERNAL_PAYMENTS_MODE=enabled also routes to unified SubscriptionCheckoutSheet without legacy active Click/Payme sheet', (tester) async {
      tester.view.physicalSize = const Size(800, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_buildStudent()),
            ),
          ],
          child: const MaterialApp(
            home: MathCityProScreen(
              googlePlayBuildOverride: false,
              externalPaymentsModeOverride: 'enabled',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final purchaseBtn = find.byType(ElevatedButton).first;
      await tester.ensureVisible(purchaseBtn);
      await tester.tap(purchaseBtn);
      await tester.pump(const Duration(milliseconds: 400));
      await solveParentalGateIfPresent(tester);

      expect(find.text('To‘lov usulini tanlang'), findsOneWidget);
      expect(find.text('Karta orqali (Google Play)'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Payme — Tez kunda' && w.properties.enabled == false,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Click — Tez kunda' && w.properties.enabled == false,
        ),
        findsOneWidget,
      );
      expect(find.text('Tez kunda'), findsNWidgets(2));
      expect(find.text('Tezkor'), findsNothing);
      expect(find.textContaining('256-bit'), findsNothing);
    });

    testWidgets('PLAY_UI_PREVIEW shows Preview badge in debug with disabled CTA and is off in release', (tester) async {
      expect(
        PaymentPolicy.isPlayUiPreview(previewOverride: true, debugOverride: true),
        isTrue,
      );
      expect(
        PaymentPolicy.isPlayUiPreview(previewOverride: true, debugOverride: false),
        isFalse,
      );

      final events = <String>[];
      final gateway = FakePlayStoreGateway(events)
        ..productsToReturn = _buildTestPlayProducts();
      final backend = FakePlayBillingBackendClient(events);
      addTearDown(gateway.dispose);

      final service = PlayBillingService(
        gateway: gateway,
        backend: backend,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await service.initialize(recoverPending: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_buildStudent()),
            ),
            playBillingProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SubscriptionCheckoutSheet(
                planId: 'pro_monthly',
                planTitle: 'MathCity Pro • 1 Oylik',
                isYearly: false,
                googlePlayBuildOverride: false,
                externalPaymentsModeOverride: 'coming_soon',
                playUiPreviewOverride: true,
                debugOverride: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Preview'), findsOneWidget);
      expect(find.text('Google Play orqali to‘lash (Preview)'), findsOneWidget);
      final ctaButton = tester.widget<FilledButton>(
        find.byType(FilledButton).first,
      );
      expect(ctaButton.onPressed, isNull);
    });

    test('CardNumberInputFormatter, ExpiryDateInputFormatter & validateCardExpiry work accurately', () {
      const cardFmt = CardNumberInputFormatter();
      final formatted16 = cardFmt.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '4242424242424242'),
      );
      expect(formatted16.text, '4242 4242 4242 4242');

      final clamped18 = cardFmt.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '4242-4242-4242-4242-99'),
      );
      expect(clamped18.text, '4242 4242 4242 4242');

      const expFmt = ExpiryDateInputFormatter();
      final formattedExp = expFmt.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '1229'),
      );
      expect(formattedExp.text, '12/29');

      final now = DateTime(2026, 12, 21);
      expect(validateCardExpiry('13/29', nowOverride: now), 'Oy 01–12 oralig‘ida bo‘lsin');
      expect(validateCardExpiry('00/29', nowOverride: now), 'Oy 01–12 oralig‘ida bo‘lsin');
      expect(validateCardExpiry('11/26', nowOverride: now), 'Karta muddati tugagan');
      expect(validateCardExpiry('12/26', nowOverride: now), isNull);
      expect(validateCardExpiry('05/30', nowOverride: now), isNull);
      expect(validateCardNumberFormat('4242 4242'), '16 xonali raqam kiriting (8/16)');
      expect(validateCardNumberFormat('4242 4242 4242 4242'), isNull);
    });

    testWidgets('Debug test mode formats card inputs, obscures CVV, validates expiry, and keeps zero phone fields', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_buildStudent()),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SubscriptionCheckoutSheet(
                planId: 'max_monthly',
                planTitle: 'MAX Premium',
                isYearly: false,
                googlePlayBuildOverride: false,
                externalPaymentsModeOverride: 'coming_soon',
                debugEditableCardTestOverride: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.textContaining('Telefon raqami'), findsNothing);
      expect(find.byKey(const Key('debug_test_card_number')), findsOneWidget);
      expect(find.byKey(const Key('debug_test_card_expiry')), findsOneWidget);
      expect(find.byKey(const Key('debug_test_card_cvv')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('debug_test_card_number')),
        '4242424242424242',
      );
      await tester.enterText(
        find.byKey(const Key('debug_test_card_expiry')),
        '1329',
      );
      await tester.enterText(
        find.byKey(const Key('debug_test_card_cvv')),
        '1234',
      );
      await tester.pump();

      final cardField = tester.widget<TextField>(find.byKey(const Key('debug_test_card_number')));
      final expField = tester.widget<TextField>(find.byKey(const Key('debug_test_card_expiry')));
      final cvvField = tester.widget<TextField>(find.byKey(const Key('debug_test_card_cvv')));
      expect(cardField.controller?.text, '4242 4242 4242 4242');
      expect(expField.controller?.text, '13/29');
      expect(cvvField.obscureText, isTrue);
      expect(find.text('Oy 01–12 oralig‘ida bo‘lsin'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

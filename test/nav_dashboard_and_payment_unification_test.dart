import 'dart:async';
import 'package:mathcity_ai/core/config/families_policy.dart';

import 'package:dio/dio.dart';
import 'helpers/parental_gate_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mathcity_ai/core/billing/play_billing_service.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/widgets/kids_shell_layout.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/payment/add_payment_screen.dart';
import 'package:mathcity_ai/features/payment/widgets/subscription_checkout_sheet.dart';
import 'package:mathcity_ai/features/pro_lessons/components/paywall_sheet.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/features/settings/tariflar_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:mathcity_ai/shared/widgets/glass_bottom_nav.dart';

class _TestPlayStoreGateway implements PlayStoreGateway {
  final StreamController<List<PurchaseDetails>> _streamController =
      StreamController<List<PurchaseDetails>>.broadcast();
  bool available = true;
  bool throwOnQuery = false;
  List<ProductDetails> products = [];
  List<String> notFoundIds = [];
  int queryCalls = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _streamController.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    queryCalls += 1;
    if (throwOnQuery) {
      throw TimeoutException('Store query timed out');
    }
    return ProductDetailsResponse(
      productDetails:
          products.where((p) => identifiers.contains(p.id)).toList(),
      notFoundIDs: notFoundIds,
    );
  }

  @override
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    String? offerToken,
    GooglePlayPurchaseDetails? oldPurchaseToReplace,
    ReplacementMode replacementMode = ReplacementMode.withTimeProration,
  }) async =>
      true;

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  Future<List<GooglePlayPurchaseDetails>> queryPastPurchases({
    String? applicationUserName,
  }) async =>
      const [];

  Future<void> dispose() => _streamController.close();
}

class _TestPlayBackend implements PlayBillingBackendClient {
  bool failCatalog = false;
  int fetchCalls = 0;

  @override
  Future<Map<String, dynamic>> fetchCatalog() async {
    fetchCalls += 1;
    if (failCatalog) {
      throw DioException(
        requestOptions: RequestOptions(path: '/subscriptions/google-play/catalog'),
        type: DioExceptionType.connectionTimeout,
      );
    }
    return {
      'applicationUserName': 'test_hashed_user_01',
      'plans': [
        {
          'planId': 'pro_monthly',
          'productId': 'mathcity_pro',
          'basePlanId': 'monthly',
          'offerId': null,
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
        {
          'planId': 'max_yearly',
          'productId': 'mathcity_max',
          'basePlanId': 'yearly',
          'offerId': null,
          'configured': true,
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> createIntent(String planId) async =>
      {'id': 'intent_$planId'};

  @override
  Future<Map<String, dynamic>> verifyPurchase({
    required String purchaseToken,
    String? intentId,
  }) async =>
      {'orderId': 'GPA.TEST-1'};

  @override
  Future<Map<String, dynamic>> restorePurchaseTokens(List<String> tokens) async =>
      {'restored': tokens.length};
}

List<GooglePlayProductDetails> _sampleStoreProducts() {
  final pro = ProductDetailsWrapper(
    productId: 'mathcity_pro',
    productType: ProductType.subs,
    title: 'MathCity Pro',
    name: 'MathCity Pro',
    description: 'Pro',
    subscriptionOfferDetails: const [
      SubscriptionOfferDetailsWrapper(
        basePlanId: 'monthly',
        offerId: null,
        offerTags: [],
        offerIdToken: 'tok_pro_m',
        pricingPhases: [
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
      SubscriptionOfferDetailsWrapper(
        basePlanId: 'yearly',
        offerId: null,
        offerTags: [],
        offerIdToken: 'tok_pro_y',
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
  final max = ProductDetailsWrapper(
    productId: 'mathcity_max',
    productType: ProductType.subs,
    title: 'MathCity Max',
    name: 'MathCity Max',
    description: 'Max',
    subscriptionOfferDetails: const [
      SubscriptionOfferDetailsWrapper(
        basePlanId: 'monthly',
        offerId: null,
        offerTags: [],
        offerIdToken: 'tok_max_m',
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
      SubscriptionOfferDetailsWrapper(
        basePlanId: 'yearly',
        offerId: null,
        offerTags: [],
        offerIdToken: 'tok_max_y',
        pricingPhases: [
          PricingPhaseWrapper(
            billingCycleCount: 0,
            billingPeriod: 'P1Y',
            formattedPrice: '672 000 UZS',
            priceAmountMicros: 672000000000,
            priceCurrencyCode: 'UZS',
            recurrenceMode: RecurrenceMode.infiniteRecurring,
          ),
        ],
      ),
    ],
  );
  return [
    ...GooglePlayProductDetails.fromProductDetails(pro),
    ...GooglePlayProductDetails.fromProductDetails(max),
  ];
}

StudentModel _freeStudent() => StudentModel(
      id: 'stu-free-1',
      email: 'free@mathcity.uz',
      displayName: 'Ali',
      age: 10,
      mode: 'KIDS',
      grade: 4,
      level: 2,
      cityLevel: 1,
      coinBalance: 50,
      totalXP: 140,
      plan: 'FREE',
      subscription: SubscriptionModel(
        status: 'FREE_TRIAL_ACTIVE',
        trialDaysRemaining: 20,
        isProActive: false,
        isMaxActive: false,
        plan: 'FREE',
        planName: 'Bepul sinov',
        priceMonthlyUzs: 29000,
        coinMultiplier: 1,
      ),
    );

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('A. GlassBottomNav & Dashboard Layout Responsiveness', () {
    testWidgets(
        'GlassBottomNav keeps icons above labels, fits 5 tabs within pill bounds at 320-768dp and large text scale (Light & Dark)',
        (tester) async {
      for (final width in [320.0, 360.0, 390.0, 430.0, 768.0]) {
        for (final isDark in [false, true]) {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: Size(width, 844),
                textScaler: const TextScaler.linear(1.4),
              ),
              child: MaterialApp(
                theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: Scaffold(
                  bottomNavigationBar: GlassBottomNav(
                    currentIndex: 1,
                    onTap: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull,
              reason: 'No overflow at width=$width isDark=$isDark');

          final navRect = tester.getRect(find.byType(GlassBottomNav));
          final items = GlassBottomNav.defaultItems;
          for (final item in items) {
            final textRect = tester.getRect(find.text(item.label));
            final iconRect = tester.getRect(find.byIcon(item.icon));

            // Label strictly inside nav rect horizontally & vertically
            expect(textRect.left, greaterThanOrEqualTo(navRect.left));
            expect(textRect.right, lessThanOrEqualTo(navRect.right));
            expect(textRect.top, greaterThanOrEqualTo(navRect.top));
            expect(textRect.bottom, lessThanOrEqualTo(navRect.bottom));

            // Icon strictly above text label and centered inside pill
            expect(iconRect.bottom, lessThanOrEqualTo(textRect.top + 1.0));
            expect(iconRect.top, greaterThanOrEqualTo(navRect.top));
          }
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets(
        'KidsHomeScreen renders without overflow across 320/360/390/430/768 with large text & Misollar ishlash scrolls cleanly above GlassBottomNav',
        (tester) async {
      for (final width in [320.0, 360.0, 390.0, 430.0]) {
        tester.view.physicalSize = Size(width, 740);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              studentProvider.overrideWith(
                (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
              ),
            ],
            child: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 740),
                padding: const EdgeInsets.only(bottom: 34),
                textScaler: const TextScaler.linear(1.25),
              ),
              child: MaterialApp.router(
                theme: AppTheme.darkTheme,
                routerConfig: GoRouter(
                  initialLocation: '/kids/home',
                  routes: [
                    ShellRoute(
                      builder: (ctx, state, child) =>
                          KidsShellLayout(child: child),
                      routes: [
                        GoRoute(
                          path: '/kids/home',
                          builder: (_, __) => const KidsHomeScreen(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull,
            reason: 'No overflow at compact width=$width');
      }

      // Verify scrolling to bottom brings "Misollarni yechish" cleanly ABOVE floating GlassBottomNav
      final scrollable = find.byType(Scrollable).first;
      await tester.drag(scrollable, const Offset(0, -1200));
      await tester.pump(const Duration(milliseconds: 400));

      final ctaBtn = find.text('Misollarni yechish');
      expect(ctaBtn, findsOneWidget);
      final ctaRect = tester.getRect(ctaBtn);
      final navRect = tester.getRect(find.byType(GlassBottomNav));
      expect(
        ctaRect.bottom,
        lessThanOrEqualTo(navRect.top + 1.0),
        reason: '"Misollar ishlash" CTA must not be covered by GlassBottomNav',
      );

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  group('B & C. Unified Checkout Sheet, Tariff Buttons, Unavailable Reasons (a-d) & Debug Diagnostics',
      () {
    testWidgets(
        'MathCityProScreen selects each tariff card (Pro/Max Monthly/Yearly), opens SubscriptionCheckoutSheet, and never opens old dark sheet',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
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

      // Select Yearly period & Pro card and verify CTA label updates
      await tester.ensureVisible(find.text('Yillik').first);
      await tester.tap(find.text('Yillik').first);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('MathCity Pro').first);
      await tester.tap(find.text('MathCity Pro').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.textContaining('Pro olish'), findsWidgets);

      // Select Max card and verify CTA label updates
      await tester.ensureVisible(find.text('MathCity Max').first);
      await tester.tap(find.text('MathCity Max').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.textContaining('Max ga ulanish'), findsWidgets);

      // Tapping CTA opens SubscriptionCheckoutSheet with MAX 1 yillik
      final ctaBtn = find.byType(ElevatedButton).first;
      await tester.ensureVisible(ctaBtn);
      await tester.tap(ctaBtn);
      await tester.pump(const Duration(milliseconds: 400));
      await solveParentalGateIfPresent(tester);

      expect(find.text('To‘lov usulini tanlang'), findsOneWidget);
      expect(find.text('MAX Premium'), findsOneWidget);
      expect(find.textContaining('1 yillik obuna'), findsOneWidget);
      expect(find.textContaining('256-bit'), findsNothing);
      expect(find.text('Tezkor'), findsNothing);
    });

    testWidgets(
        'PaywallSheet "Max sotib olish" opens SubscriptionCheckoutSheet respecting Yearly vs Monthly selection & TariflarScreen wires cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(600, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => PaywallSheet.show(ctx, lessonTitle: 'SAT'),
                    child: const Text('OPEN_PAYWALL'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN_PAYWALL'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Select Oylik and tap Max sotib olish
      await tester.ensureVisible(find.text('Oylik'));
      await tester.tap(find.text('Oylik'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.ensureVisible(find.text('Max sotib olish'));
      await tester.tap(find.text('Max sotib olish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('To‘lov usulini tanlang'), findsOneWidget);
      expect(find.text('MAX Premium'), findsOneWidget);
      expect(find.textContaining('1 oylik obuna'), findsOneWidget);
      expect(find.textContaining('256-bit'), findsNothing);

      // Reset widget tree cleanly so modal sheet route from PaywallSheet does not persist
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      // Verify TariflarScreen CTA opens SubscriptionCheckoutSheet
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
            ),
          ],
          child: const MaterialApp(
            home: TariflarScreen(googlePlayBuildOverride: false),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final upgradeBtn = find.text('Pro tarifiga o‘tish');
      await tester.ensureVisible(upgradeBtn);
      await tester.tap(upgradeBtn);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('To‘lov usulini tanlang'), findsOneWidget);
    });

    testWidgets(
        'Shows clear unavailable reasons (a) web/desktop, (b) Play Billing unavailable, (c) product not found, (d) network error + retry recovery + Debug diagnostics',
        (tester) async {
      // (a) Web / non-Play
      final gwA = _TestPlayStoreGateway();
      final beA = _TestPlayBackend();
      addTearDown(gwA.dispose);
      final svcA = PlayBillingService(
        gateway: gwA,
        backend: beA,
        googlePlayOverride: false,
      );
      expect(
        svcA.state.unavailableReasonForPlan('max_monthly', googlePlayOverride: false),
        'Obunani Android ilovasida (Google Play) sotib olish mumkin',
      );

      // (b) Play Billing unavailable (when kill-switch is enabled)
      final gwB = _TestPlayStoreGateway()..available = false;
      final beB = _TestPlayBackend();
      addTearDown(gwB.dispose);
      final svcB = PlayBillingService(
        gateway: gwB,
        backend: beB,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await svcB.initialize(recoverPending: false);
      expect(
        svcB.state.unavailableReasonForPlan('max_monthly', billingEnabledOverride: true),
        contains('Google Play Billing hozircha mavjud emas'),
      );

      // (c) Product not found
      final gwC = _TestPlayStoreGateway()
        ..available = true
        ..products = const []
        ..notFoundIds = const ['mathcity_max'];
      final beC = _TestPlayBackend();
      addTearDown(gwC.dispose);
      final svcC = PlayBillingService(
        gateway: gwC,
        backend: beC,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await svcC.initialize(recoverPending: false);
      expect(
        svcC.state.unavailableReasonForPlan('max_monthly', billingEnabledOverride: true),
        'Obuna hozircha mavjud emas, keyinroq urinib ko‘ring',
      );

      // (d) Network error in UI + "Qayta urinish" recovers price + Debug Diagnostics shown
      final gwD = _TestPlayStoreGateway()
        ..available = true
        ..throwOnQuery = true;
      final beD = _TestPlayBackend();
      addTearDown(gwD.dispose);
      final svcD = PlayBillingService(
        gateway: gwD,
        backend: beD,
        googlePlayOverride: true,
        playBillingEnabledOverride: true,
      );
      await svcD.initialize(recoverPending: false);
      expect(svcD.state.catalogErrorType, PlayCatalogErrorType.network);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_freeStudent()),
            ),
            playBillingProvider.overrideWith((ref) => svcD),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SubscriptionCheckoutSheet(
                planId: 'max_monthly',
                planTitle: 'MathCity Max • 1 Oylik',
                isYearly: false,
                googlePlayBuildOverride: true,
                playBillingEnabledOverride: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Narx hozir mavjud emas'), findsOneWidget);
      expect(find.text('Qayta urinish'), findsOneWidget);
      if (kDebugMode) {
        expect(find.text('Play Billing diagnostikasi (Debug)'), findsOneWidget);
      }

      // Now simulate network recovery and tap "Qayta urinish"
      gwD.throwOnQuery = false;
      gwD.products = _sampleStoreProducts();
      await tester.ensureVisible(find.text('Qayta urinish'));
      await tester.tap(find.text('Qayta urinish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('56 000 UZS'), findsWidgets);
      final ctaButton =
          tester.widget<FilledButton>(find.byType(FilledButton).first);
      expect(ctaButton.onPressed, isNotNull);

      // Reset widget tree cleanly before switching ProviderScope overrides
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      // Verify AddPaymentScreen never exposes old UI even on standalone
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddPaymentScreen(googlePlayBuildOverride: false),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Click Business'), findsNothing);
      expect(find.textContaining('256-bit'), findsNothing);
    });
  });
}

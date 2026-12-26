import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/parental_gate_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/core/pricing/payment_policy.dart';
import 'package:mathcity_ai/features/payment/add_payment_screen.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/features/settings/tariflar_screen.dart';

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Play flavor hides Click and Payme payment UI', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: MathCityProScreen(
            googlePlayBuildOverride: true,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Payme'), findsNothing);
    expect(find.textContaining('Click'), findsNothing);
    expect(find.textContaining("to‘lov usulini tanlang"), findsNothing);
    expect(find.textContaining('Google Play orqali xavfsiz to‘lov'), findsWidgets);
  });

  testWidgets('Standalone flavor with EXTERNAL_PAYMENTS_MODE=enabled retires legacy sheet and uses unified checkout sheet', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: MathCityProScreen(
            googlePlayBuildOverride: false,
            externalPaymentsModeOverride: 'enabled',
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Payme va Click orqali xavfsiz to‘lov'), findsNothing);
    expect(find.textContaining('Google Play orqali rasmiy to‘lov'), findsWidgets);

    final ctaBtn = find.byType(ElevatedButton).first;
    await tester.ensureVisible(ctaBtn);
    await tester.tap(ctaBtn);
    await tester.pump(const Duration(milliseconds: 400));
    await solveParentalGateIfPresent(tester);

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
    expect(find.textContaining('256-bit'), findsNothing);
  });

  testWidgets('Standalone flavor in default coming_soon mode opens Google Play and coming soon sheet', (tester) async {
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: MathCityProScreen(
            googlePlayBuildOverride: false,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final ctaBtn = find.byType(ElevatedButton).first;
    await tester.ensureVisible(ctaBtn);
    await tester.tap(ctaBtn);
    await tester.pump(const Duration(milliseconds: 400));
    await solveParentalGateIfPresent(tester);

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
    expect(find.text('Karta orqali (Google Play)'), findsOneWidget);
    expect(find.textContaining('ota-ona'), findsNothing);
    expect(find.textContaining('vasiy'), findsNothing);
  });

  group('PaymentPolicy centralized Play Billing guard', () {
    test('blocks /payment/add, deep links, click/payme URIs on Play distribution', () {
      expect(
        PaymentPolicy.sanitizeRoute('/payment/add', googlePlayOverride: true),
        '/kids/pro',
      );
      expect(
        PaymentPolicy.sanitizeRoute('/payment/add?plan=max&source=deep_link',
            googlePlayOverride: true),
        '/kids/pro?plan=max',
      );
      expect(
        PaymentPolicy.sanitizeRoute('/payment/click/checkout',
            googlePlayOverride: true),
        '/kids/pro',
      );
      expect(
        PaymentPolicy.sanitizeRoute('/lessons', googlePlayOverride: true),
        '/lessons',
      );

      expect(
        PaymentPolicy.sanitizeRoute('/payment/add', googlePlayOverride: false),
        '/payment/add',
      );

      expect(
        PaymentPolicy.isAllowedCheckoutUri(
          Uri.parse('https://my.click.uz/services/pay'),
          googlePlayOverride: true,
        ),
        isFalse,
      );
      expect(
        PaymentPolicy.isAllowedCheckoutUri(
          Uri.parse('https://checkout.paycom.uz/123'),
          googlePlayOverride: true,
        ),
        isFalse,
      );
      expect(
        PaymentPolicy.isAllowedCheckoutUri(
          Uri.parse('https://my.click.uz/services/pay'),
          googlePlayOverride: false,
        ),
        isTrue,
      );
    });

    testWidgets('AddPaymentScreen redirects to Google Play billing screen in Play build',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddPaymentScreen(googlePlayBuildOverride: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Google Play orqali xavfsiz to‘lov'), findsWidgets);
      expect(find.textContaining('Payme'), findsNothing);
      expect(find.textContaining('Click'), findsNothing);
    });

    testWidgets('TariflarScreen hides Click/Payme on Play and renders safely in dark mode',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: const TariflarScreen(googlePlayBuildOverride: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Payme'), findsNothing);
      expect(find.textContaining('Click'), findsNothing);
      expect(find.textContaining('Google Play'), findsWidgets);
    });
  });
}

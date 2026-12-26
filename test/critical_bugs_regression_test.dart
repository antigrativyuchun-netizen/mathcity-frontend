import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'helpers/parental_gate_helper.dart';
import 'package:mathcity_ai/core/auth/auth_service.dart';
import 'package:mathcity_ai/features/city/city_screen.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/home/teen_home_screen.dart';
import 'package:mathcity_ai/features/auth/login_screen.dart';
import 'package:mathcity_ai/features/settings/settings_screen.dart';
import 'package:mathcity_ai/features/payment/add_payment_screen.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  group('1. Google Sign-In Resiliency (Error A Recovery)', () {
    test('AuthService initializes safely without throwing uncaught assertions',
        () {
      final authService = AuthService();
      expect(authService, isNotNull);
      expect(authService.isGoogleSignInAvailable, isTrue);
    });

    testWidgets(
        'LoginScreen renders without crashing on missing Google OAuth',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Google'), findsOneWidget);
    });
  });

  group('2. Responsive Layout & RenderFlex Overflow Regression Tests', () {
    final testWidths = [320.0, 360.0, 390.0, 768.0, 1024.0];

    for (final width in testWidths) {
      testWidgets('KidsHomeScreen does NOT overflow at width: $width',
          (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: KidsHomeScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        // Verify top bar and coin badge exist without overflow
        expect(find.byType(KidsHomeScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('TeenHomeScreen does NOT overflow at width: $width',
          (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: TeenHomeScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(TeenHomeScreen), findsOneWidget);
        final exc = tester.takeException();
        if (exc is FlutterError) {
          debugPrint(exc.toStringDeep());
        }
        expect(exc, isNull);
      });

      testWidgets('CityScreen does NOT overflow at width: $width',
          (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: CityScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(CityScreen), findsOneWidget);
        final exc = tester.takeException();
        if (exc is FlutterError) {
          debugPrint(exc.toStringDeep());
        }
        expect(exc, isNull);
      });
    }
  });

  group('3. ListTile Material Ancestry Assertion Verification', () {
    testWidgets(
        'SettingsScreen ListTiles and SwitchListTiles render without Material assertions',
        (tester) async {
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: SettingsScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Tovush effektlari'), findsOneWidget);
      expect(find.text('Animatsiyalar'), findsOneWidget);
      expect(find.text('O‘quv ma’lumotlarini yuklab olish'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('4. Coin Economy and 100-Coin Building Purchase', () {
    testWidgets(
        'Student begins with 100 coins and purchases 100-coin building down to 0',
        (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(studentProvider.notifier);
      expect(container.read(studentProvider).student?.coinBalance, 100);

      // Execute 100-coin building purchase
      final success = await notifier.purchaseBuilding('house_basic', 0, 0);
      expect(success, isTrue);
      expect(container.read(studentProvider).student?.coinBalance, 0);

      // Attempt second purchase with 0 balance: must fail
      final secondSuccess =
          await notifier.purchaseBuilding('school_math', 1, 0);
      expect(secondSuccess, isFalse);
      expect(container.read(studentProvider).student?.coinBalance, 0);
    });

    testWidgets('Submit answer adds exactly 1 coin to student balance',
        (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(studentProvider.notifier);
      final initialCoins =
          container.read(studentProvider).student?.coinBalance ?? 100;

      final result = await notifier.submitAnswer('q-math-01', '20');
      expect(result['isCorrect'], isTrue);
      expect(result['coinsAwarded'], 1);
      expect(container.read(studentProvider).student?.coinBalance,
          initialCoins + 1);
    });
  });

  group('5. Unified Billing Screen & No Legacy Card Selector Regression', () {
    testWidgets(
        'AddPaymentScreen delegates to MathCityProScreen and never shows legacy Click/card checkout',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddPaymentScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('To‘lov usulini qo‘shish'), findsNothing);
      expect(find.text('Uzcard / Humo'), findsNothing);
      expect(find.text('Visa / Mastercard'), findsNothing);
      expect(find.text('Click Business'), findsNothing);
      expect(find.textContaining('Max ga ulanish'), findsWidgets);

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
      // Only the promo code TextField is allowed; zero card/expiry/CVC inputs.
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byKey(const Key('promo_code_input')), findsOneWidget);
    });
  });
}

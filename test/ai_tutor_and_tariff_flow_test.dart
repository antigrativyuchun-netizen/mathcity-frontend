import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/parental_gate_helper.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/widgets/kids_shell_layout.dart';
import 'package:mathcity_ai/features/ai_teacher/ziyo_tutor_screen.dart';
import 'package:mathcity_ai/features/lessons/widgets/math_markdown_view.dart';
import 'package:mathcity_ai/features/payment/widgets/subscription_checkout_sheet.dart';
import 'package:mathcity_ai/features/profile/widgets/profile_subscription_card.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:mathcity_ai/shared/widgets/glass_bottom_nav.dart';

StudentModel _student({
  required String plan,
  bool isPro = false,
  bool isMax = false,
  String status = 'FREE_TRIAL_ACTIVE',
}) {
  return StudentModel(
    id: 'stu-$plan',
    email: '$plan@mathcity.uz',
    displayName: 'Mirzo',
    age: 11,
    mode: 'KIDS',
    grade: 5,
    level: 3,
    cityLevel: 1,
    coinBalance: 120,
    totalXP: 400,
    plan: plan,
    subscription: SubscriptionModel(
      status: status,
      trialDaysRemaining: plan == 'FREE' ? 14 : 0,
      isProActive: isPro,
      isMaxActive: isMax,
      plan: plan,
      planName: isMax
          ? 'MathCity Max'
          : (isPro ? 'MathCity Pro' : 'Bepul sinov'),
      priceMonthlyUzs: isMax ? 56000 : 29000,
      coinMultiplier: isMax ? 5 : (isPro ? 2 : 1),
    ),
  );
}

GoRouter _buildShellRouter({
  required String initialLocation,
  required Widget Function(BuildContext, GoRouterState) tutorBuilder,
  Widget Function(BuildContext, GoRouterState)? profileBuilder,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      ShellRoute(
        builder: (context, state, child) => KidsShellLayout(child: child),
        routes: [
          GoRoute(
            path: '/kids/ai-tutor',
            builder: tutorBuilder,
          ),
          GoRoute(
            path: '/kids/profile',
            builder: profileBuilder ??
                (_, __) => const Scaffold(body: SizedBox.shrink()),
          ),
        ],
      ),
      GoRoute(
        path: '/kids/pro',
        builder: (context, state) => MathCityProScreen(
          initialPlan: state.uri.queryParameters['plan'],
          googlePlayBuildOverride: false,
        ),
      ),
    ],
  );
}

void main() {
  setUp(() => FamiliesPolicy.hidePurchasesOverride = false);
  tearDown(() => FamiliesPolicy.hidePurchasesOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('A. AI Ustoz Chat Layout, Markdown, Keyboard & Composer', () {
    testWidgets(
        'Composer sits flush above GlassBottomNav with no blank gap (keyboard closed & open)',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);

      final router = _buildShellRouter(
        initialLocation: '/kids/ai-tutor',
        tutorBuilder: (_, __) => const ZiyoTutorScreen(),
      );
      addTearDown(router.dispose);

      Widget buildApp({double keyboardInset = 0}) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboardInset);
        tester.view.padding = keyboardInset > 0
            ? FakeViewPadding.zero
            : const FakeViewPadding(bottom: 34);
        return ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_student(plan: 'FREE')),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        );
      }

      await tester.pumpWidget(buildApp(keyboardInset: 0));
      addTearDown(tester.view.resetViewInsets);
      await tester.pump(const Duration(milliseconds: 350));

      expect(tester.takeException(), isNull);
      expect(find.byType(GlassBottomNav), findsOneWidget);

      final navRect = tester.getRect(find.byType(GlassBottomNav));
      final inputField =
          find.widgetWithText(TextField, 'Savol, misol yoki tenglamani yozing...');
      expect(inputField, findsOneWidget);
      final inputRect = tester.getRect(inputField);

      // Composer sits immediately above GlassBottomNav — no giant white block underneath
      expect(inputRect.bottom, lessThanOrEqualTo(navRect.top + 1));
      expect(navRect.top - inputRect.bottom, lessThan(28.0));

      // Welcoming quick prompt chips are visible and high contrast
      expect(find.text('2x + 6 = 16'), findsOneWidget);
      expect(find.text('15 ning 20 foizi'), findsOneWidget);

      // Multiline TextField configuration & Send disabled when empty
      final textFieldWidget = tester.widget<TextField>(inputField);
      expect(textFieldWidget.minLines, 1);
      expect(textFieldWidget.maxLines, 5);

      final sendInkBefore = tester.widget<InkWell>(
        find.ancestor(
          of: find.byIcon(Icons.send_rounded),
          matching: find.byType(InkWell),
        ),
      );
      expect(sendInkBefore.onTap, isNull);

      await tester.enterText(inputField, '3x + 5 = 20');
      await tester.pump();
      final sendInkAfter = tester.widget<InkWell>(
        find.ancestor(
          of: find.byIcon(Icons.send_rounded),
          matching: find.byType(InkWell),
        ),
      );
      expect(sendInkAfter.onTap, isNotNull);

      // Keyboard open: GlassBottomNav hides cleanly and composer moves above keyboard
      await tester.pumpWidget(buildApp(keyboardInset: 280));
      await tester.pump(const Duration(milliseconds: 350));

      expect(tester.takeException(), isNull);
      expect(find.byType(GlassBottomNav), findsNothing);
      final inputRectKb = tester.getRect(inputField);
      expect(inputRectKb.bottom, lessThanOrEqualTo(740 - 280 + 2));
      expect((740 - 280) - inputRectKb.bottom, lessThan(28.0));
    });

    testWidgets(
        'MathMarkdownView renders bold, italic, code, lists and TeX with zero raw asterisks',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: MathMarkdownView(
                content:
                    '**Mirzo**, bu tenglama:\n- Birinchi qadam: `2x = 10`\n*Qo‘shimcha eslatma:* javob \$x = 5\$.',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('**'), findsNothing);
      final richTexts = tester.widgetList<RichText>(find.byType(RichText));
      for (final rt in richTexts) {
        final plain = rt.text.toPlainText();
        expect(plain, isNot(contains('**')));
        expect(plain, isNot(contains('*Qo‘shimcha')));
      }
      expect(
        richTexts.any((rt) => rt.text.toPlainText().contains('Mirzo')),
        isTrue,
      );
      expect(
        richTexts.any((rt) => rt.text.toPlainText().contains('Qo‘shimcha eslatma:')),
        isTrue,
      );
    });

    testWidgets(
        'ZiyoTutorScreen renders with zero overflow across 320/360/430/768, textScale 1.35, Light & Dark',
        (tester) async {
      for (final size in [
        const Size(320, 640),
        const Size(360, 740),
        const Size(430, 932),
        const Size(768, 1024),
      ]) {
        for (final isDark in [false, true]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                studentProvider.overrideWith(
                  (ref) => StudentNotifier()
                    ..setStudentForTest(_student(plan: 'PRO', isPro: true, status: 'PRO_ACTIVE')),
                ),
              ],
              child: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: const TextScaler.linear(1.35),
                ),
                child: MaterialApp(
                  theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
                  home: const ZiyoTutorScreen(),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow at $size (isDark=$isDark)',
          );
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  group('B & C. Tariff Flow Order, Root Overlay Modal, Max State & Side-by-Side Logos', () {
    testWidgets(
        'Profile CTA opens MathCityProScreen first, then SubscriptionCheckoutSheet overlays above GlassBottomNav',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final router = _buildShellRouter(
        initialLocation: '/kids/profile',
        tutorBuilder: (_, __) => const Scaffold(body: SizedBox.shrink()),
        profileBuilder: (_, __) => Scaffold(
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 40, 16, 120),
            children: const [
              ProfileSubscriptionCard(googlePlayBuildOverride: false),
            ],
          ),
        ),
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_student(plan: 'FREE')),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text("Premium'ga o'tish"), findsOneWidget);
      await tester.tap(find.text("Premium'ga o'tish"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      // Step 1: Must land on MathCityProScreen (tariff selection screen), not directly on checkout sheet
      expect(find.byType(MathCityProScreen), findsOneWidget);
      expect(find.text('To‘lov usulini tanlang'), findsNothing);

      // Step 2: Select CTA on MathCityProScreen -> opens SubscriptionCheckoutSheet above root navigator
      final ctaBtn = find
          .descendant(
            of: find.byType(MathCityProScreen),
            matching: find.byType(ElevatedButton),
          )
          .first;
      await tester.ensureVisible(ctaBtn);
      await tester.tap(ctaBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await solveParentalGateIfPresent(tester);

      expect(find.byType(SubscriptionCheckoutSheet), findsOneWidget);
      expect(find.text('To‘lov usulini tanlang'), findsOneWidget);
      final sheetRect = tester.getRect(find.byType(SubscriptionCheckoutSheet));
      expect(sheetRect.bottom, greaterThan(880));
    });

    testWidgets('MathCityProScreen hides upgrade CTAs when user is already Max',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()
                ..setStudentForTest(
                  _student(plan: 'MAX', isPro: true, isMax: true, status: 'MAX_ACTIVE'),
                ),
            ),
          ],
          child: const MaterialApp(
            home: MathCityProScreen(googlePlayBuildOverride: false),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Max faol'), findsWidgets);
      expect(find.textContaining('Pro olish'), findsNothing);
      expect(find.textContaining('Max ga ulanish'), findsNothing);
      expect(find.textContaining('Max ga o‘tish'), findsNothing);
    });

    testWidgets(
        'Checkout sheet renders Payme & Click side-by-side equal cards at 320dp with Tez kunda badge',
        (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studentProvider.overrideWith(
              (ref) => StudentNotifier()..setStudentForTest(_student(plan: 'FREE')),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SubscriptionCheckoutSheet(
                planId: 'max_monthly',
                planTitle: 'MAX • 1 oylik tarif',
                isYearly: false,
                googlePlayBuildOverride: false,
                externalPaymentsModeOverride: 'coming_soon',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));

      expect(tester.takeException(), isNull);
      final paymeFinder = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Payme — Tez kunda',
      );
      final clickFinder = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Click — Tez kunda',
      );
      expect(paymeFinder, findsOneWidget);
      expect(clickFinder, findsOneWidget);
      expect(find.text('Tez kunda'), findsNWidgets(2));

      final paymeRect = tester.getRect(paymeFinder);
      final clickRect = tester.getRect(clickFinder);
      // Side by side on same row & equal dimensions inside 320dp width
      expect((paymeRect.top - clickRect.top).abs(), lessThan(2.0));
      expect((paymeRect.width - clickRect.width).abs(), lessThan(2.0));
      expect((paymeRect.height - clickRect.height).abs(), lessThan(2.0));
      expect(clickRect.left, greaterThan(paymeRect.right));
      expect(clickRect.right, lessThanOrEqualTo(320.0));
    });
  });
}

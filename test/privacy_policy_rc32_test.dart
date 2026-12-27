import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/features/legal/privacy_policy_screen.dart';

void main() {
  testWidgets(
    'PrivacyPolicyScreen shows 2026-12-27 UZ 18+ account rule and RAM-only Hududim without overflow',
    (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            home: PrivacyPolicyScreen(key: ValueKey(mode)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('2026-12-27'), findsOneWidget);

        final scrollable = find.byType(Scrollable);
        await tester.scrollUntilVisible(
          find.textContaining(
            'O‘zbekistonda bulutli hisob ochish yoki unga kirish uchun foydalanuvchi kamida 18 yoshda',
          ),
          300,
          scrollable: scrollable,
        );
        await tester.scrollUntilVisible(
          find.textContaining('«Hududim» — ixtiyoriy profil funksiyasi'),
          300,
          scrollable: scrollable,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}

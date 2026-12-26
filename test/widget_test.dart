import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/app/app.dart';
import 'package:mathcity_ai/app/router.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';

void main() {
  setUp(() {
    GuestSessionManager.instance.endSession();
    ApiClient.setGuestMode(false);
    appRouter.go('/');
  });

  tearDown(() {
    GuestSessionManager.instance.endSession();
    ApiClient.setGuestMode(false);
  });

  testWidgets(
      'MathCity AI offers offline guest before identifiers or Google',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const ProviderScope(
        child: MathCityApp(),
      ),
    );

    // Splash screen brand verification
    expect(find.text('MathCity AI'), findsOneWidget);
    expect(
      find.text('Matematika va Kelajak Shahri'),
      findsOneWidget,
    );

    // Advance past splash delay (1150ms)
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // A neutral entry point. Account forms and autofill are still absent.
    expect(find.text('Tug‘ilgan sana'), findsNothing);
    expect(find.text('Mamlakat / Hudud'), findsNothing);
    expect(find.text('Ota-ona roziligi'), findsNothing);
    expect(find.textContaining('Google'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byKey(const Key('account_entry')), findsOneWidget);
    expect(find.text('Mehmon sifatida boshlash'), findsOneWidget);
    expect(find.text('Hisobga kirish'), findsOneWidget);

    // Tap "Mehmon sifatida boshlash" -> enters RAM-only Guest Mode immediately
    final guestBtn = find.byKey(const Key('login_guest_mode_button'));
    await tester.ensureVisible(guestBtn);
    await tester.tap(guestBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(GuestSessionManager.instance.isActive, isTrue);
    expect(ApiClient.isGuestModeActive, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });
}

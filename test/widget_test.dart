import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/app/app.dart';
import 'package:mathcity_ai/app/router.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';

void main() {
  setUp(() {
    GuestSessionManager.instance.endSession();
    ApiClient.setGuestMode(false);
    AccountAccess.close();
    appRouter.go('/');
  });

  tearDown(() {
    GuestSessionManager.instance.endSession();
    ApiClient.setGuestMode(false);
    AccountAccess.close();
  });

  testWidgets(
      'MathCity AI launches directly into social entry screen without Guest or password inputs',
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

    // Advance past splash delay
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // Direct social entry screen: Telegram, Phone, Google G, Apple; zero Guest/password UI
    expect(find.byKey(const Key('social_telegram_button')), findsOneWidget);
    expect(find.byKey(const Key('social_phone_button')), findsOneWidget);
    expect(find.byKey(const Key('social_google_button')), findsOneWidget);
    expect(find.byKey(const Key('social_apple_button')), findsOneWidget);
    expect(find.text('TELEGRAM'), findsOneWidget);
    expect(find.text('TELEFON RAQAM'), findsOneWidget);
    expect(find.byIcon(Icons.apple), findsOneWidget);
    expect(find.text('Mehmon sifatida boshlash'), findsNothing);
    expect(find.text('Mehmon sifatida davom etish'), findsNothing);
    expect(find.text('Hisobga kirish'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Maxfiylik siyosati'), findsOneWidget);
    expect(find.text('Foydalanish shartlari'), findsOneWidget);

    // Tapping Telegram / Phone / Apple shows honest "Tez orada" notice without entering Guest Mode
    await tester.tap(find.byKey(const Key('social_apple_button')));
    await tester.pump();
    expect(find.textContaining('Apple orqali kirish tez orada'), findsOneWidget);
    expect(GuestSessionManager.instance.isActive, isFalse);
    expect(ApiClient.isGuestModeActive, isFalse);
  });
}

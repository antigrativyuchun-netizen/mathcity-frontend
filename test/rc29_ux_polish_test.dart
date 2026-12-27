import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/widgets/kids_shell_layout.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';
import 'package:mathcity_ai/features/auth/account_entry_screen.dart';
import 'package:mathcity_ai/features/leaderboard/leaderboard_screen.dart';
import 'package:mathcity_ai/features/ustoz_ai/local_math_solver.dart';
import 'package:mathcity_ai/features/ustoz_ai/ustoz_ai_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient.setGuestMode(false);
    AccountAccess.close();
  });

  tearDown(() {
    ApiClient.setGuestMode(false);
    AccountAccess.close();
  });

  group('RC29 1 & 2 — Entry Screen, Compact Save Card & Age Dialog Spinner Fix', () {
    testWidgets(
        'Entry screen renders cleanly at 320x568 with 1.5x text scale and zero overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const ProviderScope(
          child: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.5),
            ),
            child: MaterialApp(home: AccountEntryScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('social_telegram_button')), findsOneWidget);
      expect(find.byKey(const Key('social_phone_button')), findsOneWidget);
      expect(find.byKey(const Key('social_google_button')), findsOneWidget);
      expect(find.byKey(const Key('social_apple_button')), findsOneWidget);
      expect(find.text('TELEGRAM'), findsOneWidget);
      expect(find.text('TELEFON RAQAM'), findsOneWidget);
      expect(find.text('Mehmon sifatida boshlash'), findsNothing);
      expect(find.text('Hisobga kirish'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Maxfiylik siyosati'), findsOneWidget);
      expect(find.text('Foydalanish shartlari'), findsOneWidget);
    });

    testWidgets(
        'Opening age dialog and tapping close leaves ZERO spinning indicator',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: AccountEntryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final googleBtn = find.byKey(const Key('social_google_button'));
      await tester.ensureVisible(googleBtn);
      await tester.tap(googleBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // While dialog is open, dialog shows neutral age check cleanly (without Guest Mode button).
      expect(find.text('Sana va hudud'), findsOneWidget);
      expect(find.text('Mehmon sifatida boshlash'), findsNothing);

      // Tap close (X) -> dialog closes and ZERO spinning indicator remains.
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Sana va hudud'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const Key('social_google_button')), findsOneWidget);
    });

    test('RegionalConsentPolicy keeps strict 16+ / UZ 18+ age floor intact', () {
      expect(RegionalConsentPolicy.consentAgeFor('UZ'), 18);
      expect(RegionalConsentPolicy.consentAgeFor('DE'), 16);
      expect(
        RegionalConsentPolicy.allowsAccount(
          DateTime(2012, 5, 10),
          'UZ',
          now: DateTime(2026, 12, 26),
        ),
        isFalse,
      );
      expect(
        RegionalConsentPolicy.allowsAccount(
          DateTime(2000, 5, 10),
          'UZ',
          now: DateTime(2026, 12, 26),
        ),
        isTrue,
      );
    });
  });

  group('RC29 3 — Ustoz AI Greetings, Header & Zero Bottom Gap', () {
    test('Friendly short Uzbek responses for salom, rahmat, xayr & help', () {
      for (final greeting in [
        'salom',
        'Assalomu alaykum!',
        'hi',
        'rahmat',
        'Katta rahmat!',
        'tushundim',
        'xayr',
        'nima qila olasan?',
      ]) {
        final sol = LocalMathSolver.solve(greeting);
        expect(sol.solved, isTrue, reason: 'Failed greeting "$greeting"');
        expect(sol.category, 'greeting');
        expect(sol.reply, isNot(contains('Bu savolni hali yecha olmayman')));
      }
      // Non-math unknown questions still honestly refuse
      final unk = LocalMathSolver.solve('Bugun ob-havo qanday?');
      expect(unk.solved, isFalse);
      expect(unk.reply, contains('Bu savolni hali yecha olmayman'));
    });

    testWidgets(
        'UstozAiScreen renders cleanly at 320x568 with 1.5x text scale & compact keyboard padding',
        (tester) async {
      ApiClient.setGuestMode(true);
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final errors = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
      };

      // Inside shell with extendBody padding (simulating floating nav = 96px)
      await tester.pumpWidget(
        const ProviderScope(
          child: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 568),
              padding: EdgeInsets.only(bottom: 96),
              textScaler: TextScaler.linear(1.5),
            ),
            child: MaterialApp(
              home: KidsNavShellScope(
                hasShell: true,
                child: UstozAiScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = prevOnError;
      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.toString()).join('\n---\n'),
      );
      expect(find.text('Ustoz AI'), findsOneWidget);
      expect(find.text('Oflayn · Faol'), findsOneWidget);

      // Simulate keyboard open (viewInsets.bottom = 260) -> zero overflow
      FlutterError.onError = (details) => errors.add(details);
      await tester.pumpWidget(
        const ProviderScope(
          child: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 568),
              padding: EdgeInsets.only(bottom: 96),
              viewInsets: EdgeInsets.only(bottom: 260),
              textScaler: TextScaler.linear(1.5),
            ),
            child: MaterialApp(
              home: KidsNavShellScope(
                hasShell: true,
                child: UstozAiScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = prevOnError;
      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.toString()).join('\n---\n'),
      );
    });
  });

  group('RC29 4 — Leaderboard Guest Screen & Privacy-Minimized JSON Parsing', () {
    testWidgets(
        'Guest Mode shows friendly "Reyting hisob bilan ishlaydi" card with zero overflow at 320x568 1.5x',
        (tester) async {
      ApiClient.setGuestMode(true);
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const ProviderScope(
          child: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.5),
            ),
            child: MaterialApp(home: LeaderboardScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Reyting hisob bilan ishlaydi'), findsOneWidget);
      expect(find.byKey(const Key('leaderboard_guest_login_button')),
          findsOneWidget);
      expect(find.text('Hisobga kirish'), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_rounded), findsNothing);
      expect(find.textContaining('yuklab bo‘lmadi'), findsNothing);
    });

    test(
        'LeaderboardUser.fromJson safely parses privacy-minimized staging rows without id/avatar collisions',
        () {
      final u1 = LeaderboardUser.fromJson({
        'rank': 1,
        'username': 'supermathhero',
        'displayName': 'supermathhero',
        'avatar': null,
        'avatarUrl': null,
        'level': 6,
        'cityLevel': 1,
        'isMe': false,
      });
      final u2 = LeaderboardUser.fromJson({
        'rank': 2,
        'username': 'algebra_pro',
        'displayName': 'algebra_pro',
        'avatar': null,
        'avatarUrl': null,
        'level': 5,
        'isMe': false,
      });
      expect(u1.id, isNotEmpty);
      expect(u2.id, isNotEmpty);
      expect(u1.id, isNot(equals(u2.id)));
      expect(u1.avatarUrl, isNull);
      expect(u1.totalXP, 0);
      expect(u1.coinBalance, 0);
    });
  });
}

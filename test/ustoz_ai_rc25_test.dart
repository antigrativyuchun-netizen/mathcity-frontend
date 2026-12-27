import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/features/legal/privacy_policy_screen.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:mathcity_ai/features/ustoz_ai/ustoz_ai_screen.dart';
import 'package:mathcity_ai/features/ustoz_ai/ustoz_ai_service.dart';
import 'package:mathcity_ai/features/ustoz_ai/widgets/crystal_orb_widget.dart';
import 'package:mathcity_ai/shared/widgets/glass_bottom_nav.dart';

class _StubUstozNotifier extends UstozAiNotifier {
  _StubUstozNotifier(UstozAiState initial) : super(initialState: initial);

  @override
  Future<void> checkAccessAndLoad() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await GuestLocalLessons.ensureLoaded();
  });

  tearDown(() {
    ustozAiClaudeEnabledOverride = null;
    ApiClient.setGuestMode(false);
  });

  group(
      'RC26 Default Offline Ustoz AI (No API Key, No Internet, Open to Kids/Guests)',
      () {
    test('Default flag disables Claude and routes to offline mode', () {
      expect(kUstozAiClaudeEnabled, isFalse);
      expect(isUstozAiClaudeEnabled, isFalse);
    });

    test('Bottom nav middle is Ustoz AI while Home card is Mashqlar', () {
      expect(GlassBottomNav.defaultItems[2].label, 'Ustoz AI');
      expect(GlassBottomNav.defaultItems[2].route, '/kids/ustoz-ai');
      expect(FamiliesPolicy.homePracticeLabel, 'Mashqlar');
      expect(FamiliesPolicy.homePracticeRoute, '/kids/exercise');
    });

    test(
        'Offline mode opens immediately for Guest users with zero network calls',
        () async {
      ApiClient.setGuestMode(true);
      final notifier = UstozAiNotifier();
      await notifier.checkAccessAndLoad();
      expect(notifier.state.isAllowed, isTrue);
      expect(notifier.state.isOfflineMode, isTrue);

      await notifier.sendMessage('2x + 6 = 16');
      expect(notifier.state.messages.length, 2);
      expect(notifier.state.messages.last.content, contains('x = 5'));
      expect(notifier.state.messages.last.content, contains('Javob:'));
      expect(notifier.state.conversations.length, 1);

      // Local history switching & deletion work completely offline
      final convId = notifier.state.conversations.first.id;
      notifier.startNewChat();
      expect(notifier.state.messages, isEmpty);
      await notifier.openConversation(convId);
      expect(notifier.state.messages.length, 2);
      await notifier.deleteConversation(convId);
      expect(notifier.state.conversations, isEmpty);
    });

    testWidgets(
        'Offline Ustoz AI screen shows Aqlli matematik yordamchi, crystal orb, quick prompts, and solves live',
        (tester) async {
      ApiClient.setGuestMode(true);
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: UstozAiScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ustoz AI'), findsOneWidget);
      expect(find.text('Oflayn · Faol'), findsOneWidget);
      expect(find.text('AQLLI MATEMATIK YORDAMCHI'), findsOneWidget);
      expect(find.textContaining('Aqlli matematik yordamchi'), findsWidgets);
      expect(find.textContaining('inson kabi'), findsNothing);
      expect(find.byType(UstozCrystalOrb), findsOneWidget);
      expect(find.text('Tezkor savollar'), findsOneWidget);
      expect(find.text('Savolingizni yozing...'), findsOneWidget);

      // Must NOT show camera, gallery, file, or voice buttons
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
      expect(find.byIcon(Icons.mic_none_rounded), findsNothing);
      expect(find.byIcon(Icons.attach_file_rounded), findsNothing);
      expect(find.byIcon(Icons.image_outlined), findsNothing);

      // Tap quick prompt "Tenglama yechish" -> solves 2x + 6 = 16 offline with LaTeX
      await tester.ensureVisible(find.text('Tenglama yechish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tenglama yechish'));
      await tester.pumpAndSettle();
      expect(find.byType(Math), findsWidgets);
      expect(find.text('Aqlli yordamchi · Oflayn'), findsOneWidget);
    });
  });

  group('RC25 Flagged Claude Mode (kept intact behind USTOZ_AI_CLAUDE_ENABLED)',
      () {
    testWidgets('Claude mode gates non-allowlisted users with Tez orada',
        (tester) async {
      ustozAiClaudeEnabledOverride = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ustozAiProvider.overrideWith(
              (_) => _StubUstozNotifier(
                const UstozAiState(
                  accessReason: UstozAiAccessReason.comingSoon,
                  isOfflineMode: false,
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: UstozAiScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Ustoz AI'), findsOneWidget);
      expect(find.text('Tez orada'), findsWidgets);
      expect(find.textContaining('Bu AI, inson emas'), findsOneWidget);
      expect(find.byType(UstozCrystalOrb), findsOneWidget);
    });

    testWidgets('Claude mode gates minors with parental consent notice',
        (tester) async {
      ustozAiClaudeEnabledOverride = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ustozAiProvider.overrideWith(
              (_) => _StubUstozNotifier(
                const UstozAiState(
                  accessReason: UstozAiAccessReason.requiresParentalConsent,
                  isOfflineMode: false,
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: UstozAiScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Ota-ona roziligi kerak'), findsOneWidget);
      expect(find.text('Savolingizni yozing...'), findsNothing);
    });

    testWidgets(
        'Claude mode renders LaTeX formula and in-app Shikoyat qilish dialog',
        (tester) async {
      ustozAiClaudeEnabledOverride = true;
      final msg = UstozAiMessage(
        id: 'uam_1',
        role: 'assistant',
        content: 'Albatta! Keling, birgalikda yechamiz.\n'
            '1-qadam \$2x + 6 = 16\$\n'
            '2-qadam \$x = 5\$\n'
            'Javob: \$x = 5\$',
        createdAt: DateTime(2026, 12, 26, 19, 20),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ustozAiProvider.overrideWith(
              (_) => _StubUstozNotifier(
                UstozAiState(
                  accessReason: UstozAiAccessReason.allowed,
                  isOfflineMode: false,
                  remainingToday: 18,
                  dailyLimit: 20,
                  messages: [msg],
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: UstozAiScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Faol · 18/20'), findsOneWidget);
      expect(find.byType(Math), findsWidgets);
      expect(find.text('Shikoyat qilish'), findsOneWidget);

      await tester.tap(find.text('Shikoyat qilish'));
      await tester.pumpAndSettle();
      expect(find.text('Javob bo‘yicha shikoyat qilish'), findsOneWidget);
      expect(find.text('Matematik xato'), findsOneWidget);
      expect(find.text('Noo‘rin javob'), findsOneWidget);
      expect(find.text('Shikoyat yuborish'), findsOneWidget);
    });

    testWidgets('UstozCrystalOrb lightweight fallback renders cleanly',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: UstozCrystalOrb(size: 140, lowPowerFallback: true),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'In-app PrivacyPolicyScreen matches RC27 offline Ustoz AI & no-MLKit/no-STT',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PrivacyPolicyScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('2026-12-27'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(
        find.text('Ustoz AI — Aqlli matematik yordamchi (Oflayn)'),
        findsOneWidget,
      );
      expect(find.textContaining('Nutqni matnga'), findsNothing);
      expect(find.textContaining('google_mlkit'), findsNothing);
    });
  });
}

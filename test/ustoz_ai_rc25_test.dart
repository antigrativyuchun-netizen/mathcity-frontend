import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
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
  group('RC25 Ustoz AI UI, Disclosure, Report & No-Media Compliance', () {
    test('Bottom nav middle is Ustoz AI while Home card is Mashqlar', () {
      expect(GlassBottomNav.defaultItems[2].label, 'Ustoz AI');
      expect(GlassBottomNav.defaultItems[2].route, '/kids/ustoz-ai');
      expect(FamiliesPolicy.homePracticeLabel, 'Mashqlar');
      expect(FamiliesPolicy.homePracticeRoute, '/kids/exercise');
    });

    testWidgets('Non-allowlisted users see Tez orada gate and AI disclosure',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ustozAiProvider.overrideWith(
              (_) => _StubUstozNotifier(
                const UstozAiState(
                  accessReason: UstozAiAccessReason.comingSoon,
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
      // Must NOT show camera, gallery, file, or voice buttons
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
      expect(find.byIcon(Icons.mic_none_rounded), findsNothing);
      expect(find.byIcon(Icons.attach_file_rounded), findsNothing);
    });

    testWidgets('Minors see parental consent gate (never open without VPC)',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ustozAiProvider.overrideWith(
              (_) => _StubUstozNotifier(
                const UstozAiState(
                  accessReason: UstozAiAccessReason.requiresParentalConsent,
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
        'Allowlisted adult sees Crystal Orb, quick prompts, and text-only composer',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ustozAiProvider.overrideWith(
              (_) => _StubUstozNotifier(
                const UstozAiState(
                  accessReason: UstozAiAccessReason.allowed,
                  remainingToday: 18,
                  dailyLimit: 20,
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: UstozAiScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('MATEMATIKA YORDAMCHISI'), findsOneWidget);
      expect(find.text('Tezkor savollar'), findsOneWidget);
      expect(find.text('Tenglama yechish'), findsOneWidget);
      expect(find.text('Formulani tushuntir'), findsOneWidget);
      expect(find.text('Savolingizni yozing...'), findsOneWidget);
      expect(find.text('Faol · 18/20'), findsOneWidget);
      expect(find.textContaining('Bu AI, inson emas'), findsOneWidget);
      // Zero camera / voice / file icons in composer
      expect(find.byIcon(Icons.camera_alt), findsNothing);
      expect(find.byIcon(Icons.mic), findsNothing);
      expect(find.byIcon(Icons.mic_rounded), findsNothing);
      expect(find.byIcon(Icons.image_outlined), findsNothing);
    });

    testWidgets(
        'Assistant message renders LaTeX formula and in-app Shikoyat qilish dialog',
        (tester) async {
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
                  messages: [msg],
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: UstozAiScreen()),
        ),
      );
      await tester.pump();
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
  });
}

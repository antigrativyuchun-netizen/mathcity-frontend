import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/widgets/plan_widgets.dart';
import 'package:mathcity_ai/features/ai_teacher/widgets/ai_limit_sheet.dart';
import 'package:mathcity_ai/features/ai_teacher/widgets/right_ai_history_drawer.dart';

void main() {
  group('MathCity AI — Plan Badges, Limit Indicator & Right History Drawer Tests', () {
    testWidgets('PlanBadge renders FREE, PRO and MAX tiers cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                PlanBadge(plan: 'FREE', showFree: true),
                PlanBadge(plan: 'PRO'),
                PlanBadge(plan: 'MAX', animate: false),
              ],
            ),
          ),
        ),
      );
      expect(find.text('FREE'), findsOneWidget);
      expect(find.text('PRO'), findsOneWidget);
      expect(find.text('MAX'), findsOneWidget);
    });

    testWidgets('PlanStatusCard renders PRO FAOL and MAX FAOL with expiry warning', (tester) async {
      final expiry = DateTime.now().add(const Duration(days: 2)).toIso8601String();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  PlanStatusCard(
                    plan: 'PRO',
                    expiresAt: expiry,
                    daysRemaining: 2,
                    warningMessage: 'Obuna muddati 2 kunda tugaydi.',
                    onManageTap: () {},
                  ),
                  const SizedBox(height: 12),
                  PlanStatusCard(
                    plan: 'MAX',
                    expiresAt: expiry,
                    daysRemaining: 2,
                    onManageTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('PRO FAOL'), findsOneWidget);
      expect(find.text('MathCity Pro faol'), findsOneWidget);
      expect(find.text('Pro obunani boshqarish'), findsOneWidget);
      expect(find.text('Obuna muddati 2 kunda tugaydi.'), findsOneWidget);

      expect(find.text('MAX FAOL'), findsOneWidget);
      expect(find.text('MathCity Max faol'), findsOneWidget);
      expect(find.text('Max obunani boshqarish'), findsOneWidget);
    });

    testWidgets('AiLimitIndicator displays 3/5, 42/50 and infinity symbol', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                AiLimitIndicator(used: 3, limit: 5, plan: 'FREE'),
                AiLimitIndicator(used: 42, limit: 50, plan: 'PRO'),
                AiLimitIndicator(used: 12, limit: 500, isUnlimited: true, plan: 'MAX'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('3/5'), findsOneWidget);
      expect(find.text('42/50'), findsOneWidget);
      expect(find.text('∞'), findsOneWidget);
    });

    testWidgets('RightAiHistoryDrawer opens from right, selects all and batch-deletes', (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 800 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      List<String> deletedBatch = [];
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final items = [
        AiHistoryEntry(
          id: 'c1',
          title: 'Kvadrat tenglama',
          preview: 'D = b² - 4ac',
          messageCount: 4,
          updatedAt: nowIso,
        ),
        AiHistoryEntry(
          id: 'c2',
          title: 'Kasrlar qo‘shish',
          preview: '1/2 + 1/4 = 3/4',
          messageCount: 2,
          updatedAt: nowIso,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  showRightAiHistoryDrawer(
                    context: ctx,
                    conversations: items,
                    activeConversationId: 'c1',
                    isDark: false,
                    onSelectConversation: (_) {},
                    onNewConversation: () {},
                    onDeleteConversations: (ids) async {
                      deletedBatch = ids;
                      return true;
                    },
                  );
                },
                child: const Text('Tarix'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Tarix'));
      await tester.pumpAndSettle();

      expect(find.text('Suhbatlar tarixi'), findsOneWidget);
      expect(find.text('Bugun'), findsOneWidget);
      expect(find.text('Kvadrat tenglama'), findsOneWidget);
      expect(find.text('Tarixni tozalash'), findsOneWidget);

      // Enter Selection Mode
      await tester.tap(find.text('Tarixni tozalash'));
      await tester.pumpAndSettle();

      expect(find.text('Hammasi'), findsOneWidget);
      expect(find.text('Tozalash (0)'), findsOneWidget);

      // Select all -> 2 selected -> Confirm dialog
      await tester.tap(find.text('Hammasi'));
      await tester.pumpAndSettle();
      expect(find.text('Tozalash (2)'), findsOneWidget);

      await tester.tap(find.text('Tozalash (2)'));
      await tester.pumpAndSettle();
      expect(
        find.text('2 ta suhbat o‘chiriladi. Bu amalni qaytarib bo‘lmaydi.'),
        findsOneWidget,
      );

      await tester.tap(find.text('O‘chirish'));
      await tester.pumpAndSettle();
      expect(deletedBatch, containsAll(['c1', 'c2']));
      expect(find.text('Hali suhbatlar yo‘q'), findsOneWidget);
    });

    testWidgets('AiLimitExhaustedBottomSheet renders countdown and Pro/Max CTA cleanly at 360px', (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 760 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showAiLimitExhaustedBottomSheet(
                  context: ctx,
                  currentPlan: 'FREE',
                  limit: 5,
                  isDark: false,
                ),
                child: const Text('ShowLimit'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('ShowLimit'));
      await tester.pumpAndSettle();

      expect(find.text('Bugungi limit tugadi'), findsOneWidget);
      expect(find.textContaining('Yangilanishgacha:'), findsOneWidget);
      expect(find.text('Pro/Max ga o‘tish'), findsOneWidget);
    });
  });
}

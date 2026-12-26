import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mathcity_ai/core/widgets/mathcity_bottom_nav.dart';
import 'package:mathcity_ai/core/widgets/kids_shell_layout.dart';
import 'package:mathcity_ai/shared/widgets/glass_bottom_nav.dart';

class _StatefulTabCounter extends StatefulWidget {
  final String label;
  const _StatefulTabCounter({super.key, required this.label});

  @override
  State<_StatefulTabCounter> createState() => _StatefulTabCounterState();
}

class _StatefulTabCounterState extends State<_StatefulTabCounter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('${widget.label}: $_count'),
        ElevatedButton(
          onPressed: () => setState(() => _count++),
          child: const Text('Increment'),
        ),
      ],
    );
  }
}

void main() {
  group('MathCity AI — Liquid Glass Bottom Navigation & Shell Tests', () {
    testWidgets(
        '1. MathCityBottomNav (GlassBottomNav) renders all 5 primary tabs, localized BackdropFilter, RepaintBoundary, and >=48x48 targets',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            bottomNavigationBar: MathCityBottomNav(currentIndex: 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GlassBottomNav), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.byType(RepaintBoundary), findsWidgets);

      for (final label in ['Asosiy', 'Darslar', 'Ustoz AI', 'Reyting', 'Profil']) {
        final tabFinder = find.text(label);
        expect(tabFinder, findsOneWidget);
        final tabSize = tester.getSize(find.ancestor(of: tabFinder, matching: find.byType(Expanded)).first);
        expect(tabSize.width, greaterThanOrEqualTo(48));
        expect(tabSize.height, greaterThanOrEqualTo(48));
      }

      expect(find.byIcon(Icons.home_rounded), findsOneWidget);
      expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
      expect(find.byIcon(Icons.leaderboard_rounded), findsOneWidget);
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    });

    testWidgets(
        '2. Tab switching in persistent KidsShellLayout keeps MathCityBottomNav mounted',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final router = GoRouter(
        initialLocation: '/kids/home',
        routes: [
          ShellRoute(
            builder: (context, state, child) => KidsShellLayout(child: child),
            routes: [
              GoRoute(
                path: '/kids/home',
                builder: (context, state) => const Text('CONTENT_ASOSIY'),
              ),
              GoRoute(
                path: '/kids/lessons',
                builder: (context, state) => const Text('CONTENT_DARSLAR'),
              ),
              GoRoute(
                path: '/kids/ustoz-ai',
                builder: (context, state) => const Text('CONTENT_AI_USTOZ'),
              ),
              GoRoute(
                path: '/kids/leaderboard',
                builder: (context, state) => const Text('CONTENT_RETYING'),
              ),
              GoRoute(
                path: '/kids/profile',
                builder: (context, state) => const Text('CONTENT_PROFIL'),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CONTENT_ASOSIY'), findsOneWidget);
      expect(find.byType(MathCityBottomNav), findsOneWidget);

      await tester.tap(find.text('Darslar'));
      await tester.pumpAndSettle();
      expect(find.text('CONTENT_DARSLAR'), findsOneWidget);

      await tester.tap(find.text('Ustoz AI'));
      await tester.pumpAndSettle();
      expect(find.text('CONTENT_AI_USTOZ'), findsOneWidget);

      await tester.tap(find.text('Reyting'));
      await tester.pumpAndSettle();
      expect(find.text('CONTENT_RETYING'), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('CONTENT_PROFIL'), findsOneWidget);

      await tester.tap(find.text('Asosiy'));
      await tester.pumpAndSettle();
      expect(find.text('CONTENT_ASOSIY'), findsOneWidget);
    });

    testWidgets(
        '3. StatefulShellRoute.indexedStack with KidsShellLayout preserves tab state across switches',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final router = GoRouter(
        initialLocation: '/kids/practice',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) =>
                KidsShellLayout(navigationShell: navigationShell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/kids/home',
                    builder: (_, __) => const Center(child: Text('HOME_TAB')),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/kids/lessons',
                    builder: (_, __) => const Center(child: Text('LESSONS_TAB')),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/kids/practice',
                    builder: (_, __) => const Center(
                      child: _StatefulTabCounter(
                        key: PageStorageKey('ai_state_counter'),
                        label: 'AI_CHAT_MSG',
                      ),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/kids/leaderboard',
                    builder: (_, __) => const Center(child: Text('RANK_TAB')),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/kids/profile',
                    builder: (_, __) => const Center(child: Text('PROFILE_TAB')),
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI_CHAT_MSG: 0'), findsOneWidget);
      await tester.tap(find.text('Increment'));
      await tester.pumpAndSettle();
      expect(find.text('AI_CHAT_MSG: 1'), findsOneWidget);

      // Switch to Darslar, then return to AI Ustoz -> state must persist!
      await tester.tap(find.text('Darslar'));
      await tester.pumpAndSettle();
      expect(find.text('LESSONS_TAB'), findsOneWidget);

      await tester.tap(find.text('Ustoz AI'));
      await tester.pumpAndSettle();
      expect(find.text('AI_CHAT_MSG: 1'), findsOneWidget);
    });

    testWidgets(
        '4. Responsive Light/Dark, lowPowerFallback, and reduce-motion work cleanly without overflow',
        (WidgetTester tester) async {
      for (final width in [360.0, 390.0, 430.0, 768.0]) {
        tester.view.physicalSize = Size(width, 720);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                bottomNavigationBar: GlassBottomNav(
                  currentIndex: 2,
                  lowPowerFallback: true,
                  badges: const {2: 3},
                  onTap: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('3'), findsOneWidget);
        final filter = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
        expect(filter.enabled, isFalse);
      }
      tester.view.resetPhysicalSize();
    });

    testWidgets('5. Hides GlassBottomNav automatically when keyboard is open in KidsShellLayout',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final router = GoRouter(
        initialLocation: '/kids/practice',
        routes: [
          ShellRoute(
            builder: (context, state, child) => MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                viewInsets: EdgeInsets.only(bottom: 300),
              ),
              child: KidsShellLayout(child: child),
            ),
            routes: [
              GoRoute(
                path: '/kids/practice',
                builder: (_, __) => const Center(child: Text('AI_KEYBOARD_OPEN')),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );
      await tester.pump();

      expect(find.text('AI_KEYBOARD_OPEN'), findsOneWidget);
      expect(find.byType(GlassBottomNav), findsNothing);
    });
  });
}

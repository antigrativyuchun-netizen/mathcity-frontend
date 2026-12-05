import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mathcity_ai/features/games/games_hub_screen.dart';
import 'package:mathcity_ai/features/games/house_building_screen.dart';
import 'package:mathcity_ai/features/games/fraction_battle_game_screen.dart';
import 'package:mathcity_ai/features/games/game_result_screen.dart';

void main() {
  testWidgets('GamesHubScreen renders Figma design elements correctly',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: GamesHubScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Math Games'), findsWidgets);
    expect(find.textContaining('O‘yna'), findsWidgets);
    expect(find.text('Hammasi'), findsWidgets);
    expect(find.text('Tezkorlik'), findsWidgets);
    expect(find.text('Mantiq'), findsWidgets);
  });

  testWidgets('HouseBuildingScreen renders house building overview and stages',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: HouseBuildingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Uy qurish'), findsWidgets);
    expect(find.byIcon(Icons.storefront_rounded), findsOneWidget);
    expect(find.textContaining('Poydevor'), findsWidgets);
  });

  testWidgets(
      'FractionBattleGameScreen renders fraction cards and operator buttons',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: FractionBattleGameScreen(),
        ),
      ),
    );

    expect(find.text('Kasrlar jangi'), findsWidgets);
    expect(find.text('Qaysi kasr\nkattaroq?'), findsOneWidget);
    expect(find.text('To‘g‘ri belgini tanlang'), findsOneWidget);
    expect(find.text('<'), findsOneWidget);
    expect(find.text('='), findsOneWidget);
    expect(find.text('>'), findsOneWidget);
  });

  testWidgets('GameResultScreen renders celebration and reward banner',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: GameResultScreen(),
        ),
      ),
    );

    expect(find.text('Natija'), findsWidgets);
    expect(find.text('Ajoyib natija!'), findsOneWidget);
    expect(find.text('+70 oltin tanga'), findsOneWidget);
    expect(find.text('Savollar'), findsOneWidget);
    expect(find.text('To‘g‘ri'), findsOneWidget);
    expect(find.text('Aniqllik'), findsOneWidget);
    expect(find.textContaining('Yana o‘ynash'), findsOneWidget);
    expect(find.text('O‘yinlar markaziga qaytish'), findsOneWidget);
  });
}

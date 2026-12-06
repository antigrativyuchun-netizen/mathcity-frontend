import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/features/settings/mathcity_pro_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Play flavor hides Click and Payme payment UI', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: MathCityProScreen(
            googlePlayBuildOverride: true,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Payme'), findsNothing);
    expect(find.textContaining('Click'), findsNothing);
    expect(find.textContaining("to‘lov usulini tanlang"), findsNothing);
    expect(find.textContaining('Google Play orqali xavfsiz to‘lov'), findsWidgets);
  });

  testWidgets('Standalone flavor retains Click and Payme payment UI', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: MathCityProScreen(
            googlePlayBuildOverride: false,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Payme va Click orqali xavfsiz to‘lov'), findsWidgets);
  });
}

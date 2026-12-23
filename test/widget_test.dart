import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/app/app.dart';
import 'package:mathcity_ai/app/router.dart';

void main() {
  setUp(() {
    appRouter.go('/');
  });

  testWidgets('MathCity AI app cold launch opens neutral age gate first',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    // Build MathCityApp within ProviderScope
    await tester.pumpWidget(
      const ProviderScope(
        child: MathCityApp(),
      ),
    );

    // Initial splash frame verification
    expect(find.text('Welcome to MathCity AI'), findsOneWidget);
    expect(find.text('Matematika va Kelajak Shahri'), findsOneWidget);

    // Advance timer past splash transition (1200ms delay in SplashScreen)
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // Neutral pre-auth age & region gate MUST appear before login/OAuth
    expect(find.text('Tug‘ilgan sana'), findsOneWidget);
    expect(find.text('Mamlakat / Hudud'), findsOneWidget);
    expect(find.text('Davom etish'), findsOneWidget);
    expect(find.text('Yana xush kelibsiz!'), findsNothing);
  });

  testWidgets('MathCity AI app routes passed age gate user to login',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'mc_age_gate_passed_v1': true,
      'mc_kids_guest_mode_v1': false,
      'mc_welcome_seen_v2': true,
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: MathCityApp(),
      ),
    );

    expect(find.text('Welcome to MathCity AI'), findsOneWidget);
    expect(find.text('Matematika va Kelajak Shahri'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // Login screen frame verification
    expect(find.text('Yana xush kelibsiz!'), findsOneWidget);
    expect(find.text('Kirish'), findsOneWidget);
  });
}

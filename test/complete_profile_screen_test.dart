import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mathcity_ai/features/auth/complete_profile_screen.dart';
import 'package:mathcity_ai/core/widgets/custom_button.dart';

void main() {
  group('MathCity AI Complete Profile Screen Tests', () {
    testWidgets(
        'CompleteProfileScreen renders header, username field, date selectors, and initial age badge',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: CompleteProfileScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Verify header
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Profilni to‘ldiring'), findsOneWidget);

      // Verify First Name, Last Name & Username inputs
      expect(find.text('Ism'), findsOneWidget);
      expect(find.text('Familiya'), findsOneWidget);
      expect(find.text('Foydalanuvchi nomi (Username)'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(3));

      // Verify date selectors
      expect(find.text('Tug‘ilgan sana'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<int>), findsNWidgets(3));

      // Verify action button
      expect(find.text('Davom etish'), findsOneWidget);
      expect(find.byType(CustomButton), findsOneWidget);
    });

    testWidgets(
        'Validates username input rules: too short error and invalid character warnings',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: CompleteProfileScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final usernameField = find.byType(TextField).last;

      // Enter short username (2 chars)
      await tester.enterText(usernameField, 'ab');
      await tester.pump(const Duration(milliseconds: 100));
      expect(
          find.text(
              'Foydalanuvchi nomi 3 dan 20 tagacha belgidan iborat bo‘lishi kerak.'),
          findsOneWidget);

      // Enter invalid character (e.g. space)
      await tester.enterText(usernameField, 'user name');
      await tester.pump(const Duration(milliseconds: 100));
      expect(
          find.text(
              'Faqat lotin harflari, raqamlar va pastki chiziq ruxsat etiladi.'),
          findsOneWidget);
    });

    testWidgets(
        'Starts with neutral blank DOB and displays parent guidance when age under 13 is selected',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: CompleteProfileScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Neutral age gate: no pre-filled age guidance before DOB is selected
      expect(find.text('Ota-onalar bilan birgalikda'), findsNothing);

      final dropdowns = find.byType(DropdownButtonFormField<int>);
      // Select Day: 15
      await tester.tap(dropdowns.at(0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('15').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Select Month: May
      await tester.tap(dropdowns.at(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('May').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // Select Year: currentYear - 10 (< 16)
      final childYear = '${DateTime.now().year - 10}';
      await tester.tap(dropdowns.at(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(childYear).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Ota-onalar bilan birgalikda'), findsNothing);
      expect(find.textContaining('Bolalar xavfsizligi'), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.textContaining('ota-ona roziligi'), findsOneWidget);
      expect(find.textContaining('Mehmon rejimidan'), findsOneWidget);
    });
  });
}

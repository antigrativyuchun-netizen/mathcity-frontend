import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/widgets/parental_gate_dialog.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';

void main() {
  test('RegionalConsentPolicy enforces minimum 16+ cloud account age', () {
    expect(RegionalConsentPolicy.consentAgeFor('US'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('GB'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('ES'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('IT'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('AT'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('FR'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('CZ'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('UZ'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('DE'), 16);
    expect(RegionalConsentPolicy.consentAgeFor('UNKNOWN'), 16);

    expect(RegionalConsentPolicy.statutoryConsentAgeFor('US'), 13);
    expect(RegionalConsentPolicy.statutoryConsentAgeFor('FR'), 15);
    expect(RegionalConsentPolicy.statutoryConsentAgeFor('UZ'), 16);

    expect(
      RegionalConsentPolicy.requiresParentalConsent(age: 15, countryCode: 'US'),
      isTrue,
    );
    expect(
      RegionalConsentPolicy.requiresParentalConsent(age: 15, countryCode: 'UZ'),
      isTrue,
    );
    expect(
      RegionalConsentPolicy.requiresParentalConsent(age: 16, countryCode: 'UZ'),
      isFalse,
    );
    expect(
      RegionalConsentPolicy.requiresParentalConsent(age: 17, countryCode: 'UZ'),
      isFalse,
    );
  });

  testWidgets('ParentalGateDialog rejects wrong answer and passes right answer',
      (tester) async {
    bool? outcome;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                outcome = await ParentalGateDialog.verifyIfMinor(
                  context,
                  age: 10,
                  isGuest: false,
                  parentalConsentRequired: true,
                );
              },
              child: const Text('Buy'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buy'));
    await tester.pumpAndSettle();
    expect(find.text('Ota-onalar tekshiruvi'), findsOneWidget);

    // Wrong answer regenerates challenge and keeps dialog open
    await tester.enterText(find.byKey(const Key('parental_gate_input')), '0');
    await tester.tap(find.byKey(const Key('parental_gate_submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Noto‘g‘ri javob'), findsOneWidget);
    expect(outcome, isNull);

    // Solve the displayed expression dynamically
    final exprFinder = find.textContaining('×');
    final exprText = tester.widget<Text>(exprFinder).data!;
    final match = RegExp(r'(\d+)\s*×\s*(\d+)\s*\+\s*(\d+)').firstMatch(exprText);
    expect(match, isNotNull);
    final answer = int.parse(match!.group(1)!) * int.parse(match.group(2)!) +
        int.parse(match.group(3)!);

    await tester.enterText(
        find.byKey(const Key('parental_gate_input')), '$answer');
    await tester.tap(find.byKey(const Key('parental_gate_submit')));
    await tester.pumpAndSettle();
    expect(outcome, isTrue);
  });

  testWidgets('ParentalGateDialog bypasses prompt for verified 18+ adults',
      (tester) async {
    bool? outcome;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                outcome = await ParentalGateDialog.verifyIfMinor(
                  context,
                  age: 22,
                  isGuest: false,
                  parentalConsentRequired: false,
                );
              },
              child: const Text('Buy'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buy'));
    await tester.pumpAndSettle();
    expect(find.text('Ota-onalar tekshiruvi'), findsNothing);
    expect(outcome, isTrue);
  });
}

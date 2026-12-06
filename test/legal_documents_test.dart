import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/legal/terms_of_service_screen.dart';

void main() {
  testWidgets('Terms screen switches between Uzbek, Russian, and English',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: TermsOfServiceScreen()),
    );

    expect(find.text('MathCity AI foydalanish shartlari'), findsNWidgets(2));

    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    expect(find.text('Условия использования MathCity AI'), findsNWidgets(2));
    expect(find.textContaining('Ответы AI могут содержать ошибки.'),
        findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('MathCity AI Terms of Service'), findsNWidgets(2));
    expect(
        find.textContaining('AI responses can be inaccurate.'), findsOneWidget);
  });
}

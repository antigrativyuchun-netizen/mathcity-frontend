import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'helpers/eligible_account.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/ai_teacher/teen_ziyo_tutor_screen.dart';
import 'package:mathcity_ai/features/ai_teacher/ziyo_tutor_screen.dart';

void main() {
  testWidgets('TeenZiyoTutorScreen exposes camera picker and renders cleanly at 390px',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    useEligibleAccount(container);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: TeenZiyoTutorScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('AI Ustoz • O‘smirlar'), findsOneWidget);
    expect(find.byIcon(Icons.camera_alt_rounded), findsOneWidget);
    expect(find.text('Kvadrat tenglamani yechish'), findsOneWidget);
  });

  testWidgets('ZiyoTutorScreen exposes image picker & MessageItem supports logId/feedback/retry',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    useEligibleAccount(container);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: ZiyoTutorScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byIcon(Icons.add_a_photo_rounded), findsOneWidget);

    bool retried = false;
    final msg = MessageItem(
      text: 'Test javob',
      isUser: false,
      logId: 'log_123',
      isError: true,
      onRetry: () => retried = true,
      imagePreviewBytes: Uint8List.fromList([1, 2, 3]),
    );
    final rated = msg.copyWith(feedback: 'UP');
    expect(rated.logId, 'log_123');
    expect(rated.feedback, 'UP');
    expect(rated.isError, true);
    rated.onRetry?.call();
    expect(retried, true);

    final reported = msg.copyWith(feedback: 'REPORTED');
    expect(reported.feedback, 'REPORTED');
    expect(find.byType(ZiyoTutorScreen), findsOneWidget);
  });
}

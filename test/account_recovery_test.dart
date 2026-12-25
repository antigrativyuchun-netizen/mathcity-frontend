import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/auth/auth_service.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';
import 'package:mathcity_ai/features/auth/account_recovery_screen.dart';

void main() {
  test(
      'Only a 403 recovery response carries a transient proof, never a session',
      () {
    final options = RequestOptions(path: '/auth/login');
    final proof = 'a' * 64;
    for (final status in [401, 403, 503]) {
      final result = AuthService.classifyAuthError(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response:
                Response(requestOptions: options, statusCode: status, data: {
              'error': {'code': 'REVERIFICATION_REQUIRED'},
              'recoveryProof': proof,
            }),
          ),
          fallbackCredentialMsg: 'denied',
          genericNetworkMsg: 'network');
      expect(result.recoveryProof, status == 403 ? proof : isNull);
      expect(result.token, isNull);
      expect(result.success, isFalse);
      expect(result.errorMessage, isNot(contains(proof)));
    }
  });

  Future<void> selectAge(WidgetTester tester, int age) async {
    final picker = tester
        .widget<ModernBirthDatePicker>(find.byType(ModernBirthDatePicker));
    picker.onDayChanged(1);
    picker.onMonthChanged(1);
    picker.onYearChanged(DateTime.now().year - age);
    tester
        .widget<DropdownButtonFormField<String>>(
            find.byType(DropdownButtonFormField<String>))
        .onChanged!('UZ');
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.text('Davom etish');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }

  for (final mode in Brightness.values) {
    testWidgets('Narrow $mode form keeps minors offline and allows guest',
        (tester) async {
      tester.view.physicalSize = const Size(320, 620);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int calls = 0;
      bool? guest;
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: mode),
          home: Builder(
              builder: (context) => TextButton(
                    onPressed: () async {
                      guest = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                              builder: (_) => AccountRecoveryScreen(
                                    submit: (date, region) async {
                                      calls++;
                                      return 'unexpected';
                                    },
                                  )));
                    },
                    child: const Text('open'),
                  ))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await submit(tester);
      expect(find.textContaining('hududingizni'), findsOneWidget);
      await selectAge(tester, 15);
      await submit(tester);
      expect(find.text(RegionalConsentPolicy.underAgeMessage), findsOneWidget);
      expect(find.textContaining('kamida 16'), findsNothing);
      expect(calls, 0);
      final button = find.text('Mehmon sifatida davom etish');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(guest, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('One request, pending receipt and support, no session',
      (tester) async {
    final wait = Completer<String>();
    var calls = 0;
    await tester.pumpWidget(
        MaterialApp(home: AccountRecoveryScreen(submit: (date, region) {
      calls++;
      expect(region, 'UZ');
      return wait.future;
    })));
    await selectAge(tester, 18);
    await submit(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(calls, 1);
    wait.complete('test-case');
    await tester.pumpAndSettle();
    expect(find.text('test-case'), findsOneWidget);
    expect(find.textContaining('hali ochilmadi'), findsOneWidget);
    expect(find.byType(ModernBirthDatePicker), findsNothing);
    await tester.ensureVisible(find.text('Yordam bilan bog‘lanish'));
    await tester.tap(find.text('Yordam bilan bog‘lanish'));
    await tester.pumpAndSettle();
    expect(find.textContaining('yubormang'), findsOneWidget);
  });

  testWidgets('Network failure allows retry, consumed proof requires login',
      (tester) async {
    int calls = 0;
    await tester.pumpWidget(
        MaterialApp(home: AccountRecoveryScreen(submit: (date, region) async {
      if (calls++ == 0) throw const FormatException();
      throw const ReviewExpired();
    })));
    await selectAge(tester, 18);
    await submit(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('tasdiqlanmadi'), findsOneWidget);
    await submit(tester);
    await tester.pumpAndSettle();
    expect(find.text('Kirishga qaytish'), findsOneWidget);
    expect(find.text('So‘rovingiz qabul qilindi'), findsNothing);
  });
}

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mathcity_ai/core/auth/auth_service.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/home/teen_home_screen.dart';
import 'package:mathcity_ai/core/widgets/coin_badge.dart';

void main() {
  test('Registration rejects null DOB and ages outside 16-120', () async {
    final now = DateTime.now();
    final noDob = await AuthService().register(
      name: 'No Dob',
      loginOrEmail: 'nodob_test',
      password: 'Password123',
      confirmPassword: 'Password123',
      dob: null,
    );
    expect(noDob.success, isFalse);

    for (final invalidAge in [5, 12, 15, 121]) {
      final dob = DateTime(now.year - invalidAge, now.month, now.day);
      final res = await AuthService().register(
        name: 'Invalid Age',
        loginOrEmail: 'invalid_$invalidAge',
        password: 'Password123',
        confirmPassword: 'Password123',
        dob: dob,
      );
      expect(res.success, isFalse);
      expect(res.isAgeDenied, isTrue);
    }
  });

  test('Registration allows eligible ages in DE: 16, 17, 18, 25, 60',
      () async {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({});
    final mockDio = Dio();
    mockDio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(Response(
          requestOptions: options,
          statusCode: 201,
          data: {
            'success': true,
            'data': {
              'token': 'test-token',
              'user': {
                'id': 'u-test',
                'email': 't@example.com',
                'displayName': 'Tester',
                'username': 'tester_age',
                'age': 18,
                'grade': 11,
                'mode': 'TEENS',
              },
            },
          },
        ));
      },
    ));
    AuthService.configureForTest(dio: mockDio, authRetryDelays: const []);
    addTearDown(() => AuthService.configureForTest(dio: null));

    for (final validAge in [16, 17, 18, 25, 60]) {
      final dob = DateTime(now.year - validAge, now.month, now.day);
      final res = await AuthService().register(
        name: 'Tester $validAge',
        loginOrEmail: 'tester_age_$validAge',
        countryCode: 'DE',
        acceptedTerms: true,
        password: 'Password123',
        confirmPassword: 'Password123',
        dob: dob,
      );
      expect(res.isAgeDenied, isFalse, reason: 'Age $validAge was rejected');
      expect(res.success, isTrue, reason: 'Age $validAge did not register');
    }
  });

  testWidgets(
      'CoinBadge displays yellow gold currency with official dollar coin (never stars)',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CoinBadge(count: 350),
        ),
      ),
    );

    expect(find.text('350'), findsOneWidget);
    expect(find.byType(CoinIcon), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNothing);
  });

  testWidgets('Kids Home Screen displays personalized dashboard and features',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: KidsHomeScreen(),
        ),
      ),
    );

    expect(find.text('Misollar ishlash'), findsOneWidget);
    expect(find.text('Reyting'), findsAtLeastNWidgets(1));
    expect(find.text('Uy qurish'), findsOneWidget);
    expect(find.text('Mashqlar'), findsAtLeastNWidgets(1));
  });

  testWidgets(
      'Teen Home Screen displays mature dark theme and high school math',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: TeenHomeScreen(),
        ),
      ),
    );

    expect(find.text('Kvadrat tenglamalar va Diskriminant'), findsOneWidget);
    expect(find.text('Reyting'), findsAtLeastNWidgets(1));
    expect(find.text('Ustoz AI'), findsAtLeastNWidgets(1));
  });
}

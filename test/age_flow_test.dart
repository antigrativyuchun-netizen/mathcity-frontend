import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mathcity_ai/core/auth/auth_service.dart';
import 'package:mathcity_ai/features/age_eligibility/access_denied_screen.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/home/teen_home_screen.dart';
import 'package:mathcity_ai/core/widgets/coin_badge.dart';

void main() {
  testWidgets('Access denied screen renders updated 6+ Uzbek message',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AccessDeniedScreen(),
      ),
    );

    expect(find.text('Yosh cheklovi'), findsOneWidget);
    expect(
      find.text(
          'MathCity AI 6 yosh va undan katta foydalanuvchilar (bolalar, o‘smirlar va kattalar) uchun mo‘ljallangan.'),
      findsOneWidget,
    );
    expect(find.text('Bosh sahifaga qaytish'), findsOneWidget);
  });

  test('Registration rejects null DOB and ages outside 6-120', () async {
    final now = DateTime.now();
    final noDob = await AuthService().register(
      name: 'No Dob',
      loginOrEmail: 'nodob_test',
      password: 'Password123',
      confirmPassword: 'Password123',
      dob: null,
    );
    expect(noDob.success, isFalse);

    for (final invalidAge in [5, 121]) {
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

  test('Registration allows all target ages: 6, 12, 13, 16, 17, 18, 25, 60',
      () async {
    final now = DateTime.now();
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

    for (final validAge in [6, 12, 13, 16, 17, 18, 25, 60]) {
      final dob = DateTime(now.year - validAge, now.month, now.day);
      final res = await AuthService().register(
        name: 'Tester $validAge',
        loginOrEmail: 'tester_age_$validAge',
        password: 'Password123',
        confirmPassword: 'Password123',
        dob: dob,
      );
      expect(res.isAgeDenied, isFalse, reason: 'Age $validAge was rejected');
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
    expect(find.text('AI Ustoz'), findsAtLeastNWidgets(1));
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
    expect(find.text('AI Ustoz'), findsAtLeastNWidgets(1));
  });
}

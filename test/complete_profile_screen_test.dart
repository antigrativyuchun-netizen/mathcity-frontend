import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';
import 'package:mathcity_ai/features/auth/complete_profile_screen.dart';
import 'package:mathcity_ai/core/widgets/custom_button.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MathCity AI Complete Profile Screen Tests', () {
    for (final username in ['new_user', 'new.user']) {
      testWidgets(
          'Pending profile keeps the registered login $username and can sign out',
          (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        FlutterSecureStorage.setMockInitialValues({});
        AccountAccess.accept(AgeCheckResult(
          outcome: AgeCheckOutcome.allowedForAccount,
          dateOfBirth: DateTime(1990, 1, 1),
          countryCode: 'UZ',
        ));
        AccountAccess.authenticated(profileCompleted: false);
        addTearDown(AccountAccess.close);
        final container = ProviderContainer();
        addTearDown(container.dispose);
        container.read(studentProvider.notifier).setStudentForTest(
              StudentModel.fromJson({
                'id': 'new-account',
                'username': username,
                'displayName': 'Ali',
                'dateOfBirth': '1990-01-01',
                'profileCompleted': false,
              }),
            );
        final api = ApiClient()..setAuthToken('test-access');
        addTearDown(api.clearAuthToken);
        final requests = <RequestOptions>[];
        final stub = InterceptorsWrapper(onRequest: (options, handler) {
          requests.add(options);
          // A failed submission leaves the pending screen open for logout.
          handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'success': options.path != '/auth/complete-profile',
              'available': false,
              'error': 'Profilni saqlab bo‘lmadi.',
            },
          ));
        });
        api.dio.interceptors.add(stub);
        addTearDown(() => api.dio.interceptors.remove(stub));
        final router = GoRouter(routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const CompleteProfileScreen(),
          ),
          GoRoute(path: '/login', builder: (_, __) => const Text('Kirish')),
        ]);
        addTearDown(router.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text(username), findsOneWidget);
        expect(requests, isEmpty);

        final field = find.byType(TextField).last;
        await tester.enterText(field, 'taken_name');
        await tester.pump(const Duration(milliseconds: 500));
        expect(requests.single.path, '/auth/username-available');
        expect(requests.single.queryParameters['username'], 'taken_name');
        await tester.enterText(field, username);
        await tester.pump(const Duration(milliseconds: 500));
        expect(requests, hasLength(1));

        await tester.tap(find.text('Davom etish'));
        await tester.pumpAndSettle();
        expect(requests.last.path, '/auth/complete-profile');
        expect(requests.last.data as Map, isNot(contains('username')));
        await tester.tap(find.text('Hisobdan chiqish'));
        await tester.pumpAndSettle();
        expect(find.text('Kirish'), findsOneWidget);
        expect(AccountAccess.eligible, isFalse);
        expect(container.read(studentProvider).student, isNull);
        expect(api.authToken, isNull);
      });
    }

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
        'Starts with neutral blank DOB and keeps threshold private when age under 13 is selected',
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
      expect(find.textContaining('kamida'), findsNothing);
      expect(find.textContaining('mehmon rejimida'), findsOneWidget);
    });
  });
}

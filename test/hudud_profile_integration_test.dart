import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mathcity_ai/app/router.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';
import 'package:mathcity_ai/features/profile/hudud_session_provider.dart';
import 'package:mathcity_ai/features/profile/profile_screen.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:mathcity_hudud/mathcity_hudud.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path.contains('/weekly-activity')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': {'week': []},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (options.path.contains('/support/unread')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': {'unreadCount': 0},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (options.path.contains('/me') && options.method == 'DELETE') {
      return ResponseBody.fromString(
        jsonEncode({'success': true}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': {}}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

StudentModel _buildStudent({
  required String id,
  String? dateOfBirth = '2000-05-10',
  String? countryCode = 'UZ',
  bool isGuest = false,
  bool profileCompleted = true,
  bool needsAgeReverification = false,
  bool parentalConsentRequired = false,
  String parentalConsentStatus = 'NOT_REQUIRED',
  int age = 26,
}) {
  return StudentModel(
    id: id,
    email: '$id@example.test',
    displayName: 'Test User $id',
    username: 'user_$id',
    dateOfBirth: dateOfBirth,
    countryCode: countryCode,
    profileCompleted: profileCompleted,
    needsAgeReverification: needsAgeReverification,
    parentalConsentRequired: parentalConsentRequired,
    parentalConsentStatus: parentalConsentStatus,
    isGuest: isGuest,
    age: age,
    mode: 'TEEN',
    grade: 11,
    coinBalance: 50,
    totalXP: 120,
    level: 2,
    cityLevel: 1,
    subscription: SubscriptionModel(
      status: 'FREE_TRIAL_ACTIVE',
      trialDaysRemaining: 30,
      isProActive: false,
      planName: 'MathCity Free',
      priceMonthlyUzs: 52000,
    ),
  );
}

void _signInAccountAccess({
  DateTime? dob,
  String countryCode = 'UZ',
  bool profileCompleted = true,
}) {
  AccountAccess.close();
  ApiClient.setGuestMode(false);
  GuestSessionManager.instance.endSession();
  ApiClient().setAuthToken('test-session-token');
  final ageResult = AgeCheckResult(
    outcome: AgeCheckOutcome.allowedForAccount,
    dateOfBirth: dob ?? DateTime(2000, 5, 10),
    countryCode: countryCode,
  );
  AccountAccess.accept(ageResult);
  AccountAccess.authenticated(profileCompleted: profileCompleted);
}

void main() {
  late HttpClientAdapter originalAdapter;
  late _RecordingAdapter recordingAdapter;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
    SharedPreferences.setMockInitialValues({});
    recordingAdapter = _RecordingAdapter();
    originalAdapter = ApiClient().dio.httpClientAdapter;
    ApiClient().dio.httpClientAdapter = recordingAdapter;
    AccountAccess.close();
    ApiClient.setGuestMode(false);
    GuestSessionManager.instance.endSession();
  });

  tearDown(() {
    ApiClient().dio.httpClientAdapter = originalAdapter;
    AccountAccess.close();
    ApiClient.setGuestMode(false);
    GuestSessionManager.instance.endSession();
  });

  group('Hudud eligibility gate (fail-closed UZ 18+)', () {
    final refNow = DateTime(2026, 12, 27);

    test('allows only verified UZ 18+ signed-in completed adult', () {
      final adultUz = _buildStudent(
        id: 'adult_uz_1',
        dateOfBirth: '2008-12-27',
        countryCode: 'UZ',
        age: 18,
      );
      expect(
        isHududEligible(
          studentState: StudentState(student: adultUz),
          isGuestModeActive: false,
          isAccountSignedIn: true,
          isProfilePending: false,
          now: refNow,
        ),
        isTrue,
      );
    });

    test(
      'blocks 17-year-old UZ, unknown DOB, non-UZ, guest, and signed-out',
      () {
        final uz17 = _buildStudent(
          id: 'uz_17',
          dateOfBirth: '2008-12-28',
          countryCode: 'UZ',
          age: 17,
        );
        final unknownDob = _buildStudent(
          id: 'unknown_dob',
          dateOfBirth: null,
          countryCode: 'UZ',
          age: 20,
        );
        final nonUz = _buildStudent(
          id: 'adult_de',
          dateOfBirth: '1995-03-15',
          countryCode: 'DE',
          age: 31,
        );
        final unknownCountry = _buildStudent(
          id: 'no_country',
          dateOfBirth: '1995-03-15',
          countryCode: null,
          age: 31,
        );
        final guest = _buildStudent(
          id: 'local_guest',
          dateOfBirth: '1995-03-15',
          countryCode: 'UZ',
          isGuest: true,
          age: 31,
        );
        final reverif = _buildStudent(
          id: 'reverify_user',
          dateOfBirth: '1995-03-15',
          countryCode: 'UZ',
          needsAgeReverification: true,
          age: 31,
        );
        final incomplete = _buildStudent(
          id: 'incomplete_user',
          dateOfBirth: '1995-03-15',
          countryCode: 'UZ',
          profileCompleted: false,
          age: 31,
        );

        for (final student in [
          uz17,
          unknownDob,
          nonUz,
          unknownCountry,
          guest,
          reverif,
          incomplete,
        ]) {
          expect(
            isHududEligible(
              studentState: StudentState(student: student),
              isGuestModeActive: false,
              isAccountSignedIn: true,
              isProfilePending: false,
              now: refNow,
            ),
            isFalse,
            reason: 'Expected ${student.id} to be blocked',
          );
        }

        final adultUz = _buildStudent(id: 'adult_ok');
        expect(
          isHududEligible(
            studentState: StudentState(student: adultUz),
            isGuestModeActive: true,
            isAccountSignedIn: true,
            isProfilePending: false,
            now: refNow,
          ),
          isFalse,
        );
        expect(
          isHududEligible(
            studentState: StudentState(student: adultUz),
            isGuestModeActive: false,
            isAccountSignedIn: false,
            isProfilePending: false,
            now: refNow,
          ),
          isFalse,
        );
        expect(
          isHududEligible(
            studentState: StudentState(student: adultUz),
            isGuestModeActive: false,
            isAccountSignedIn: true,
            isProfilePending: true,
            now: refNow,
          ),
          isFalse,
        );
      },
    );

    test('GoRouter exposes no direct /hudud bypass route', () {
      final paths = <String>[];
      void collect(List<RouteBase> routes) {
        for (final r in routes) {
          if (r is GoRoute) {
            paths.add(r.path);
            collect(r.routes);
          } else if (r is StatefulShellRoute) {
            for (final b in r.branches) {
              collect(b.routes);
            }
          }
        }
      }

      collect(appRouter.configuration.routes);
      expect(paths.any((p) => p.toLowerCase().contains('hudud')), isFalse);
    });
  });

  group('ProfileScreen Hududim end-to-end integration', () {
    Future<void> pumpFrames(
      WidgetTester tester, {
      int count = 6,
      Duration step = const Duration(milliseconds: 60),
    }) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(step);
      }
    }

    Future<ProviderContainer> mountProfile(
      WidgetTester tester, {
      required StudentModel? student,
      bool signIn = true,
      Size size = const Size(390, 844),
      double textScale = 1.0,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      if (signIn && student != null && !student.isGuest) {
        _signInAccountAccess();
      } else if (student != null && student.isGuest) {
        ApiClient.setGuestMode(true);
      }

      final container = ProviderContainer();
      addTearDown(container.dispose);

      if (student != null) {
        container.read(studentProvider.notifier).setStudentForTest(student);
      }
      container.read(themeModeProvider.notifier).setThemeMode(themeMode);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: true,
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
            home: const ProfileScreen(),
          ),
        ),
      );
      await pumpFrames(tester, count: 8);
      return container;
    }

    testWidgets('hides Hududim for 17yo UZ, unknown DOB, and Guest Mode', (
      tester,
    ) async {
      for (final student in [
        _buildStudent(id: 'uz17', dateOfBirth: '2009-05-10', age: 17),
        _buildStudent(id: 'nodob', dateOfBirth: null, age: 22),
        _buildStudent(id: 'guest', isGuest: true, age: 25),
      ]) {
        final container = await mountProfile(
          tester,
          student: student,
          signIn: !student.isGuest,
        );
        expect(find.byKey(const Key('profile_hudud_section')), findsNothing);
        expect(find.text('Hududim'), findsNothing);
        expect(container.read(hududSessionProvider).session, isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpFrames(tester);
      }
    });

    testWidgets(
      'UZ 18+ full picker flow, Cyrillic search, parent reset, custom name, cancel, clear, reopen persistence, zero network/disk/log leak',
      (tester) async {
        final debugLogs = <String>[];
        final origDebugPrint = debugPrint;
        debugPrint = (String? msg, {int? wrapWidth}) {
          if (msg != null) debugLogs.add(msg);
        };
        try {
          final adult = _buildStudent(
            id: 'adult_uz_e2e',
            dateOfBirth: '1998-04-12',
            countryCode: 'UZ',
            age: 28,
          );
          final container = await mountProfile(tester, student: adult);
          // Clear initial ProfileScreen weekly-activity/unread requests.
          recordingAdapter.requests.clear();
          debugLogs.clear();

          // Single Hududim tile visible.
          expect(
              find.byKey(const Key('profile_hudud_section')), findsOneWidget);
          expect(find.byKey(const ValueKey('open')), findsOneWidget);
          expect(find.text('Hududim'), findsOneWidget);

          // Open picker.
          await tester.ensureVisible(find.byKey(const ValueKey('open')));
          await pumpFrames(tester);
          await tester.tap(find.byKey(const ValueKey('open')));
          await tester.runAsync(() => HududCatalog.load());
          await pumpFrames(tester, count: 10);

          expect(find.text('Hududingizni tanlang'), findsOneWidget);
          expect(
            find.text('Tanlovingiz faqat shu qurilmada qoladi.'),
            findsOneWidget,
          );

          // Dependent fields stay locked until parent selected.
          await tester.tap(find.byKey(const ValueKey('field1')));
          await pumpFrames(tester);
          expect(find.byKey(const ValueKey('search')), findsNothing);

          // 1. Select Samarqand viloyati using Cyrillic search.
          await tester.tap(find.byKey(const ValueKey('field0')));
          await pumpFrames(tester);
          await tester.enterText(
            find.byKey(const ValueKey('search')),
            'Самарқанд',
          );
          await pumpFrames(tester);
          await tester.tap(find.text('Samarqand viloyati'));
          await pumpFrames(tester);

          // 2. Select Urgut tumani.
          await tester.tap(find.byKey(const ValueKey('field1')));
          await pumpFrames(tester);
          await tester.enterText(find.byKey(const ValueKey('search')), 'Urgut');
          await pumpFrames(tester);
          await tester.tap(find.text('Urgut tumani'));
          await pumpFrames(tester);

          // 3. Search Ipak yo'li with ASCII apostrophe and verify Urgut has 116 items.
          await tester.tap(find.byKey(const ValueKey('field2')));
          await pumpFrames(tester);
          await tester.enterText(
            find.byKey(const ValueKey('search')),
            "Ipak yo'li",
          );
          await pumpFrames(tester);
          await tester.tap(find.text('Ipak yo‘li'));
          await pumpFrames(tester);

          // Confirm selection.
          await tester.ensureVisible(find.byKey(const ValueKey('confirm')));
          await pumpFrames(tester);
          await tester.tap(find.byKey(const ValueKey('confirm')));
          await pumpFrames(tester, count: 8);

          final choice = container.read(hududSessionProvider).session?.choice;
          expect(choice, isNotNull);
          expect(
            choice!.label,
            'Samarqand viloyati · Urgut tumani · Ipak yo‘li',
          );
          expect(choice.district.mahallas.length, 116);
          expect(
            find.text('Samarqand viloyati · Urgut tumani · Ipak yo‘li'),
            findsOneWidget,
          );

          // Close and reopen ProfileScreen in the same ProviderContainer -> choice stays in RAM!
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const MaterialApp(home: Scaffold(body: Text('Other tab'))),
            ),
          );
          await pumpFrames(tester);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                builder: (context, child) => MediaQuery(
                  data:
                      MediaQuery.of(context).copyWith(disableAnimations: true),
                  child: child!,
                ),
                home: const ProfileScreen(),
              ),
            ),
          );
          await pumpFrames(tester, count: 8);
          expect(
            find.text('Samarqand viloyati · Urgut tumani · Ipak yo‘li'),
            findsOneWidget,
          );
          recordingAdapter.requests.clear();

          // Reopen picker, change region -> district & mahalla must clear; Keyinroq preserves old choice.
          await tester.ensureVisible(find.byKey(const ValueKey('open')));
          await pumpFrames(tester);
          await tester.tap(find.byKey(const ValueKey('open')));
          await pumpFrames(tester, count: 8);
          await tester.tap(find.byKey(const ValueKey('field0')));
          await pumpFrames(tester);
          await tester.enterText(
            find.byKey(const ValueKey('search')),
            'Toshkent',
          );
          await pumpFrames(tester);
          await tester.tap(find.text('Toshkent shahri'));
          await pumpFrames(tester);
          expect(find.text('Urgut tumani'), findsNothing);
          expect(find.text('Ipak yo‘li'), findsNothing);

          // Cancel via Keyinroq -> previous confirmed choice remains intact.
          await tester.ensureVisible(find.byKey(const ValueKey('skip')));
          await pumpFrames(tester);
          await tester.tap(find.byKey(const ValueKey('skip')));
          await pumpFrames(tester, count: 8);
          expect(
            container.read(hududSessionProvider).session?.choice?.label,
            'Samarqand viloyati · Urgut tumani · Ipak yo‘li',
          );

          // Reopen and test invalid custom input rejection + valid custom name (no ID).
          await tester.ensureVisible(find.byKey(const ValueKey('open')));
          await pumpFrames(tester);
          await tester.tap(find.byKey(const ValueKey('open')));
          await pumpFrames(tester, count: 8);
          await tester.tap(find.byKey(const ValueKey('field2')));
          await pumpFrames(tester);
          await tester.tap(find.byKey(const ValueKey('custom')));
          await pumpFrames(tester);

          // Reject phone/street input.
          await tester.enterText(
            find.byKey(const ValueKey('search')),
            'Navoiy kocha 12345',
          );
          await pumpFrames(tester);
          await tester.tap(find.text('Tanlash'));
          await pumpFrames(tester);
          expect(
            find.text(
              'Faqat mahalla nomini yozing. Uy yoki telefon raqamini kiritmang.',
            ),
            findsOneWidget,
          );

          // Accept valid custom mahalla name.
          await tester.enterText(
            find.byKey(const ValueKey('search')),
            'Yangi Bogzor MFY',
          );
          await pumpFrames(tester);
          await tester.tap(find.text('Tanlash'));
          await pumpFrames(tester);
          await tester.ensureVisible(find.byKey(const ValueKey('confirm')));
          await pumpFrames(tester);
          await tester.tap(find.byKey(const ValueKey('confirm')));
          await pumpFrames(tester, count: 8);

          final customChoice =
              container.read(hududSessionProvider).session?.choice;
          expect(customChoice, isNotNull);
          expect(customChoice!.mahalla.isCustom, isTrue);
          expect(customChoice.mahalla.id, isNull);
          expect(customChoice.mahalla.name, 'Yangi Bogzor MFY');

          // Clear via tile delete icon resets confirmed choice.
          await tester.tap(find.byTooltip('Tanlovni o‘chirish'));
          await pumpFrames(tester);
          expect(container.read(hududSessionProvider).session?.choice, isNull);
          expect(find.text('O‘zbekiston · Ixtiyoriy'), findsOneWidget);

          // Privacy assertions: ZERO network calls, ZERO disk writes, ZERO logs containing hudud data!
          expect(recordingAdapter.requests, isEmpty);
          final prefs = await SharedPreferences.getInstance();
          for (final key in prefs.getKeys()) {
            final val = prefs.get(key)?.toString() ?? '';
            expect(key.toLowerCase(), isNot(contains('hudud')));
            expect(val, isNot(contains('Samarqand')));
            expect(val, isNot(contains('Urgut')));
            expect(val, isNot(contains('Ipak')));
            expect(val, isNot(contains('Yangi Bogzor')));
          }
          final allLogs = debugLogs.join('\n');
          expect(allLogs, isNot(contains('Samarqand')));
          expect(allLogs, isNot(contains('Urgut')));
          expect(allLogs, isNot(contains('Ipak')));
          expect(allLogs, isNot(contains('Yangi Bogzor')));
        } finally {
          debugPrint = origDebugPrint;
        }
      },
    );

    testWidgets(
      'logout & deleteAccount while picker is open close picker, clear session, and isolate next account/re-login',
      (tester) async {
        final accountA = _buildStudent(
          id: 'adult_a',
          dateOfBirth: '1996-01-01',
          countryCode: 'UZ',
          age: 30,
        );
        final container = await mountProfile(tester, student: accountA);
        final sessionA = container.read(hududSessionProvider).session!;

        // Open picker and open region sheet on top of it.
        await tester.ensureVisible(find.byKey(const ValueKey('open')));
        await pumpFrames(tester);
        await tester.tap(find.byKey(const ValueKey('open')));
        await tester.runAsync(() => HududCatalog.load());
        await pumpFrames(tester, count: 10);
        expect(find.byType(HududPage), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('field0')));
        await pumpFrames(tester);
        expect(find.text('Samarqand viloyati'), findsOneWidget);

        // Trigger logout while picker + bottom sheet are open!
        await tester.runAsync(
          () => container.read(studentProvider.notifier).logout(),
        );
        await pumpFrames(tester, count: 10);

        // Picker and bottom sheet must be closed, session cleared & retired.
        expect(find.byType(HududPage), findsNothing);
        expect(find.text('Samarqand viloyati'), findsNothing);
        expect(container.read(hududSessionProvider).session, isNull);
        expect(sessionA.choice, isNull);

        // Switch to Account B -> brand-new empty HududSession (no leak from A).
        _signInAccountAccess(dob: DateTime(1994, 8, 20), countryCode: 'UZ');
        final accountB = _buildStudent(
          id: 'adult_b',
          dateOfBirth: '1994-08-20',
          countryCode: 'UZ',
          age: 32,
        );
        container.read(studentProvider.notifier).setStudentForTest(accountB);
        await pumpFrames(tester, count: 8);

        final sessionB = container.read(hududSessionProvider).session;
        expect(sessionB, isNotNull);
        expect(identical(sessionB, sessionA), isFalse);
        expect(sessionB!.choice, isNull);

        // Select a value for Account B, then trigger deleteAccountConfirm while picker is open.
        await tester.ensureVisible(find.byKey(const ValueKey('open')));
        await pumpFrames(tester);
        await tester.tap(find.byKey(const ValueKey('open')));
        await pumpFrames(tester, count: 8);
        await tester.tap(find.byKey(const ValueKey('field0')));
        await pumpFrames(tester);
        await tester.enterText(
          find.byKey(const ValueKey('search')),
          'Toshkent',
        );
        await pumpFrames(tester);
        await tester.tap(find.text('Toshkent shahri'));
        await pumpFrames(tester);
        await tester.tap(find.byKey(const ValueKey('field1')));
        await pumpFrames(tester);
        await tester.enterText(
          find.byKey(const ValueKey('search')),
          'Chilonzor',
        );
        await pumpFrames(tester);
        await tester.tap(find.text('Chilonzor tumani'));
        await pumpFrames(tester);
        await tester.tap(find.byKey(const ValueKey('field2')));
        await pumpFrames(tester);
        await tester.enterText(find.byKey(const ValueKey('search')), 'Al');
        await pumpFrames(tester);
        await tester.tap(find.byIcon(Icons.home_outlined).first);
        await pumpFrames(tester);
        await tester.ensureVisible(find.byKey(const ValueKey('confirm')));
        await pumpFrames(tester);
        await tester.tap(find.byKey(const ValueKey('confirm')));
        await pumpFrames(tester, count: 8);
        expect(sessionB.choice, isNotNull);

        // Re-open picker and invoke account deletion while picker is open.
        await tester.ensureVisible(find.byKey(const ValueKey('open')));
        await pumpFrames(tester);
        await tester.tap(find.byKey(const ValueKey('open')));
        await pumpFrames(tester, count: 8);
        expect(find.byType(HududPage), findsOneWidget);

        await tester.runAsync(
          () => container
              .read(studentProvider.notifier)
              .deleteAccountConfirm(username: accountB.username),
        );
        await pumpFrames(tester, count: 10);

        expect(find.byType(HududPage), findsNothing);
        expect(container.read(hududSessionProvider).session, isNull);

        // Re-login Account A -> starts with brand-new empty session (RAM-only).
        _signInAccountAccess(dob: DateTime(1996, 1, 1), countryCode: 'UZ');
        container.read(studentProvider.notifier).setStudentForTest(accountA);
        await pumpFrames(tester, count: 8);
        final sessionA2 = container.read(hududSessionProvider).session;
        expect(sessionA2, isNotNull);
        expect(identical(sessionA2, sessionA), isFalse);
        expect(identical(sessionA2, sessionB), isFalse);
        expect(sessionA2!.choice, isNull);
      },
    );

    testWidgets(
      'small screen 320x568 + 1.5x text scale + keyboard + dark & light theme renders without overflow',
      (tester) async {
        final adult = _buildStudent(
          id: 'adult_small_screen',
          dateOfBirth: '1992-07-04',
          countryCode: 'UZ',
          age: 34,
        );
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          // 1. Full ProfileScreen at compact 320x568 (1.0x) in light & dark mode.
          await mountProfile(
            tester,
            student: adult,
            size: const Size(320, 568),
            textScale: 1.0,
            themeMode: mode,
          );
          expect(
              find.byKey(const Key('profile_hudud_section')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await pumpFrames(tester);

          // 2. HududProfileSection + HududPage + ChoiceSheet with keyboard at 320x568 & 1.5x text scale.
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          _signInAccountAccess();
          final container = ProviderContainer();
          addTearDown(container.dispose);
          container.read(studentProvider.notifier).setStudentForTest(adult);
          container.read(themeModeProvider.notifier).setThemeMode(mode);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: mode,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    disableAnimations: true,
                    textScaler: const TextScaler.linear(1.5),
                    viewInsets: const EdgeInsets.only(bottom: 220),
                  ),
                  child: child!,
                ),
                home: const Scaffold(
                  body: SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: HududProfileSection(),
                  ),
                ),
              ),
            ),
          );
          await pumpFrames(tester);
          expect(find.byKey(const ValueKey('open')), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('open')));
          await tester.runAsync(() => HududCatalog.load());
          await pumpFrames(tester, count: 8);
          expect(find.byType(HududPage), findsOneWidget);
          await tester.ensureVisible(find.byKey(const ValueKey('field0')));
          await pumpFrames(tester);
          await tester.tap(find.byKey(const ValueKey('field0')));
          await pumpFrames(tester);
          expect(find.byKey(const ValueKey('search')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await pumpFrames(tester);
        }
      },
    );
  });
}

import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/session/authenticated_session_manager.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/core/widgets/neutral_age_check_dialog.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';

class _RecordingAdapter implements HttpClientAdapter {
  final List<String> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add('${options.method} ${options.path}');
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': {}}),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    GuestSessionManager.instance.endSession();
    ApiClient.setGuestMode(false);
  });

  group('GuestSessionManager (ephemeral in-memory only)', () {
    test('creates fresh guest without saving anything to SharedPreferences',
        () async {
      SharedPreferences.setMockInitialValues({});
      final notifier = StudentNotifier();
      notifier.enterGuestMode();

      expect(notifier.state.isGuest, isTrue);
      expect(notifier.state.isAuthenticated, isFalse);
      expect(GuestSessionManager.instance.isActive, isTrue);
      expect(ApiClient.isGuestModeActive, isTrue);

      // Update coins, XP, and lesson completion in-session
      notifier.updateCoins(25);
      notifier.updateXP(100);
      notifier.markLessonCompleted(
        lessonId: 'lesson-guest-1',
        rewardCoins: 10,
        rewardXP: 50,
      );

      expect(notifier.state.student!.coinBalance, 35);
      expect(notifier.state.student!.totalXP, 150);
      expect(
        GuestSessionManager.instance.completedLessons.contains('lesson-guest-1'),
        isTrue,
      );

      // SharedPreferences MUST remain completely empty for guest users
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);

      // Clearing guest session simulates app restart
      GuestSessionManager.instance.endSession();
      expect(GuestSessionManager.instance.isActive, isFalse);
      expect(GuestSessionManager.instance.completedLessons, isEmpty);
      expect(GuestSessionManager.instance.aiMessages, isEmpty);
      notifier.dispose();
    });

    test('computes local math tutor replies for guest users cleanly', () {
      final gsm = GuestSessionManager.instance;
      gsm.startSession();
      expect(gsm.buildLocalTutorReply('12 * 8'), contains('96'));
      expect(gsm.buildLocalTutorReply('x + 5 = 12'), contains('x = 7'));
      expect(gsm.buildLocalTutorReply('2x + 3 = 11'), contains('x = 4'));
      expect(gsm.buildLocalTutorReply('200 ning 15%'), contains('30'));
      expect(gsm.buildLocalTutorReply('√81'), contains('9'));
      expect(gsm.buildLocalTutorReply('2^5'), contains('32'));
      expect(gsm.buildLocalTutorReply("6 qo'shish 7"), contains('13'));
      expect(gsm.buildLocalTutorReply('', hasImage: true), contains('OCR'));
      expect(gsm.buildLocalTutorReply('', hasVoice: true), contains('yuborilmadi'));
      expect(gsm.buildLocalTutorReply('kasr nima?'), contains('surat'));
    });

    test('GuestLocalLessons ships full 411-lesson offline bundle with verified answer keys',
        () async {
      await GuestLocalLessons.ensureLoaded();
      expect(GuestLocalLessons.isFullBundleLoaded, isTrue);
      expect(GuestLocalLessons.loadedModuleCount, 26);
      expect(GuestLocalLessons.loadedLessonCount, 411);
      expect(GuestLocalLessons.loadedQuestionCount, 6299);

      for (final id in ['lesson-g1-01', 'lesson-g2-01', 'lesson-g5-01', 'lesson-g11-01']) {
        final bundle = GuestLocalLessons.resolve(id);
        expect(bundle.questions, isNotEmpty, reason: 'Empty quiz for $id');
        for (final q in bundle.questions) {
          final opts = List<String>.from(q['options'] as List);
          final ans = q['correctAnswer']?.toString() ?? '';
          expect(opts.length, greaterThanOrEqualTo(2));
          expect(opts, contains(ans), reason: 'Answer missing from options in $id/${q['id']}');
        }
      }
    });

    test('offline lesson notes, examples and course grades use the curriculum', () async {
      await GuestLocalLessons.ensureLoaded();
      final notes = GuestLocalLessons.resolve('lesson-g1-01').lesson.keyPoints;
      expect(notes, hasLength(3));
      expect(notes.first, startsWith('Narsalarni shakli'));
      expect(GuestLocalLessons.resolve('lesson-k4-01').lesson.grade, 4);
      expect(GuestLocalLessons.resolve('lesson-t8-01').lesson.grade, 8);
      for (var grade = 1; grade <= 11; grade++) {
        for (final module in GuestLocalLessons.modulesForGrade(grade)) {
          for (final lesson in GuestLocalLessons.lessonsForModule(module.id)) {
            expect(lesson.courseId, startsWith('course-g$grade-'));
            expect(lesson.miniExample, isNotEmpty);
            for (final point in lesson.keyPoints) {
              expect(point, isNot(startsWith('["')));
            }
          }
        }
      }
    });

    test('offline navigation reaches every bundled grade and lesson exactly once', () async {
      await GuestLocalLessons.ensureLoaded();
      final visited = <String>{};
      var questionCount = 0;
      for (var grade = 1; grade <= 11; grade++) {
        final modules = GuestLocalLessons.modulesForGrade(grade);
        expect(modules, isNotEmpty, reason: 'No modules for grade $grade');
        for (final module in modules) {
          final lessons = GuestLocalLessons.lessonsForModule(module.id);
          expect(lessons.length, module.lessonCount);
          questionCount += module.questionCount;
          expect(lessons, isNotEmpty);
          for (final lesson in lessons) {
            expect(lesson.grade, grade);
            expect(visited.add(lesson.id), isTrue);
          }
        }
        final first = GuestLocalLessons.lessonsForModule(modules.first.id).first;
        final results = GuestLocalLessons.search(grade, first.title);
        expect(results.map((item) => item['id']), contains(first.id));
      }
      expect(visited, hasLength(411));
      expect(questionCount, 6299);
    });

    test('RegionalConsentPolicy enforces 16+ cloud account minimum across all regions', () {
      expect(RegionalConsentPolicy.consentAgeFor('US'), 16);
      expect(RegionalConsentPolicy.consentAgeFor('GB'), 16);
      expect(RegionalConsentPolicy.consentAgeFor('ES'), 16);
      expect(RegionalConsentPolicy.consentAgeFor('IT'), 16);
      expect(RegionalConsentPolicy.consentAgeFor('FR'), 16);
      expect(RegionalConsentPolicy.consentAgeFor('DE'), 16);
      expect(RegionalConsentPolicy.consentAgeFor('UZ'), 16);
      expect(RegionalConsentPolicy.consentAgeFor('OTHER'), 16);

      expect(
        RegionalConsentPolicy.requiresParentalConsent(age: 12, countryCode: 'US'),
        isTrue,
      );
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

    testWidgets('NeutralAgeCheckDialog routes under-consent minors to Guest Mode',
        (tester) async {
      AgeCheckOutcome? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  captured = await NeutralAgeCheckDialog.show(context);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Neutral blank state
      expect(find.text('Kun'), findsOneWidget);
      expect(find.text('Oy'), findsOneWidget);
      expect(find.text('Yil'), findsOneWidget);

      await tester.tap(find.byKey(const Key('age_check_day')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('age_check_month')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yanvar').last);
      await tester.pumpAndSettle();

      final childYear = '${DateTime.now().year - 10}';
      await tester.tap(find.byKey(const Key('age_check_year')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(childYear),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text(childYear).last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('age_check_continue')));
      await tester.pumpAndSettle();

      // Exact Uzbek under-16 refusal message and NO auto-Guest Mode redirect
      expect(find.text(RegionalConsentPolicy.underAgeMessage), findsOneWidget);
      expect(captured, isNull);
      final guestBtn = find.byKey(const Key('age_check_guest_button'));
      expect(guestBtn, findsOneWidget);
      await tester.ensureVisible(guestBtn);
      await tester.tap(guestBtn);
      await tester.pumpAndSettle();
      expect(captured, AgeCheckOutcome.useGuestMode);
    });

    test('blocks guest cloud reads and writes, keeps explicit auth and signed-out public reads',
        () async {
      final api = ApiClient();
      final prevAdapter = api.dio.httpClientAdapter;
      final adapter = _RecordingAdapter();
      api.dio.httpClientAdapter = adapter;
      addTearDown(() {
        api.dio.httpClientAdapter = prevAdapter;
        ApiClient.setGuestMode(false);
      });

      ApiClient.setGuestMode(true);

      // Cloud persistence / private mutation routes MUST be blocked
      final blockedMutations = [
        '/lessons/l1/step',
        '/lessons/l1/test/start',
        '/lessons/l1/test/save',
        '/lessons/l1/test/submit',
        '/lessons/l1/complete',
        '/practice/submit',
        '/students/profile',
        '/activity/heartbeat',
        '/daily-rewards/claim',
        '/ai/conversations',
        '/support/messages',
        '/auth/complete-profile',
        '/auth/refresh',
        '/other/auth/google',
        '/auth/google/suffix',
        '/auth/google?next=foo',
      ];
      for (final path in blockedMutations) {
        try {
          await api.dio.post(path, data: {});
          fail('Expected guest mutation $path to be blocked');
        } on DioException catch (e) {
          expect(e.error, 'GUEST_PERSISTENCE_BLOCKED');
        }
      }
      expect(adapter.calls, isEmpty);

      for (final path in ['/modules', '/lessons', '/leaderboard', '/plans', '/auth/google']) {
        await expectLater(
          api.dio.get(path, queryParameters: {'search': 'guest text'}),
          throwsA(isA<DioException>().having((e) => e.error, 'guest denial', 'GUEST_PERSISTENCE_BLOCKED')),
        );
      }
      expect(adapter.calls, isEmpty);
      // Explicit guest upgrades remain reachable. Public GET is still
      // available to signed-out clients outside local-only guest mode.
      await api.dio.post('/auth/google', data: {'idToken': 'probe'});
      expect(adapter.calls, ['POST /auth/google']);
      ApiClient.setGuestMode(false);
      await api.dio.get('/modules');
      expect(adapter.calls, contains('GET /modules'));
      expect(adapter.calls, contains('POST /auth/google'));
    });
  });

  group('AuthenticatedSessionManager', () {
    test('clears guest session when activating authenticated user', () async {
      SharedPreferences.setMockInitialValues({});
      GuestSessionManager.instance.startSession();
      ApiClient.setGuestMode(true);

      final user = StudentModel(
        id: 'auth-user-1',
        email: 'user@example.com',
        displayName: 'Auth User',
        username: 'auth_user',
        profileCompleted: true,
        isGuest: false,
        age: 20,
        mode: 'TEENS',
        grade: 11,
        coinBalance: 50,
        totalXP: 200,
        level: 2,
        cityLevel: 1,
        studyMinutes: 10,
        currentStreak: 2,
        longestStreak: 2,
        subscription: SubscriptionModel(
          status: 'FREE_TRIAL_ACTIVE',
          trialDaysRemaining: 30,
          isProActive: false,
          plan: 'FREE',
          planName: 'FREE',
          priceMonthlyUzs: 52000,
        ),
      );

      await AuthenticatedSessionManager.instance.activateAuthenticatedStudent(
        user,
        token: 'valid-token-123',
      );

      expect(GuestSessionManager.instance.isActive, isFalse);
      expect(ApiClient.isGuestModeActive, isFalse);
      final cached =
          await AuthenticatedSessionManager.instance.loadValidCachedStudent();
      expect(cached?.id, 'auth-user-1');
    });
  });
}

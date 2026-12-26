import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mathcity_ai/core/ai/local_math_ocr_service.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/widgets/xp_bar.dart';
import 'package:mathcity_ai/features/leaderboard/leaderboard_screen.dart';
import 'package:mathcity_ai/features/legal/privacy_policy_screen.dart';
import 'package:mathcity_ai/features/ustoz_ai/local_math_solver.dart';
import 'package:mathcity_ai/features/ustoz_ai/offline_knowledge_base.dart';
import 'package:mathcity_ai/features/ustoz_ai/ustoz_ai_screen.dart';
import 'package:mathcity_ai/features/ustoz_ai/ustoz_ai_service.dart';
import 'package:mathcity_ai/features/ustoz_ai/widgets/crystal_orb_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Valid 1x1 transparent PNG bytes so Image.memory renders cleanly in tests.
final Uint8List _samplePng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await OfflineKnowledgeBase.ensureLoaded();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient.setGuestMode(false);
    LocalMathOcrService.testRecognizer = null;
  });

  tearDown(() {
    ApiClient.setGuestMode(false);
    LocalMathOcrService.testRecognizer = null;
  });

  group('RC30 2 — Unified Offline Knowledge Base (Admin + Legacy + 411 + 2000 Q&A)', () {
    test('Loads admin ai_knowledge, 411 lessons, and 2000 Q&A cleanly offline',
        () async {
      expect(OfflineKnowledgeBase.adminKnowledgeCount, greaterThanOrEqualTo(10));
      expect(OfflineKnowledgeBase.mathQaCount, 2000);

      // 1. Admin ai_knowledge (rag-1, rag-2, rag-3)
      final viyet = await LocalMathSolver.solveAsync('Viyet teoremasi nima?');
      expect(viyet.solved, isTrue);
      expect(viyet.reply, contains('Diskriminant'));

      final kasrRule =
          await LocalMathSolver.solveAsync("Kasrlarni qo'shish qoidasi");
      expect(kasrRule.solved, isTrue);
      expect(kasrRule.reply, contains('EKUK'));

      // 2. Legacy Ustoz rules (Qisqa ko'paytirish, EKUB/EKUK, Hosila/Integral)
      final hosila = await LocalMathSolver.solveAsync('Hosila va integral nima?');
      expect(hosila.solved, isTrue);
      expect(hosila.reply, contains('x^n'));

      // 3. Spoken Uzbek arithmetic from legacy GuestSessionManager
      final spoken = await LocalMathSolver.solveAsync("19 ga 11 ni qo'shing");
      expect(spoken.solved, isTrue);
      expect(spoken.shortAnswer, '30');

      // 4. 2,000 math_knowledge.json exact match + strict number guard
      final qaMatch = await LocalMathSolver.solveAsync(
        '(x + 3)^2 ifodani qisqa ko‘paytirish formulasi bo‘yicha yoying',
      );
      expect(qaMatch.solved, isTrue);
      expect(qaMatch.reply, contains('x² + 6x + 9'));

      // Different numbers MUST NOT return the wrong cached Q&A!
      final wrongNum = await LocalMathSolver.solveAsync(
        '(x + 99)^2 ifodani qisqa ko‘paytirish formulasi bo‘yicha yoying',
      );
      expect(wrongNum.reply, isNot(contains('x² + 6x + 9')));

      // 5. Unknown non-math prompt -> honest refusal, never fabricates
      final unknown = await LocalMathSolver.solveAsync(
        'Bugun Toshkentda yomg‘ir yog‘adimi?',
      );
      expect(unknown.solved, isFalse);
      expect(unknown.reply, contains('Bu savolni hali yecha olmayman'));
    });
  });

  group('RC30 1 — On-Device Telemetry-Free Photo OCR (Gallery & Camera)', () {
    test('normalizeRecognizedMath cleans math OCR artifacts without breaking words', () {
      expect(LocalMathOcrService.normalizeRecognizedMath('2X + 6 = 16'), '2x + 6 = 16');
      expect(LocalMathOcrService.normalizeRecognizedMath('1O + 2O = 3O'), '10 + 20 = 30');
      expect(LocalMathOcrService.normalizeRecognizedMath('12 : 4'), '12 / 4');
      expect(LocalMathOcrService.normalizeRecognizedMath('3 × 4 − 2'), '3 * 4 - 2');
      expect(
        LocalMathOcrService.normalizeRecognizedMath('250 ning 20% i'),
        '250 ning 20% i',
      );
    });

    testWidgets(
        'Gallery photo OCR pre-fills editable box, allows user edit, and solves offline',
        (tester) async {
      ApiClient.setGuestMode(true);
      ImageSource? capturedSource;
      LocalMathOcrService.testRecognizer = (_) async => const LocalMathOcrResult(
            text: '2X + 6 = 16',
            confidence: 88,
            readable: true,
            platformSupported: true,
          );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: UstozAiScreen(
              imagePickerOverride: (src) async {
                capturedSource = src;
                return _samplePng;
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Tap photo button -> pick Gallery
      await tester.tap(find.byKey(const Key('ustoz_photo_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('ustoz_pick_gallery')), findsOneWidget);
      expect(find.byKey(const Key('ustoz_pick_camera')), findsOneWidget);

      await tester.tap(find.byKey(const Key('ustoz_pick_gallery')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(capturedSource, ImageSource.gallery);
      // Editable review field is pre-filled with normalized OCR text
      final editFinder = find.byKey(const Key('ustoz_ocr_edit_field'));
      expect(editFinder, findsOneWidget);
      expect(tester.widget<TextField>(editFinder).controller?.text, '2x + 6 = 16');

      // User edits recognized text before sending ("2x + 6 = 20" -> x = 7)
      await tester.enterText(editFinder, '2x + 6 = 20');
      await tester.pump();

      await tester.tap(find.byKey(const Key('ustoz_ocr_send_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Solved offline with exact answer x = 7 rendered via Math.tex (zero network upload)
      expect(find.text('2x + 6 = 20'), findsWidgets);
      expect(find.byType(Math), findsWidgets);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(UstozAiScreen)),
      );
      final msgs = container.read(ustozAiProvider).messages;
      expect(msgs.length, 2);
      expect(msgs.last.content, contains('x = 7'));
    });

    testWidgets(
        'Unreadable camera photo NEVER fabricates text and keeps Send disabled until typed',
        (tester) async {
      ApiClient.setGuestMode(true);
      ImageSource? capturedSource;
      LocalMathOcrService.testRecognizer = (_) async =>
          const LocalMathOcrResult.unreadable(confidence: 12);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: UstozAiScreen(
              imagePickerOverride: (src) async {
                capturedSource = src;
                return _samplePng;
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(const Key('ustoz_photo_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const Key('ustoz_pick_camera')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(capturedSource, ImageSource.camera);
      expect(find.textContaining('Rasmdan matn aniq o‘qilmadi'), findsOneWidget);
      final editField =
          tester.widget<TextField>(find.byKey(const Key('ustoz_ocr_edit_field')));
      expect(editField.controller?.text ?? '', isEmpty);

      final sendBtn = tester.widget<FilledButton>(
        find.byKey(const Key('ustoz_ocr_send_button')),
      );
      expect(sendBtn.onPressed, isNull);
    });
  });

  group('RC30 3 — 3D Crystal Orb Lifecycle, Keyboard & Low-Power Guards', () {
    testWidgets(
        'Animates when visible, pauses on keyboard open, off-screen TickerMode, and low-power mode',
        (tester) async {
      final orbKey = GlobalKey<UstozCrystalOrbState>();

      // Visible + keyboard closed -> animating
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: UstozCrystalOrb(
                key: orbKey,
                size: 140,
                allowAnimationInTest: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(orbKey.currentState!.isAnimatingForTest, isTrue);

      // Keyboard open (viewInsets.bottom = 260) -> MUST pause
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              viewInsets: EdgeInsets.only(bottom: 260),
            ),
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: Center(
                child: UstozCrystalOrb(
                  key: orbKey,
                  size: 140,
                  allowAnimationInTest: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(orbKey.currentState!.isAnimatingForTest, isFalse);

      // Off-screen / inactive tab (TickerMode disabled) -> MUST pause
      await tester.pumpWidget(
        MaterialApp(
          home: TickerMode(
            enabled: false,
            child: Scaffold(
              body: Center(
                child: UstozCrystalOrb(
                  key: orbKey,
                  size: 140,
                  allowAnimationInTest: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(orbKey.currentState!.isAnimatingForTest, isFalse);

      // Weak phone / low-power fallback -> static lightweight variant
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: UstozCrystalOrb(
                key: orbKey,
                size: 140,
                lowPowerFallback: true,
                allowAnimationInTest: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(orbKey.currentState!.isAnimatingForTest, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('RC30 4 & 5 — Leaderboard Offline Retry & Privacy Policy Sync', () {
    testWidgets(
        'Shows clear Uzbek offline message on network failure at 320x568 1.5x and recovers on Qayta urinish',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var attempts = 0;
      Future<Response<dynamic>> fakeFetch(String scope, int limit) async {
        attempts++;
        if (attempts == 1) {
          throw DioException.connectionError(
            requestOptions: RequestOptions(path: '/leaderboard'),
            reason: 'No internet connection',
          );
        }
        return Response<dynamic>(
          requestOptions: RequestOptions(path: '/leaderboard'),
          statusCode: 200,
          data: {
            'success': true,
            'data': {
              'leaderboard': [
                {
                  'rank': 1,
                  'username': 'math_champion',
                  'displayName': 'math_champion',
                  'level': 8,
                  'isMe': false,
                },
              ],
            },
          },
        );
      }

      await tester.pumpWidget(
        ProviderScope(
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.5),
            ),
            child: MaterialApp(
              home: LeaderboardScreen(testFetcher: fakeFetch),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(attempts, 1);
      expect(find.text('Internet aloqasi uzildi'), findsOneWidget);
      expect(find.byKey(const Key('leaderboard_retry_button')), findsOneWidget);

      // Tap Qayta urinish -> recovers and removes offline error card
      await tester.ensureVisible(find.byKey(const Key('leaderboard_retry_button')));
      await tester.tap(find.byKey(const Key('leaderboard_retry_button')));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('Internet aloqasi uzildi'), findsNothing);
      expect(find.byKey(const Key('leaderboard_retry_button')), findsNothing);
      expect(find.byType(RefreshIndicator), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -260));
      await tester.pumpAndSettle();
      expect(find.textContaining('math_champion'), findsWidgets);
    });

    testWidgets('PrivacyPolicyScreen documents on-device Tesseract OCR and zero upload',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PrivacyPolicyScreen()),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tesseract OCR'), findsOneWidget);
      expect(find.textContaining('hech qaysi serverga yuborilmaydi'), findsOneWidget);
    });

    testWidgets('XPBar renders safely inside unbounded horizontal Row without infinite width crash',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  XPBar(currentXP: 0, level: 1),
                  SizedBox(width: 12),
                  XPBar(currentXP: 140, level: 2, isDark: true),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('1-daraja'), findsOneWidget);
      expect(find.text('0 XP'), findsOneWidget);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mathcity_ai/core/widgets/ad_effects_renderer.dart';
import 'package:mathcity_ai/core/widgets/ad_platform_bridge.dart';
import 'package:mathcity_ai/core/widgets/ad_scheduler.dart';
import 'package:mathcity_ai/core/widgets/announcement_popup.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    clearInMemorySessionStorage();
  });

  AnnouncementItem buildDiscountOffer({int sessionGapSec = 120}) =>
      AnnouncementItem.fromJson({
        'id': 'offer-30',
        'type': 'SPECIAL_OFFER',
        'title': 'Maxsus 30% Chegirma',
        'text': 'PRO obuna 7 kun ichida 30% arzon!',
        'priority': 10,
        'audience': 'free_users',
        'delaySeconds': 0,
        'maxShowsPerSession': 2,
        'sessionGapSec': sessionGapSec,
        'repeatIntervalMinutes': 1,
        'showCloseButton': true,
        'design': {
          'layout': 'popup',
          'theme': 'theme-neon',
          'badgeText': 'CHEGIRMA -30%',
          'textColors': {
            'title': '#FDE047',
            'body': '#E2E8F0',
            'newPrice': '#22C55E',
            'oldPrice': '#94A3B8',
            'savingsText': '#38BDF8',
            'timerDigits': '#FFFFFF',
            'timerLabel': '#FACC15',
            'primaryBtn': '#FFFFFF',
          },
          'effects': {
            'glow': {'enabled': true, 'intensity': 75},
            'shimmer': {'enabled': true, 'intensity': 60},
            'rotating_border': {'enabled': true, 'intensity': 70},
            'sparkles': {'enabled': true, 'intensity': 65},
          },
          'animations': {
            'enter': 'elastic',
            'button': 'heartbeat',
            'speedMs': 250,
            'delayMs': 0,
          },
          'timer': {
            'show': true,
            'mode': 'user_duration',
            'label': 'Taklif tugashiga qoldi:',
            'durationDays': 7,
          },
          'price': {
            'show': true,
            'discountPercent': 30,
            'oldPrice': 29000,
            'newPrice': 20300,
          },
          'buttons': [
            {'text': 'PRO sotib olish', 'route': '/kids/pro'},
          ],
        },
      });

  AnnouncementItem buildCompetitionAd() => AnnouncementItem.fromJson({
        'id': 'comp-1',
        'type': 'COMPETITION',
        'title': '30 kunlik o‘quvchilar musobaqasi!',
        'text': 'Top-3 o‘rin uchun coin mukofotlari!',
        'priority': 8,
        'audience': 'all',
        'maxShowsPerSession': 2,
        'showCloseButton': true,
        'design': {
          'layout': 'popup',
          'theme': 'theme-fire',
          'badgeText': 'MUSOBAQA',
          'effects': {
            'confetti': {'enabled': true, 'intensity': 70},
          },
          'animations': {'enter': 'bounce', 'button': 'tada'},
          'timer': {'show': false},
          'price': {'show': false},
          'buttons': [
            {'text': 'Qatnashish', 'route': '/kids/leaderboard'},
            {'text': 'Qoidalar', 'route': 'dismiss'},
          ],
        },
      });

  AnnouncementItem buildNewsSheetAd() => AnnouncementItem.fromJson({
        'id': 'news-1',
        'type': 'NEWS',
        'title': 'Yangi darslar qo‘shildi!',
        'text': '2-sinf 2-qism barcha 35 mavzu tayyor.',
        'priority': 5,
        'audience': 'all',
        'maxShowsPerSession': 2,
        'design': {
          'layout': 'bottom_sheet',
          'theme': 'theme-blue',
          'badgeText': 'YANGILIK',
          'effects': {
            'floating_math': {'enabled': true, 'intensity': 60},
          },
          'animations': {'enter': 'slide_up', 'button': 'none'},
          'timer': {'show': false},
          'price': {'show': false},
          'buttons': [
            {'text': 'Darslarga o‘tish', 'route': '/kids/curriculum'},
          ],
        },
      });

  group('Ads Studio Scheduler Rules', () {
    test('enforces max 2 per session + sessionGapSec + resets to 2 on exit/re-enter',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final scheduler = AdSessionScheduler();
      final offer = buildDiscountOffer(sessionGapSec: 60);

      // Show #1 in Session 1
      final first = scheduler.selectReadyAd(
        candidates: [offer],
        userId: 'u1',
        isUserPro: false,
        prefs: prefs,
        dateStr: '2026-12-04',
      );
      expect(first?.id, 'offer-30');
      await scheduler.markAdShown(
        ad: first!,
        userId: 'u1',
        prefs: prefs,
        dateStr: '2026-12-04',
      );

      // Before sessionGapSec (30s < 60s) -> blocked
      scheduler.tickSecond(30);
      expect(
        scheduler.selectReadyAd(
          candidates: [offer],
          userId: 'u1',
          isUserPro: false,
          prefs: prefs,
          dateStr: '2026-12-04',
        ),
        isNull,
      );

      // After sessionGapSec (another 35s -> 65s >= 60s) -> Show #2 allowed
      scheduler.tickSecond(35);
      final second = scheduler.selectReadyAd(
        candidates: [offer],
        userId: 'u1',
        isUserPro: false,
        prefs: prefs,
        dateStr: '2026-12-04',
      );
      expect(second?.id, 'offer-30');
      await scheduler.markAdShown(
        ad: second!,
        userId: 'u1',
        prefs: prefs,
        dateStr: '2026-12-04',
      );

      // Wait longer in same session -> blocked because maxShowsPerSession == 2
      scheduler.tickSecond(300);
      expect(
        scheduler.selectReadyAd(
          candidates: [offer],
          userId: 'u1',
          isUserPro: false,
          prefs: prefs,
          dateStr: '2026-12-04',
        ),
        isNull,
      );

      // User exits app and re-opens (session reset) -> 2 more shows allowed!
      scheduler.resetSession();
      final reopened = scheduler.selectReadyAd(
        candidates: [offer],
        userId: 'u1',
        isUserPro: false,
        prefs: prefs,
        dateStr: '2026-12-04',
      );
      expect(reopened?.id, 'offer-30');
    });

    test('dismissed ad stays hidden for rest of open session and audience filters MAX/free',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final scheduler = AdSessionScheduler();
      final offer = buildDiscountOffer();
      final comp = buildCompetitionAd();

      // MAX user does NOT receive free_users offer
      final maxPick = scheduler.selectReadyAd(
        candidates: [offer, comp],
        userId: 'u-max',
        isUserPro: true,
        isUserMax: true,
        prefs: prefs,
        dateStr: '2026-12-04',
      );
      expect(maxPick?.id, 'comp-1');

      // Manual close blocks comp-1 for remainder of same open session
      scheduler.markDismissed('comp-1');
      expect(
        scheduler.selectReadyAd(
          candidates: [offer, comp],
          userId: 'u-max',
          isUserPro: true,
          isUserMax: true,
          prefs: prefs,
          dateStr: '2026-12-04',
        ),
        isNull,
      );
    });
  });

  group('DynamicAdPopupDialog Studio Fidelity & Zero Overflow', () {
    testWidgets(
      'renders 30% chegirma popup with custom textColors, effects & live timer at 320px without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final ad = buildDiscountOffer();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: DynamicAdPopupDialog(item: ad)),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));

        expect(find.text('Maxsus 30% Chegirma'), findsOneWidget);
        expect(find.text('CHEGIRMA -30%'), findsOneWidget);
        expect(find.text('Taklif tugashiga qoldi:'), findsOneWidget);
        expect(find.text('kun'), findsOneWidget);
        expect(find.text('29 000 so‘m'), findsOneWidget);
        expect(find.text('20 300 so‘m'), findsOneWidget);
        expect(find.text('Siz 8 700 so‘m tejaysiz'), findsOneWidget);
        expect(find.text('PRO sotib olish'), findsOneWidget);
        expect(find.byType(AdEffectsOverlay), findsOneWidget);

        final titleWidget =
            tester.widget<Text>(find.text('Maxsus 30% Chegirma'));
        expect(titleWidget.style?.color, const Color(0xFFFDE047));

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders Musobaqa popup with price hidden (price.show=false) & confetti effect cleanly at 360px',
      (tester) async {
        tester.view.physicalSize = const Size(360, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final comp = buildCompetitionAd();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: DynamicAdPopupDialog(item: comp)),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('30 kunlik o‘quvchilar musobaqasi!'), findsOneWidget);
        expect(find.text('MUSOBAQA'), findsOneWidget);
        expect(find.text('Qatnashish'), findsOneWidget);
        expect(find.text('Qoidalar'), findsOneWidget);
        expect(find.textContaining('tejaysiz'), findsNothing);
        expect(find.textContaining('so‘m'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders Yangilik bottom_sheet cleanly at 320px without overflow or price block',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final news = buildNewsSheetAd();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: DynamicAdPopupDialog(item: news)),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Yangi darslar qo‘shildi!'), findsOneWidget);
        expect(find.text('YANGILIK'), findsOneWidget);
        expect(find.text('Darslarga o‘tish'), findsOneWidget);
        expect(find.textContaining('tejaysiz'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/widgets/announcement_popup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('AnnouncementItem v2 parsing & Display Rules', () {
    test('parses schema v2 fields, storagePath, likesCount & likedByMe', () {
      final item = AnnouncementItem.fromJson({
        'id': 'ann-v2-test',
        'type': 'SPECIAL_OFFER',
        'title': 'Yangi yil e’loni',
        'text': '20% chegirma',
        'storagePath': 'ads/banner-1.png',
        'imageUrl': 'https://example.supabase.co/storage/v1/object/public/mathcity-public-media/ads/banner-1.png',
        'delaySeconds': 300,
        'maxDailyShows': 2,
        'sessionGapSec': 60,
        'likesCount': 14,
        'likedByMe': true,
        'schemaVersion': 2,
      });

      expect(item.id, 'ann-v2-test');
      expect(item.storagePath, 'ads/banner-1.png');
      expect(item.delaySeconds, 300);
      expect(item.maxDailyShows, 2);
      expect(item.sessionGapSec, 60);
      expect(item.likesCount, 14);
      expect(item.likedByMe, isTrue);
      expect(item.schemaVersion, 2);
    });

    test('5-minute and 10-minute foreground-only delay rules block early display', () async {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();

      final ad5m = AnnouncementItem(
        id: 'ad-5m',
        type: 'NEWS',
        title: '5 daqiqa',
        text: 'Test',
        delaySeconds: 300,
        sessionGapSec: 0,
      );
      expect(
        AnnouncementManager.isEligibleByDisplayRules(
          item: ad5m,
          prefs: prefs,
          activeForegroundSec: 120,
          now: now,
        ),
        isFalse,
      );
      expect(
        AnnouncementManager.isEligibleByDisplayRules(
          item: ad5m,
          prefs: prefs,
          activeForegroundSec: 305,
          now: now,
        ),
        isTrue,
      );

      final ad10m = AnnouncementItem(
        id: 'ad-10m',
        type: 'NEWS',
        title: '10 daqiqa',
        text: 'Test',
        delaySeconds: 600,
        sessionGapSec: 0,
      );
      expect(
        AnnouncementManager.isEligibleByDisplayRules(
          item: ad10m,
          prefs: prefs,
          activeForegroundSec: 599,
          now: now,
        ),
        isFalse,
      );
      expect(
        AnnouncementManager.isEligibleByDisplayRules(
          item: ad10m,
          prefs: prefs,
          activeForegroundSec: 600,
          now: now,
        ),
        isTrue,
      );
    });

    test('frequency limits (once, once_per_day, maxDailyShows) work accurately', () async {
      final now = DateTime.now();
      final todayStr = now.toIso8601String().substring(0, 10);
      SharedPreferences.setMockInitialValues({
        'announcement_viewed_ad-once': true,
        'announcement_last_viewed_date_ad-daily': todayStr,
        'announcement_count_ad-cap2_$todayStr': 2,
      });
      final prefs = await SharedPreferences.getInstance();

      expect(
        AnnouncementManager.isEligibleByDisplayRules(
          item: AnnouncementItem(id: 'ad-once', type: 'NEWS', title: 'T', text: 'B', frequency: 'once', sessionGapSec: 0),
          prefs: prefs,
          activeForegroundSec: 100,
          now: now,
        ),
        isFalse,
      );
      expect(
        AnnouncementManager.isEligibleByDisplayRules(
          item: AnnouncementItem(id: 'ad-daily', type: 'NEWS', title: 'T', text: 'B', frequency: 'once_per_day', sessionGapSec: 0),
          prefs: prefs,
          activeForegroundSec: 100,
          now: now,
        ),
        isFalse,
      );
      expect(
        AnnouncementManager.isEligibleByDisplayRules(
          item: AnnouncementItem(id: 'ad-cap2', type: 'NEWS', title: 'T', text: 'B', maxDailyShows: 2, sessionGapSec: 0),
          prefs: prefs,
          activeForegroundSec: 100,
          now: now,
        ),
        isFalse,
      );
    });

    test('removeFromCacheAndCloseIfOpen immediately invokes remote close callback', () {
      bool closed = false;
      AnnouncementManager.registerOpenDialog('ad-live-close', () => closed = true);
      expect(AnnouncementManager.currentlyOpenAdId, 'ad-live-close');
      AnnouncementManager.removeFromCacheAndCloseIfOpen('ad-live-close');
      expect(closed, isTrue);
      expect(AnnouncementManager.currentlyOpenAdId, isNull);
    });
  });

  testWidgets('AdLikeButton renders count and toggles state cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Color(0xFF14092A),
          body: Center(
            child: AdLikeButton(adId: 'ad-like-ui', initialCount: 7, initialLiked: false),
          ),
        ),
      ),
    );
    expect(find.text('7'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);

    await tester.tap(find.byType(AdLikeButton));
    await tester.pump();
    expect(find.text('8'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
  });
}

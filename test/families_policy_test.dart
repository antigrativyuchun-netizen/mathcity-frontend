import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/features/daily_tasks/daily_tasks_screen.dart';
import 'package:mathcity_ai/shared/widgets/glass_bottom_nav.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Families has no tutor destination or mission', () {
    expect(FamiliesPolicy.previewTutor, isFalse);
    expect(GlassBottomNav.defaultItems[2].route, '/kids/ustoz-ai');
    expect(GlassBottomNav.defaultItems[2].label, 'Ustoz AI');
    expect(FamiliesPolicy.homePracticeRoute, '/kids/exercise');
    expect(FamiliesPolicy.homePracticeLabel, 'Mashqlar');
    expect(FamiliesPolicy.teenTab, '/kids/ustoz-ai');
    expect(FamiliesPolicy.allowMission({'key': 'mission_ask_ai_1'}), isFalse);
    expect(FamiliesPolicy.allowMission({'route': '/kids/ai-tutor'}), isFalse);
    for (final plan in ['FREE', 'PRO', 'MAX']) {
      expect(buildFallbackDailyMissionsForPlan(plan).every(FamiliesPolicy.allowMission), isTrue);
    }
  });

  test('Families cancels tutor requests before transport', () async {
    final client = ApiClient().dio;
    for (final path in ['/ai/chat','/ai/quota','/ai/chat/stream','/api/ai/voice','/ai/conversations']) {
      await expectLater(client.get<dynamic>(path),
        throwsA(isA<DioException>().having((e) => e.error, 'reason', 'TUTOR_DISABLED')));
    }
    expect(FamiliesPolicy.blocksApi(Uri.parse('/lessons')), isFalse);
  });
}

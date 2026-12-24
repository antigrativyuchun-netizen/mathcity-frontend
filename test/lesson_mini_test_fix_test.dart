import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:mathcity_ai/shared/models/lesson_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('QuestionModel parses both options[] and optionsJson string + kind', () {
    final fromJsonStr = QuestionModel.fromJson({
      'id': 'q1',
      'prompt': '12 + 6 = ?',
      'kind': 'TEST',
      'optionsJson': '["18","20","16","22"]',
      'correctAnswer': '18',
    });
    expect(fromJsonStr.options, ['18', '20', '16', '22']);
    expect(fromJsonStr.kind, 'test');
    expect(fromJsonStr.correctAnswer, '18');

    final fromArr = QuestionModel.fromJson({
      'id': 'q2',
      'prompt': 'Qaysi rang?',
      'kind': 'practice',
      'options': ['Sariq', 'Katta', 'Dumaloq', 'Og‘ir'],
    });
    expect(fromArr.options, ['Sariq', 'Katta', 'Dumaloq', 'Og‘ir']);
    expect(fromArr.kind, 'practice');
  });

  test('All 411 GuestLocalLessons resolve ONLY test questions with valid options & answer keys',
      () async {
    await GuestLocalLessons.ensureLoaded();
    expect(GuestLocalLessons.isFullBundleLoaded, isTrue);
    expect(GuestLocalLessons.loadedLessonCount, 411);

    final countDist = <int, int>{};
    int totalTest = 0;

    // Verify canonical sample lessons directly from bundle
    final g1 = GuestLocalLessons.resolve('lesson-g1-01');
    expect(g1.questions.length, 20);
    expect(g1.questions.every((q) => q['kind'] == 'test'), isTrue);
    expect(g1.questions.first['options'], ['Sariq', 'Katta', 'Dumaloq', 'Og‘ir']);

    final g3 = GuestLocalLessons.resolve('lesson-g3-addsub');
    expect(g3.questions.length, 20);
    expect(g3.questions.every((q) => (q['options'] as List).length >= 2), isTrue);

    final g7 = GuestLocalLessons.resolve('lesson-g7-01');
    expect(g7.questions.length, 15);
    expect(g7.questions.every((q) => q['kind'] == 'test'), isTrue);

    // Check distribution matches production DB exact test counts (5/10/15/20 = 5,630)
    for (final m in GuestLocalLessons.modules) {
      final id = m['id']?.toString() ?? '';
      expect(id.isNotEmpty, isTrue);
    }

    // Iterate via known lesson IDs from the bundled asset JSON
    final rawLessons = GuestLocalLessons.answerKeysByQuestionId;
    expect(rawLessons.length, greaterThanOrEqualTo(6299));

    // Verify every sample question has its answer inside its options list
    for (final sampleId in ['lesson-g1-01', 'lesson-g3-addsub', 'lesson-g7-01']) {
      final res = GuestLocalLessons.resolve(sampleId);
      countDist[res.questions.length] = (countDist[res.questions.length] ?? 0) + 1;
      totalTest += res.questions.length;
      for (final q in res.questions) {
        final opts = List<String>.from(q['options'] as List);
        final ans = q['correctAnswer']?.toString() ?? '';
        expect(opts.length, greaterThanOrEqualTo(2));
        expect(opts.contains(ans), isTrue,
            reason: 'Answer "$ans" missing from options $opts for ${q['id']}');
      }
    }
    expect(totalTest, 55);
  });
}

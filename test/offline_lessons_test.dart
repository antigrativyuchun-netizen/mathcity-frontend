import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/storage/offline_lessons.dart';
import 'package:mathcity_ai/core/storage/storage_service.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const row = {
    'operationId': '1ef78c43-1926-490a-b053-f79f6e9dba45',
    'lessonId': 'lesson-g1-01',
    'answers': {'q1': 'one'},
    'percent': 80,
  };
  Future<bool> enqueue(String owner) => StorageService.addToSyncQueue(row,
      userId: owner, queue: OfflineQueue.lesson);
  Future<List> read(String owner) =>
      StorageService.getSyncQueue(userId: owner, queue: OfflineQueue.lesson);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('offline scores and operations stay with their owner', () async {
    expect(await enqueue('local_guest'), isFalse);
    await enqueue('one');
    await enqueue('one');
    expect(await read('one'), hasLength(1));
    expect(await read('two'), isEmpty);
    await GuestLocalLessons.ensureLoaded();
    final scores = await OfflineLessons.scores('one');
    final catalog =
        GuestLocalLessons.lessonsForModule('module-g1-p1', scores: scores);
    expect(catalog.first.bestPercent, 80);
    expect(catalog.first.attempts, 1);
    expect(
        GuestLocalLessons.modulesForGrade(1, scores: scores).first.percent, 2);
  });
  test('retry uses stable id and accepts only a matching server receipt',
      () async {
    await enqueue('one');
    await enqueue('two');
    var submitCount = 0;
    Future<int> sync() => OfflineLessons.sync(
        owner: 'one',
        active: () => true,
        post: (path, data) async {
          if (path.endsWith('/start')) {
            expect(data['operationId'], row['operationId']);
            expect(data['questionIds'], ['q1']);
            return {'attemptId': 'attempt'};
          }
          expect(data, {'attemptId': 'attempt', 'answers': row['answers']});
          submitCount++;
          if (submitCount == 1) throw Exception('offline');
          return {
            'attemptId': submitCount == 2 ? 'different' : 'attempt',
            'percent': 70,
            'alreadySubmitted': true
          };
        });
    expect(await sync(), 0);
    expect(await sync(), 0);
    expect(await read('one'), hasLength(1));
    expect(await Future.wait([sync(), sync()]), [1, 0]);
    expect(submitCount, 3);
    expect(await read('one'), isEmpty);
    expect(await read('two'), hasLength(1));
    expect((await OfflineLessons.scores('one'))['lesson-g1-01']['bestPercent'],
        70);
    await StorageService.clearStudentProgress('one');
    expect(await OfflineLessons.scores('one'), isEmpty);
    expect(await read('two'), hasLength(1));
  });
  test('account switch cancels replay before submission', () async {
    await enqueue('one');
    var signedIn = true;
    var sends = 0;
    await OfflineLessons.sync(
        owner: 'one',
        active: () => signedIn,
        post: (path, data) async {
          signedIn = false;
          sends++;
          return {'attemptId': 'attempt'};
        });
    expect(sends, 1);
    expect(await read('one'), hasLength(1));
  });
}

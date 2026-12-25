import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/storage/storage_service.dart';
import 'package:mathcity_ai/shared/models/student_model.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/eligible_account.dart';

class _Adapter implements HttpClientAdapter {
  final calls = <RequestOptions>[];
  Future<void> Function()? beforeResponse;
  int status = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    await beforeResponse?.call();
    return ResponseBody.fromString(
      jsonEncode({
        'success': status == 200,
        'data': {'newCoinBalance': 321},
      }),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _queueAnswer(String owner, String attempt) async {
  await StorageService.addToSyncQueue({
    'questionId': 'q1',
    'answer': '42',
    'attemptId': attempt,
  }, userId: owner, queue: OfflineQueue.practice);
}

Future<List<Map<String, dynamic>>> _answers(String owner) =>
    StorageService.getSyncQueue(userId: owner, queue: OfflineQueue.practice);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late StudentNotifier notifier;
  late _Adapter adapter;
  late String owner;

  setUp(() {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    final api = ApiClient();
    final previous = api.dio.httpClientAdapter;
    api.dio.httpClientAdapter = adapter = _Adapter();
    api.setAuthToken('fixture');
    container = ProviderContainer();
    useEligibleAccount(container);
    notifier = container.read(studentProvider.notifier);
    owner = container.read(studentProvider).student!.id;
    addTearDown(() {
      container.dispose();
      api.clearAuthToken();
      api.dio.httpClientAdapter = previous;
      SharedPreferences.resetStatic();
    });
  });

  test('replays only owned profile edits and attempts with their original ID',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('offline_practice_answers', [
      jsonEncode({'questionId': 'old', 'answer': 'legacy'}),
    ]);
    await prefs.setStringList('pending_offline_sync_queue', [
      jsonEncode({'action': 'UPDATE_PROFILE', 'displayName': 'legacy'}),
      jsonEncode({'action': 'UPDATE_AVATAR', 'avatarUrl': 'legacy'}),
    ]);
    await _queueAnswer('other', 'other-attempt');
    await StorageService.addToSyncQueue({
      'action': 'UPDATE_PROFILE',
      'displayName': 'Other',
      'grade': 6,
    }, userId: 'other');
    await notifier.syncOfflineAnswers();
    await notifier.syncOfflineQueue();
    expect(adapter.calls, isEmpty);

    adapter.status = 503;
    expect(await notifier.updateProfileDetails(displayName: 'New', grade: 4),
        isTrue);
    expect(await StorageService.getSyncQueue(userId: owner), hasLength(1));
    await _queueAnswer(owner, 'attempt-1');
    adapter.status = 200;
    adapter.calls.clear();
    await notifier.syncOfflineQueue();
    await notifier.syncOfflineAnswers();
    expect(adapter.calls.map((r) => r.path),
        ['/students/profile', '/practice/submit']);
    expect(adapter.calls.first.data, {'displayName': 'New', 'grade': 4});
    expect(adapter.calls.last.data['idempotencyKey'], 'attempt-1');
    expect(adapter.calls.last.data.containsKey('userId'), isFalse);
    expect(await StorageService.getSyncQueue(userId: owner), isEmpty);
    expect(await _answers(owner), isEmpty);
    expect(await _answers('other'), hasLength(1));
    expect(await StorageService.getSyncQueue(userId: 'other'), hasLength(1));
  });

  test('offline bonus waits for answers and keeps its operation ID', () async {
    await _queueAnswer(owner, 'practice-A');
    await StorageService.addToSyncQueue({
      'action': 'PERFECT_BONUS', 'attemptId': 'bonus-session-A',
    }, userId: owner, queue: OfflineQueue.practice);
    adapter.status = 503;
    await notifier.syncOfflineAnswers();
    expect(adapter.calls.map((r) => r.path), ['/practice/submit']);
    expect(await _answers(owner), hasLength(2));
    adapter.status = 200;
    await notifier.syncOfflineAnswers();
    expect(adapter.calls.last.path, '/practice/bonus');
    expect(adapter.calls.last.data, {'idempotencyKey': 'bonus-session-A'});
    expect(await _answers(owner), isEmpty);
    await notifier.syncOfflineAnswers();
    expect(adapter.calls, hasLength(3));
  });

  test('a replacement owner cannot receive results or send the next answer',
      () async {
    await _queueAnswer(owner, 'old-1');
    await _queueAnswer(owner, 'old-2');
    adapter.beforeResponse = () async {
      notifier.setStudentForTest(StudentModel.fromJson({
        'id': 'other',
        'coinBalance': 18,
        'profileCompleted': true,
      }));
    };
    await notifier.syncOfflineAnswers();
    expect(adapter.calls, hasLength(1));
    expect(container.read(studentProvider).student!.coinBalance, 18);
    expect(await _answers(owner), hasLength(2));
    expect(await _answers('other'), isEmpty);
  });

  test('session revocation stops replay even if the displayed ID is unchanged',
      () async {
    await _queueAnswer(owner, 'old-1');
    await _queueAnswer(owner, 'old-2');
    adapter.beforeResponse = () async => ApiClient().clearAuthToken();
    await notifier.syncOfflineAnswers();
    expect(adapter.calls, hasLength(1));
    expect(await _answers(owner), hasLength(2));
    expect(container.read(studentProvider).student!.coinBalance, 100);
  });

  test('a successful replay preserves entries added while uploading', () async {
    await _queueAnswer(owner, 'first');
    adapter.beforeResponse = () => _queueAnswer(owner, 'second');
    await notifier.syncOfflineAnswers();
    expect((await _answers(owner)).single['attemptId'], 'second');
  });

  test('logout clears the current owner and preserves other accounts and builds',
      () async {
    final other = '${owner}_second';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('device_setting', true);
    await prefs.setInt('account_retry_after_v1', 42);
    for (final id in [owner, other]) {
      await _queueAnswer(id, 'production');
      await StorageService.saveActiveLessonTest(
        userId: id,
        lessonId: 'lesson',
        answers: {'q1': 2},
      );
    }
    await StorageService.saveCachedStudent({'id': owner});
    await StorageService.saveUserData(mode: 'KIDS', age: 18, name: 'Production');

    // Use the same backing store and startup prefix as the closed test build.
    SharedPreferences.resetStatic();
    SharedPreferences.setPrefix('flutter.closed_staging.');
    expect(await _answers(owner), isEmpty);
    expect(await StorageService.getCachedStudent(), isNull);
    expect(await StorageService.getLatestActiveLessonId(owner), isNull);
    expect((await StorageService.getUserData())['name'], isNot('Production'));
    await _queueAnswer(owner, 'staging');
    await StorageService.saveCachedStudent({'id': owner});

    SharedPreferences.resetStatic();
    await notifier.logout();
    expect(await _answers(owner), isEmpty);
    expect(await StorageService.getLatestActiveLessonId(owner), isNull);
    expect(await StorageService.getCachedStudent(), isNull);
    expect(await _answers(other), hasLength(1));
    expect(await StorageService.getLatestActiveLessonId(other), 'lesson');
    final after = await SharedPreferences.getInstance();
    expect(after.getBool('device_setting'), isTrue);
    expect(after.getInt('account_retry_after_v1'), 42);

    SharedPreferences.resetStatic();
    SharedPreferences.setPrefix('flutter.closed_staging.');
    expect((await _answers(owner)).single['attemptId'], 'staging');
    expect((await StorageService.getCachedStudent())?['id'], owner);
  });
}

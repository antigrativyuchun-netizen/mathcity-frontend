import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_colors.dart';
import '../../core/responsive.dart';
import '../../core/storage/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/coin_badge.dart';
import '../../core/widgets/xp_coin.dart';
import '../../core/network/api_client.dart';
import '../../core/session/guest_session_manager.dart';
import '../../core/widgets/promo_dialog_controller.dart';
import '../../shared/models/lesson_model.dart';
import '../../shared/models/module_model.dart';
import '../../shared/providers/student_provider.dart';
import 'course_lesson_sequence.dart';
import 'guest_local_lessons.dart';
import 'widgets/math_markdown_view.dart';
import 'widgets/test_result_widgets.dart';
import 'widgets/web_back_guard.dart';

class LessonReaderScreen extends ConsumerStatefulWidget {
  final String lessonId;

  const LessonReaderScreen({super.key, required this.lessonId});

  @override
  ConsumerState<LessonReaderScreen> createState() => _LessonReaderScreenState();
}

class _LessonReaderScreenState extends ConsumerState<LessonReaderScreen>
    with SingleTickerProviderStateMixin {
  LessonModel? _lesson;
  bool _isLoading = true;
  String? _errorMessage;
  int _currentStep =
      0; // 0: Kirish, 1: Tushuntirish, 2: Misollar, 3: Mashq, 4: Mini-test

  // Quiz & Test state
  List<Map<String, dynamic>> _quizQuestions = [];
  List<Map<String, dynamic>> _lessonTestAnswerKey = [];
  final Map<int, String> _selectedAnswers = {};
  final Map<int, int> _selectedAnswerIndices = {};
  final Map<int, int> _practiceSelected = {};
  String? _testAttemptId;
  String _operationId = const Uuid().v4();
  bool _localCatalog = false;
  Map<String, dynamic>? _testResult;
  int? _unansweredHighlightIndex;
  bool _showErrorsOnly = false;
  int _correctCount = 0;
  bool _quizSubmitted = false;
  bool _isSavingProgress = false;
  bool _testSaveEndpointMissing = false;
  bool _isLockDialogOpen = false;
  bool _isResolvingNextLesson = false;
  bool _courseFinished = false;
  CourseLessonTarget? _nextCourseTarget;
  String? _nextLessonResolutionError;
  List<GlobalKey> _questionReviewKeys = [];
  Timer? _saveTestDebounce;
  final WebBackGuard _webBackGuard = WebBackGuard();

  bool get _isInActiveMiniTest =>
      _lesson != null && _currentStep == 4 && !_quizSubmitted;

  bool get _isGuest =>
      ref.read(studentProvider).student?.isGuest == true ||
      GuestSessionManager.instance.isActive;

  String get _currentUserId => ref.read(studentProvider).student?.id ?? 'guest';

  String _sanitizeText(String raw) {
    return raw
        .replaceAll(r'\dots', '...')
        .replaceAll(r'\ldots', '...')
        .replaceAll(r'\cdots', '...')
        .replaceAll(r'\cdot', '·')
        .replaceAll(r'\times', '×')
        .replaceAll(r'\div', '÷')
        .trim();
  }

  void _syncBackGuard() {
    _webBackGuard.setLocked(_isInActiveMiniTest, () {
      if (mounted) {
        _showTestLockDialog();
      }
    });
  }

  Future<void> _showTestLockDialog() async {
    if (_isLockDialogOpen || !mounted) return;
    _isLockDialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.lock_clock_rounded, color: Color(0xFF6C3CE0)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Test davom etmoqda',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          content: const Text(
            'Test tugamaguncha chiqib bo‘lmaydi. Davom eting!',
            style: TextStyle(
                fontSize: 14, height: 1.4, fontWeight: FontWeight.w600),
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6C3CE0),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Davom etish',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      );
    } finally {
      _isLockDialogOpen = false;
    }
  }

  late AnimationController _animationController;
  late Animation<double> _floatAnimation;
  late Animation<double> _pulseAnimation;

  final List<String> _stepTitles = [
    'Kirish',
    'Tushuntirish',
    'Misollar',
    'Mashqlar',
    'Mini-test',
  ];

  @override
  void initState() {
    super.initState();
    PromoDialogController.instance.onLessonStarted();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: -8, end: 8).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.18).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _fetchLesson();
  }

  @override
  void dispose() {
    _saveTestDebounce?.cancel();
    _webBackGuard.dispose();
    _animationController.dispose();
    PromoDialogController.instance.onLessonEnded();
    super.dispose();
  }

  Future<void> _recordStep(int step) async {
    if (_lesson == null || _isGuest || _localCatalog) return;
    try {
      final res = await ApiClient().dio.post(
        '/lessons/${_lesson!.id}/step',
        data: {'step': step},
      );
      if (res.data != null && res.data['success'] == true) {
        final data = res.data['data'];
        final xpAwarded = data['xpAwarded'] as int? ?? 0;
        final coinsAwarded = data['coinsAwarded'] as int? ?? 0;
        if (xpAwarded > 0) {
          ref.read(studentProvider.notifier).updateXP(xpAwarded);
        }
        if (coinsAwarded > 0) {
          ref.read(studentProvider.notifier).updateCoins(coinsAwarded);
        }
      }
    } catch (error) {
      if (kDebugMode) {
        final statusCode =
            error is DioException ? error.response?.statusCode : null;
        debugPrint(
          '[LessonReader] Dars qadamini saqlash xatosi (HTTP $statusCode).',
        );
      }
    }
  }

  void _applySavedAnswersMap(Map<dynamic, dynamic> rawMap) {
    if (rawMap.isEmpty) return;
    for (int i = 0; i < _quizQuestions.length; i++) {
      final q = _quizQuestions[i];
      final qId = q['id']?.toString() ?? '$i';
      final rawVal = rawMap[qId] ?? rawMap['$i'] ?? rawMap['${i + 1}'];
      if (rawVal == null) continue;
      final opts = LessonModel.parseStringList(q['options'] ?? q['optionsJson']);
      if (opts.isEmpty) continue;
      final strVal = rawVal.toString().trim();
      final exactTextIdx = opts.indexWhere(
        (o) => o.trim().toLowerCase() == strVal.toLowerCase(),
      );
      if (exactTextIdx >= 0) {
        _selectedAnswerIndices[i] = exactTextIdx;
        _selectedAnswers[i] = opts[exactTextIdx];
        continue;
      }
      final optIdx = rawVal is int ? rawVal : int.tryParse(strVal);
      if (optIdx != null && optIdx >= 0 && optIdx < opts.length) {
        _selectedAnswerIndices[i] = optIdx;
        _selectedAnswers[i] = opts[optIdx];
      }
    }
  }

  Map<String, int> _buildAnswersByQId() {
    final answersMap = <String, int>{};
    for (int i = 0; i < _quizQuestions.length; i++) {
      final selected = _selectedAnswerIndices[i];
      if (selected != null && selected >= 0) {
        final qId = _quizQuestions[i]['id']?.toString() ?? '$i';
        answersMap[qId] = selected;
      }
    }
    return answersMap;
  }

  void _persistActiveTestProgress() {
    final lesson = _lesson;
    if (lesson == null || _quizSubmitted || _testSaveEndpointMissing) return;
    // Answers and in-progress guest tests always stay in memory.
    if (_isGuest) return;
    final answersMap = _buildAnswersByQId();
    final attemptId = _testAttemptId;
    StorageService.saveActiveLessonTest(
      userId: _currentUserId,
      lessonId: lesson.id,
      attemptId: attemptId,
      answers: answersMap,
      step: 4,
    );

    _saveTestDebounce?.cancel();
    if (_localCatalog || attemptId == null || attemptId.startsWith('att_local_')) return;
    _saveTestDebounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted || _quizSubmitted || _lesson == null) return;
      await _saveTestAttemptProgress(answersMap, _testAttemptId);
    });
  }

  bool _isRetryableTestRequestError(Object error) {
    if (error is! DioException || error.type == DioExceptionType.cancel) {
      return false;
    }
    final statusCode = error.response?.statusCode;
    return statusCode == null ||
        statusCode == 408 ||
        statusCode == 429 ||
        statusCode >= 500;
  }

  Future<void> _saveTestAttemptProgress(
    Map<String, int> answers,
    String? attemptId, {
    bool manualRetry = false,
  }) async {
    final lesson = _lesson;
    if (lesson == null || !mounted) return;
    if (manualRetry) _testSaveEndpointMissing = false;
    if (_testSaveEndpointMissing) return;

    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await ApiClient().dio.post(
              '/lessons/${lesson.id}/test/save',
              data: {'attemptId': attemptId, 'answers': answers},
              options: Options(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 12),
                sendTimeout: const Duration(seconds: 12),
              ),
            );
        if (response.data?['success'] != true) {
          throw StateError('Test javoblarini saqlash amalga oshmadi.');
        }
        final returnedAttemptId =
            response.data?['data']?['attemptId']?.toString();
        if (returnedAttemptId != null && returnedAttemptId.isNotEmpty) {
          _testAttemptId = returnedAttemptId;
        }
        _testSaveEndpointMissing = false;
        return;
      } catch (error) {
        if (kDebugMode) {
          final statusCode =
              error is DioException ? error.response?.statusCode : null;
          debugPrint(
            '[LessonReader] Test javoblarini saqlash xatosi (HTTP $statusCode).',
          );
        }
        final statusCode =
            error is DioException ? error.response?.statusCode : null;
        if (statusCode == 404) _testSaveEndpointMissing = true;
        if (attempt == 2 || !_isRetryableTestRequestError(error)) {
          _showTestSaveFailure(
            onRetry: () => unawaited(
              _saveTestAttemptProgress(
                answers,
                attemptId,
                manualRetry: true,
              ),
            ),
          );
          return;
        }
        await Future.delayed(Duration(milliseconds: 500 * (1 << attempt)));
      }
    }
  }

  void _showTestSaveFailure({required VoidCallback onRetry}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Natija saqlanmadi, qayta urinib ko‘ring'),
          duration: const Duration(seconds: 12),
          action: SnackBarAction(
            label: 'Qayta yuborish',
            onPressed: onRetry,
          ),
        ),
      );
  }

  Future<void> _startTestAttempt({bool forceNew = false}) async {
    if (_lesson == null) return;
    final lesson = _lesson!;
    if (_isGuest) {
      _testAttemptId ??= 'att_guest_${DateTime.now().millisecondsSinceEpoch}';
      if (forceNew && mounted) {
        setState(() {
          _selectedAnswerIndices.clear();
          _selectedAnswers.clear();
          _quizSubmitted = false;
          _testResult = null;
          _unansweredHighlightIndex = null;
        });
      }
      _syncBackGuard();
      return;
    }
    final localSaved = forceNew
        ? null
        : await StorageService.getActiveLessonTest(
            userId: _currentUserId,
            lessonId: lesson.id,
          );

    if (_localCatalog) {
      if (!mounted) return;
      _testAttemptId = 'att_local_$_operationId';
      if (localSaved?['answers'] is Map) {
        setState(() => _applySavedAnswersMap(localSaved!['answers'] as Map));
      }
      return;
    }
    try {
      final res = await ApiClient().dio.post(
        '/lessons/${lesson.id}/test/start',
        data: {'forceNew': forceNew},
      );
      if (res.data != null && res.data['success'] == true) {
        final data = res.data['data'];
        final attemptId = data['attemptId'] as String?;
        final parsedAll = (data['questions'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((q) {
              final opts = LessonModel.parseStringList(
                q['options'] ?? q['optionsJson'],
              ).map(_sanitizeText).toList();
              return {
                'id': q['id']?.toString() ?? '',
                'prompt': _sanitizeText(
                  (q['text'] ?? q['prompt'] ?? '').toString(),
                ),
                'options': opts,
                'kind': (q['kind'] ?? 'test').toString().trim().toLowerCase(),
              };
            })
            .where((q) => (q['options'] as List<String>).length >= 2)
            .toList();
        final testOnly =
            parsedAll.where((q) => q['kind'] == 'test').toList();
        final qList = testOnly.isNotEmpty ? testOnly : parsedAll;

        if (mounted && qList.isNotEmpty) {
          setState(() {
            _testAttemptId = attemptId;
            _quizQuestions = qList;
            if (forceNew) {
              _selectedAnswerIndices.clear();
              _selectedAnswers.clear();
            }
            if (data['savedAnswers'] is Map) {
              _applySavedAnswersMap(data['savedAnswers'] as Map);
            }
            if (localSaved != null && localSaved['answers'] is Map) {
              _applySavedAnswersMap(localSaved['answers'] as Map);
            }
            _quizSubmitted = false;
            _testResult = null;
            _unansweredHighlightIndex = null;
          });
          _syncBackGuard();
          await StorageService.saveActiveLessonTest(
            userId: _currentUserId,
            lessonId: lesson.id,
            attemptId: attemptId,
            answers: _buildAnswersByQId(),
            step: 4,
          );
          return;
        }
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[LessonReader] Test urinishini boshlash xatosi (${error.runtimeType}).',
        );
      }
    }

    if (mounted) {
      _testAttemptId ??= (localSaved?['attemptId']?.toString()) ??
          'att_local_${DateTime.now().millisecondsSinceEpoch}';
      if (!forceNew && localSaved != null && localSaved['answers'] is Map) {
        setState(() {
          _applySavedAnswersMap(localSaved['answers'] as Map);
        });
      }
      _syncBackGuard();
      await StorageService.saveActiveLessonTest(
        userId: _currentUserId,
        lessonId: lesson.id,
        attemptId: _testAttemptId,
        answers: _buildAnswersByQId(),
        step: 4,
      );
    }
  }

  Future<void> _submitTestAttempt() async {
    if (_lesson == null || _isSavingProgress) return;

    final totalQ = _quizQuestions.length;
    if (totalQ == 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Test savollari yuklanmadi. Qayta urinib ko‘ring.'),
          backgroundColor: Color(0xFFE5484D),
        ),
      );
      return;
    }
    int firstUnanswered = -1;
    for (int i = 0; i < totalQ; i++) {
      final sel = _selectedAnswerIndices[i];
      if (sel == null || sel < 0) {
        firstUnanswered = i;
        break;
      }
    }

    if (firstUnanswered != -1) {
      setState(() {
        _unansweredHighlightIndex = firstUnanswered;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Iltimos, barcha $totalQ ta savolga javob bering! (${_selectedAnswerIndices.length}/$totalQ bajarildi)',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          backgroundColor: const Color(0xFFE5484D),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    // Guest mode: grade immediately in-memory without backend persistence or hanging!
    if (_isGuest) {
      await _gradeTestLocally(saveFailed: false, isGuestPreview: true);
      return;
    }

    setState(() => _isSavingProgress = true);

    final owner = _currentUserId;
    final revision = ApiClient().sessionRevision;
    final answersMap = <String, String>{};
    try {
      for (int i = 0; i < _quizQuestions.length; i++) {
        final q = _quizQuestions[i];
        final qId = q['id']?.toString() ?? '$i';
        final opts = LessonModel.parseStringList(q['options'] ?? q['optionsJson']);
        final selIdx = _selectedAnswerIndices[i] ?? -1;
        answersMap[qId] = (selIdx >= 0 && selIdx < opts.length)
            ? opts[selIdx]
            : (_selectedAnswers[i] ?? '');
      }

      final resultData = _localCatalog || _testAttemptId == null ||
              _testAttemptId!.startsWith('att_local_')
          ? null : await _submitTestToBackend(answersMap);
      if (!mounted || owner != _currentUserId || revision != ApiClient().sessionRevision) return;
      if (resultData != null) {
        final xpAwarded = (resultData['xpAwarded'] as num?)?.toInt() ?? 0;
        final coinsAwarded = (resultData['coinsAwarded'] as num?)?.toInt() ?? 0;
        final correctCount = (resultData['correctCount'] as num?)?.toInt() ??
            (resultData['correct'] as num?)?.toInt() ??
            0;
        final totalCount = (resultData['totalCount'] as num?)?.toInt() ??
            (resultData['total'] as num?)?.toInt() ??
            _quizQuestions.length;
        final normalizedResult = <String, dynamic>{
          ...resultData,
          'correctCount': correctCount,
          'incorrectCount': (resultData['incorrectCount'] as num?)?.toInt() ??
              (totalCount - correctCount).clamp(0, totalCount),
          'totalCount': totalCount,
          'xpAwarded': xpAwarded,
          'coinsAwarded': coinsAwarded,
        };

        if (xpAwarded > 0) {
          ref.read(studentProvider.notifier).updateXP(xpAwarded);
        }
        if (coinsAwarded > 0) {
          ref.read(studentProvider.notifier).updateCoins(coinsAwarded);
        }

        _saveTestDebounce?.cancel();
        await StorageService.clearActiveLessonTest(
          userId: _currentUserId,
          lessonId: _lesson!.id,
        );
        _testSaveEndpointMissing = false;

        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
          setState(() {
            _testResult = normalizedResult;
            _correctCount = correctCount;
            _quizSubmitted = true;
            _isSavingProgress = false;
          });
          _syncBackGuard();
          final passed = normalizedResult['isPassed'] as bool? ??
              ((normalizedResult['percent'] as num?)?.toInt() ?? 0) >= 60;
          if (passed) {
            unawaited(_resolveNextCourseLesson(_lesson!));
          }
        }
        return;
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[LessonReader] Test natijasini qayta ishlash xatosi (${error.runtimeType}).',
        );
      }
    }

    // Keep an offline result visible without hanging or granting cloud rewards.
    _saveTestDebounce?.cancel();
    if (mounted && owner == _currentUserId && revision == ApiClient().sessionRevision) {
      await _gradeTestLocally(saveFailed: true, isGuestPreview: false,
          queuedAnswers: answersMap);
      if (!mounted) return;
      if (_testResult?['pendingSync'] == true) return;
      _showTestSaveFailure(
        onRetry: () => unawaited(_submitTestAttempt()),
      );
    }
  }

  Future<void> _gradeTestLocally({
    required bool saveFailed,
    required bool isGuestPreview,
    Map<String, String>? queuedAnswers,
  }) async {
    final totalQ = _quizQuestions.length;
    int correct = 0;
    final reviews = <Map<String, dynamic>>[];
    final localQuestionsById = {
      for (final question in _lessonTestAnswerKey)
        question['id']?.toString() ?? '': question,
    };
    int keyedCount = 0;
    for (int i = 0; i < totalQ; i++) {
      final q = _quizQuestions[i];
      final selected = _selectedAnswerIndices[i] ?? 0;
      final opts = List<String>.from(q['options'] ?? []);
      final questionId = q['id']?.toString() ?? '';
      final answerKey = localQuestionsById[questionId] ??
          (i < _lessonTestAnswerKey.length
              ? _lessonTestAnswerKey[i]
              : const <String, dynamic>{});
      final correctAnswerRaw = answerKey['correctAnswer']?.toString() ?? '';
      final bundledKey = GuestLocalLessons.answerKeyFor(questionId);
      final correctAnswer = correctAnswerRaw.isNotEmpty
          ? correctAnswerRaw
          : (bundledKey?['correctAnswer'] ?? '');
      final hasKey = correctAnswer.isNotEmpty;
      if (hasKey) keyedCount++;
      final correctOption = opts.indexOf(correctAnswer);
      final isCorr = hasKey &&
          selected >= 0 &&
          selected < opts.length &&
          correctOption >= 0 &&
          selected == correctOption;
      if (isCorr) correct++;
      reviews.add({
        'text': q['prompt'],
        'options': opts,
        'selectedOption': selected,
        'correctOption': correctOption,
        'isCorrect': isCorr,
        'explanation': hasKey
            ? ((answerKey['explanation']?.toString().isNotEmpty == true)
                ? answerKey['explanation']
                : (bundledKey?['explanation'] ?? ''))
            : 'Rasmiy javob kaliti serverda saqlanadi. To‘liq tekshirish uchun hisobingizga kiring.',
      });
    }
    final pct = keyedCount > 0 && totalQ > 0
        ? ((correct / totalQ) * 100).round()
        : 0;
    final resultPayload = {
      'percent': pct,
      'isPassed': keyedCount == totalQ && pct >= 60,
      'correctCount': correct,
      'incorrectCount': keyedCount > 0 ? (totalQ - correct) : 0,
      'totalCount': totalQ,
      'xpAwarded': 0,
      'coinsAwarded': 0,
      'questions': reviews,
      'saveFailed': saveFailed,
      'isGuestPreview': isGuestPreview,
      'answerKeyUnavailable': keyedCount != totalQ,
    };
    if (queuedAnswers != null && queuedAnswers.length == totalQ &&
        totalQ > 0 && _lesson != null && !_isGuest &&
        ref.read(studentProvider).isAuthenticated) {
      final owner = _currentUserId;
      final id = _lesson!.id;
      final revision = ApiClient().sessionRevision;
      final queued = await StorageService.addToSyncQueue({
        'lessonId': id, 'operationId': _operationId,
        if (_testAttemptId != null && !_testAttemptId!.startsWith('att_local_'))
          'attemptId': _testAttemptId,
        'answers': queuedAnswers,
        if (keyedCount == totalQ) 'percent': pct,
      }, userId: owner, queue: OfflineQueue.lesson);
      if (!mounted || owner != _currentUserId || revision != ApiClient().sessionRevision) return;
      if (queued) {
        resultPayload['saveFailed'] = false;
        resultPayload['pendingSync'] = true;
        await StorageService.clearActiveLessonTest(userId: owner, lessonId: id);
        if (!mounted || owner != _currentUserId || revision != ApiClient().sessionRevision) return;
      }
    }
    if (isGuestPreview && _lesson != null) {
      final guest = GuestSessionManager.instance;
      resultPayload['localCoin'] = guest.savesScores && pct >= 60 &&
          keyedCount == totalQ && !guest.completedLessons.contains(_lesson!.id);
      guest.recordTestResult(_lesson!.id, resultPayload);
      if (pct >= 60 && keyedCount == totalQ) {
        ref.read(studentProvider.notifier).markLessonCompleted(
              lessonId: _lesson!.id,
              rewardCoins: guest.savesScores ? 1 : 0,
              rewardXP: 0,
            );
      }
      if (guest.savesScores && keyedCount > 0) {
        setState(() => _isSavingProgress = true);
        final saved = await guest.saveScores();
        if (!mounted) return;
        if (!saved) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Natija qurilmaga yozilmadi. U faqat shu seansda ko‘rinadi.'),
          ));
        }
      }
    }
    setState(() {
      _correctCount = correct;
      _quizSubmitted = true;
      _isSavingProgress = false;
      _testResult = resultPayload;
    });
    _syncBackGuard();
    if (pct >= 60 && _lesson != null) {
      unawaited(_resolveNextCourseLesson(_lesson!));
    }
  }

  Future<Map<String, dynamic>?> _submitTestToBackend(
    Map<String, String> answers,
  ) async {
    final lesson = _lesson;
    if (lesson == null) return null;

    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await ApiClient().dio.post(
              '/lessons/${lesson.id}/test/submit',
              data: {
                'attemptId': _testAttemptId ?? 'att_offline',
                'answers': answers,
              },
              options: Options(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 8),
                sendTimeout: const Duration(seconds: 8),
              ),
            );
        if (response.data?['success'] == true &&
            response.data?['data'] is Map<String, dynamic>) {
          return response.data['data'] as Map<String, dynamic>;
        }
        return null;
      } catch (error) {
        if (kDebugMode) {
          final statusCode =
              error is DioException ? error.response?.statusCode : null;
          debugPrint(
            '[LessonReader] Test natijasini yuborish xatosi (HTTP $statusCode).',
          );
        }
        if (attempt == 1 || !_isRetryableTestRequestError(error)) return null;
        await Future.delayed(Duration(milliseconds: 400 * (1 << attempt)));
      }
    }
    return null;
  }

  Future<CourseLessonTarget?> _nextOnlineLesson(LessonModel currentLesson) async {
    final response = await ApiClient().dio.get(
      '/modules',
      queryParameters: {'grade': currentLesson.grade},
    );
    final rawModules = response.data?['data'];
    if (response.data?['success'] != true || rawModules is! List) {
      throw StateError('Kurs mavzularini yuklab bo‘lmadi.');
    }

    final modules = rawModules
        .whereType<Map>()
        .map((item) => ModuleModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
    return findNextCourseLesson(
      modules: modules,
      currentLesson: currentLesson,
      loadModuleLessons: (moduleId) async {
        final lessonsResponse = await ApiClient().dio.get(
              '/modules/${Uri.encodeComponent(moduleId)}/lessons',
            );
        final rawLessons = lessonsResponse.data?['data'];
        if (lessonsResponse.data?['success'] != true || rawLessons is! List) {
          throw StateError('Mavzu darslarini yuklab bo‘lmadi.');
        }
        return rawLessons
            .whereType<Map>()
            .map((item) =>
                LessonModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      },
    );
  }

  Future<void> _resolveNextCourseLesson(LessonModel currentLesson) async {
    if (!mounted) return;
    final guest = _isGuest;
    final revision = ApiClient().sessionRevision;
    bool stale() => !mounted || !_quizSubmitted ||
        revision != ApiClient().sessionRevision || guest != _isGuest;
    setState(() {
      _isResolvingNextLesson = true;
      _courseFinished = false;
      _nextCourseTarget = null;
      _nextLessonResolutionError = null;
    });

    try {
      final target = guest || _localCatalog || _testResult?['pendingSync'] == true
          ? await GuestLocalLessons.nextLesson(currentLesson)
          : await _nextOnlineLesson(currentLesson);

      if (stale()) return;
      setState(() {
        _nextCourseTarget = target;
        _courseFinished = target == null;
        _isResolvingNextLesson = false;
      });
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[LessonReader] Keyingi darsni aniqlashda xatolik: $error');
      }
      if (stale()) return;
      setState(() {
        _isResolvingNextLesson = false;
        _nextLessonResolutionError = guest
            ? 'Keyingi dars qurilmada topilmadi. Mavzularga qayting.'
            : 'Keyingi darsni aniqlab bo‘lmadi. Internetni tekshirib qayta urinib ko‘ring.';
      });
    }
  }

  void _navigateToNextCourseLesson() {
    if (_courseFinished) {
      if (_isGuest) {
        context.go('/kids/lessons');
      } else {
        context.pushReplacement('/kids/lesson-complete');
      }
      return;
    }
    final target = _nextCourseTarget;
    if (target != null) {
      context.pushReplacement(
        '/kids/lesson/${Uri.encodeComponent(target.lesson.id)}',
      );
    }
  }

  void _retryTest() {
    _operationId = const Uuid().v4();
    _saveTestDebounce?.cancel();
    _testAttemptId = null;
    setState(() {
      _selectedAnswerIndices.clear();
      _selectedAnswers.clear();
      _quizSubmitted = false;
      _testResult = null;
      _unansweredHighlightIndex = null;
      _showErrorsOnly = false;
      _nextCourseTarget = null;
      _isResolvingNextLesson = false;
      _courseFinished = false;
      _testSaveEndpointMissing = false;
      _nextLessonResolutionError = null;
      _questionReviewKeys = [];
    });
    _syncBackGuard();
    _startTestAttempt(forceNew: true);
  }

  void _fetchLesson() async {
    if (_isGuest) {
      await GuestLocalLessons.ensureLoaded();
      if (mounted && _isGuest) _loadFallbackLesson();
      return;
    }
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTest) {
      _loadFallbackLesson();
      return;
    }

    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiClient().dio.get(
            '/lessons/${widget.lessonId}',
            options: Options(
              extra: ApiClient.bundledRead,
              validateStatus: (status) => true,
              sendTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 6),
            ),
          );

      if (res.statusCode == 200 &&
          res.data != null &&
          res.data['success'] == true) {
        final data = res.data['data'];
        final lesson = LessonModel.fromJson(data);

        // Extract quiz questions strictly belonging to this lesson (test kind preferred).
        final allQuestions = <Map<String, dynamic>>[];
        if (lesson.questions.isNotEmpty) {
          for (final q in lesson.questions) {
            if (q.options.length < 2) continue;
            allQuestions.add({
              'id': q.id,
              'prompt': q.prompt,
              'options': q.options,
              'correctAnswer': q.correctAnswer,
              'explanation': q.explanation,
              'kind': q.kind.toLowerCase(),
            });
          }
        } else if (data['sections'] != null &&
            (data['sections'] as List).isNotEmpty) {
          for (final sec in data['sections']) {
            if (sec['questions'] != null &&
                (sec['questions'] as List).isNotEmpty) {
              for (final q in sec['questions']) {
                final sectionOpts = LessonModel.parseStringList(
                  q['options'] ?? q['optionsJson'],
                );
                if (sectionOpts.length < 2) continue;
                allQuestions.add({
                  'id': q['id'],
                  'prompt': q['prompt'] ?? '',
                  'options': sectionOpts,
                  'correctAnswer': q['correctAnswer'] ?? '',
                  'explanation': q['explanation'] ?? '',
                  'kind': (q['kind'] ?? 'test').toString().toLowerCase(),
                });
              }
            }
          }
        }

        final testOnly =
            allQuestions.where((q) => q['kind'] == 'test').toList();
        var questions = testOnly.isNotEmpty ? testOnly : allQuestions;
        // Offline bundle fallback strictly for THIS exact lessonId if API omitted options.
        if (questions.isEmpty) {
          await GuestLocalLessons.ensureLoaded();
          final localForLesson = GuestLocalLessons.resolve(lesson.id);
          if (localForLesson.lesson.id == lesson.id &&
              localForLesson.questions.isNotEmpty) {
            questions = localForLesson.questions;
          }
        }
        _lessonTestAnswerKey = questions
            .map((question) => Map<String, dynamic>.from(question))
            .toList();

        final localActive = await StorageService.getActiveLessonTest(
          userId: _currentUserId,
          lessonId: lesson.id,
        );
        final hasServerActive = lesson.activeTestAttempt != null;
        final hasLocalActive = localActive != null;
        final shouldResumeTest =
            lesson.isReview || hasServerActive || hasLocalActive;

        if (mounted) {
          setState(() {
            _lesson = lesson;
            _quizQuestions = questions;
            _isLoading = false;
            _errorMessage = null;
            if (shouldResumeTest) {
              _currentStep = 4;
            }
          });
          if (shouldResumeTest) {
            await _startTestAttempt();
          }
          _syncBackGuard();
          return;
        }
      } else if (res.statusCode == 404) {
        // Safe graceful fallback for offline / unseeded lesson IDs
        if (mounted) {
          _loadFallbackLesson();
          return;
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('ℹ️ [LessonReader] Darsni yuklashda ogohlantirish: $e');
      }
    }

    if (mounted) {
      _loadFallbackLesson();
    }
  }

  Future<void> _loadFallbackLesson() async {
    await GuestLocalLessons.ensureLoaded();
    if (!mounted) return;
    _localCatalog = true;
    final local = GuestLocalLessons.resolve(widget.lessonId);
    final lesson = local.lesson;
    final fallbackQuestions = local.questions;

    if (mounted) {
      setState(() {
        _lesson = lesson;
        _quizQuestions = fallbackQuestions;
        _lessonTestAnswerKey = fallbackQuestions
            .map((question) => Map<String, dynamic>.from(question))
            .toList();
        _isLoading = false;
      });
    }
  }

  Future<void> _completeLesson() async {
    if (_lesson == null || _isSavingProgress) return;
    if (_isGuest) {
      ref.read(studentProvider.notifier).markLessonCompleted(
            lessonId: _lesson!.id,
            rewardCoins: 0,
            rewardXP: 0,
          );
      if (mounted) {
        _showSuccessDialog(false, 0, 0);
      }
      return;
    }

    setState(() => _isSavingProgress = true);

    try {
      final res =
          await ApiClient().dio.post('/lessons/${_lesson!.id}/complete');
      if (res.data['success'] == true) {
        final data = res.data['data'];
        final isFirst = data['isFirstCompletion'] == true;
        final coins = data['coinsAwarded'] as int? ??
            (isFirst ? _lesson!.rewardCoins : 0);
        final xp =
            data['xpAwarded'] as int? ?? (isFirst ? _lesson!.rewardXP : 0);

        ref.read(studentProvider.notifier).markLessonCompleted(
              lessonId: _lesson!.id,
              rewardCoins: coins,
              rewardXP: xp,
            );

        if (!mounted) return;
        _showSuccessDialog(isFirst, coins, xp);
        return;
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isSavingProgress = false);
      }
    }

    // No verified receipt means no change to the spendable wallet.
    if (!mounted || _isGuest) return;
    ref.read(studentProvider.notifier).markLessonCompleted(
          lessonId: _lesson!.id,
          rewardCoins: 0,
          rewardXP: 0,
        );

    if (mounted) {
      _showSuccessDialog(false, 0, 0);
    }
  }

  void _showSuccessDialog(bool isFirst, int coins, int xp) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: Color(0xFFECFDF5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.stars_rounded,
                    color: Color(0xFF10B981), size: 44),
              ),
              const SizedBox(height: 16),
              const Text(
                'Dars muvaffaqiyatli yakunlandi!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                isFirst
                    ? 'Siz ${_quizQuestions.length} ta savoldan $_correctCount tasiga to‘g‘ri javob berdingiz va yutuqlarni qo‘lga kiritdingiz!'
                    : 'Siz ${_quizQuestions.length} ta savoldan $_correctCount tasiga to‘g‘ri javob berdingiz.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 18),
              if (isFirst)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0xFFFED7AA)),
                      ),
                      child: Row(
                        children: [
                          const XpCoin(size: 16, showGlow: false),
                          const SizedBox(width: 4),
                          Text('+$xp XP',
                              style: const TextStyle(
                                  color: Color(0xFFD97706),
                                  fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEFCE8),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0xFFFEF08A)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.monetization_on_rounded,
                              color: Color(0xFFCA8A04), size: 16),
                          const SizedBox(width: 4),
                          Text('+$coins',
                              style: const TextStyle(
                                  color: Color(0xFFCA8A04),
                                  fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    context.pop(); // Go back to lesson list or map
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6C47FF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Darslar ro‘yxatiga qaytish',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final student = ref.watch(studentProvider).student;
    final coins = student?.coinBalance ?? 0;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: colors.bg,
        body: Center(
          child: CircularProgressIndicator(color: colors.primary),
        ),
      );
    }

    if (_lesson == null) {
      return Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.card,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_rounded, color: colors.ink),
            onPressed: () => context.pop(),
          ),
          title: Text('Dars',
              style: TextStyle(color: colors.ink, fontWeight: FontWeight.bold)),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.menu_book_rounded, size: 64, color: colors.primary),
                const SizedBox(height: 16),
                Text(
                  _errorMessage ?? 'Dars topilmadi yoki vaqtincha ochilmadi.',
                  style: TextStyle(
                      color: colors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _fetchLesson,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Qayta urinish'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final lesson = _lesson!;

    return PopScope(
      canPop: !_isInActiveMiniTest,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isInActiveMiniTest) {
          _showTestLockDialog();
        }
      },
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.card,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded,
                size: 20, color: colors.ink),
            tooltip: 'Orqaga',
            onPressed: () {
              if (_isInActiveMiniTest) {
                _showTestLockDialog();
              } else {
                context.pop();
              }
            },
          ),
          title: Text(
            lesson.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: colors.ink,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: CoinBadge(count: coins, size: 24),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // Top Step Progress Indicator (1 of 5)
              _buildStepIndicator(colors),

              // Step Content Area
              Expanded(
                child: context.isCompact
                    ? SingleChildScrollView(
                        key: _readingKey(lesson),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 16),
                        child: _buildCurrentStepContent(colors, lesson),
                      )
                    : (context.isExpanded
                        ? _buildExpandedTwoPanel(colors, lesson)
                        : DecoratedBox(
                            decoration: mathCityWideBackdropDecoration(
                                Theme.of(context).brightness ==
                                    Brightness.dark),
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 680),
                                child: SingleChildScrollView(
                                  key: _readingKey(lesson),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 16),
                                  child:
                                      _buildCurrentStepContent(colors, lesson),
                                ),
                              ),
                            ),
                          )),
              ),

              // Bottom Navigation Bar (Orqaga / Keyingi)
              _buildBottomNav(colors, lesson),
            ],
          ),
        ),
      ),
    );
  }

  // Preserve position while answering, but open each step and the score
  // summary at the top, even when the last answer was far down the page.
  Key _readingKey(LessonModel lesson) =>
      ValueKey((lesson.id, _currentStep, _quizSubmitted));

  Widget _buildExpandedTwoPanel(AppThemeColors colors, LessonModel lesson) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Comfortable 760px reading/learning column
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: colors.border),
                    ),
                    child: SingleChildScrollView(
                      key: _readingKey(lesson),
                      child: _buildCurrentStepContent(colors, lesson),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              // Side Progress & Steps Panel
              SizedBox(
                width: 260,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dars qadamlari',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (int s = 1; s <= 5; s++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: s == _currentStep
                                  ? const Color(0xFF6C3CE0)
                                      .withValues(alpha: 0.14)
                                  : colors.bg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: s == _currentStep
                                    ? const Color(0xFF6C3CE0)
                                    : colors.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  s < _currentStep
                                      ? Icons.check_circle_rounded
                                      : (s == _currentStep
                                          ? Icons.play_circle_filled_rounded
                                          : Icons.circle_outlined),
                                  size: 16,
                                  color: s <= _currentStep
                                      ? const Color(0xFF6C3CE0)
                                      : colors.muted,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '$s-qadam',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: s == _currentStep
                                          ? FontWeight.w900
                                          : FontWeight.w700,
                                      color: s == _currentStep
                                          ? const Color(0xFF6C3CE0)
                                          : colors.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          const Text('🎯', style: TextStyle(fontSize: 16)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Jarayon: ${((_currentStep / 5) * 100).round()}%',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepIndicator(AppThemeColors colors) {
    if (_lesson?.isReview == true) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: colors.card,
          border: Border(bottom: BorderSide(color: colors.border, width: 1)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFC83D).withOpacity(0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('📝', style: TextStyle(fontSize: 18)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _lesson?.title ?? 'Nazorat ishi',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF6C3CE0),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _isGuest
                        ? '${_quizQuestions.length} ta test savoli'
                        : '${_quizQuestions.length} ta test savoli · ${_lesson!.rewardXP} XP · ${_lesson!.rewardCoins} 🪙',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: colors.card,
        border: Border(bottom: BorderSide(color: colors.border, width: 1)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${_currentStep + 1}-qadam: ${_stepTitles[_currentStep]}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6C3CE0),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_currentStep + 1} / ${_stepTitles.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 5 Circular Progress Dots with connecting lines
          Row(
            children: [
              for (int i = 0; i < _stepTitles.length; i++) ...[
                // Dot
                AnimatedBuilder(
                  animation: _pulseAnimation,
                  builder: (context, child) {
                    final isPassed = i < _currentStep;
                    final isCurrent = i == _currentStep;

                    return Transform.scale(
                      scale: isCurrent ? _pulseAnimation.value : 1.0,
                      child: Container(
                        width: isCurrent ? 18 : 12,
                        height: isCurrent ? 18 : 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: isCurrent || isPassed
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFF6C3CE0),
                                    Color(0xFF7C4DFF)
                                  ],
                                )
                              : null,
                          color: isCurrent || isPassed ? null : colors.border,
                          boxShadow: isCurrent
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFF7C4DFF)
                                        .withOpacity(0.5),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                        child: isPassed
                            ? const Icon(
                                Icons.check,
                                size: 8,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    );
                  },
                ),
                // Connector line
                if (i < _stepTitles.length - 1)
                  Expanded(
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: i < _currentStep
                            ? const Color(0xFF7C4DFF)
                            : colors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStepContent(AppThemeColors colors, LessonModel lesson) {
    switch (_currentStep) {
      case 0:
        return _buildStepKirish(colors, lesson);
      case 1:
        return _buildStepTushuntirish(colors, lesson);
      case 2:
        return _buildStepMisollar(colors, lesson);
      case 3:
        return _buildStepMashq(colors, lesson);
      case 4:
        return _buildStepMiniTest(colors, lesson);
      default:
        return const SizedBox();
    }
  }

  Widget _buildStepKirish(AppThemeColors colors, LessonModel lesson) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emoji = lesson.emoji ?? lesson.icon ?? '🔷';
    final keyPoints = lesson.keyPoints.isNotEmpty
        ? lesson.keyPoints
        : [
            'Mavzuni diqqat bilan o‘rganamiz.',
            'Misollarni qadam-baqadam ko‘rib chiqamiz.',
            'Mashqlarni mustaqil bajarib ko‘ramiz.'
          ];
    final miniExample =
        lesson.miniExample ?? '🔴 (doira) va 🟦 (kvadrat) — har xil shakllar!';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Hero Card (~220px, radius 28, gradient #7C4DFF -> #5B2EE6)
        Container(
          constraints: const BoxConstraints(minHeight: 220),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7C4DFF), Color(0xFF5B2EE6)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF5B2EE6).withOpacity(0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Chapter pill
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${lesson.grade}-SINF • ${(lesson.chapterTitle ?? 'MATEMATIKA').toUpperCase()}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Floating 2s Animated Emoji
              AnimatedBuilder(
                animation: _floatAnimation,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, _floatAnimation.value),
                    child: child,
                  );
                },
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    emoji,
                    style: const TextStyle(fontSize: 48),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title
              Text(
                lesson.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 2. "Bugun nimani o‘rganamiz?" Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF160E36) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF6C3CE0).withOpacity(0.2)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6C3CE0).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.track_changes_rounded,
                        color: Color(0xFF6C3CE0), size: 18),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bugun nimani o‘rganamiz?',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF6C3CE0),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                lesson.intro ?? lesson.description,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. "Esda tuting" Block (#FFF6D6)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF282010) : const Color(0xFFFFF6D6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? const Color(0xFF6B5310) : const Color(0xFFFFE082),
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Text('💡', style: TextStyle(fontSize: 20)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Esda tuting!',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...keyPoints.map((point) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '• ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFD97706),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          point,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFFDE68A)
                                : const Color(0xFF78350F),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. "Keling, ko‘ramiz" Visual Example Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1738) : const Color(0xFFF8F7FF),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF7C4DFF).withOpacity(0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Text('👀', style: TextStyle(fontSize: 20)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Keling, ko‘ramiz!',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF6C3CE0),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  miniExample,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 5. "Boshlaymiz! 🚀" Big Button
        GestureDetector(
          onTap: () {
            _recordStep(1);
            setState(() {
              _currentStep = 1;
            });
          },
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6C3CE0), Color(0xFF7C4DFF)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6C3CE0).withOpacity(0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Boshlaymiz! 🚀',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Subtext under button
        Center(
          child: Text(
            _isGuest
                ? '~${lesson.estMinutes} daqiqa · ${_quizQuestions.length} ta test savoli'
                : '~${lesson.estMinutes} daqiqa · +${lesson.rewardXP} XP · +${lesson.rewardCoins} 🪙',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.muted,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildStepTushuntirish(AppThemeColors colors, LessonModel lesson) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Formula Banner if available
        if (lesson.formulaLatex != null && lesson.formulaLatex!.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colors.primary.withOpacity(0.12),
                  colors.primary.withOpacity(0.04)
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.primary.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                Text(
                  'Asosiy Formula / Qoida',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  lesson.formulaLatex!,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: colors.ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],

        // Visual Diagram
        _buildVisualDiagram(lesson),
        const SizedBox(height: 18),

        // Detailed Explanation Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.menu_book_rounded,
                      color: colors.primary, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Nazariy tushunchalar',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: colors.ink),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              MathMarkdownView(
                content: _sanitizeText(
                  (lesson.textExplanation != null &&
                          lesson.textExplanation!.trim().isNotEmpty)
                      ? lesson.textExplanation!
                      : ((lesson.contentMd != null &&
                              lesson.contentMd!.trim().isNotEmpty)
                          ? lesson.contentMd!
                          : '''### Qoidaning mohiyati
Har qanday matematik amal va formula aniq mantiqqa tayanadi.
Qoidalarni yodlashdan ko‘ra, ularning kelib chiqish sababini tushunish muhimroq.

- Diqqat bilan shartni o‘qing.
- Amallar tartibiga e’tibor bering.
- Natijani tekshirishni unutmang.'''),
                ),
              ),
              if (lesson.keyPoints.isNotEmpty) ...[
                const SizedBox(height: 14),
                ...lesson.keyPoints.map(
                  (kp) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_rounded,
                            size: 16, color: colors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _sanitizeText(kp),
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: colors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepMisollar(AppThemeColors colors, LessonModel lesson) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.calculate_rounded, color: colors.primary, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ishlangan misollar',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: colors.ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (lesson.examples.isNotEmpty) ...[
          ...lesson.examples.asMap().entries.map((entry) {
            final idx = entry.key;
            final ex = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _buildExampleCard(
                number: '${idx + 1}',
                title: _sanitizeText(ex.title),
                problem: _sanitizeText(ex.problem),
                solution: _sanitizeText(ex.solution),
                colors: colors,
              ),
            );
          }),
        ] else ...[
          // Example 1
          _buildExampleCard(
            number: '1',
            title: 'Asosiy misol',
            problem: _sanitizeText(lesson.miniExample ??
                'Berilgan qoida asosida hisoblash amalini qadam-baqadam bajaring.'),
            solution:
                '1-qadam: Shartni diqqat bilan o‘qiymiz.\n2-qadam: Xona birliklari yoki amal tartibini qo‘llaymiz.\n3-qadam: Yakuniy natijani tekshiramiz.',
            colors: colors,
          ),
          const SizedBox(height: 14),

          // Example 2
          _buildExampleCard(
            number: '2',
            title: 'Amaliy masala',
            problem:
                'Kundalik hayotda "${lesson.title}" mavzusi qanday qo‘llaniladi?',
            solution:
                'Tushunchani real narsalar (taqsimot, o‘lchash, hisob) bilan solishtirib yechim topamiz.',
            colors: colors,
          ),
        ],
      ],
    );
  }

  Widget _buildExampleCard({
    required String number,
    required String title,
    required String problem,
    required String solution,
    required AppThemeColors colors,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Misol $number',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: colors.ink),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            problem,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: colors.ink),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border.withOpacity(0.5)),
            ),
            child: Text(
              solution,
              style: TextStyle(fontSize: 12, height: 1.45, color: colors.muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepMashq(AppThemeColors colors, LessonModel lesson) {
    final practiceQs = lesson.practice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (practiceQs.isNotEmpty) ...[
          Row(
            children: [
              Icon(Icons.edit_note_rounded, color: colors.primary, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tayyorlov mashqlari (${practiceQs.length} ta)',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...practiceQs.asMap().entries.map((entry) {
            final idx = entry.key;
            final q = entry.value;
            final selectedIdx = _practiceSelected[idx];
            final hasAnswered = selectedIdx != null;
            final selectedText = hasAnswered && selectedIdx < q.options.length
                ? q.options[selectedIdx]
                : null;
            final isCorrect = hasAnswered && selectedText == q.correctAnswer;

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: !hasAnswered
                      ? colors.border
                      : (isCorrect
                          ? const Color(0xFF2EB67D)
                          : const Color(0xFFE5484D)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mashq ${idx + 1}: ${_sanitizeText(q.prompt)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...q.options.asMap().entries.map((optEntry) {
                    final oIdx = optEntry.key;
                    final optText = _sanitizeText(optEntry.value);
                    final isPicked = selectedIdx == oIdx;
                    final isRightOpt = optEntry.value == q.correctAnswer;
                    Color bg = colors.bg;
                    Color border = colors.border;
                    if (hasAnswered) {
                      if (isRightOpt) {
                        bg = const Color(0xFFECFDF5);
                        border = const Color(0xFF2EB67D);
                      } else if (isPicked) {
                        bg = const Color(0xFFFEF2F2);
                        border = const Color(0xFFE5484D);
                      }
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          setState(() {
                            _practiceSelected[idx] = oIdx;
                          });
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: border),
                          ),
                          child: Text(
                            '${String.fromCharCode(65 + oIdx)}) $optText',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  isPicked ? FontWeight.w800 : FontWeight.w600,
                              color: colors.ink,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  if (hasAnswered && q.explanation.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '💡 ${_sanitizeText(q.explanation)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isCorrect
                            ? const Color(0xFF15803D)
                            : const Color(0xFFB91C1C),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
        ],

        // Common Mistakes Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFFCA5A5).withOpacity(0.4)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Color(0xFFEF4444), size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Keng tarqalgan xatolar',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFB91C1C),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10),
              Text(
                '• Amallar tartibini buzish (ko‘paytirish/bo‘lishni qo‘shish/ayirishdan keyin bajarish).\n'
                '• Ishoralarni unutib qoldirish (minus va plyus qoidalari).\n'
                '• Masala shartini oxirigacha diqqat bilan o‘qimaslik.',
                style: TextStyle(
                    fontSize: 13, height: 1.45, color: Color(0xFF991B1B)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // AI Ustoz Tip Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF86EFAC).withOpacity(0.4)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.smart_toy_rounded,
                  color: Color(0xFF16A34A), size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Maslahat',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF15803D),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Mini-testda ${_quizQuestions.length} ta savol bor. '
                      'Testdan o‘tish uchun kamida 60% to‘g‘ri javob bering.'
                      '${!_isGuest ? '' : GuestSessionManager.instance.savesScores ? ' Ball va urinishlar shu qurilmada saqlanadi.' : ' Natija faqat shu mehmon seansida saqlanadi.'}',
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: const Color(0xFF166534).withOpacity(0.9)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepMiniTest(AppThemeColors colors, LessonModel lesson) {
    if (_quizSubmitted && _testResult != null) {
      return _buildTestResultView(_testResult!);
    }

    final totalCount = _quizQuestions.length;
    final answeredCount = _selectedAnswerIndices.length;

    if (totalCount == 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          children: [
            Icon(Icons.quiz_outlined, size: 42, color: colors.muted),
            const SizedBox(height: 12),
            Text(
              'Bu mavzu uchun mini-test savollari hozircha mavjud emas.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () {
                _fetchLesson();
                _startTestAttempt(forceNew: true);
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Qayta urinish'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Icon(Icons.quiz_rounded, color: colors.primary, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Nazorat mini-testi',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: colors.ink,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colors.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$totalCount ta savol',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: colors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Sticky progress counter card
        Container(
          margin: const EdgeInsets.only(bottom: 18),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Javob berildi: $answeredCount/$totalCount',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                      ),
                    ),
                  ),
                  Text(
                    '${totalCount > 0 ? ((answeredCount / totalCount) * 100).round() : 0}%',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: totalCount > 0 ? answeredCount / totalCount : 0.0,
                  backgroundColor: colors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
                  minHeight: 8,
                ),
              ),
            ],
          ),
        ),

        // Render each question card
        ..._quizQuestions.asMap().entries.map((entry) {
          final qIdx = entry.key;
          final q = entry.value;
          final prompt = q['prompt'] as String;
          final options = List<String>.from(q['options'] ?? []);
          final userSelectedIdx = _selectedAnswerIndices[qIdx];
          final isHighlighted = _unansweredHighlightIndex == qIdx;

          return Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isHighlighted ? const Color(0xFFE5484D) : colors.border,
                width: isHighlighted ? 2.0 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: isHighlighted
                      ? const Color(0xFFE5484D).withOpacity(0.08)
                      : Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: userSelectedIdx != null
                            ? colors.primary.withOpacity(0.12)
                            : (isHighlighted
                                ? const Color(0xFFFEE2E2)
                                : colors.bg),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isHighlighted
                              ? const Color(0xFFE5484D)
                              : colors.border,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${qIdx + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: userSelectedIdx != null
                              ? colors.primary
                              : (isHighlighted
                                  ? const Color(0xFFE5484D)
                                  : colors.muted),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        prompt,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: colors.ink,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Option Cards
                ...options.asMap().entries.map((optEntry) {
                  final optIdx = optEntry.key;
                  final optText = optEntry.value;
                  final isSelected = userSelectedIdx == optIdx;
                  final optLetter = String.fromCharCode(65 + optIdx);

                  Color tileColor = colors.bg;
                  Color borderColor = colors.border;
                  Color textColor = colors.ink;

                  if (isSelected) {
                    tileColor = colors.primary.withOpacity(0.08);
                    borderColor = colors.primary;
                    textColor = colors.primary;
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        setState(() {
                          _selectedAnswerIndices[qIdx] = optIdx;
                          _selectedAnswers[qIdx] = optText;
                          if (_unansweredHighlightIndex == qIdx) {
                            _unansweredHighlightIndex = null;
                          }
                        });
                        _persistActiveTestProgress();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: tileColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor, width: 1.5),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? colors.primary
                                    : Colors.transparent,
                                border:
                                    Border.all(color: borderColor, width: 1.5),
                              ),
                              alignment: Alignment.center,
                              child: isSelected
                                  ? const Icon(Icons.check,
                                      size: 14, color: Colors.white)
                                  : Text(
                                      optLetter,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: colors.muted,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                optText,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTestResultView(Map<String, dynamic> result) {
    final colors = AppThemeColors.of(context);
    final percent = result['percent'] as int? ?? 0;
    final correctCount = result['correctCount'] as int? ?? 0;
    final totalCount = result['totalCount'] as int? ?? 20;
    final isPassed = result['isPassed'] as bool? ?? (percent >= 60);
    final xpAwarded = result['xpAwarded'] as int? ?? 0;
    final coinsAwarded = result['coinsAwarded'] as int? ?? 0;
    final rawReviews = (result['questions'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    if (_questionReviewKeys.length != rawReviews.length) {
      _questionReviewKeys =
          List.generate(rawReviews.length, (_) => GlobalKey());
    }
    final visibleReviewIndexes =
        List.generate(rawReviews.length, (index) => index)
            .where((index) =>
                !_showErrorsOnly || rawReviews[index]['isCorrect'] != true)
            .toList();
    final questionStatuses =
        rawReviews.map((review) => review['isCorrect'] as bool?).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (result['localCoin'] == true)
          const Text('+1 mehmon tangasi · faqat shu qurilmada'),
        if (result['pendingSync'] == true)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Natija saqlandi. Server javoblarni tekshirganidan so‘ng tanga balansda ko‘rinadi.',
              textAlign: TextAlign.center),
          ),
        if (result['saveFailed'] == true) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppThemeMetrics.resultCardInset),
            decoration: BoxDecoration(
              color: AppColors.resultDanger.withOpacity(0.08),
              borderRadius:
                  BorderRadius.circular(AppThemeMetrics.resultControlRadius),
              border: Border.all(
                color: AppColors.resultDanger.withOpacity(0.25),
              ),
            ),
            child: Text(
              'Natija saqlanmadi, qayta urinib ko‘ring.',
              textAlign: TextAlign.center,
              style: AppTextStyles.resultBody.copyWith(
                color: AppColors.resultDanger,
              ),
            ),
          ),
          const SizedBox(height: AppThemeMetrics.resultCardInset),
        ],
        ResultStaggeredItem(
          index: 0,
          child: ResultHeader(
            percent: percent,
            correctCount: correctCount,
            totalCount: totalCount,
            isPassed: isPassed,
          ),
        ),
        const SizedBox(height: AppThemeMetrics.resultSectionGap),
        ResultStaggeredItem(
          index: 1,
          child: ResultStatsRow(
            correctCount: correctCount,
            incorrectCount: (totalCount - correctCount).clamp(0, totalCount),
          ),
        ),
        const SizedBox(height: AppThemeMetrics.resultSectionGap),
        if (result['isGuestPreview'] != true) ...[
          ResultStaggeredItem(
            index: 2,
            child: XpCard(
              xpAwarded: xpAwarded,
              coinsAwarded: coinsAwarded,
              isPassed: isPassed,
            ),
          ),
          const SizedBox(height: 18),
        ],
        if (rawReviews.isNotEmpty)
          ResultStaggeredItem(
            index: 3,
            child: QuestionProgressChips(
              statuses: questionStatuses,
              onSelected: (index) {
                if (_showErrorsOnly && questionStatuses[index] == true) {
                  setState(() => _showErrorsOnly = false);
                }
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final reviewContext = index < _questionReviewKeys.length
                      ? _questionReviewKeys[index].currentContext
                      : null;
                  if (reviewContext != null) {
                    Scrollable.ensureVisible(
                      reviewContext,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeInOut,
                      alignment: 0.08,
                    );
                  }
                });
              },
            ),
          ),
        const SizedBox(height: AppThemeMetrics.resultWideGap),
        const SizedBox(height: AppThemeMetrics.resultLargeGap),
        Row(
          children: [
            Expanded(
              child: Text(
                'Savollar tahlili (${visibleReviewIndexes.length}/${rawReviews.length})',
                style: AppTextStyles.resultSectionTitle
                    .copyWith(color: colors.ink),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: _showErrorsOnly ? colors.primary : colors.field,
                borderRadius:
                    BorderRadius.circular(AppThemeMetrics.resultChipRadius),
                border: Border.all(
                  color: _showErrorsOnly ? colors.primary : colors.border,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius:
                      BorderRadius.circular(AppThemeMetrics.resultChipRadius),
                  onTap: () => setState(
                    () => _showErrorsOnly = !_showErrorsOnly,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppThemeMetrics.resultFieldInset,
                      vertical: AppThemeMetrics.resultInlineGap,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showErrorsOnly
                              ? Icons.visibility_rounded
                              : Icons.filter_alt_outlined,
                          size: 16,
                          color:
                              _showErrorsOnly ? Colors.white : colors.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _showErrorsOnly
                              ? 'Barchasini ko‘rish'
                              : 'Faqat xatolar',
                          style: AppTextStyles.resultCaption.copyWith(
                            color:
                                _showErrorsOnly ? Colors.white : colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppThemeMetrics.resultCardInset),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) => SizeTransition(
              sizeFactor: animation,
              axisAlignment: -1,
              child: FadeTransition(opacity: animation, child: child),
            ),
            layoutBuilder: (currentChild, previousChildren) =>
                currentChild ?? const SizedBox.shrink(),
            child: Column(
              key: ValueKey(_showErrorsOnly),
              children: [
                for (var visibleIndex = 0;
                    visibleIndex < visibleReviewIndexes.length;
                    visibleIndex++)
                  Builder(
                    builder: (context) {
                      final reviewIndex = visibleReviewIndexes[visibleIndex];
                      final review = rawReviews[reviewIndex];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ResultStaggeredItem(
                          key: ValueKey(
                            'review-$reviewIndex-$_showErrorsOnly',
                          ),
                          index: visibleIndex + 4,
                          child: QuestionReviewCard(
                            key: _questionReviewKeys[reviewIndex],
                            questionNumber: reviewIndex + 1,
                            prompt: (review['text'] ?? review['prompt'] ?? '')
                                .toString(),
                            options: List<String>.from(
                              review['options'] as List? ?? const [],
                            ),
                            selectedOptionIndex:
                                review['selectedOption'] as int? ?? -1,
                            correctOptionIndex:
                                review['correctOption'] as int? ?? 0,
                            isCorrect: review['isCorrect'] as bool? ?? false,
                            explanation:
                                review['explanation']?.toString() ?? '',
                          ),
                        ),
                      );
                    },
                  ),
                if (visibleReviewIndexes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppThemeMetrics.resultLargeGap,
                    ),
                    child: Text(
                      _showErrorsOnly
                          ? 'Xatolar topilmadi — ajoyib natija!'
                          : 'Savollar tahlili mavjud emas.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.resultBody.copyWith(
                        color: colors.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVisualDiagram(LessonModel lesson) {
    final title = lesson.title.toLowerCase();
    final isFraction = title.contains('kasr');
    final isPercentage = title.contains('foiz');

    if (isFraction) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.kidsBorder, width: 1.2),
        ),
        child: Column(
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: CustomPaint(
                painter:
                    FractionPiePainter(highlightedSlices: 1, totalSlices: 4),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '1/4 — To‘rtdan bir qism (chorak)',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: AppColors.kidsDarkText),
            ),
          ],
        ),
      );
    } else if (isPercentage) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.kidsBorder, width: 1.2),
        ),
        child: Column(
          children: [
            const Text('Foiz shkalasi: 100% — Butun',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 28,
                color: const Color(0xFFEFF0FA),
                child: Row(
                  children: [
                    Expanded(
                        flex: 25,
                        child: Container(
                            color: const Color(0xFF6C5CE7),
                            child: const Center(
                                child: Text('25%',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold))))),
                    Expanded(
                        flex: 25,
                        child: Container(
                            color: const Color(0xFF8B7CF6),
                            child: const Center(
                                child: Text('50%',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold))))),
                    Expanded(
                        flex: 50,
                        child: Container(
                            color: const Color(0xFFDED6FF),
                            child: const Center(
                                child: Text('100%',
                                    style: TextStyle(
                                        color: Color(0xFF4C3EC7),
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold))))),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      final emoji = lesson.emoji ?? lesson.icon ?? '📐';
      final example = lesson.miniExample ?? lesson.intro ?? lesson.title;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.kidsBorder, width: 1.2),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 40)),
            const SizedBox(height: 10),
            Text(
              example,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Color(0xFF6C47FF),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildBottomNav(AppThemeColors colors, LessonModel lesson) {
    if (_currentStep == 0) {
      return const SizedBox.shrink();
    }

    final isLastStep = _currentStep == _stepTitles.length - 1;
    final inActiveTest = isLastStep && !_quizSubmitted;
    final allQuestionsAnswered = _quizQuestions.isNotEmpty &&
        List.generate(_quizQuestions.length, (i) => i).every((i) {
          final sel = _selectedAnswerIndices[i];
          return sel != null && sel >= 0;
        });

    if (isLastStep && _quizSubmitted && _testResult != null) {
      final result = _testResult!;
      final percent = result['percent'] as int? ?? 0;
      final isPassed = result['isPassed'] as bool? ?? percent >= 60;
      final target = _nextCourseTarget;
      final nextLabel =
          target == null ? null : 'Keyingi: ${target.lesson.title}';

      return ResultActionBar(
        resultSaved: result['saveFailed'] != true,
        isSavingResult: _isSavingProgress && result['saveFailed'] == true,
        isPassed: isPassed,
        isResolvingNext: _isResolvingNextLesson,
        courseFinished: _courseFinished,
        nextLessonTitle: nextLabel,
        nextLessonId: _isGuest ? null : target?.lesson.id,
        resolutionError: _nextLessonResolutionError,
        onRetry: _retryTest,
        onRetrySave: () => unawaited(_submitTestAttempt()),
        onBackToTopics: () => context.pop(),
        onNext: _isResolvingNextLesson || _nextLessonResolutionError != null
            ? null
            : _navigateToNextCourseLesson,
        onResolveNext: () => _resolveNextCourseLesson(lesson),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: colors.card,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      child: Row(
        children: [
          // "Orqaga" button is strictly hidden during Nazorat mini-testi (Step 5)
          if (!inActiveTest) ...[
            OutlinedButton(
              onPressed: () {
                if (_lesson?.isReview == true) {
                  context.pop();
                } else {
                  setState(() {
                    _currentStep--;
                  });
                  _syncBackGuard();
                }
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.ink,
                side: BorderSide(color: colors.border),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                _lesson?.isReview == true ? 'Chiqish' : 'Orqaga',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
          ],

          // "Keyingi" or "Testni tekshirish" Button
          Expanded(
            child: SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: (_isSavingProgress ||
                        (inActiveTest && !allQuestionsAnswered))
                    ? null
                    : () {
                        if (!isLastStep) {
                          final nextStep = _currentStep + 1;
                          _recordStep(nextStep + 1);
                          if (nextStep == 4 && _testAttemptId == null) {
                            _startTestAttempt();
                          }
                          setState(() {
                            _currentStep = nextStep;
                          });
                          _syncBackGuard();
                        } else {
                          if (!_quizSubmitted) {
                            _submitTestAttempt();
                          } else {
                            _completeLesson();
                          }
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6C3CE0),
                  disabledBackgroundColor: colors.border,
                  foregroundColor: Colors.white,
                  disabledForegroundColor: colors.muted,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: Text(
                  !isLastStep
                      ? 'Keyingi bosqich'
                      : (!_quizSubmitted
                          ? 'Testni tekshirish'
                          : 'Darsni yakunlash'),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FractionPiePainter extends CustomPainter {
  final int highlightedSlices;
  final int totalSlices;

  FractionPiePainter(
      {required this.highlightedSlices, required this.totalSlices});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final sweepAngle = 2 * math.pi / totalSlices;

    final basePaint = Paint()
      ..color = const Color(0xFFF3F0FF)
      ..style = PaintingStyle.fill;

    final highlightPaint = Paint()
      ..color = const Color(0xFF6C5CE7)
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    for (int i = 0; i < totalSlices; i++) {
      final startAngle = -math.pi / 2 + i * sweepAngle;
      final isHighlighted = i < highlightedSlices;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        true,
        isHighlighted ? highlightPaint : basePaint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        true,
        borderPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant FractionPiePainter oldDelegate) {
    return oldDelegate.highlightedSlices != highlightedSlices ||
        oldDelegate.totalSlices != totalSlices;
  }
}

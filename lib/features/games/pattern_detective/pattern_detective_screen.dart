import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/student_provider.dart';
import '../common/game_play_result_dialog.dart';
import '../common/game_rules_dialog.dart';

/// "Qonuniyat detektivi" (Pattern Detective / Sequences)
/// Sonlar yoki shakllar ketma-ketligidagi yo'qolgan elementni topish (2, 4, 8, ?, 32).
/// Har 5 ta savoldan keyin "qiyinroq daraja".
class PatternDetectiveScreen extends ConsumerStatefulWidget {
  const PatternDetectiveScreen({super.key});

  @override
  ConsumerState<PatternDetectiveScreen> createState() => _PatternDetectiveScreenState();
}

class _PatternProblem {
  final List<String> sequence;
  final int missingIndex;
  final int correctAnswer;
  final List<int> options;
  final String ruleExplanation;
  final int level;

  _PatternProblem({
    required this.sequence,
    required this.missingIndex,
    required this.correctAnswer,
    required this.options,
    required this.ruleExplanation,
    required this.level,
  });
}

class _PatternDetectiveScreenState extends ConsumerState<PatternDetectiveScreen> {
  static const int kTotalGameSeconds = 60;
  final math.Random _random = math.Random();

  Timer? _gameTimer;
  int _secondsLeft = kTotalGameSeconds;
  bool _isPlaying = false;

  int _score = 0;
  int _correctCount = 0;
  int _wrongCount = 0;
  int _combo = 0;
  int _maxCombo = 0;

  String? _sessionId;
  bool _isLoading = true;

  _PatternProblem? _currentProblem;
  int? _selectedAnswer;
  bool? _isCurrentCorrect;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showRulesAndStart();
    });
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    super.dispose();
  }

  Future<void> _showRulesAndStart() async {
    final start = await GameRulesDialog.show(
      context,
      title: 'Qonuniyat detektivi',
      description: 'Ketma-ketlikdagi qonuniyatni toping va yo‘qolgan sonni aniqlang!',
      icon: Icons.search_rounded,
      gradient: const [Color(0xFF6366F1), Color(0xFFC026D3)],
      rules: const [
        'Sonlar ketma-ketligidagi maxfiy qonuniyatni aniqlang.',
        'Savol belgisi (?) o‘rnidagi to‘g‘ri sonni tanlang.',
        'Har 5 ta to‘g‘ri javobdan keyin yangi, murakkabroq bosqich ochiladi!',
        'Ketma-ket to‘g‘ri yechib combo ballari va eng yuqori reytingni qo‘lga kiriting!',
      ],
    );

    if (start == true && mounted) {
      _startGame();
    } else if (mounted) {
      context.pop();
    }
  }

  Future<void> _startGame() async {
    setState(() {
      _isLoading = true;
      _secondsLeft = kTotalGameSeconds;
      _score = 0;
      _correctCount = 0;
      _wrongCount = 0;
      _combo = 0;
      _maxCombo = 0;
    });

    try {
      final res = await ApiClient().dio.post('/games/qonuniyat_detektivi/start');
      if (res.data['success'] == true) {
        _sessionId = res.data['data']['sessionId'];
      }
    } catch (_) {}

    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _isPlaying = true;
    });

    _nextProblem();
    _startTimer();
  }

  void _startTimer() {
    _gameTimer?.cancel();
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        timer.cancel();
        _finishGame();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _nextProblem() {
    final currentLevel = (_correctCount ~/ 5) + 1;
    _currentProblem = _generatePattern(currentLevel);
    _selectedAnswer = null;
    _isCurrentCorrect = null;
    setState(() {});
  }

  _PatternProblem _generatePattern(int level) {
    if (level == 1) {
      // Linear Arithmetic (+d or -d)
      final step = _random.nextInt(6) + 2; // +2 to +7
      final isSub = _random.nextBool();
      final start = isSub ? (step * 6 + _random.nextInt(10)) : (_random.nextInt(10) + 1);

      final full = <int>[];
      for (int i = 0; i < 5; i++) {
        full.add(isSub ? (start - i * step) : (start + i * step));
      }

      final missingIdx = _random.nextInt(3) + 1; // index 1, 2, or 3
      final correct = full[missingIdx];
      final seqDisplay = full.map((n) => n.toString()).toList();
      seqDisplay[missingIdx] = '?';

      return _PatternProblem(
        sequence: seqDisplay,
        missingIndex: missingIdx,
        correctAnswer: correct,
        options: _generateOptions(correct),
        ruleExplanation: isSub ? 'Har safar $step ga kamaymoqda (-$step)' : 'Har safar $step ga oshmoqda (+$step)',
        level: 1,
      );
    } else if (level == 2) {
      // Geometric / Multiplicative (*2, *3, or double increments +2, +4, +6)
      final type = _random.nextInt(2);
      if (type == 0) {
        // Multiplier x2 or x3
        final mult = _random.nextBool() ? 2 : 3;
        final start = _random.nextInt(3) + 1;
        final full = <int>[start];
        for (int i = 1; i < 5; i++) {
          full.add(full.last * mult);
        }
        final missingIdx = _random.nextInt(3) + 1;
        final correct = full[missingIdx];
        final seqDisplay = full.map((n) => n.toString()).toList();
        seqDisplay[missingIdx] = '?';

        return _PatternProblem(
          sequence: seqDisplay,
          missingIndex: missingIdx,
          correctAnswer: correct,
          options: _generateOptions(correct),
          ruleExplanation: 'Har bir son $mult ga ko‘paytirib borilmoqda (×$mult)',
          level: 2,
        );
      } else {
        // Double step: +2, +4, +6, +8
        final start = _random.nextInt(5) + 1;
        final full = <int>[start];
        for (int i = 1; i < 5; i++) {
          full.add(full.last + i * 2);
        }
        final missingIdx = _random.nextInt(3) + 1;
        final correct = full[missingIdx];
        final seqDisplay = full.map((n) => n.toString()).toList();
        seqDisplay[missingIdx] = '?';

        return _PatternProblem(
          sequence: seqDisplay,
          missingIndex: missingIdx,
          correctAnswer: correct,
          options: _generateOptions(correct),
          ruleExplanation: 'Qadamlar har safar 2 ga ko‘paymoqda (+2, +4, +6, +8...)',
          level: 2,
        );
      }
    } else {
      // Fibonacci or Squares (n^2)
      final isFibo = _random.nextBool();
      if (isFibo) {
        final a = _random.nextInt(3) + 1;
        final b = _random.nextInt(3) + 2;
        final full = <int>[a, b, a + b, b + (a + b), (a + b) + (b + (a + b))];
        final missingIdx = 3;
        final correct = full[missingIdx];
        final seqDisplay = full.map((n) => n.toString()).toList();
        seqDisplay[missingIdx] = '?';

        return _PatternProblem(
          sequence: seqDisplay,
          missingIndex: missingIdx,
          correctAnswer: correct,
          options: _generateOptions(correct),
          ruleExplanation: 'Har bir son o‘zidan oldingi ikki son yig‘indisiga teng (Fibonachchi)',
          level: 3,
        );
      } else {
        // Squares: 1, 4, 9, 16, 25
        final start = _random.nextInt(3) + 1;
        final full = <int>[];
        for (int i = 0; i < 5; i++) {
          final n = start + i;
          full.add(n * n);
        }
        final missingIdx = _random.nextInt(3) + 1;
        final correct = full[missingIdx];
        final seqDisplay = full.map((n) => n.toString()).toList();
        seqDisplay[missingIdx] = '?';

        return _PatternProblem(
          sequence: seqDisplay,
          missingIndex: missingIdx,
          correctAnswer: correct,
          options: _generateOptions(correct),
          ruleExplanation: 'Sonlarning kvadratlari ketma-ketligi (n²)',
          level: 3,
        );
      }
    }
  }

  List<int> _generateOptions(int correct) {
    final set = <int>{correct};
    while (set.length < 4) {
      final offset = (_random.nextInt(8) + 1) * (_random.nextBool() ? 1 : -1);
      final cand = correct + offset;
      if (cand > 0 && cand != correct) {
        set.add(cand);
      }
    }
    final list = set.toList();
    list.shuffle(_random);
    return list;
  }

  void _onOptionSelected(int answer) {
    if (_selectedAnswer != null || !_isPlaying || _currentProblem == null) return;

    final isCorrect = answer == _currentProblem!.correctAnswer;
    _selectedAnswer = answer;
    _isCurrentCorrect = isCorrect;

    if (isCorrect) {
      HapticFeedback.mediumImpact();
      _correctCount++;
      _combo++;
      if (_combo > _maxCombo) _maxCombo = _combo;

      final mult = _combo >= 5 ? 3 : (_combo >= 3 ? 2 : 1);
      _score += 10 * mult;
    } else {
      HapticFeedback.heavyImpact();
      _wrongCount++;
      _combo = 0;
    }

    setState(() {});

    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted || !_isPlaying) return;
      _nextProblem();
    });
  }

  Future<void> _finishGame() async {
    _gameTimer?.cancel();
    setState(() {
      _isPlaying = false;
    });

    final won = _correctCount >= 6;
    final resultStr = won ? 'win' : (_correctCount >= 3 ? 'draw' : 'participated');

    int coinsAwarded = won ? 20 : (_correctCount >= 3 ? 10 : 5);
    int xpAwarded = 40;
    int remainingPlays = 0;
    bool isPro = false;

    try {
      final res = await ApiClient().dio.post(
        '/games/qonuniyat_detektivi/finish',
        data: {
          'sessionId': _sessionId,
          'result': resultStr,
          'score': _score,
          'durationSeconds': kTotalGameSeconds - _secondsLeft,
          'correctAnswers': _correctCount,
          'totalQuestions': _correctCount + _wrongCount,
        },
      );
      if (res.data['success'] == true) {
        final d = res.data['data'];
        coinsAwarded = d['coinsAwarded'] ?? coinsAwarded;
        xpAwarded = d['xpAwarded'] ?? xpAwarded;
        remainingPlays = d['remaining'] ?? 0;
        isPro = d['unlimited'] == true;
        ref.read(studentProvider.notifier).refreshProfile();
      }
    } catch (_) {}

    if (!mounted) return;

    GamePlayResultDialog.show(
      context,
      gameTitle: 'Qonuniyat detektivi',
      result: resultStr,
      score: _score,
      coinsEarned: coinsAwarded,
      xpEarned: xpAwarded,
      isPro: isPro,
      remainingPlays: remainingPlays,
      stats: [
        {'label': 'To‘plangan ball', 'value': '$_score ball'},
        {'label': 'To‘g‘ri topilgan', 'value': '$_correctCount ta'},
        {'label': 'Xatolar', 'value': '$_wrongCount ta'},
        {'label': 'Eng yuqori combo', 'value': 'x$_maxCombo'},
      ],
      onPlayAgain: () {
        Navigator.of(context).pop();
        _startGame();
      },
      onGoHome: () {
        Navigator.of(context).pop();
        context.pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;

    final currentLevel = (_correctCount ~/ 5) + 1;
    final rankTitle = currentLevel == 1
        ? 'Kichik detektiv'
        : (currentLevel == 2 ? 'Katta tergovchi' : 'Sharlok darajasi');

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.card,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: colors.ink),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Qonuniyat detektivi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: colors.ink,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF6366F1).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.timer_rounded, size: 18, color: Color(0xFF6366F1)),
                const SizedBox(width: 5),
                Text(
                  '${_secondsLeft}s',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF6366F1),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  children: [
                    // Stats bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: colors.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.border),
                          ),
                          child: Text(
                            'Ball: $_score',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: colors.ink,
                            ),
                          ),
                        ),
                        if (_combo >= 2)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF6366F1), Color(0xFFC026D3)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '🔥 ${_combo}x Combo!',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '🕵️ $rankTitle',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF6366F1),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Detective Case Board (Magnifying glass & sequence cards)
                    Expanded(
                      flex: 5,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: _isCurrentCorrect == true
                                ? const Color(0xFF10B981)
                                : (_isCurrentCorrect == false
                                    ? const Color(0xFFEF4444)
                                    : colors.border),
                            width: _isCurrentCorrect != null ? 2.0 : 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF6366F1).withValues(alpha: 0.08),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Detective badge
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.search_rounded,
                                    color: Color(0xFF6366F1),
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$currentLevel-daraja qonuniyati:',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: colors.muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),

                            // Sequence Cards Row
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: (_currentProblem?.sequence ?? []).map((elem) {
                                  final isQuestion = elem == '?';
                                  return Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 5),
                                    width: 58,
                                    height: 72,
                                    decoration: BoxDecoration(
                                      gradient: isQuestion
                                          ? const LinearGradient(
                                              colors: [Color(0xFF6366F1), Color(0xFFC026D3)],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            )
                                          : null,
                                      color: isQuestion
                                          ? null
                                          : (isDark ? const Color(0xFF2E2A66) : const Color(0xFFF1F5F9)),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isQuestion
                                            ? Colors.amberAccent
                                            : colors.border,
                                        width: isQuestion ? 2.0 : 1.2,
                                      ),
                                      boxShadow: isQuestion
                                          ? [
                                              BoxShadow(
                                                color: const Color(0xFFC026D3).withValues(alpha: 0.4),
                                                blurRadius: 12,
                                                offset: const Offset(0, 4),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      elem,
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: isQuestion ? Colors.white : colors.ink,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Feedback message or rule tip
                            if (_isCurrentCorrect != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: (_isCurrentCorrect == true
                                          ? const Color(0xFF10B981)
                                          : const Color(0xFFEF4444))
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _isCurrentCorrect == true
                                      ? 'To‘g‘ri! ${_currentProblem?.ruleExplanation}'
                                      : 'Xato! ${_currentProblem?.ruleExplanation}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: _isCurrentCorrect == true
                                        ? const Color(0xFF059669)
                                        : const Color(0xFFDC2626),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 4 Options Grid (2x2)
                    Expanded(
                      flex: 3,
                      child: GridView.count(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 2.2,
                        physics: const NeverScrollableScrollPhysics(),
                        children: (_currentProblem?.options ?? [2, 4, 8, 16]).map((opt) {
                          final isSelected = _selectedAnswer == opt;
                          final isCorrectOpt = _currentProblem?.correctAnswer == opt;

                          Color btnColor = colors.card;
                          Color textColor = colors.ink;
                          BorderSide borderSide = BorderSide(color: colors.border, width: 1.5);

                          if (_selectedAnswer != null) {
                            if (isCorrectOpt) {
                              btnColor = const Color(0xFF10B981);
                              textColor = Colors.white;
                              borderSide = BorderSide.none;
                            } else if (isSelected) {
                              btnColor = const Color(0xFFEF4444);
                              textColor = Colors.white;
                              borderSide = BorderSide.none;
                            }
                          }

                          return Material(
                            color: btnColor,
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _onOptionSelected(opt),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.fromBorderSide(borderSide),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '$opt',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: textColor,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

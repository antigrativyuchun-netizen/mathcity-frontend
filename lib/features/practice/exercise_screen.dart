import 'dart:async';
import 'package:uuid/uuid.dart';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/responsive.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/coin_badge.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/xp_coin.dart';
import '../../core/services/sound_service.dart';
import '../../core/widgets/promo_dialog_controller.dart';
import '../../shared/models/lesson_model.dart';
import '../../shared/repositories/exercise_repository.dart';
import '../../shared/providers/student_provider.dart';

class ExerciseScreen extends ConsumerStatefulWidget {
  final String? questionId;
  final String? lessonId;
  final String? sectionId;
  final int? testLength;
  final int? initialLevel;

  const ExerciseScreen({
    super.key,
    this.questionId,
    this.lessonId,
    this.sectionId,
    this.testLength,
    this.initialLevel,
  });

  @override
  ConsumerState<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends ConsumerState<ExerciseScreen>
    with TickerProviderStateMixin {
  int _currentIndex = 0;
  String? _selectedOption;
  bool _isAnswerChecked = false;
  bool _isCorrect = false;
  bool _isSubmitting = false;
  String _revealedCorrectAnswer = '';
  String _explanation = '';
  String? _syncWarningMessage;

  int _sessionCoinsEarned = 0;
  int _sessionXpEarned = 0;
  int _bonusCoinsEarned = 0;
  int _correctCount = 0;
  int _wrongCount = 0;
  int _consecutiveCorrect = 0;
  bool _showSantaFeedback = false;
  bool _showStreakModal = false;
  int _streakMilestoneReached = 0;
  int? _activeLevel;
  late final String _sessionId;
  bool _isCompleted = false;
  bool _isLoading = true;

  late List<QuestionModel> _questions;

  // GlobalKeys for flight trajectory
  final GlobalKey _coinBadgeKey = GlobalKey();
  final Map<int, GlobalKey> _optionKeys = {
    0: GlobalKey(),
    1: GlobalKey(),
    2: GlobalKey(),
    3: GlobalKey(),
  };

  // Animations
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  late AnimationController _cardTransitionController;
  late Animation<double> _cardScaleAnimation;
  late Animation<double> _cardFadeAnimation;
  late Animation<Offset> _cardSlideAnimation;

  late AnimationController _particlesController;
  late FocusNode _focusNode;

  Timer? _autoAdvanceTimer;
  Timer? _santaFeedbackTimer;
  DateTime _questionStartTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    PromoDialogController.instance.onLessonStarted();
    _activeLevel = widget.initialLevel;
    _sessionId = const Uuid().v4();
    _focusNode = FocusNode();
    _questions = [];

    // Shake animation for incorrect answer
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -8.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: -6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6.0, end: 0.0), weight: 1),
    ]).animate(
        CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut));

    // Question Card transition animation (start at 1.0 so initial frame & TickerMode(false) render visibly)
    _cardTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      value: 1.0,
    );
    _cardScaleAnimation = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(
          parent: _cardTransitionController, curve: Curves.easeOutCubic),
    );
    _cardFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _cardTransitionController, curve: Curves.easeOut),
    );
    _cardSlideAnimation =
        Tween<Offset>(begin: const Offset(0.06, 0.0), end: Offset.zero).animate(
      CurvedAnimation(
          parent: _cardTransitionController, curve: Curves.easeOutCubic),
    );

    // Particle burst on correct answer
    _particlesController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    SoundService().init();
    _loadQuestions();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true ||
        !TickerMode.of(context);
    if (reduceMotion && _cardTransitionController.value < 1.0) {
      _cardTransitionController.value = 1.0;
    }
  }

  void _playCardEntrance() {
    if (!mounted) return;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true ||
        !TickerMode.of(context);
    if (reduceMotion) {
      _cardTransitionController.value = 1.0;
    } else {
      _cardTransitionController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    PromoDialogController.instance.onLessonEnded();
    _focusNode.dispose();
    _autoAdvanceTimer?.cancel();
    _santaFeedbackTimer?.cancel();
    _shakeController.dispose();
    _cardTransitionController.dispose();
    _particlesController.dispose();
    super.dispose();
  }

  void _loadQuestions() async {
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    final targetCount = widget.testLength ?? 20;

    if (isTest) {
      final level = _activeLevel;
      final fallbackList = List.generate(targetCount, (i) {
        if (level == 2) {
          final a = i + 3;
          final b = (i % 7) + 2;
          final prod = a * b;
          final opts = [
            '$prod',
            '${prod + a}',
            '${prod - 2}',
            '${prod + 5}',
          ]..shuffle(math.Random(i + 101));
          return QuestionModel(
            id: 'q-practice-l2-${i + 1}',
            prompt: '$a × $b = ?',
            options: opts,
            correctAnswer: '$prod',
            hint: '$a sonini $b marta ko‘paytiring.',
            explanation: '$a × $b = $prod bo‘ladi.',
            difficulty: 'MEDIUM',
            orderIndex: i + 1,
          );
        } else if (level == 3) {
          final x = i + 4;
          final rhs = 2 * x + 6;
          final opts = [
            '$x',
            '${x + 2}',
            '${x - 1}',
            '${x + 4}',
          ]..shuffle(math.Random(i + 202));
          return QuestionModel(
            id: 'q-practice-l3-${i + 1}',
            prompt: '2x + 6 = $rhs, x = ?',
            options: opts,
            correctAnswer: '$x',
            hint: 'Avval $rhs dan 6 ni ayiring, so‘ng 2 ga bo‘ling.',
            explanation: '2x = ${rhs - 6}, demak x = $x.',
            difficulty: 'HARD',
            orderIndex: i + 1,
          );
        }

        final a = (i + 2) * 3;
        final b = (i + 1) * 2;
        final sum = a + b;
        final opts = [
          '$sum',
          '${sum + 2}',
          '${sum - 3}',
          '${sum + 4}',
        ]..shuffle(math.Random(i + 42));
        return QuestionModel(
          id: 'q-practice-${i + 1}',
          prompt: '$a + $b = ?',
          options: opts,
          correctAnswer: '$sum',
          hint: '$a ga $b sonini qo‘shing.',
          explanation: '$a + $b = $sum bo‘ladi.',
          difficulty: _difficultyCode(level),
          orderIndex: i + 1,
        );
      });
      setState(() {
        _questions = fallbackList;
        _isLoading = false;
      });
      return;
    }

    try {
      final student = ref.read(studentProvider).student;
      final exercises = await ExerciseRepository().getSessionExercises(
        level: _activeLevel,
        age: student?.age,
        count: targetCount,
      );

      if (!mounted) return;

      if (exercises.isNotEmpty) {
        final questionsList = exercises.asMap().entries.map((entry) {
          final i = entry.key;
          final ex = entry.value;
          return QuestionModel(
            id: 'q-${ex.id}',
            prompt: ex.question,
            options: ex.options,
            correctAnswer: ex.answer,
            hint: ex.hint,
            explanation: ex.explanation,
            difficulty: _difficultyCode(ex.level),
            orderIndex: i + 1,
          );
        }).toList();

        setState(() {
          _questions = questionsList;
          _isLoading = false;
        });
        _playCardEntrance();
        return;
      }
    } catch (e) {
      debugPrint('ℹ️ [ExerciseScreen] Savollarni yuklashda xatolik: $e');
    }

    // Secondary fallback
    final fallbackList = List.generate(targetCount, (i) {
      final a = (i + 1) * 3;
      final b = (i + 2) * 2;
      final sum = a + b;
      return QuestionModel(
        id: 'q-fallback-${i + 1}',
        prompt: '$a + $b = ?',
        options: ['$sum', '${sum + 1}', '${sum - 2}', '${sum + 3}'],
        correctAnswer: '$sum',
        hint: '$a ga $b sonini qo‘shing.',
        explanation: '$a + $b = $sum bo‘ladi.',
        orderIndex: i + 1,
      );
    });

    if (mounted) {
      setState(() {
        _questions = fallbackList;
        _isLoading = false;
      });
      _playCardEntrance();
    }
  }

  void _onOptionSelected(String option) {
    if (_isAnswerChecked || _isSubmitting) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedOption = option;
    });
  }

  void _checkAnswer() async {
    if (_selectedOption == null || _isAnswerChecked || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    final currentQ = _questions[_currentIndex];
    final selected = _selectedOption!;
    final timeSpentMs =
        DateTime.now().difference(_questionStartTime).inMilliseconds;

    // Check correctness locally
    final bool isCorrect = selected == currentQ.correctAnswer ||
        (currentQ.options.contains(selected) &&
            currentQ.options.indexOf(selected) ==
                currentQ.options.indexOf(currentQ.correctAnswer));

    // Call student notifier submitAnswer with local correctness evaluated
    final result = await ref.read(studentProvider.notifier).submitAnswer(
          currentQ.id,
          selected,
          timeSpentMs: timeSpentMs,
          isCorrectLocally: isCorrect,
          correctAnswer: currentQ.correctAnswer,
          explanation: currentQ.explanation,
          difficulty: currentQ.difficulty,
          exactOneCoin: true,
        );

    if (!mounted) return;

    final String serverCorrect =
        result['correctAnswer']?.toString() ?? currentQ.correctAnswer;
    final String serverExplanation =
        result['explanation']?.toString() ?? currentQ.explanation;
    final bool serverIsCorrect = result['isCorrect'] == true;
    final bool syncFailed =
        result['syncFailed'] == true || result['offline'] == true;
    final int coinsAwarded =
        syncFailed ? 0 : ((result['coinsAwarded'] as num?)?.toInt() ?? 0);
    final int xpAwarded =
        syncFailed ? 0 : ((result['xpAwarded'] as num?)?.toInt() ?? 0);
    final String? syncWarning = syncFailed
        ? (result['errorMessage']?.toString() ??
            'Internet ulanmagan: server tasdiqlamaguncha coin berilmaydi.')
        : null;
    final String planTier =
        (result['planTier'] ?? ref.read(studentProvider).effectivePlan)
            .toString()
            .toUpperCase();
    final int coinMultiplier = (result['coinMultiplier'] as num?)?.toInt() ??
        (planTier == 'MAX' ? 5 : (planTier == 'PRO' ? 2 : 1));
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

    if (serverIsCorrect) {
      _correctCount++;
      _consecutiveCorrect++;
      if (!syncFailed && coinsAwarded > 0) {
        _sessionCoinsEarned += coinsAwarded;
        _sessionXpEarned += xpAwarded;
      }

      final reachedFiveStreak =
          _consecutiveCorrect > 0 && _consecutiveCorrect % 5 == 0;

      setState(() {
        _isSubmitting = false;
        _isAnswerChecked = true;
        _isCorrect = true;
        _revealedCorrectAnswer =
            serverCorrect.isNotEmpty ? serverCorrect : selected;
        _explanation = serverExplanation;
        _syncWarningMessage = syncWarning;
        _showSantaFeedback = true;
        _showStreakModal = reachedFiveStreak;
        if (reachedFiveStreak) {
          _streakMilestoneReached = _consecutiveCorrect;
        }
      });

      _santaFeedbackTimer?.cancel();
      _santaFeedbackTimer = Timer(const Duration(milliseconds: 2600), () {
        if (mounted) {
          setState(() => _showSantaFeedback = false);
        }
      });

      SoundService().playCorrect();
      _particlesController.forward(from: 0.0);

      // Only trigger flying coin animation when server actually awarded coins
      if (!syncFailed && coinsAwarded > 0) {
        _triggerFlyingCoin(
          coinsAwarded: coinsAwarded,
          xpAwarded: xpAwarded,
          planTier: planTier,
          coinMultiplier: coinMultiplier,
        );
      }

      _autoAdvanceTimer?.cancel();
      if (!reachedFiveStreak) {
        _autoAdvanceTimer = Timer(
          Duration(milliseconds: isTest ? 1200 : 2500),
          () {
            if (mounted && _isAnswerChecked && _isCorrect) {
              _advanceToNext();
            }
          },
        );
      } else {
        _autoAdvanceTimer = Timer(
          Duration(milliseconds: isTest ? 1200 : 3200),
          () {
            if (mounted && _isAnswerChecked && _isCorrect) {
              _advanceToNext();
            }
          },
        );
      }
    } else {
      _wrongCount++;
      _consecutiveCorrect = 0;

      setState(() {
        _isSubmitting = false;
        _isAnswerChecked = true;
        _isCorrect = false;
        _revealedCorrectAnswer =
            serverCorrect.isNotEmpty ? serverCorrect : selected;
        _explanation = serverExplanation;
        _syncWarningMessage = syncWarning;
        _showSantaFeedback = false;
        _showStreakModal = false;
      });

      _shakeController.forward(from: 0.0);
      HapticFeedback.mediumImpact();
      SoundService().playWrong();

      // Educational review: give time to read explanation or tap Davom etish
      _autoAdvanceTimer?.cancel();
      _autoAdvanceTimer = Timer(const Duration(milliseconds: 2500), () {
        if (mounted && _isAnswerChecked && !_isCorrect) {
          _advanceToNext();
        }
      });
    }
  }

  /// Curved Bezier Flight Animation: Coin + XP + tier badge flies to header coin badge
  void _triggerFlyingCoin({
    int coinsAwarded = 1,
    int xpAwarded = 10,
    String planTier = 'FREE',
    int coinMultiplier = 1,
  }) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    if (disableAnimations || (coinsAwarded <= 0 && xpAwarded <= 0)) return;

    final currentQ = _questions[_currentIndex];
    final selectedIdx = currentQ.options.indexOf(_selectedOption ?? '');

    final optionBox = _optionKeys[selectedIdx]
        ?.currentContext
        ?.findRenderObject() as RenderBox?;
    final coinBadgeBox =
        _coinBadgeKey.currentContext?.findRenderObject() as RenderBox?;

    if (optionBox == null || coinBadgeBox == null) return;

    final startPos = optionBox.localToGlobal(
        Offset(optionBox.size.width / 2, optionBox.size.height / 2));
    final endPos = coinBadgeBox.localToGlobal(
        Offset(coinBadgeBox.size.width * 0.25, coinBadgeBox.size.height / 2));

    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    final flightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    final isMax = planTier == 'MAX';
    final isPro = planTier == 'PRO';

    entry = OverlayEntry(
      builder: (ctx) {
        return AnimatedBuilder(
          animation: flightController,
          builder: (ctx, child) {
            final t = flightController.value;
            // Quadratic Bezier arc
            final controlX = (startPos.dx + endPos.dx) / 2 + 30;
            final controlY = math.min(startPos.dy, endPos.dy) - 70;

            final x = (1 - t) * (1 - t) * startPos.dx +
                2 * (1 - t) * t * controlX +
                t * t * endPos.dx;
            final y = (1 - t) * (1 - t) * startPos.dy +
                2 * (1 - t) * t * controlY +
                t * t * endPos.dy;
            final scale = (1.18 - 0.28 * t).clamp(0.85, 1.25);

            return Positioned(
              left: x - 46,
              top: y - 22,
              child: Transform.scale(
                scale: scale,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        colors: isMax
                            ? const [Color(0xFF6D28D9), Color(0xFFEC4899)]
                            : (isPro
                                ? const [Color(0xFF4F46E5), Color(0xFFF59E0B)]
                                : const [
                                    Color(0xFF1E293B),
                                    Color(0xFF334155),
                                  ]),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CoinIcon(size: 20, sparkle: true),
                        const SizedBox(width: 4),
                        Text(
                          '+$coinsAwarded coin',
                          style: const TextStyle(
                            color: Color(0xFFFDE047),
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '+$xpAwarded XP',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (isMax || isPro) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$planTier ×$coinMultiplier',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    overlay.insert(entry);
    flightController.forward().then((_) {
      entry.remove();
      flightController.dispose();
      HapticFeedback.lightImpact();
    });
  }

  Future<void> _advanceToNext() async {
    _autoAdvanceTimer?.cancel();
    _santaFeedbackTimer?.cancel();
    _questionStartTime = DateTime.now();
    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedOption = null;
        _isAnswerChecked = false;
        _isCorrect = false;
        _revealedCorrectAnswer = '';
        _explanation = '';
        _syncWarningMessage = null;
        _showSantaFeedback = false;
        _showStreakModal = false;
      });
      _playCardEntrance();
    } else {
      if (_correctCount == _questions.length &&
          _wrongCount == 0 &&
          _questions.length >= 20 &&
          _bonusCoinsEarned == 0 &&
          (_sessionCoinsEarned > 0 || ref.read(studentProvider).isAuthenticated)) {
        final awardedBonus =
            await ref.read(studentProvider.notifier).awardPerfectExerciseBonus(
                  bonusCoins: 5,
                  sessionId: _sessionId,
                );
        if (!mounted) return;
        if (awardedBonus > 0) {
          _bonusCoinsEarned += awardedBonus;
          _sessionCoinsEarned += awardedBonus;
        }
      }
      if (!mounted) return;
      setState(() {
        _showSantaFeedback = false;
        _showStreakModal = false;
        _isCompleted = true;
      });
      HapticFeedback.heavyImpact();
    }
  }

  void _confirmExit() {
    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (ctx) {
        final colors = AppThemeColors.of(context);
        return AlertDialog(
          backgroundColor: colors.card,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'Mashqni to‘xtatmoqchimisiz?',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w800, color: colors.ink),
          ),
          content: Text(
            'Hozirgacha to‘plangan $_sessionCoinsEarned ta tanga va $_sessionXpEarned XP balansingizda saqlanadi.',
            style: TextStyle(fontSize: 14, color: colors.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Davom etish',
                style: TextStyle(
                    color: colors.primary, fontWeight: FontWeight.w700),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                context.go('/kids/home');
              },
              child: const Text(
                'Chiqish',
                style:
                    TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape) {
      _confirmExit();
      return;
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      if (_isAnswerChecked) {
        _advanceToNext();
      } else if (_selectedOption != null && !_isSubmitting) {
        _checkAnswer();
      }
      return;
    }

    if (!_isAnswerChecked && !_isSubmitting && _questions.isNotEmpty) {
      final opts = _questions[_currentIndex].options;
      int? targetIdx;
      if (key == LogicalKeyboardKey.digit1 ||
          key == LogicalKeyboardKey.numpad1 ||
          key == LogicalKeyboardKey.keyA) {
        targetIdx = 0;
      } else if (key == LogicalKeyboardKey.digit2 ||
          key == LogicalKeyboardKey.numpad2 ||
          key == LogicalKeyboardKey.keyB) {
        targetIdx = 1;
      } else if (key == LogicalKeyboardKey.digit3 ||
          key == LogicalKeyboardKey.numpad3 ||
          key == LogicalKeyboardKey.keyC) {
        targetIdx = 2;
      } else if (key == LogicalKeyboardKey.digit4 ||
          key == LogicalKeyboardKey.numpad4 ||
          key == LogicalKeyboardKey.keyD) {
        targetIdx = 3;
      }
      if (targetIdx != null && targetIdx < opts.length) {
        _onOptionSelected(opts[targetIdx]);
      }
    }
  }

  String _difficultyCode(int? level) {
    switch (level) {
      case 2:
        return 'MEDIUM';
      case 3:
        return 'HARD';
      default:
        return 'EASY';
    }
  }

  int _levelFromDifficulty(String difficulty) {
    switch (difficulty.toUpperCase()) {
      case 'HARD':
      case '3':
        return 3;
      case 'MEDIUM':
      case '2':
        return 2;
      default:
        return 1;
    }
  }

  String _difficultyLabel(int? level) {
    switch (level) {
      case 1:
        return 'Oson';
      case 2:
        return 'O‘rta';
      case 3:
        return 'Qiyin';
      default:
        return 'Aralash';
    }
  }

  Color _difficultyColor(int? level) {
    switch (level) {
      case 1:
        return const Color(0xFF10B981);
      case 2:
        return LiquidGlassPalette.primaryPurple;
      case 3:
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF6C55E0);
    }
  }

  void _selectDifficultyInSession(int? level) {
    _autoAdvanceTimer?.cancel();
    _santaFeedbackTimer?.cancel();
    setState(() {
      _activeLevel = level;
      _isLoading = true;
      _isCompleted = false;
      _currentIndex = 0;
      _selectedOption = null;
      _isAnswerChecked = false;
      _isCorrect = false;
      _revealedCorrectAnswer = '';
      _explanation = '';
      _syncWarningMessage = null;
      _sessionCoinsEarned = 0;
      _sessionXpEarned = 0;
      _bonusCoinsEarned = 0;
      _correctCount = 0;
      _wrongCount = 0;
      _consecutiveCorrect = 0;
      _showSantaFeedback = false;
      _showStreakModal = false;
    });
    _loadQuestions();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final student = ref.watch(studentProvider).student;
    final totalCoins = student?.coinBalance ?? 0;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: colors.bg,
        body: NewYearBackground(
          isDark: isDark,
          child: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_isCompleted) {
      return _buildResultScreen(colors, totalCoins);
    }

    final currentQ = _questions[_currentIndex];
    final totalQ = _questions.length;
    final progress = (totalQ > 0) ? (_currentIndex + 1) / totalQ : 0.0;
    final optionList = currentQ.options;
    final screenWidth = MediaQuery.of(context).size.width;
    final diffLevel = _activeLevel ?? _levelFromDifficulty(currentQ.difficulty);
    final diffColor = _difficultyColor(diffLevel);

    Widget content = Column(
      children: [
        // ==============================================================
        // 1. TOP BAR: X (exit), Difficulty Pill, Real Coin Counter
        // ==============================================================
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Exit Button X
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: InkWell(
                  onTap: _confirmExit,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color:
                          colors.card.withValues(alpha: isDark ? 0.68 : 0.80),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color:
                            Colors.white.withValues(alpha: isDark ? 0.2 : 0.85),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child:
                        Icon(Icons.close_rounded, color: colors.ink, size: 22),
                  ),
                ),
              ),

              // Difficulty selector pill
              Flexible(
                child: PopupMenuButton<int?>(
                  tooltip: 'Darajani tanlang',
                  onSelected: _selectDifficultyInSession,
                  itemBuilder: (ctx) => const [
                    PopupMenuItem<int?>(value: 1, child: Text('🌟 Oson')),
                    PopupMenuItem<int?>(value: 2, child: Text('⚡ O‘rta')),
                    PopupMenuItem<int?>(value: 3, child: Text('🚀 Qiyin')),
                  ],
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: diffColor.withValues(alpha: isDark ? 0.24 : 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: diffColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.tune_rounded, size: 14, color: diffColor),
                          const SizedBox(width: 5),
                          Text(
                            _difficultyLabel(_activeLevel),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: diffColor,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(Icons.keyboard_arrow_down_rounded,
                              size: 16, color: diffColor),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Coin Badge Target
              CoinBadge(
                key: _coinBadgeKey,
                count: totalCoins,
                size: 26,
              ),
            ],
          ),
        ),

        // Progress Header: "Misol X / 20" & Animated Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Misol ${_currentIndex + 1} / $totalQ',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: colors.muted,
                    ),
                  ),
                  Text(
                    '${(progress * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF6C55E0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 8,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0.0, end: progress),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    builder: (context, val, child) {
                      return LinearProgressIndicator(
                        value: val,
                        backgroundColor: colors.border,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF6C55E0)),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ==============================================================
        // 2. SCROLLABLE QUESTION CARD & OPTIONS
        // ==============================================================
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              children: [
                // Question Card with entrance animation & shake on error
                AnimatedBuilder(
                  animation: _shakeAnimation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(_shakeAnimation.value, 0),
                      child: child,
                    );
                  },
                  child: SlideTransition(
                    position: _cardSlideAnimation,
                    child: FadeTransition(
                      opacity: _cardFadeAnimation,
                      child: ScaleTransition(
                        scale: _cardScaleAnimation,
                        child: _buildQuestionCard(currentQ, colors),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                if (_showSantaFeedback && _isCorrect)
                  _buildSantaReactionBanner(colors),

                // Options A, B, C, D
                Column(
                  children: List.generate(optionList.length, (idx) {
                    final option = optionList[idx];
                    final letter = String.fromCharCode(65 + idx); // A, B, C, D
                    return _buildOptionCard(
                      key: _optionKeys[idx],
                      letter: letter,
                      optionText: option,
                      isSelected: _selectedOption == option,
                      colors: colors,
                      currentQ: currentQ,
                    );
                  }),
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),

        // ==============================================================
        // 3. BOTTOM ACTION BAR ("Javobni tekshirish" / "Keyingi")
        // ==============================================================
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: _buildBottomButton(colors),
        ),
      ],
    );

    Widget finalBody = content;
    if (screenWidth >= 1024) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      finalBody = DecoratedBox(
        decoration: mathCityWideBackdropDecoration(isDark),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: content,
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 260,
                    child: _buildDesktopStepsPanel(
                      colors: colors,
                      totalQ: totalQ,
                      progress: progress,
                      totalCoins: totalCoins,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else if (screenWidth >= 600) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      finalBody = DecoratedBox(
        decoration: mathCityWideBackdropDecoration(isDark),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: content,
          ),
        ),
      );
    }

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: colors.bg,
        body: NewYearBackground(
          isDark: isDark,
          child: Stack(
            children: [
              SafeArea(
                child: finalBody,
              ),
              if (_showStreakModal) _buildFiveStreakOverlay(colors, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSantaReactionBanner(AppThemeColors colors) {
    final streakText = _consecutiveCorrect > 1
        ? '$_consecutiveCorrect ketma-ket to‘g‘ri!'
        : 'Barakalla! To‘g‘ri javob!';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.88, end: 1.0),
        duration: const Duration(milliseconds: 360),
        curve: Curves.elasticOut,
        builder: (context, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: LiquidGlassCard(
          borderRadius: 22,
          blurSigma: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          gradientColors: const [
            Color(0xDDF0FDF4),
            Color(0xCCDCFCE7),
          ],
          borderColor: const Color(0xFF10B981).withValues(alpha: 0.55),
          child: Row(
            children: [
              Image.asset(
                SantaIllustration.assetPath,
                height: 46,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Text(
                  '🎅',
                  style: TextStyle(fontSize: 32),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      streakText,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF065F46),
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Qorbobo sovg‘asi: +1 coin qo‘shildi! 🎄',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFFF59E0B),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFiveStreakOverlay(AppThemeColors colors, bool isDark) {
    final milestone = _streakMilestoneReached > 0 ? _streakMilestoneReached : 5;
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.42),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.85, end: 1.0),
                duration: const Duration(milliseconds: 420),
                curve: Curves.elasticOut,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: LiquidGlassCard(
                  borderRadius: 28,
                  blurSigma: 22,
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                  gradientColors: isDark
                      ? const [Color(0xEE1A1446), Color(0xE8321F7A)]
                      : const [Color(0xF5FFFFFF), Color(0xE8EDE9FE)],
                  borderColor: const Color(0xFFFFBE23).withValues(alpha: 0.78),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SantaIllustration(
                        height: 92,
                        animate: true,
                        heroTag: 'streak-santa-3d',
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFD54F), Color(0xFFFFA000)],
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '🔥 $milestone TA KETMA-KET',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF451A03),
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '5 marta ketma-ket to‘g‘ri ishladingiz!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        milestone > 5
                            ? 'Ajoyib seriya ($milestone ta)! Shunday davom eting!'
                            : 'Zo‘r natija! Yangi yil qahramoni kabi davom eting!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.muted,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6C55E0),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () {
                            _advanceToNext();
                          },
                          child: const Text(
                            'Davom etish',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopStepsPanel({
    required AppThemeColors colors,
    required int totalQ,
    required double progress,
    required int totalCoins,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.border),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mini-test jarayoni',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${_currentIndex + 1} / $totalQ savol • ${(progress * 100).round()}%',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _miniBadgeStat(
                      'To‘g‘ri', '$_correctCount', const Color(0xFF10B981)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _miniBadgeStat(
                      'Xato', '$_wrongCount', const Color(0xFFEF4444)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(totalQ, (idx) {
                final isCurrent = idx == _currentIndex;
                final isDone = idx < _currentIndex;
                return Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? const Color(0xFF6C55E0)
                        : (isDone
                            ? const Color(0xFF10B981).withValues(alpha: 0.16)
                            : colors.bg),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isCurrent
                          ? const Color(0xFF6C55E0)
                          : (isDone ? const Color(0xFF10B981) : colors.border),
                    ),
                  ),
                  child: Text(
                    '${idx + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isCurrent
                          ? Colors.white
                          : (isDone ? const Color(0xFF10B981) : colors.muted),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),
            Text(
              'Klaviatura: 1–4 tanlash · Enter tasdiqlash · Esc chiqish',
              style: TextStyle(
                fontSize: 11,
                color: colors.muted,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniBadgeStat(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            val,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(QuestionModel q, AppThemeColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isWrongState = _isAnswerChecked && !_isCorrect;
    final bool isRightState = _isAnswerChecked && _isCorrect;

    final List<Color> cardGradient = isWrongState
        ? (isDark
            ? const [Color(0xD84C1420), Color(0xCC350D17)]
            : const [Color(0xF0FFF1F2), Color(0xE8FFE4E6)])
        : (isRightState
            ? (isDark
                ? const [Color(0xD80D3B2E), Color(0xCC0A2920)]
                : const [Color(0xF0F0FDF4), Color(0xE8DCFCE7)])
            : (isDark
                ? const [Color(0xCC1B1F42), Color(0xB8251F55)]
                : const [Color(0xB8FFFFFF), Color(0x96EDF5FF)]));

    final Color borderColor = isWrongState
        ? const Color(0xFFEF4444)
        : (isRightState
            ? const Color(0xFF10B981)
            : Colors.white.withValues(alpha: isDark ? 0.24 : 0.88));

    return LiquidGlassCard(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      borderRadius: 28,
      blurSigma: 20,
      gradientColors: cardGradient,
      borderColor: borderColor,
      borderWidth: _isAnswerChecked ? 1.8 : 1.3,
      boxShadow: [
        BoxShadow(
          color:
              (isWrongState ? const Color(0xFFEF4444) : const Color(0xFF6C55E0))
                  .withValues(alpha: isWrongState ? 0.20 : 0.10),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ],
      child: Column(
        children: [
          if (SeasonalTheme.isNewYear && !_isAnswerChecked)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF6C55E0).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: const Color(0xFF6C55E0).withValues(alpha: 0.22),
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('❄️', style: TextStyle(fontSize: 12)),
                      const SizedBox(width: 4),
                      Text(
                        '${_difficultyLabel(_activeLevel ?? _levelFromDifficulty(q.difficulty))} daraja · +1 coin',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFFD8D0FF)
                              : const Color(0xFF5B3BE8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // Mathematical Formula in large prominent typography
          Text(
            q.prompt,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: isWrongState && !isDark
                  ? const Color(0xFF991B1B)
                  : colors.ink,
              letterSpacing: 0.5,
            ),
          ),

          if (q.hint.isNotEmpty && !_isAnswerChecked) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lightbulb_outline_rounded,
                    color: Color(0xFFF59E0B), size: 16),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    q.hint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ],

          if (_isAnswerChecked && _syncWarningMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Text(
                _syncWarningMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF92400E),
                ),
              ),
            ),
          ],
          if (_isAnswerChecked && _explanation.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: _isCorrect
                    ? const Color(0xFFDDF5E8)
                    : const Color(0xFFFDECEC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _explanation,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _isCorrect
                      ? const Color(0xFF1B8A55)
                      : const Color(0xFFE24B4A),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOptionCard({
    required Key? key,
    required String letter,
    required String optionText,
    required bool isSelected,
    required AppThemeColors colors,
    required QuestionModel currentQ,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Color borderColor = Colors.white.withValues(alpha: isDark ? 0.20 : 0.85);
    Color bgColor = isDark
        ? colors.card.withValues(alpha: 0.58)
        : Colors.white.withValues(alpha: 0.66);
    Color letterBgColor =
        isDark ? colors.bg.withValues(alpha: 0.72) : const Color(0xFFF1F5FF);
    Color letterTextColor = colors.ink;
    Color optionTextColor = colors.ink;
    Widget letterChild = Text(
      letter,
      style: TextStyle(
          fontSize: 15, fontWeight: FontWeight.w800, color: letterTextColor),
    );

    if (_isAnswerChecked) {
      final isThisChoice = _selectedOption == optionText;
      final isRealCorrect = optionText == _revealedCorrectAnswer;

      if (isThisChoice && _isCorrect) {
        // Correct selection: Green
        borderColor = const Color(0xFF10B981);
        bgColor = const Color(0xFFDDF5E8);
        letterBgColor = const Color(0xFF10B981);
        optionTextColor = const Color(0xFF064E3B);
        letterChild =
            const Icon(Icons.check_rounded, color: Colors.white, size: 18);
      } else if (isThisChoice && !_isCorrect) {
        // Wrong selection: Red
        borderColor = const Color(0xFFEF4444);
        bgColor = const Color(0xFFFDECEC);
        letterBgColor = const Color(0xFFEF4444);
        optionTextColor = const Color(0xFF7F1D1D);
        letterChild =
            const Icon(Icons.close_rounded, color: Colors.white, size: 18);
      } else if (isRealCorrect) {
        // Reveal correct answer: Soft Green
        borderColor = const Color(0xFF10B981);
        bgColor = const Color(0xFFF0FDF4);
        letterBgColor = const Color(0xFF10B981);
        optionTextColor = const Color(0xFF064E3B);
        letterChild =
            const Icon(Icons.check_rounded, color: Colors.white, size: 18);
      }
    } else if (isSelected) {
      // Selected state: Primary purple background with high contrast dark text
      borderColor = const Color(0xFF6C55E0);
      bgColor = const Color(0xFFEDE8FF);
      letterBgColor = const Color(0xFF6C55E0);
      optionTextColor = const Color(0xFF1E1742);
      letterChild = Text(
        letter,
        style: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
      );
    }

    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedScale(
        scale: isSelected ? 1.0 : 0.985,
        duration: const Duration(milliseconds: 150),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: InkWell(
            onTap: () => _onOptionSelected(optionText),
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: borderColor,
                    width: isSelected || _isAnswerChecked ? 2.0 : 1.2),
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? const Color(0x226C55E0)
                        : Colors.black.withOpacity(0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Letter badge
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: letterBgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Center(child: letterChild),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      optionText,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight:
                            isSelected ? FontWeight.w800 : FontWeight.w700,
                        color: optionTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomButton(AppThemeColors colors) {
    if (_isAnswerChecked) {
      return SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6C55E0),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 4,
          ),
          onPressed: _advanceToNext,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Keyingi misol',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
              SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
            ],
          ),
        ),
      );
    }

    final isEnabled = _selectedOption != null && !_isSubmitting;

    return MouseRegion(
      cursor: isEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: isEnabled
              ? const LinearGradient(
                  colors: [Color(0xFF6C55E0), Color(0xFF8B6BFF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isEnabled ? null : colors.inactive.withOpacity(0.35),
          boxShadow: isEnabled
              ? [
                  BoxShadow(
                    color: const Color(0xFF6C55E0).withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isEnabled ? _checkAnswer : null,
            borderRadius: BorderRadius.circular(20),
            child: Center(
              child: _isSubmitting
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5),
                    )
                  : Text(
                      'Javobni tekshirish',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: isEnabled
                            ? Colors.white
                            : colors.muted.withOpacity(0.7),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultScreen(AppThemeColors colors, int totalCoins) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accuracy = _questions.isNotEmpty
        ? ((_correctCount / _questions.length) * 100).round()
        : 0;

    return Scaffold(
      backgroundColor: colors.bg,
      body: NewYearBackground(
        isDark: isDark,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Big celebration Santa / Trophy badge
                    if (SeasonalTheme.isNewYear) ...[
                      const SantaIllustration(
                        height: 112,
                        animate: true,
                        heroTag: 'result-santa-3d',
                      ),
                    ] else
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFE082), Color(0xFFFFB300)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFFB300).withOpacity(0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Icon(Icons.emoji_events_rounded,
                              color: Colors.white, size: 52),
                        ),
                      ),
                    const SizedBox(height: 16),

                    Text(
                      'Mashq muvaffaqiyatli yakunlandi!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: colors.ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Barcha ${_questions.length} ta misol ko‘rib chiqildi',
                      style: TextStyle(fontSize: 14, color: colors.muted),
                    ),
                    if (_bonusCoinsEarned > 0) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFD54F), Color(0xFFFFA000)],
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '🎁 20/20 mukammal natija! +$_bonusCoinsEarned bonus tanga (jami $_sessionCoinsEarned)',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF451A03),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),

                    // Stats Card (Frosted Liquid Glass)
                    LiquidGlassCard(
                      padding: const EdgeInsets.all(22),
                      borderRadius: 24,
                      blurSigma: 20,
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildResultStat(
                                title: 'To‘g‘ri',
                                value: '$_correctCount',
                                color: const Color(0xFF10B981),
                              ),
                              _buildResultStat(
                                title: 'Aniqlik',
                                value: '$accuracy%',
                                color: const Color(0xFF6C55E0),
                              ),
                              _buildResultStat(
                                title: 'Noto‘g‘ri',
                                value: '$_wrongCount',
                                color: const Color(0xFFEF4444),
                              ),
                            ],
                          ),
                          const Divider(height: 28),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            alignment: WrapAlignment.spaceEvenly,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CoinIcon(size: 24),
                                  const SizedBox(width: 8),
                                  TweenAnimationBuilder<double>(
                                    tween: Tween<double>(
                                        begin: 0.0,
                                        end: _sessionCoinsEarned.toDouble()),
                                    duration: const Duration(milliseconds: 700),
                                    curve: Curves.easeOutCubic,
                                    builder: (context, val, child) {
                                      return Text(
                                        '+${val.round()} tanga',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFFD97706),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDE8FF),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const XpCoin(size: 16, showGlow: false),
                                    const SizedBox(width: 4),
                                    Text(
                                      '+$_sessionXpEarned XP',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF6C55E0),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Action Buttons
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6C55E0),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18)),
                          elevation: 4,
                        ),
                        onPressed: () => context.go('/kids/leaderboard'),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.leaderboard_rounded,
                                  color: Colors.white, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Reytingni ko‘rish',
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                              color: Color(0xFF6C55E0), width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18)),
                        ),
                        onPressed: () {
                          setState(() {
                            _isLoading = true;
                            _isCompleted = false;
                            _currentIndex = 0;
                            _selectedOption = null;
                            _isAnswerChecked = false;
                            _sessionCoinsEarned = 0;
                            _sessionXpEarned = 0;
                            _bonusCoinsEarned = 0;
                            _correctCount = 0;
                            _wrongCount = 0;
                            _consecutiveCorrect = 0;
                            _showSantaFeedback = false;
                            _showStreakModal = false;
                          });
                          _loadQuestions();
                        },
                        child: const Text(
                          'Yana mashq qilish',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF6C55E0)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultStat(
      {required String title, required String value, required Color color}) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
              fontSize: 22, fontWeight: FontWeight.w900, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          title,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF94A3B8)),
        ),
      ],
    );
  }
}

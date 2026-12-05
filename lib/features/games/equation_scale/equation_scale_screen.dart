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

/// "Tenglama tarozisi" (Equation Scale / Algebra)
/// Tarozining ikki pallasida sonlar va noma'lum "x" bor.
/// O'yinchi tarozini muvozanatga keltirish uchun x ni topadi.
class EquationScaleScreen extends ConsumerStatefulWidget {
  const EquationScaleScreen({super.key});

  @override
  ConsumerState<EquationScaleScreen> createState() => _EquationScaleScreenState();
}

class _ScaleEquation {
  final String leftDisplay;
  final String rightDisplay;
  final int correctX;
  final List<int> options;
  final String explanation;
  final int level; // 1, 2, or 3

  _ScaleEquation({
    required this.leftDisplay,
    required this.rightDisplay,
    required this.correctX,
    required this.options,
    required this.explanation,
    required this.level,
  });
}

class _EquationScaleScreenState extends ConsumerState<EquationScaleScreen>
    with SingleTickerProviderStateMixin {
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

  _ScaleEquation? _currentEquation;
  int? _selectedAnswer;
  bool? _isCurrentCorrect;

  late final AnimationController _tiltController;
  late Animation<double> _tiltAnimation;

  @override
  void initState() {
    super.initState();
    _tiltController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _tiltAnimation = Tween<double>(begin: -0.15, end: 0.0).animate(
      CurvedAnimation(parent: _tiltController, curve: Curves.easeOutBack),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showRulesAndStart();
    });
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _tiltController.dispose();
    super.dispose();
  }

  Future<void> _showRulesAndStart() async {
    final start = await GameRulesDialog.show(
      context,
      title: 'Tenglama tarozisi',
      description: 'Noma’lum x ni toping va tarozini muvozanatga keltiring!',
      icon: Icons.balance_rounded,
      gradient: const [Color(0xFF0D9488), Color(0xFF059669)],
      rules: const [
        'Tarozining ikki pallasi teng bo‘lishi uchun noma’lum "x" qiymatini toping.',
        '1-daraja: Oddiy tenglamalar (x + a = b)',
        '2-daraja: Ko‘paytmali tenglamalar (2x + a = b)',
        '3-daraja: Kasrli va murakkab tenglamalar (x/2 + a = b)',
        'To‘g‘ri javob tarozini mukammal tenglashtiradi va combo ochadi!',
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
      final res = await ApiClient().dio.post('/games/tenglama_tarozisi/start');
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
    // Escalate difficulty based on correct count
    final level = _correctCount < 3 ? 1 : (_correctCount < 7 ? 2 : 3);
    _currentEquation = _generateEquation(level);
    _selectedAnswer = null;
    _isCurrentCorrect = null;

    // Start with scale tilted down on right
    _tiltAnimation = Tween<double>(begin: 0.12, end: 0.12).animate(_tiltController);
    _tiltController.reset();

    setState(() {});
  }

  _ScaleEquation _generateEquation(int level) {
    if (level == 1) {
      // 1-step: x + a = b or a + x = b or x - a = b
      final isSub = _random.nextBool();
      if (!isSub) {
        final a = _random.nextInt(12) + 2;
        final x = _random.nextInt(15) + 1;
        final b = x + a;
        final options = _generateOptions(x);
        return _ScaleEquation(
          leftDisplay: 'x + $a',
          rightDisplay: '$b',
          correctX: x,
          options: options,
          explanation: '$b - $a = $x',
          level: 1,
        );
      } else {
        final a = _random.nextInt(8) + 2;
        final x = _random.nextInt(12) + a + 1;
        final b = x - a;
        final options = _generateOptions(x);
        return _ScaleEquation(
          leftDisplay: 'x - $a',
          rightDisplay: '$b',
          correctX: x,
          options: options,
          explanation: '$b + $a = $x',
          level: 1,
        );
      }
    } else if (level == 2) {
      // 2-step: 2x + a = b or 3x - a = b
      final coef = _random.nextInt(2) + 2; // 2 or 3
      final x = _random.nextInt(9) + 2;
      final a = _random.nextInt(8) + 1;
      final isSub = _random.nextBool();
      final b = isSub ? (coef * x - a) : (coef * x + a);
      final options = _generateOptions(x);
      return _ScaleEquation(
        leftDisplay: isSub ? '${coef}x - $a' : '${coef}x + $a',
        rightDisplay: '$b',
        correctX: x,
        options: options,
        explanation: '${coef}x = ${coef * x} => x = $x',
        level: 2,
      );
    } else {
      // 3-step: x / 2 + a = b or 2(x + a) = b
      final isFraction = _random.nextBool();
      if (isFraction) {
        final div = 2;
        final x = (_random.nextInt(8) + 2) * div; // even number
        final a = _random.nextInt(6) + 2;
        final b = (x ~/ div) + a;
        final options = _generateOptions(x);
        return _ScaleEquation(
          leftDisplay: 'x / $div + $a',
          rightDisplay: '$b',
          correctX: x,
          options: options,
          explanation: 'x / $div = ${b - a} => x = $x',
          level: 3,
        );
      } else {
        final a = _random.nextInt(5) + 1;
        final x = _random.nextInt(8) + 1;
        final b = 2 * (x + a);
        final options = _generateOptions(x);
        return _ScaleEquation(
          leftDisplay: '2(x + $a)',
          rightDisplay: '$b',
          correctX: x,
          options: options,
          explanation: 'x + $a = ${x + a} => x = $x',
          level: 3,
        );
      }
    }
  }

  List<int> _generateOptions(int correct) {
    final set = <int>{correct};
    while (set.length < 4) {
      final offset = (_random.nextInt(7) + 1) * (_random.nextBool() ? 1 : -1);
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
    if (_selectedAnswer != null || !_isPlaying || _currentEquation == null) return;

    final isCorrect = answer == _currentEquation!.correctX;
    _selectedAnswer = answer;
    _isCurrentCorrect = isCorrect;

    if (isCorrect) {
      HapticFeedback.mediumImpact();
      _correctCount++;
      _combo++;
      if (_combo > _maxCombo) _maxCombo = _combo;

      final multiplier = _combo >= 5 ? 3 : (_combo >= 3 ? 2 : 1);
      _score += 10 * multiplier;

      // Animate scale to perfectly balanced (0.0)
      _tiltAnimation = Tween<double>(
        begin: 0.12,
        end: 0.0,
      ).animate(CurvedAnimation(parent: _tiltController, curve: Curves.elasticOut));
      _tiltController.forward(from: 0.0);
    } else {
      HapticFeedback.heavyImpact();
      _wrongCount++;
      _combo = 0;

      // Tilt heavily wrong
      _tiltAnimation = Tween<double>(
        begin: 0.12,
        end: -0.20,
      ).animate(CurvedAnimation(parent: _tiltController, curve: Curves.easeOutBack));
      _tiltController.forward(from: 0.0);
    }

    setState(() {});

    Future.delayed(const Duration(milliseconds: 750), () {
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
        '/games/tenglama_tarozisi/finish',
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
      gameTitle: 'Tenglama tarozisi',
      result: resultStr,
      score: _score,
      coinsEarned: coinsAwarded,
      xpEarned: xpAwarded,
      isPro: isPro,
      remainingPlays: remainingPlays,
      stats: [
        {'label': 'To‘plangan ball', 'value': '$_score ball'},
        {'label': 'To‘g‘ri yechilgan', 'value': '$_correctCount ta'},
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
          'Tenglama tarozisi',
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
              color: const Color(0xFF0D9488).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.timer_rounded, size: 18, color: Color(0xFF0D9488)),
                const SizedBox(width: 5),
                Text(
                  '${_secondsLeft}s',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0D9488),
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
                    // Top stats row (Score, combo, level)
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
                                colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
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
                            color: const Color(0xFF059669).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _currentEquation?.level == 1
                                ? '⭐ Oddiy'
                                : (_currentEquation?.level == 2 ? '⭐⭐ O‘rta' : '⭐⭐⭐ Ilg‘or'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF059669),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Central Interactive Balance Scale
                    Expanded(
                      flex: 5,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF13222B) : Colors.white,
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
                              color: const Color(0xFF0D9488).withValues(alpha: 0.08),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Tarozini tenglashtirish uchun x ni toping:',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colors.muted,
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Scale Visual
                            Expanded(
                              child: AnimatedBuilder(
                                animation: _tiltAnimation,
                                builder: (context, _) {
                                  return CustomPaint(
                                    size: Size.infinite,
                                    painter: _ScalePainter(
                                      angle: _tiltAnimation.value,
                                      leftText: _currentEquation?.leftDisplay ?? '',
                                      rightText: _currentEquation?.rightDisplay ?? '',
                                      isBalanced: _isCurrentCorrect == true,
                                      isDark: isDark,
                                    ),
                                  );
                                },
                              ),
                            ),

                            // Feedback message
                            if (_isCurrentCorrect != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _isCurrentCorrect == true
                                      ? 'Ajoyib! Tarozi mukammal tenglashdi (x = ${_currentEquation?.correctX})'
                                      : 'Noto‘g‘ri! ${_currentEquation?.explanation}',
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
                        children: (_currentEquation?.options ?? [1, 2, 3, 4]).map((opt) {
                          final isSelected = _selectedAnswer == opt;
                          final isCorrectOpt = _currentEquation?.correctX == opt;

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
                                  'x = $opt',
                                  style: TextStyle(
                                    fontSize: 19,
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

/// Custom painter to draw the two-pan balance scale
class _ScalePainter extends CustomPainter {
  final double angle;
  final String leftText;
  final String rightText;
  final bool isBalanced;
  final bool isDark;

  _ScalePainter({
    required this.angle,
    required this.leftText,
    required this.rightText,
    required this.isBalanced,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.45;
    final beamLength = size.width * 0.72;
    final halfBeam = beamLength / 2;

    // Paints
    final basePaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.fill;

    final beamPaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    final stringPaint = Paint()
      ..color = isDark ? Colors.white38 : Colors.black26
      ..strokeWidth = 2;

    final panPaint = Paint()
      ..color = isBalanced ? const Color(0xFF10B981) : const Color(0xFF0D9488)
      ..style = PaintingStyle.fill;

    // 1. Fulcrum Stand (Triangle base)
    final path = Path();
    path.moveTo(cx, cy);
    path.lineTo(cx - 24, size.height * 0.88);
    path.lineTo(cx + 24, size.height * 0.88);
    path.close();
    canvas.drawPath(path, basePaint);

    // Stand base plate
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, size.height * 0.88), width: 100, height: 12),
        const Radius.circular(6),
      ),
      basePaint,
    );

    // Pivot center dot
    canvas.drawCircle(Offset(cx, cy), 9, Paint()..color = const Color(0xFFB45309));

    // 2. Tilting Beam
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(angle);

    canvas.drawLine(Offset(-halfBeam, 0), Offset(halfBeam, 0), beamPaint);

    canvas.restore();

    // Calculate actual worldwide position of left and right pivots after rotation
    final cosA = math.cos(angle);
    final sinA = math.sin(angle);

    final leftWorld = Offset(cx - halfBeam * cosA, cy - halfBeam * sinA);
    final rightWorld = Offset(cx + halfBeam * cosA, cy + halfBeam * sinA);

    const panHang = 55.0;
    const panWidth = 76.0;

    // 3. Left Pan
    final leftPanCenter = Offset(leftWorld.dx, leftWorld.dy + panHang);
    canvas.drawLine(leftWorld, Offset(leftPanCenter.dx - panWidth / 2, leftPanCenter.dy), stringPaint);
    canvas.drawLine(leftWorld, Offset(leftPanCenter.dx + panWidth / 2, leftPanCenter.dy), stringPaint);

    final leftPanRect = Rect.fromCenter(center: leftPanCenter, width: panWidth, height: 16);
    canvas.drawRRect(RRect.fromRectAndRadius(leftPanRect, const Radius.circular(8)), panPaint);

    // Left Pan Content (Formula block)
    _drawTextBadge(
      canvas,
      leftPanCenter.translate(0, -18),
      leftText,
      const Color(0xFF0D9488),
      Colors.white,
    );

    // 4. Right Pan
    final rightPanCenter = Offset(rightWorld.dx, rightWorld.dy + panHang);
    canvas.drawLine(rightWorld, Offset(rightPanCenter.dx - panWidth / 2, rightPanCenter.dy), stringPaint);
    canvas.drawLine(rightWorld, Offset(rightPanCenter.dx + panWidth / 2, rightPanCenter.dy), stringPaint);

    final rightPanRect = Rect.fromCenter(center: rightPanCenter, width: panWidth, height: 16);
    canvas.drawRRect(RRect.fromRectAndRadius(rightPanRect, const Radius.circular(8)), panPaint);

    // Right Pan Content (Weight block)
    _drawTextBadge(
      canvas,
      rightPanCenter.translate(0, -18),
      rightText,
      const Color(0xFF059669),
      Colors.white,
    );
  }

  void _drawTextBadge(
    Canvas canvas,
    Offset center,
    String text,
    Color bg,
    Color textColor,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: textColor,
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final badgeWidth = math.max(tp.width + 16, 46.0);
    final badgeHeight = tp.height + 8;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: badgeWidth, height: badgeHeight),
      const Radius.circular(10),
    );

    canvas.drawRRect(rrect, Paint()..color = bg);
    tp.paint(canvas, center.translate(-tp.width / 2, -tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _ScalePainter oldDelegate) {
    return oldDelegate.angle != angle ||
        oldDelegate.leftText != leftText ||
        oldDelegate.rightText != rightText ||
        oldDelegate.isBalanced != isBalanced;
  }
}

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

/// "Kasr pitsa" (Fraction Pizza Game)
/// Pitsa bo'laklari orqali kasrlarni solishtirish, qo'shish va soddalashtirish.
/// Buyurtmachi aytadi: "Menga 3/4 pitsa kerak" — o'yinchi to'g'ri bo'laklarni tanlaydi.
class FractionPizzaScreen extends ConsumerStatefulWidget {
  const FractionPizzaScreen({super.key});

  @override
  ConsumerState<FractionPizzaScreen> createState() => _FractionPizzaScreenState();
}

class _PizzaOrder {
  final int targetNumerator;
  final int targetDenominator;
  final int sliceCount; // denominator of slices
  final String customerMessage;
  final String customerEmoji;

  _PizzaOrder({
    required this.targetNumerator,
    required this.targetDenominator,
    required this.sliceCount,
    required this.customerMessage,
    required this.customerEmoji,
  });

  int get requiredSlices {
    // scale to sliceCount
    return (targetNumerator * (sliceCount ~/ targetDenominator));
  }
}

class _FractionPizzaScreenState extends ConsumerState<FractionPizzaScreen> {
  static const int kTotalGameSeconds = 60;
  final math.Random _random = math.Random();

  Timer? _gameTimer;
  int _secondsLeft = kTotalGameSeconds;
  bool _isPlaying = false;

  int _score = 0;
  int _ordersFulfilled = 0;
  int _wrongCount = 0;
  int _combo = 0;
  int _maxCombo = 0;

  String? _sessionId;
  bool _isLoading = true;

  _PizzaOrder? _currentOrder;
  final Set<int> _selectedSlices = {};
  bool? _isCurrentOrderSuccess;

  final List<String> _emojis = ['😋', '🧒', '👧', '👨‍🍳', '👩‍🦰', '🧑‍🎓'];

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
      title: 'Kasr pitsa',
      description: 'Pitsa bo‘laklarini tanlab mijozlar buyurtmasini bajaring!',
      icon: Icons.local_pizza_rounded,
      gradient: const [Color(0xFFF97316), Color(0xFFE11D48)],
      rules: const [
        'Mijozlar buyurtma qilgan kasr miqdoridagi pitsani bo‘laklarga teging.',
        'Pitsa bo‘laklarini tanlash uchun ustiga bosing.',
        'To‘g‘ri miqdor yig‘ilgach "Tayyor! Topshirish" tugmasini bosing.',
        'Tez va ketma-ket to‘g‘ri bajarsangiz, combo ko‘paytiruvchi ochiladi!',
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
      _ordersFulfilled = 0;
      _wrongCount = 0;
      _combo = 0;
      _maxCombo = 0;
    });

    try {
      final res = await ApiClient().dio.post('/games/kasr_pitsa/start');
      if (res.data['success'] == true) {
        _sessionId = res.data['data']['sessionId'];
      }
    } catch (_) {}

    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _isPlaying = true;
    });

    _nextOrder();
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

  void _nextOrder() {
    _selectedSlices.clear();
    _isCurrentOrderSuccess = null;

    // Pick from fraction scenarios
    final scenarios = [
      {'num': 1, 'den': 2, 'slices': 4, 'msg': 'Menga 1/2 pitsa kerak!'},
      {'num': 3, 'den': 4, 'slices': 4, 'msg': 'Menga 3/4 pitsa kerak!'},
      {'num': 2, 'den': 3, 'slices': 6, 'msg': 'Menga 2/3 pitsa kesib bering!'},
      {'num': 1, 'den': 4, 'slices': 4, 'msg': 'Kichikroq bo‘lak: 1/4 pitsa!'},
      {'num': 5, 'den': 8, 'slices': 8, 'msg': 'Menga 5/8 pitsa tayyorlab bering!'},
      {'num': 3, 'den': 8, 'slices': 8, 'msg': 'Menga 3/8 pitsa kerak!'},
      {'num': 1, 'den': 3, 'slices': 6, 'msg': '1/3 qismini tanlang!'},
      {'num': 4, 'den': 6, 'slices': 6, 'msg': 'Menga 4/6 pitsa tayyorlang!'},
    ];

    final sc = scenarios[_random.nextInt(scenarios.length)];
    final emoji = _emojis[_random.nextInt(_emojis.length)];

    _currentOrder = _PizzaOrder(
      targetNumerator: sc['num'] as int,
      targetDenominator: sc['den'] as int,
      sliceCount: sc['slices'] as int,
      customerMessage: sc['msg'] as String,
      customerEmoji: emoji,
    );

    setState(() {});
  }

  void _toggleSlice(int index) {
    if (!_isPlaying || _isCurrentOrderSuccess != null) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedSlices.contains(index)) {
        _selectedSlices.remove(index);
      } else {
        _selectedSlices.add(index);
      }
    });
  }

  void _submitOrder() {
    if (!_isPlaying || _currentOrder == null || _isCurrentOrderSuccess != null) return;

    final req = _currentOrder!.requiredSlices;
    final userCount = _selectedSlices.length;

    if (userCount == req) {
      HapticFeedback.mediumImpact();
      _ordersFulfilled++;
      _combo++;
      if (_combo > _maxCombo) _maxCombo = _combo;

      final mult = _combo >= 5 ? 3 : (_combo >= 3 ? 2 : 1);
      _score += 10 * mult;
      _isCurrentOrderSuccess = true;
    } else {
      HapticFeedback.heavyImpact();
      _wrongCount++;
      _combo = 0;
      _isCurrentOrderSuccess = false;
    }

    setState(() {});

    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted || !_isPlaying) return;
      _nextOrder();
    });
  }

  Future<void> _finishGame() async {
    _gameTimer?.cancel();
    setState(() {
      _isPlaying = false;
    });

    final won = _ordersFulfilled >= 6;
    final resultStr = won ? 'win' : (_ordersFulfilled >= 3 ? 'draw' : 'participated');

    int coinsAwarded = won ? 20 : (_ordersFulfilled >= 3 ? 10 : 5);
    int xpAwarded = 40;
    int remainingPlays = 0;
    bool isPro = false;

    try {
      final res = await ApiClient().dio.post(
        '/games/kasr_pitsa/finish',
        data: {
          'sessionId': _sessionId,
          'result': resultStr,
          'score': _score,
          'durationSeconds': kTotalGameSeconds - _secondsLeft,
          'correctAnswers': _ordersFulfilled,
          'totalQuestions': _ordersFulfilled + _wrongCount,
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
      gameTitle: 'Kasr pitsa',
      result: resultStr,
      score: _score,
      coinsEarned: coinsAwarded,
      xpEarned: xpAwarded,
      isPro: isPro,
      remainingPlays: remainingPlays,
      stats: [
        {'label': 'To‘plangan ball', 'value': '$_score ball'},
        {'label': 'Muvaffaqiyatli buyurtmalar', 'value': '$_ordersFulfilled ta'},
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
          'Kasr pitsa',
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
              color: const Color(0xFFF97316).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF97316).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.timer_rounded, size: 18, color: Color(0xFFF97316)),
                const SizedBox(width: 5),
                Text(
                  '${_secondsLeft}s',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFF97316),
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
                    // Stats bar (Score, combo, orders count)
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
                                colors: [Color(0xFFF97316), Color(0xFFE11D48)],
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
                            color: const Color(0xFFF97316).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '🍕 $_ordersFulfilled buyurtma',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFF97316),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Customer Order Speech Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFF7ED), Color(0xFFFFEDD5)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFFDBA74), width: 1.2),
                      ),
                      child: Row(
                        children: [
                          Text(
                            _currentOrder?.customerEmoji ?? '😋',
                            style: const TextStyle(fontSize: 34),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Mijoz talabi:',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFC2410C),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                Text(
                                  _currentOrder?.customerMessage ?? '',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF9A3412),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEA580C),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_currentOrder?.targetNumerator}/${_currentOrder?.targetDenominator}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Interactive Pizza Canvas
                    Expanded(
                      child: Center(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final size = math.min(constraints.maxWidth, constraints.maxHeight) * 0.92;
                            final sliceCount = _currentOrder?.sliceCount ?? 4;

                            return GestureDetector(
                              onTapUp: (details) {
                                final center = Offset(size / 2, size / 2);
                                final touch = details.localPosition;
                                final dx = touch.dx - center.dx;
                                final dy = touch.dy - center.dy;
                                final dist = math.sqrt(dx * dx + dy * dy);

                                if (dist <= size / 2) {
                                  var rad = math.atan2(dy, dx);
                                  if (rad < 0) rad += 2 * math.pi;
                                  final sliceAngle = (2 * math.pi) / sliceCount;
                                  final sliceIndex = (rad / sliceAngle).floor() % sliceCount;
                                  _toggleSlice(sliceIndex);
                                }
                              },
                              child: CustomPaint(
                                size: Size(size, size),
                                painter: _PizzaPainter(
                                  sliceCount: sliceCount,
                                  selectedSlices: _selectedSlices,
                                  isSuccess: _isCurrentOrderSuccess,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),

                    // Counter Indicator & Submit CTA
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: colors.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tanlangan bo‘laklar:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: colors.muted,
                                ),
                              ),
                              Text(
                                '${_selectedSlices.length}/${_currentOrder?.sliceCount ?? 4} pitsa',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: colors.ink,
                                ),
                              ),
                            ],
                          ),
                          ElevatedButton(
                            onPressed: _selectedSlices.isNotEmpty ? _submitOrder : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF97316),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.check_circle_outline_rounded, size: 18),
                                SizedBox(width: 6),
                                Text(
                                  'Topshirish',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Custom painter to render slices, crust, toppings and selection highlight
class _PizzaPainter extends CustomPainter {
  final int sliceCount;
  final Set<int> selectedSlices;
  final bool? isSuccess;

  _PizzaPainter({
    required this.sliceCount,
    required this.selectedSlices,
    required this.isSuccess,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final sliceAngle = (2 * math.pi) / sliceCount;

    final crustPaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.fill;

    final cheesePaint = Paint()
      ..color = const Color(0xFFFBBF24)
      ..style = PaintingStyle.fill;

    final selectedCheesePaint = Paint()
      ..color = isSuccess == true
          ? const Color(0xFF34D399)
          : (isSuccess == false ? const Color(0xFFF87171) : const Color(0xFFF59E0B))
      ..style = PaintingStyle.fill;

    final linePaint = Paint()
      ..color = const Color(0xFFB45309)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke;

    final pepperoniPaint = Paint()
      ..color = const Color(0xFFDC2626)
      ..style = PaintingStyle.fill;

    // Draw slices
    for (int i = 0; i < sliceCount; i++) {
      final startAngle = i * sliceAngle;
      final isSelected = selectedSlices.contains(i);

      // Offset selected slices outward slightly
      Offset sliceCenter = center;
      if (isSelected) {
        final midAngle = startAngle + sliceAngle / 2;
        sliceCenter = Offset(
          center.dx + math.cos(midAngle) * 8,
          center.dy + math.sin(midAngle) * 8,
        );
      }

      final crustRect = Rect.fromCircle(center: sliceCenter, radius: radius);
      final cheeseRect = Rect.fromCircle(center: sliceCenter, radius: radius * 0.88);

      // 1. Crust
      canvas.drawArc(crustRect, startAngle, sliceAngle, true, crustPaint);

      // 2. Cheese layer
      canvas.drawArc(
        cheeseRect,
        startAngle,
        sliceAngle,
        true,
        isSelected ? selectedCheesePaint : cheesePaint,
      );

      // 3. Slice edge border
      canvas.drawArc(crustRect, startAngle, sliceAngle, true, linePaint);

      // 4. Pepperoni slices
      final midAngle = startAngle + sliceAngle / 2;
      final pepPos1 = Offset(
        sliceCenter.dx + math.cos(midAngle) * (radius * 0.55),
        sliceCenter.dy + math.sin(midAngle) * (radius * 0.55),
      );
      canvas.drawCircle(pepPos1, radius * 0.10, pepperoniPaint);

      if (radius > 100) {
        final pepPos2 = Offset(
          sliceCenter.dx + math.cos(midAngle - sliceAngle * 0.2) * (radius * 0.32),
          sliceCenter.dy + math.sin(midAngle - sliceAngle * 0.2) * (radius * 0.32),
        );
        canvas.drawCircle(pepPos2, radius * 0.07, pepperoniPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PizzaPainter oldDelegate) {
    return oldDelegate.sliceCount != sliceCount ||
        oldDelegate.selectedSlices != selectedSlices ||
        oldDelegate.isSuccess != isSuccess;
  }
}

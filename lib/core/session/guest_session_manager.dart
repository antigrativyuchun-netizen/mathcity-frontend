import '../../features/ustoz_ai/local_math_solver.dart';
import '../../shared/models/student_model.dart';
import 'guest_progress_store.dart';

/// Guest sessions are ephemeral by default. Only an explicitly selected
/// local score store can retain summaries of completed mini-tests.
class GuestSessionManager {
  GuestSessionManager._();

  static final GuestSessionManager instance = GuestSessionManager._();

  bool _isActive = false;
  GuestProgressStore? _progress;
  bool get savesScores => _progress != null;
  int houseStage = 0;
  StudentModel? _guestStudent;
  final Set<String> _completedLessons = <String>{};
  final Map<String, Map<String, dynamic>> _testResults = {};
  final List<Map<String, dynamic>> _aiMessages = [];

  bool get isActive => _isActive;
  StudentModel? get currentStudent => _guestStudent;
  Set<String> get completedLessons => Set.unmodifiable(_completedLessons);
  List<Map<String, dynamic>> get aiMessages => List.unmodifiable(_aiMessages);

  StudentModel startSession({GuestProgressStore? progress}) {
    clearData();
    _progress = progress;
    if (progress != null) {
      _testResults.addAll(progress.restore());
      for (final entry in _testResults.entries) {
        if ((entry.value['bestPercent'] as int) >= 60) {
          _completedLessons.add(entry.key);
        }
      }
    }
    _isActive = true;
    _guestStudent = StudentModel(
      id: 'local_guest',
      email: '',
      displayName: 'Mehmon',
      username: 'mehmon',
      dateOfBirth: null,
      profileCompleted: true,
      parentalConsentRequired: false,
      parentalConsentStatus: 'NOT_REQUIRED',
      isGuest: true,
      completedLessons: _completedLessons.toList(),
      completedLessonsCount: _completedLessons.length,
      age: 10,
      mode: 'KIDS',
      grade: 5,
      coinBalance: _completedLessons.length,
      totalXP: 0,
      level: 1,
      cityLevel: 1,
      studyMinutes: 0,
      currentStreak: 0,
      longestStreak: 0,
      subscription: SubscriptionModel(
        status: 'FREE_TRIAL_ACTIVE',
        trialDaysRemaining: 0,
        isProActive: false,
        isMaxActive: false,
        plan: 'FREE',
        planName: 'FREE',
        priceMonthlyUzs: 0,
      ),
    );
    return _guestStudent!;
  }

  /// Ends the guest session and clears every in-memory artifact.
  void endSession() {
    _progress = null;
    _isActive = false;
    _guestStudent = null;
    clearData();
  }

  void clearData() {
    houseStage = 0;
    _completedLessons.clear();
    _testResults.clear();
    _aiMessages.clear();
  }

  void recordLessonCompleted(String lessonId) {
    if (!_isActive) return;
    _completedLessons.add(lessonId);
  }

  void recordTestResult(String lessonId, Map<String, dynamic> result) {
    if (!_isActive) return;
    final previous = _testResults[lessonId];
    final best = previous?['bestPercent'] as int? ?? 0;
    final score = result['percent'] as int? ?? 0;
    _testResults[lessonId] = {
      ...result,
      'bestPercent': score > best ? score : best,
      'attempts': (previous?['attempts'] as int? ?? 0) + 1,
    };
  }

  Map<String, dynamic>? getTestResult(String lessonId) =>
      _testResults[lessonId];

  Future<bool> saveScores() =>
      _progress?.save(_testResults) ?? Future.value(false);

  void appendAiMessage(Map<String, dynamic> message) {
    if (!_isActive) return;
    _aiMessages.add(Map<String, dynamic>.from(message));
  }

  void syncGuestStudent(StudentModel student) {
    if (!_isActive || !student.isGuest) return;
    _guestStudent = student;
  }

  /// Local, stateless math tutor reply used for guest sessions when no cloud
  /// session is active (or when the device is offline). Nothing is persisted.
  String buildLocalTutorReply(String input, {bool hasImage = false, bool hasVoice = false}) {
    final trimmed = input.trim();

    if (hasImage && trimmed.isEmpty) {
      return 'Rasmdan matematik ifoda aniqlanmadi yoki bu platformada lokal OCR mavjud emas. '
          'Rasmingiz serverga yuborilmadi va saqlanmadi. '
          'Misoldagi ifodani matn qilib yozing yoki ovoz orqali ayting!';
    }

    if (hasVoice && trimmed.isEmpty) {
      return 'Ovozli xabar qurilmadan tashqariga yuborilmadi va saqlanmadi. '
          'Savolingiz aniq eshitilmadi — iltimos, qaytadan ayting yoki matn shaklida yozing (masalan: `12 * 8` yoki `x + 5 = 12`).';
    }

    // Delegate to the unified offline solver (rules + 411 lessons + admin ai_knowledge + 2000 Q&A)
    final unified = LocalMathSolver.solve(trimmed);
    if (unified.solved && unified.category != 'greeting') {
      return '${unified.reply}\n\n💡 *Mehmon rejimi: bu suhbat vaqtinchalik va saqlanmaydi.*';
    }

    final eval = _tryEvaluateSimpleMath(trimmed);
    if (eval != null) {
      return eval;
    }

    final lower = trimmed.toLowerCase();
    if (lower.contains('kasr')) {
      return 'Kasr — butunning teng bo‘laklarini bildiradi. Yuqoridagi son **surat** '
          '(necha bo‘lak olingani), pastdagi son **maxraj** (jami necha teng bo‘lak). '
          'Masalan, 1/4 — 4 ta teng bo‘lakdan 1 tasi.\n\n'
          '💡 *Mehmon rejimi: bu suhbat vaqtinchalik va saqlanmaydi.*';
    }
    if (lower.contains('foiz') || lower.contains('%')) {
      return 'Foiz (%) — sonning yuzdan bir qismi. Masalan, 200 ning 15% ini topish uchun: '
          '`200 × 15 ÷ 100 = 30`. O‘zingizning misolingizni yozsangiz, birga yechamiz!\n\n'
          '💡 *Mehmon rejimi: bu suhbat saqlanmaydi.*';
    }
    if (lower.contains('tenglama')) {
      return 'Chiziqli tenglamani yechishda noma’lum (`x`) ni bir tomonda, sonlarni ikkinchi '
          'tomonda qoldiring (ishora o‘zgaradi!). Masalan: `x + 5 = 12` → `x = 12 - 5 = 7`.\n\n'
          '💡 *Mehmon rejimi: bu suhbat saqlanmaydi.*';
    }
    if (lower.contains('salom') || lower.contains('assalom')) {
      return 'Salom! Men Ziyo Ustoz — MathCity AI yordamchingizman (AI). '
          'Menga istalgan matematika misolini yozing (masalan: `12 * 8`, `200 ning 15%`, `√81`, `x + 4 = 10` '
          'yoki `2x + 3 = 11`).\n\n'
          '💡 *Mehmon rejimi: bu suhbat saqlanmaydi.*';
    }

    return 'Savolingizni qabul qildim: "$trimmed". '
        'Mehmon rejimida lokal matematik solver (`+`, `-`, `×`, `÷`, `√`, `^`, foiz, chiziqli tenglama `ax + b = c`) '
        'qurilmangizning o‘zida ishlaydi — hech qanday ma’lumot serverga yuborilmaydi.';
  }

  String? _tryEvaluateSimpleMath(String raw) {
    final lower = raw.toLowerCase();

    // Percentage prompt: "200 ning 15%" or "15% of 200"
    final pctMatch = RegExp(
      r'(\d+(?:\.\d+)?)\s*ning\s*(\d+(?:\.\d+)?)\s*%',
    ).firstMatch(lower);
    if (pctMatch != null) {
      final base = double.tryParse(pctMatch.group(1)!);
      final pct = double.tryParse(pctMatch.group(2)!);
      if (base != null && pct != null) {
        final ans = base * pct / 100.0;
        return 'Foiz yechimi:\n'
            '1. `${_fmt(base)} × ${_fmt(pct)} ÷ 100`\n'
            '2. `${_fmt(base * pct)} ÷ 100 = ${_fmt(ans)}`\n'
            '3. **Javob:** `${_fmt(ans)}` ✅\n\n'
            '💡 *Mehmon rejimi: suhbat saqlanmaydi.*';
      }
    }

    // Square root: "√81" or "sqrt(81)"
    final sqrtMatch = RegExp(r'(?:√|sqrt\s*\(?)\s*(\d+(?:\.\d+)?)\)?')
        .firstMatch(lower);
    if (sqrtMatch != null) {
      final val = double.tryParse(sqrtMatch.group(1)!);
      if (val != null && val >= 0) {
        double x = val == 0 ? 0 : val;
        if (val > 0) {
          for (int i = 0; i < 20; i++) {
            x = 0.5 * (x + val / x);
          }
        }
        return 'Kvadrat ildiz yechimi:\n'
            '`√${_fmt(val)} = ${_fmt(x)}`\n'
            '**Javob:** `${_fmt(x)}` ✅';
      }
    }

    // Normalize Uzbek spoken arithmetic operators
    final normalized = lower
        .replaceAll("qo'shish", '+')
        .replaceAll('qo‘shish', '+')
        .replaceAll('pilus', '+')
        .replaceAll('ayirish', '-')
        .replaceAll('minus', '-')
        .replaceAll("ko'paytirish", '*')
        .replaceAll('ko‘paytirish', '*')
        .replaceAll("bo'lish", '/')
        .replaceAll('bo‘lish', '/')
        .replaceAll('×', '*')
        .replaceAll('·', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll('–', '-')
        .replaceAll(':', '/')
        .replaceAll(',', '.')
        .replaceAll('?', '')
        .replaceAll('=', '')
        .trim();

    // Linear equation: ax + b = c or x + b = c
    final rawEq = raw
        .replaceAll('−', '-')
        .replaceAll('–', '-')
        .replaceAll(' ', '')
        .toLowerCase();
    final eqMatch = RegExp(
      r'^(\-?\d*(?:\.\d+)?)x([+-])(\d+(?:\.\d+)?)=(\-?\d+(?:\.\d+)?)$',
    ).firstMatch(rawEq);
    if (eqMatch != null) {
      final coefStr = eqMatch.group(1)!;
      final coef = (coefStr.isEmpty || coefStr == '+')
          ? 1.0
          : (coefStr == '-' ? -1.0 : double.tryParse(coefStr));
      final op = eqMatch.group(2)!;
      final b = double.tryParse(eqMatch.group(3)!);
      final c = double.tryParse(eqMatch.group(4)!);
      if (coef != null && coef != 0 && b != null && c != null) {
        final rhs = op == '+' ? (c - b) : (c + b);
        final x = rhs / coef;
        final invOp = op == '+' ? '-' : '+';
        final step2 = coef == 1
            ? 'x = ${_fmt(c)} $invOp ${_fmt(b)} = ${_fmt(rhs)}'
            : '${_fmt(coef)}x = ${_fmt(c)} $invOp ${_fmt(b)} = ${_fmt(rhs)}\n3. `x = ${_fmt(rhs)} ÷ ${_fmt(coef)} = ${_fmt(x)}`';
        return 'Keling, tenglamani bosqichma-bosqich yechamiz:\n'
            '1. `$raw`\n'
            '2. `$step2`\n'
            '**Javob:** `x = ${_fmt(x)}` ✅';
      }
    }

    // Power: a^b
    final powMatch =
        RegExp(r'^(\-?\d+(?:\.\d+)?)\s*\^\s*(\d+)$').firstMatch(normalized);
    if (powMatch != null) {
      final base = double.tryParse(powMatch.group(1)!);
      final exp = int.tryParse(powMatch.group(2)!);
      if (base != null && exp != null && exp <= 12) {
        double res = 1;
        for (int i = 0; i < exp; i++) {
          res *= base;
        }
        return 'Daraja yechimi:\n'
            '`${_fmt(base)}^$exp = ${_fmt(res)}`\n'
            '**Javob:** `${_fmt(res)}` ✅';
      }
    }

    // Simple binary expression: a op b
    final match =
        RegExp(r'^(\-?\d+(?:\.\d+)?)\s*([+\-*/])\s*(\-?\d+(?:\.\d+)?)$')
            .firstMatch(normalized);
    if (match == null) return null;

    final a = double.tryParse(match.group(1)!);
    final op = match.group(2)!;
    final b = double.tryParse(match.group(3)!);
    if (a == null || b == null) return null;

    double result;
    String symbol;
    switch (op) {
      case '+':
        result = a + b;
        symbol = '+';
        break;
      case '-':
        result = a - b;
        symbol = '−';
        break;
      case '*':
        result = a * b;
        symbol = '×';
        break;
      case '/':
        if (b == 0) {
          return 'Diqqat: sonni **0** ga bo‘lib bo‘lmaydi! Boshqa bo‘luvchi kiriting.';
        }
        result = a / b;
        symbol = '÷';
        break;
      default:
        return null;
    }

    return 'Yechim:\n'
        '`${_fmt(a)} $symbol ${_fmt(b)} = ${_fmt(result)}`\n\n'
        '**Javob:** `${_fmt(result)}` ✅\n\n'
        '💡 *Mehmon rejimi: suhbat tarixi saqlanmaydi.*';
  }

  String _fmt(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  }
}

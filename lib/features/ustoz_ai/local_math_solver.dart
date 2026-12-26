import 'dart:math' as math;
import 'offline_knowledge_base.dart';

/// Result returned by [LocalMathSolver].
class LocalMathSolution {
  final bool solved;
  final String category; // arithmetic | fraction | percentage | power_root | linear_eq | quadratic_eq | geometry | topic | error | unknown
  final String reply;
  final String? shortAnswer;

  const LocalMathSolution({
    required this.solved,
    required this.category,
    required this.reply,
    this.shortAnswer,
  });
}

class _SolverException implements Exception {
  final String messageUz;
  final String code;
  const _SolverException(this.code, this.messageUz);
}

class _Frac {
  final int num;
  final int den;
  const _Frac._(this.num, this.den);

  factory _Frac(int n, int d) {
    if (d == 0) {
      throw const _SolverException(
        'div_zero',
        'Nolga bo‘lish mumkin emas! Kasr maxraji 0 bo‘la olmaydi.',
      );
    }
    if (n == 0) return const _Frac._(0, 1);
    final sign = d < 0 ? -1 : 1;
    final an = n.abs();
    final ad = d.abs();
    final g = _gcd(an, ad);
    return _Frac._(sign * (n < 0 ? -an : an) ~/ g, ad ~/ g);
  }

  static int _gcd(int a, int b) {
    var x = a.abs();
    var y = b.abs();
    while (y != 0) {
      final t = x % y;
      x = y;
      y = t;
    }
    return x == 0 ? 1 : x;
  }

  _Frac operator +(_Frac o) => _Frac(num * o.den + o.num * den, den * o.den);
  _Frac operator -(_Frac o) => _Frac(num * o.den - o.num * den, den * o.den);
  _Frac operator *(_Frac o) => _Frac(num * o.num, den * o.den);
  _Frac operator /(_Frac o) {
    if (o.num == 0) {
      throw const _SolverException(
        'div_zero',
        'Nolga bo‘lish mumkin emas!',
      );
    }
    return _Frac(num * o.den, den * o.num);
  }

  String toLatex() => den == 1 ? '$num' : '\\frac{$num}{$den}';
  String toPlain() => den == 1 ? '$num' : '$num/$den';
  double toDouble() => num / den;
}

/// Polynomial up to degree 2: a*x^2 + b*x + c
class _Poly {
  final double a;
  final double b;
  final double c;
  const _Poly(this.a, this.b, this.c);

  factory _Poly.constant(double v) => _Poly(0, 0, v);
  factory _Poly.variable() => const _Poly(0, 1, 0);

  _Poly operator +(_Poly o) => _Poly(a + o.a, b + o.b, c + o.c);
  _Poly operator -(_Poly o) => _Poly(a - o.a, b - o.b, c - o.c);
  _Poly operator -() => _Poly(-a, -b, -c);

  _Poly operator *(_Poly o) {
    // Check degree <= 2
    final d1 = a.abs() > 1e-12 ? 2 : (b.abs() > 1e-12 ? 1 : 0);
    final d2 = o.a.abs() > 1e-12 ? 2 : (o.b.abs() > 1e-12 ? 1 : 0);
    if (d1 + d2 > 2) {
      throw const _SolverException(
        'degree_gt_2',
        'Hozircha faqat chiziqli va kvadrat (2-darajagacha) tenglamalar yechiladi.',
      );
    }
    return _Poly(
      a * o.c + b * o.b + c * o.a,
      b * o.c + c * o.b,
      c * o.c,
    );
  }

  _Poly divideBy(_Poly o) {
    if (o.a.abs() > 1e-12 || o.b.abs() > 1e-12) {
      throw const _SolverException(
        'var_in_denom',
        'Maxrajda noma’lum bo‘lgan ratsional tenglamalar hali qo‘llab-quvvatlanmaydi.',
      );
    }
    if (o.c.abs() < 1e-12) {
      throw const _SolverException('div_zero', 'Nolga bo‘lish mumkin emas!');
    }
    return _Poly(a / o.c, b / o.c, c / o.c);
  }

  _Poly power(_Poly exp) {
    if (exp.a.abs() > 1e-12 || exp.b.abs() > 1e-12) {
      throw const _SolverException(
        'var_in_exp',
        'Darajada noma’lum qatnashgan tenglamalar hali qo‘llab-quvvatlanmaydi.',
      );
    }
    final e = exp.c;
    if (a.abs() < 1e-12 && b.abs() < 1e-12) {
      final res = math.pow(c, e).toDouble();
      if (!res.isFinite) {
        throw const _SolverException(
            'overflow', 'Hisoblash natijasi haddan tashqari katta yoki aniqlanmagan.');
      }
      return _Poly.constant(res);
    }
    if ((e - 2).abs() < 1e-12) return this * this;
    if ((e - 1).abs() < 1e-12) return this;
    if (e.abs() < 1e-12) return _Poly.constant(1);
    throw const _SolverException(
      'degree_gt_2',
      'Hozircha faqat chiziqli va kvadrat (2-darajagacha) tenglamalar yechiladi.',
    );
  }
}

/// Offline, zero-API-key, deterministic Uzbek rule-based math solver.
/// Covers:
/// 1. Four operations & order of operations (+, -, *, /, parentheses)
/// 2. Fractions (+, -, *, /, simplification)
/// 3. Percentages (X% of Y, add/subtract %, what % is X of Y)
/// 4. Powers & square roots (a^b, sqrt(x), √x)
/// 5. Linear & Quadratic equations (with discriminant steps)
/// 6. Perimeter & Area (square, rectangle, triangle, right triangle/Pythagoras, circle)
/// 7. Topic explanations from the 411-lesson offline curriculum database
/// 8. Strict honesty: never fabricates answers to unknown prompts.
class LocalMathSolver {
  const LocalMathSolver._();

  static const String unknownMessage =
      'Bu savolni hali yecha olmayman.\n'
      'Quyidagi namuna savollardan birini sinab ko‘ring:\n'
      '• 2x + 6 = 16\n'
      '• x^2 - 5x + 6 = 0\n'
      '• 3/4 + 2/5\n'
      '• 250 ning 20% i\n'
      '• (12 + 8) * 3 - 10\n'
      '• to‘rtburchak a=6, b=4 perimetr va yuza\n'
      '• Kasr nima?';

  static String formatNumber(double value) {
    if (!value.isFinite) return 'aniqlanmagan';
    final cleaned = value.abs() < 1e-10 ? 0.0 : value;
    final rounded = cleaned.roundToDouble();
    if ((cleaned - rounded).abs() < 1e-9 && rounded.abs() < 1e15) {
      return rounded.toInt().toString();
    }
    var s = cleaned.toStringAsFixed(6);
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return s;
  }

  static Future<LocalMathSolution> solveAsync(String rawInput) async {
    await OfflineKnowledgeBase.ensureLoaded();
    return solve(rawInput);
  }

  static LocalMathSolution solve(String rawInput) {
    final original = rawInput.trim();
    if (original.isEmpty) {
      return const LocalMathSolution(
        solved: false,
        category: 'error',
        reply: 'Iltimos, matematik misol yoki mavzu yozing.',
      );
    }

    final normalized = _normalizeText(original);
    final lower = normalized.toLowerCase();

    try {
      // 0. Friendly short responses for greetings, thanks, farewells & capability questions
      final smallTalk = _trySmallTalk(lower);
      if (smallTalk != null) return smallTalk;

      // 1. Check explicit topic question BEFORE equations/geometry if phrased as "X nima?" / "haqida" / "tushuntir"
      // unless it also contains numbers to calculate!
      final hasDigits = RegExp(r'\d').hasMatch(lower);
      final asksConcept = RegExp(
        r"\b(nima|degani|haqida|tushuntir|tushuntiring|qoidasi|ta'rif|tarif|formulani\s+tushuntir)\b",
      ).hasMatch(lower);

      if (asksConcept && !hasDigits) {
        final topicRes = _trySolveTopic(original, lower);
        if (topicRes != null) return topicRes;
      }

      // 2. Geometry (perimeter / area / Pythagoras)
      final geo = _trySolveGeometry(lower);
      if (geo != null) return geo;

      // 3. Percentages
      final pct = _trySolvePercentage(lower);
      if (pct != null) return pct;

      // 4. Equations (linear & quadratic) — skip if trailing "=" like "24 * 5 ="
      if (normalized.contains('=')) {
        final trimmedEq = normalized.replaceAll(RegExp(r'\s*\?\s*$'), '').trim();
        if (!trimmedEq.endsWith('=')) {
          final eq = _trySolveEquation(normalized);
          if (eq != null) return eq;
        }
      }

      // 5. Fractions (exact a/b op c/d or simplification)
      final frac = _trySolveFraction(normalized, lower);
      if (frac != null) return frac;

      // 6. General arithmetic, order of operations, powers & square roots
      final arith = _trySolveArithmetic(normalized, lower);
      if (arith != null) return arith;

      // 7. Topic lookup from 411 bundled lessons
      final topic = _trySolveTopic(original, lower);
      if (topic != null) return topic;
    } on _SolverException catch (e) {
      return LocalMathSolution(
        solved: false,
        category: 'error',
        reply: '1-qadam Tekshiruv: ${e.messageUz}\nJavob: Xatolik (${e.messageUz})',
        shortAnswer: e.messageUz,
      );
    }

    return const LocalMathSolution(
      solved: false,
      category: 'unknown',
      reply: unknownMessage,
    );
  }

  static String _normalizeText(String input) {
    var s = input
        .replaceAll('×', '*')
        .replaceAll('·', '*')
        .replaceAll('∙', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('²', '^2')
        .replaceAll('³', '^3')
        .replaceAll('⁴', '^4')
        .replaceAll('⁵', '^5')
        .replaceAll('√', 'sqrt')
        .replaceAll(RegExp(r"[‘’`ʻʼ']"), "'")
        .trim();
    // Convert decimal commas inside digits like 2,5 -> 2.5 (only when no space around comma)
    s = s.replaceAllMapped(
      RegExp(r'(\d),(\d)'),
      (m) => '${m.group(1)}.${m.group(2)}',
    );
    // Support Uzbek spoken arithmetic extracted from legacy GuestSessionManager:
    // e.g. "6 qo'shish 7", "19 ga 11 ni qo'shing", "50 dan 18 ni ayiring", "7 ni 8 ga ko'paytir", "72 ni 9 ga bo'l"
    s = s.replaceAllMapped(
      RegExp(
        r"(-?\d+(?:\.\d+)?)\s+(?:qo'shish|qoshish|pilus|plus)\s+(-?\d+(?:\.\d+)?)",
        caseSensitive: false,
      ),
      (m) => '${m.group(1)} + ${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(
        r"(-?\d+(?:\.\d+)?)\s+(?:ayirish|minus)\s+(-?\d+(?:\.\d+)?)",
        caseSensitive: false,
      ),
      (m) => '${m.group(1)} - ${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(
        r"(-?\d+(?:\.\d+)?)\s+(?:ko'paytirish|kopaytirish)\s+(-?\d+(?:\.\d+)?)",
        caseSensitive: false,
      ),
      (m) => '${m.group(1)} * ${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(
        r"(-?\d+(?:\.\d+)?)\s+(?:bo'lish|bolish)\s+(-?\d+(?:\.\d+)?)",
        caseSensitive: false,
      ),
      (m) => '${m.group(1)} / ${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(
        r"(-?\d+(?:\.\d+)?)\s*ga\s+(-?\d+(?:\.\d+)?)\s*ni\s+(?:qo'sh\w*|qosh\w*)",
        caseSensitive: false,
      ),
      (m) => '${m.group(1)} + ${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(
        r"(-?\d+(?:\.\d+)?)\s*dan\s+(-?\d+(?:\.\d+)?)\s*ni\s+(?:ayir\w*)",
        caseSensitive: false,
      ),
      (m) => '${m.group(1)} - ${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(
        r"(-?\d+(?:\.\d+)?)\s*ni\s+(-?\d+(?:\.\d+)?)\s*ga\s+(?:ko'paytir\w*|kopaytir\w*)",
        caseSensitive: false,
      ),
      (m) => '${m.group(1)} * ${m.group(2)}',
    );
    s = s.replaceAllMapped(
      RegExp(
        r"(-?\d+(?:\.\d+)?)\s*ni\s+(-?\d+(?:\.\d+)?)\s*ga\s+(?:bo'l\w*|bol\w*)",
        caseSensitive: false,
      ),
      (m) => '${m.group(1)} / ${m.group(2)}',
    );
    return s;
  }

  // ---------------------------------------------------------------------------
  // 0. FRIENDLY SMALL TALK (Greetings, thanks, farewells, help)
  // ---------------------------------------------------------------------------
  static LocalMathSolution? _trySmallTalk(String lower) {
    final clean = lower
        .replaceAll(RegExp(r"[!?.,:;]+"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) return null;

    if (RegExp(
      r"^(salom|assalomu alaykum|assalom|alaykum|salom ustoz|salom ai|hi|hello|hey|xayrli tong|xayrli kun|xayrli kech|qaleysan|qalaysiz|yaxshimisan|yaxshimisiz|ishlar qalay)$",
    ).hasMatch(clean)) {
      return const LocalMathSolution(
        solved: true,
        category: 'greeting',
        shortAnswer: 'Salom!',
        reply: 'Assalomu alaykum! Men Ustoz AI — aqlli matematik yordamchingizman.\n'
            'Bugun qaysi misol yoki mavzuni birga yechamiz?\n'
            'Masalan: `2x + 6 = 16`, `3/4 + 2/5`, `250 ning 20% i` yoki `Kasr nima?`',
      );
    }

    if (RegExp(
      r"^(rahmat|katta rahmat|raxmat|tashakkur|thanks|thank you|spasibo|tushundim|zor|zo'r|ajoyib|barakalla|super|ok|yaxshi|xo'p|xop)$",
    ).hasMatch(clean)) {
      return const LocalMathSolution(
        solved: true,
        category: 'greeting',
        shortAnswer: 'Arzimaydi!',
        reply: 'Arzimaydi! Yana biror matematik misol yoki mavzu bo‘lsa, bemalol yozing — darhol yordam beraman.',
      );
    }

    if (RegExp(
      r"^(xayr|hayr|ko'rishguncha|korishguncha|bye|goodbye|poka)$",
    ).hasMatch(clean)) {
      return const LocalMathSolution(
        solved: true,
        category: 'greeting',
        shortAnswer: 'Xayr!',
        reply: 'Xayr! Matematika o‘rganishda omad tilayman — qachon kerak bo‘lsa, shu yerdaman.',
      );
    }

    if (RegExp(
      r"^(nima qila olasan|nimalarni bilasan|yordam|help|kim san|kimsan|sen kimsan)$",
    ).hasMatch(clean)) {
      return const LocalMathSolution(
        solved: true,
        category: 'greeting',
        shortAnswer: 'Matematik yordamchi',
        reply: 'Men oflayn ishlaydigan aqlli matematik yordamchiman. Quyidagilarni qadamma-qadam yecha olaman:\n'
            '• To‘rt amal va amallar tartibi: `(12 + 8) * 3 - 10`\n'
            '• Kasrlar va foizlar: `3/4 + 2/5`, `250 ning 20% i`\n'
            '• Daraja, ildiz, chiziqli va kvadrat tenglamalar: `2x + 6 = 16`, `x^2 - 5x + 6 = 0`\n'
            '• Perimetr, yuza va 411 ta darsdan mavzu tushuntirish: `Kasr nima?`',
      );
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // 1. GEOMETRY: Perimetr, Yuza, Pifagor
  // ---------------------------------------------------------------------------
  static LocalMathSolution? _trySolveGeometry(String lower) {
    final nums = RegExp(r'-?\d+(?:\.\d+)?')
        .allMatches(lower)
        .map((m) => double.tryParse(m.group(0)!))
        .whereType<double>()
        .toList();

    // Pythagoras theorem with numbers
    if (lower.contains('pifagor') || lower.contains('gipotenuza')) {
      if (nums.length >= 2) {
        final a = nums[0];
        final b = nums[1];
        if (a <= 0 || b <= 0) {
          throw const _SolverException(
              'neg_side', 'Uchburchak tomonlari musbat son bo‘lishi kerak.');
        }
        final cSq = a * a + b * b;
        final c = math.sqrt(cSq);
        final aS = formatNumber(a);
        final bS = formatNumber(b);
        final cS = formatNumber(c);
        return LocalMathSolution(
          solved: true,
          category: 'geometry',
          shortAnswer: cS,
          reply: 'To‘g‘ri burchakli uchburchakda Pifagor teoremasini qo‘llaymiz.\n'
              '1-qadam Formula: \$a^2 + b^2 = c^2\$\n'
              '2-qadam \$c = \\sqrt{$aS^2 + $bS^2} = \\sqrt{${formatNumber(cSq)}}\$\n'
              'Javob: \$c = $cS\$',
        );
      }
      if (!RegExp(r'\d').hasMatch(lower)) {
        return const LocalMathSolution(
          solved: true,
          category: 'geometry',
          shortAnswer: 'a^2 + b^2 = c^2',
          reply: 'To‘g‘ri burchakli uchburchakda katetlar kvadratlari yig‘indisi gipotenuza kvadratiga teng.\n'
              '1-qadam Formula: \$a^2 + b^2 = c^2\$\n'
              '2-qadam Misol: katetlari 3 va 4 bo‘lsa, \$c = \\sqrt{3^2 + 4^2} = \\sqrt{25} = 5\$\n'
              'Javob: \$a^2 + b^2 = c^2\$',
        );
      }
    }

    final wantsGeo = RegExp(
      r"\b(perimetr|yuza|yuzi|kvadrat|to'rtburchak|tortburchak|uchburchak|doira|aylana|radius|diametr)\b",
    ).hasMatch(lower);
    if (!wantsGeo || nums.isEmpty) return null;

    // Avoid hijacking quadratic equations like "kvadrat tenglama x^2 - 5x + 6 = 0"
    if (lower.contains('tenglama') || lower.contains('x^2') || lower.contains('x=')) {
      return null;
    }

    // Square
    if (lower.contains('kvadrat')) {
      final a = nums[0];
      if (a <= 0) {
        throw const _SolverException(
            'neg_side', 'Kvadrat tomoni musbat son bo‘lishi kerak.');
      }
      final p = 4 * a;
      final s = a * a;
      final aS = formatNumber(a);
      final pS = formatNumber(p);
      final sS = formatNumber(s);
      if (lower.contains('perimetr') && !lower.contains('yuza') && !lower.contains('yuzi')) {
        return LocalMathSolution(
          solved: true,
          category: 'geometry',
          shortAnswer: pS,
          reply: 'Kvadratning perimetrini hisoblaymiz (\$a = $aS\$).\n'
              '1-qadam Formula: \$P = 4 \\cdot a\$\n'
              '2-qadam \$P = 4 \\cdot $aS = $pS\$\n'
              'Javob: \$P = $pS\$',
        );
      }
      if ((lower.contains('yuza') || lower.contains('yuzi')) && !lower.contains('perimetr')) {
        return LocalMathSolution(
          solved: true,
          category: 'geometry',
          shortAnswer: sS,
          reply: 'Kvadratning yuzasini hisoblaymiz (\$a = $aS\$).\n'
              '1-qadam Formula: \$S = a^2\$\n'
              '2-qadam \$S = $aS^2 = $sS\$\n'
              'Javob: \$S = $sS\$',
        );
      }
      return LocalMathSolution(
        solved: true,
        category: 'geometry',
        shortAnswer: 'P=$pS, S=$sS',
        reply: 'Tomoni \$a = $aS\$ bo‘lgan kvadratning perimetri va yuzasi:\n'
            '1-qadam Perimetr: \$P = 4 \\cdot $aS = $pS\$\n'
            '2-qadam Yuza: \$S = $aS^2 = $sS\$\n'
            'Javob: \$P = $pS,\\; S = $sS\$',
      );
    }

    // Rectangle
    if (lower.contains("to'rtburchak") || lower.contains('tortburchak')) {
      if (nums.length < 2) {
        throw const _SolverException(
            'missing_sides', 'To‘rtburchak uchun ikki tomon (a va b) kiriting.');
      }
      final a = nums[0];
      final b = nums[1];
      if (a <= 0 || b <= 0) {
        throw const _SolverException(
            'neg_side', 'To‘rtburchak tomonlari musbat son bo‘lishi kerak.');
      }
      final p = 2 * (a + b);
      final s = a * b;
      final aS = formatNumber(a);
      final bS = formatNumber(b);
      final pS = formatNumber(p);
      final sS = formatNumber(s);
      if (lower.contains('perimetr') && !lower.contains('yuza') && !lower.contains('yuzi')) {
        return LocalMathSolution(
          solved: true,
          category: 'geometry',
          shortAnswer: pS,
          reply: 'To‘rtburchakning perimetrini hisoblaymiz (\$a = $aS, b = $bS\$).\n'
              '1-qadam Formula: \$P = 2(a + b)\$\n'
              '2-qadam \$P = 2($aS + $bS) = $pS\$\n'
              'Javob: \$P = $pS\$',
        );
      }
      if ((lower.contains('yuza') || lower.contains('yuzi')) && !lower.contains('perimetr')) {
        return LocalMathSolution(
          solved: true,
          category: 'geometry',
          shortAnswer: sS,
          reply: 'To‘rtburchakning yuzasini hisoblaymiz (\$a = $aS, b = $bS\$).\n'
              '1-qadam Formula: \$S = a \\cdot b\$\n'
              '2-qadam \$S = $aS \\cdot $bS = $sS\$\n'
              'Javob: \$S = $sS\$',
        );
      }
      return LocalMathSolution(
        solved: true,
        category: 'geometry',
        shortAnswer: 'P=$pS, S=$sS',
        reply: 'Tomonlari \$a = $aS\$ va \$b = $bS\$ bo‘lgan to‘rtburchak:\n'
            '1-qadam Perimetr: \$P = 2($aS + $bS) = $pS\$\n'
            '2-qadam Yuza: \$S = $aS \\cdot $bS = $sS\$\n'
            'Javob: \$P = $pS,\\; S = $sS\$',
      );
    }

    // Triangle
    if (lower.contains('uchburchak')) {
      if ((lower.contains('asos') || lower.contains('balandlik')) && nums.length >= 2) {
        final a = nums[0];
        final h = nums[1];
        if (a <= 0 || h <= 0) {
          throw const _SolverException(
              'neg_side', 'Asos va balandlik musbat son bo‘lishi kerak.');
        }
        final s = 0.5 * a * h;
        final sS = formatNumber(s);
        return LocalMathSolution(
          solved: true,
          category: 'geometry',
          shortAnswer: sS,
          reply: 'Uchburchakning yuzasini hisoblaymiz.\n'
              '1-qadam Formula: \$S = \\frac{1}{2} \\cdot a \\cdot h\$\n'
              '2-qadam \$S = \\frac{1}{2} \\cdot ${formatNumber(a)} \\cdot ${formatNumber(h)} = $sS\$\n'
              'Javob: \$S = $sS\$',
        );
      }
      if (nums.length >= 3) {
        final a = nums[0];
        final b = nums[1];
        final c = nums[2];
        if (a <= 0 || b <= 0 || c <= 0 || a + b <= c || a + c <= b || b + c <= a) {
          throw const _SolverException(
              'invalid_triangle', 'Bu tomonlardan uchburchak yasab bo‘lmaydi.');
        }
        final p = a + b + c;
        final sp = p / 2;
        final area = math.sqrt(sp * (sp - a) * (sp - b) * (sp - c));
        final pS = formatNumber(p);
        final areaS = formatNumber(area);
        if (lower.contains('perimetr') && !lower.contains('yuza') && !lower.contains('yuzi')) {
          return LocalMathSolution(
            solved: true,
            category: 'geometry',
            shortAnswer: pS,
            reply: 'Uchburchakning perimetrini hisoblaymiz.\n'
                '1-qadam Formula: \$P = a + b + c\$\n'
                '2-qadam \$P = ${formatNumber(a)} + ${formatNumber(b)} + ${formatNumber(c)} = $pS\$\n'
                'Javob: \$P = $pS\$',
          );
        }
        if ((lower.contains('yuza') || lower.contains('yuzi')) && !lower.contains('perimetr')) {
          return LocalMathSolution(
            solved: true,
            category: 'geometry',
            shortAnswer: areaS,
            reply: 'Uchburchakning yuzasini Geron formulasi bo‘yicha hisoblaymiz.\n'
                '1-qadam Yarim perimetr: \$p = \\frac{${formatNumber(a)} + ${formatNumber(b)} + ${formatNumber(c)}}{2} = ${formatNumber(sp)}\$\n'
                '2-qadam Geron formulasi: \$S = \\sqrt{p(p-a)(p-b)(p-c)} = $areaS\$\n'
                'Javob: \$S = $areaS\$',
          );
        }
        return LocalMathSolution(
          solved: true,
          category: 'geometry',
          shortAnswer: 'P=$pS, S=$areaS',
          reply: 'Uchburchakning perimetri va Geron formulasi bo‘yicha yuzasi:\n'
              '1-qadam Perimetr: \$P = ${formatNumber(a)} + ${formatNumber(b)} + ${formatNumber(c)} = $pS\$\n'
              '2-qadam Yarim perimetr: \$p = ${formatNumber(sp)}\$\n'
              '3-qadam Yuza: \$S = \\sqrt{p(p-a)(p-b)(p-c)} = $areaS\$\n'
              'Javob: \$P = $pS,\\; S = $areaS\$',
        );
      }
    }

    // Circle
    if (lower.contains('doira') || lower.contains('aylana') || lower.contains('radius') || lower.contains('diametr')) {
      final rawVal = nums[0];
      if (rawVal <= 0) {
        throw const _SolverException(
            'neg_side', 'Radius/diametr musbat son bo‘lishi kerak.');
      }
      final r = lower.contains('diametr') ? rawVal / 2 : rawVal;
      final l = 2 * math.pi * r;
      final s = math.pi * r * r;
      final rS = formatNumber(r);
      final lS = formatNumber((l * 100).roundToDouble() / 100);
      final sS = formatNumber((s * 100).roundToDouble() / 100);
      return LocalMathSolution(
        solved: true,
        category: 'geometry',
        shortAnswer: 'L=$lS, S=$sS',
        reply: 'Radiusi \$r = $rS\$ bo‘lgan doira uchun (\$\\pi \\approx 3.1416\$):\n'
            '1-qadam Aylana uzunligi: \$L = 2\\pi r \\approx $lS\$\n'
            '2-qadam Doira yuzasi: \$S = \\pi r^2 \\approx $sS\$\n'
            'Javob: \$L \\approx $lS,\\; S \\approx $sS\$',
      );
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // 2. PERCENTAGES
  // ---------------------------------------------------------------------------
  static LocalMathSolution? _trySolvePercentage(String lower) {
    if (!lower.contains('%') && !lower.contains('foiz')) return null;

    // Pattern A: "15 soni 60 ning necha foizi" / "15 60 ning necha foizi"
    final whatPct = RegExp(
      r'(-?\d+(?:\.\d+)?)\s*(?:soni\s+)?(-?\d+(?:\.\d+)?)\s*ning\s+necha\s+foiz',
    ).firstMatch(lower);
    if (whatPct != null) {
      final part = double.parse(whatPct.group(1)!);
      final whole = double.parse(whatPct.group(2)!);
      if (whole.abs() < 1e-12) {
        throw const _SolverException('div_zero', 'Nolga bo‘lish mumkin emas!');
      }
      final ans = (part / whole) * 100;
      final ansS = formatNumber(ans);
      return LocalMathSolution(
        solved: true,
        category: 'percentage',
        shortAnswer: '$ansS%',
        reply: '${formatNumber(part)} soni ${formatNumber(whole)} ning necha foizi ekanini topamiz.\n'
            '1-qadam \$\\frac{${formatNumber(part)}}{${formatNumber(whole)}} \\cdot 100\\%\$\n'
            '2-qadam \$${formatNumber(part / whole)} \\cdot 100\\% = $ansS\\%\$\n'
            'Javob: \$$ansS\\%\$',
      );
    }

    // Pattern B: "200 ga 15% qo'sh" / "200 + 15%"
    final addPct = RegExp(
      r"(-?\d+(?:\.\d+)?)\s*(?:ga\s+(\d+(?:\.\d+)?)\s*(?:%|foiz)\s*(?:qo'?sh|orttir)|\+\s*(\d+(?:\.\d+)?)\s*%)",
    ).firstMatch(lower);
    if (addPct != null) {
      final base = double.parse(addPct.group(1)!);
      final pct = double.parse((addPct.group(2) ?? addPct.group(3))!);
      final delta = base * pct / 100;
      final res = base + delta;
      final resS = formatNumber(res);
      return LocalMathSolution(
        solved: true,
        category: 'percentage',
        shortAnswer: resS,
        reply: '${formatNumber(base)} soniga ${formatNumber(pct)}% qo‘shamiz.\n'
            '1-qadam Foiz qiymati: \$${formatNumber(base)} \\cdot \\frac{${formatNumber(pct)}}{100} = ${formatNumber(delta)}\$\n'
            '2-qadam Yig‘indi: \$${formatNumber(base)} + ${formatNumber(delta)} = $resS\$\n'
            'Javob: \$$resS\$',
      );
    }

    // Pattern C: "200 dan 15% ayir" / "200 - 15%"
    final subPct = RegExp(
      r'(-?\d+(?:\.\d+)?)\s*(?:dan\s+(\d+(?:\.\d+)?)\s*(?:%|foiz)\s*(?:ayir|kamaytir|chegir)|-\s*(\d+(?:\.\d+)?)\s*%)',
    ).firstMatch(lower);
    if (subPct != null) {
      final base = double.parse(subPct.group(1)!);
      final pct = double.parse((subPct.group(2) ?? subPct.group(3))!);
      final delta = base * pct / 100;
      final res = base - delta;
      final resS = formatNumber(res);
      return LocalMathSolution(
        solved: true,
        category: 'percentage',
        shortAnswer: resS,
        reply: '${formatNumber(base)} sonidan ${formatNumber(pct)}% ayiramiz.\n'
            '1-qadam Foiz qiymati: \$${formatNumber(base)} \\cdot \\frac{${formatNumber(pct)}}{100} = ${formatNumber(delta)}\$\n'
            '2-qadam Ayirma: \$${formatNumber(base)} - ${formatNumber(delta)} = $resS\$\n'
            'Javob: \$$resS\$',
      );
    }

    // Pattern D: "250 ning 20% i" / "250 ning 20 foizi" / "250 dan 20%"
    final uzPct = RegExp(
      r'(-?\d+(?:\.\d+)?)\s*(?:ning|dan)\s*(\d+(?:\.\d+)?)\s*(?:%|foiz)',
    ).firstMatch(lower);
    if (uzPct != null) {
      final base = double.parse(uzPct.group(1)!);
      final pct = double.parse(uzPct.group(2)!);
      final res = base * pct / 100;
      final resS = formatNumber(res);
      return LocalMathSolution(
        solved: true,
        category: 'percentage',
        shortAnswer: resS,
        reply: '${formatNumber(base)} ning ${formatNumber(pct)}% ini hisoblaymiz.\n'
            '1-qadam Foizni kasrga aylantiramiz: \$${formatNumber(pct)}\\% = \\frac{${formatNumber(pct)}}{100}\$\n'
            '2-qadam \$${formatNumber(base)} \\cdot \\frac{${formatNumber(pct)}}{100} = $resS\$\n'
            'Javob: \$$resS\$',
      );
    }

    // Pattern E: "20% of 250" / "20% * 250"
    final enPct = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:%|foiz)\s*(?:of|\*)\s*(-?\d+(?:\.\d+)?)',
    ).firstMatch(lower);
    if (enPct != null) {
      final pct = double.parse(enPct.group(1)!);
      final base = double.parse(enPct.group(2)!);
      final res = base * pct / 100;
      final resS = formatNumber(res);
      return LocalMathSolution(
        solved: true,
        category: 'percentage',
        shortAnswer: resS,
        reply: '${formatNumber(base)} ning ${formatNumber(pct)}% ini hisoblaymiz.\n'
            '1-qadam \$\\frac{${formatNumber(pct)}}{100} \\cdot ${formatNumber(base)} = $resS\$\n'
            'Javob: \$$resS\$',
      );
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // 3. EQUATIONS (Linear & Quadratic)
  // ---------------------------------------------------------------------------
  static LocalMathSolution? _trySolveEquation(String normalized) {
    // Strip Uzbek helper words around the equation
    final cleaned = _extractMathPart(normalized);
    final eqParts = cleaned.split('=');
    if (eqParts.length != 2) return null;
    final lhsRaw = eqParts[0].trim();
    final rhsRaw = eqParts[1].trim();
    if (lhsRaw.isEmpty || rhsRaw.isEmpty) {
      throw const _SolverException(
          'malformed', 'Tenglama noto‘g‘ri yozilgan (tenglikning ikki tomonini to‘liq kiriting).');
    }

    // Find single variable letter (x, y, a, b, t, n)
    final withoutFuncs = cleaned.replaceAll(RegExp(r'\bsqrt\b', caseSensitive: false), '');
    final vars = RegExp(r'[a-zA-Z]')
        .allMatches(withoutFuncs)
        .map((m) => m.group(0)!.toLowerCase())
        .toSet();
    if (vars.isEmpty) return null; // numeric equality, not an equation with unknown
    if (vars.length > 1) return null; // multi-variable not supported
    final v = vars.first;

    final lhs = _PolyParser(lhsRaw, v).parse();
    final rhs = _PolyParser(rhsRaw, v).parse();
    final poly = lhs - rhs; // a*v^2 + b*v + c = 0

    final a = poly.a;
    final b = poly.b;
    final c = poly.c;

    // Quadratic: a != 0
    if (a.abs() > 1e-10) {
      final d = b * b - 4 * a * c;
      final aS = formatNumber(a);
      final bS = formatNumber(b);
      final cS = formatNumber(c);
      final dS = formatNumber(d);
      if (d < -1e-10) {
        return LocalMathSolution(
          solved: true,
          category: 'quadratic_eq',
          shortAnswer: 'Haqiqiy ildizi yo‘q',
          reply: 'Kvadrat tenglamani diskriminant usulida yechamiz.\n'
              '1-qadam Standart ko‘rinish: \$a = $aS,\\; b = $bS,\\; c = $cS\$\n'
              '2-qadam Diskriminant: \$D = b^2 - 4ac = $dS < 0\$\n'
              'Javob: Haqiqiy ildizlari yo‘q (\$D < 0\$)',
        );
      }
      if (d.abs() <= 1e-10) {
        final root = -b / (2 * a);
        final rS = formatNumber(root);
        return LocalMathSolution(
          solved: true,
          category: 'quadratic_eq',
          shortAnswer: '$v = $rS',
          reply: 'Kvadrat tenglamani diskriminant usulida yechamiz.\n'
              '1-qadam Koeffitsiyentlar: \$a = $aS,\\; b = $bS,\\; c = $cS\$\n'
              '2-qadam Diskriminant: \$D = b^2 - 4ac = 0\$\n'
              '3-qadam Bitta ildiz: \$$v = \\frac{-($bS)}{2 \\cdot $aS} = $rS\$\n'
              'Javob: \$$v = $rS\$',
        );
      }
      final sqrtD = math.sqrt(d);
      var x1 = (-b - sqrtD) / (2 * a);
      var x2 = (-b + sqrtD) / (2 * a);
      if (x1 > x2) {
        final tmp = x1;
        x1 = x2;
        x2 = tmp;
      }
      final x1S = formatNumber(x1);
      final x2S = formatNumber(x2);
      return LocalMathSolution(
        solved: true,
        category: 'quadratic_eq',
        shortAnswer: '${v}1=$x1S, ${v}2=$x2S',
        reply: 'Kvadrat tenglamani diskriminant usulida yechamiz.\n'
            '1-qadam Koeffitsiyentlar: \$a = $aS,\\; b = $bS,\\; c = $cS\$\n'
            '2-qadam Diskriminant: \$D = b^2 - 4ac = $dS\$\n'
            '3-qadam Ildizlar: \$${v}_1 = $x1S,\\; ${v}_2 = $x2S\$\n'
            'Javob: \$${v}_1 = $x1S,\\; ${v}_2 = $x2S\$',
      );
    }

    // Linear: b != 0
    if (b.abs() > 1e-10) {
      final root = -c / b;
      final bS = formatNumber(b);
      final rhsVal = formatNumber(-c);
      final rS = formatNumber(root);
      return LocalMathSolution(
        solved: true,
        category: 'linear_eq',
        shortAnswer: '$v = $rS',
        reply: 'Chiziqli tenglamani qadamma-qadam yechamiz.\n'
            '1-qadam Berilgan tenglama: \$$cleaned\$\n'
            '2-qadam Noma’lumni ajratamiz: \$$bS$v = $rhsVal\$\n'
            '3-qadam Bo‘lamiz: \$$v = \\frac{$rhsVal}{$bS} = $rS\$\n'
            'Javob: \$$v = $rS\$',
      );
    }

    // Degenerate: 0*x + c = 0
    if (c.abs() <= 1e-10) {
      return LocalMathSolution(
        solved: true,
        category: 'linear_eq',
        shortAnswer: 'Cheksiz ko‘p yechim',
        reply: 'Tenglamani soddalashtiramiz.\n'
            '1-qadam Har ikki tomon aynan teng: \$0 = 0\$\n'
            'Javob: Cheksiz ko‘p yechim (istalgan son)',
      );
    }
    return LocalMathSolution(
      solved: true,
      category: 'linear_eq',
      shortAnswer: 'Yechimi yo‘q',
      reply: 'Tenglamani soddalashtiramiz.\n'
          '1-qadam Ziddiyatli tenglik hosil bo‘ldi: \$0 = ${formatNumber(-c)}\$\n'
          'Javob: Yechimi yo‘q',
    );
  }

  // ---------------------------------------------------------------------------
  // 4. FRACTIONS (exact a/b op c/d or simplify a/b)
  // ---------------------------------------------------------------------------
  static LocalMathSolution? _trySolveFraction(String normalized, String lower) {
    final cleaned = _extractMathPart(normalized).replaceAll(':', '/');

    // Binary fraction operation: (-?a/b) (+|-|*|/) (-?c/d)
    final bin = RegExp(
      r'^\s*(-?\d+)\s*/\s*(-?\d+)\s*([+\-*/])\s*(-?\d+)\s*/\s*(-?\d+)\s*$',
    ).firstMatch(cleaned);
    if (bin != null) {
      final f1 = _Frac(int.parse(bin.group(1)!), int.parse(bin.group(2)!));
      final op = bin.group(3)!;
      final f2 = _Frac(int.parse(bin.group(4)!), int.parse(bin.group(5)!));

      late final _Frac res;
      late final String opLatex;
      late final String step2;
      if (op == '+') {
        res = f1 + f2;
        opLatex = '+';
        final commonDen = f1.den * f2.den;
        step2 =
            'Umumiy maxraj $commonDen: \$\\frac{${f1.num * f2.den} + ${f2.num * f1.den}}{$commonDen} = ${res.toLatex()}\$';
      } else if (op == '-') {
        res = f1 - f2;
        opLatex = '-';
        final commonDen = f1.den * f2.den;
        step2 =
            'Umumiy maxraj $commonDen: \$\\frac{${f1.num * f2.den} - ${f2.num * f1.den}}{$commonDen} = ${res.toLatex()}\$';
      } else if (op == '*') {
        res = f1 * f2;
        opLatex = '\\cdot';
        step2 =
            'Suratni suratga, maxrajni maxrajga ko‘paytiramiz: \$\\frac{${f1.num * f2.num}}{${f1.den * f2.den}} = ${res.toLatex()}\$';
      } else {
        res = f1 / f2;
        opLatex = '\\div';
        step2 =
            'Ikkinchi kasrni teskarisiga ko‘paytiramiz: \$${f1.toLatex()} \\cdot \\frac{${f2.den}}{${f2.num}} = ${res.toLatex()}\$';
      }

      return LocalMathSolution(
        solved: true,
        category: 'fraction',
        shortAnswer: res.toPlain(),
        reply: 'Kasrlar ustida amalni bajaramiz.\n'
            '1-qadam Berilgan: \$${f1.toLatex()} $opLatex ${f2.toLatex()}\$\n'
            '2-qadam $step2\n'
            'Javob: \$${res.toLatex()}\$',
      );
    }

    // Single fraction simplification if explicitly asked or simple "a/b"
    final single = RegExp(r'^\s*(-?\d+)\s*/\s*(-?\d+)\s*$').firstMatch(cleaned);
    if (single != null &&
        (lower.contains('qisqartir') || lower.contains('kasr') || cleaned == normalized.replaceAll(' ', ''))) {
      final rawN = int.parse(single.group(1)!);
      final rawD = int.parse(single.group(2)!);
      final f = _Frac(rawN, rawD);
      final dec = formatNumber(f.toDouble());
      return LocalMathSolution(
        solved: true,
        category: 'fraction',
        shortAnswer: f.toPlain(),
        reply: 'Kasrni qisqartiramiz va hisoblaymiz.\n'
            '1-qadam Qisqartirilgan kasr: \$\\frac{$rawN}{$rawD} = ${f.toLatex()}\$\n'
            '2-qadam O‘nli ko‘rinishi: \$$dec\$\n'
            'Javob: \$${f.toLatex()}\$',
      );
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // 5. ARITHMETIC, ORDER OF OPERATIONS, POWERS & ROOTS
  // ---------------------------------------------------------------------------
  static LocalMathSolution? _trySolveArithmetic(String normalized, String lower) {
    // Support Uzbek "ildiz 81" / "kvadrat ildiz 144"
    var expr = normalized;
    expr = expr.replaceAllMapped(
      RegExp(r'\b(?:kvadrat\s+)?ildiz(?:i)?\s*\(?(-?\d+(?:\.\d+)?)\)?', caseSensitive: false),
      (m) => 'sqrt(${m.group(1)})',
    );
    // Support "2 ning 5-darajasi" / "3 ning 4 darajasi"
    expr = expr.replaceAllMapped(
      RegExp(r'(-?\d+(?:\.\d+)?)\s*ning\s*(-?\d+(?:\.\d+)?)\s*-?\s*daraja\w*', caseSensitive: false),
      (m) => '(${m.group(1)})^(${m.group(2)})',
    );
    // Support "sqrt 81" -> "sqrt(81)"
    expr = expr.replaceAllMapped(
      RegExp(r'sqrt\s*(-?\d+(?:\.\d+)?)', caseSensitive: false),
      (m) => 'sqrt(${m.group(1)})',
    );

    final cleaned = _extractMathPart(expr);
    if (cleaned.isEmpty) return null;

    // Must contain at least one digit and only allowed arithmetic chars (or sqrt)
    final checkOnly = cleaned.replaceAll(RegExp(r'sqrt', caseSensitive: false), '');
    if (!RegExp(r'\d').hasMatch(checkOnly)) return null;
    if (RegExp(r'[a-zA-Z]').hasMatch(checkOnly)) return null;
    // Must have an operator, exponent, parens, or sqrt (avoid solving plain single number unless malformed)
    final hasMathOp = RegExp(r'[+\-*/^()]|sqrt', caseSensitive: false).hasMatch(cleaned);
    if (!hasMathOp) return null;

    final result = _ArithmeticParser(cleaned).parse();
    final ansS = formatNumber(result);
    final isPowerRoot = cleaned.contains('^') || cleaned.toLowerCase().contains('sqrt');
    final displayLatex = cleaned
        .replaceAll('*', ' \\cdot ')
        .replaceAllMapped(
          RegExp(r'sqrt\(([^)]+)\)', caseSensitive: false),
          (m) => '\\sqrt{${m.group(1)}}',
        );

    return LocalMathSolution(
      solved: true,
      category: isPowerRoot ? 'power_root' : 'arithmetic',
      shortAnswer: ansS,
      reply: isPowerRoot
          ? 'Daraja va ildiz amallarini bajaramiz.\n'
              '1-qadam Ifoda: \$$displayLatex\$\n'
              '2-qadam Hisoblash natijasi: \$$ansS\$\n'
              'Javob: \$$ansS\$'
          : 'Amallar tartibiga ko‘ra (avval qavs, keyin ko‘paytirish/bo‘lish, so‘ngra qo‘shish/ayirish) hisoblaymiz.\n'
              '1-qadam Ifoda: \$$displayLatex\$\n'
              '2-qadam Natija: \$$ansS\$\n'
              'Javob: \$$ansS\$',
    );
  }

  // ---------------------------------------------------------------------------
  // 6. UNIFIED OFFLINE KNOWLEDGE LOOKUP
  //    (Admin ai_knowledge + Legacy Ustoz rules + 411 lessons + 2,000 Q&A)
  // ---------------------------------------------------------------------------
  static LocalMathSolution? _trySolveTopic(String original, String lower) {
    final hit = OfflineKnowledgeBase.search(original, lower);
    if (hit == null) return null;

    return LocalMathSolution(
      solved: true,
      category: 'topic',
      shortAnswer: hit.shortAnswer,
      reply: hit.reply,
    );
  }

  /// Strips common Uzbek instruction words so `"hisobla: 45 + 55"` -> `"45 + 55"`
  /// and `"2x + 6 = 16 tenglamani yech"` -> `"2x + 6 = 16"`.
  static String _extractMathPart(String input) {
    var s = input.replaceAll(
      RegExp(
        r"\b(tenglamani|tenglama|misolni|misol|ifodani|ifoda|kasrni|kasr|hisobla|hisoblang|yech|yeching|top|toping|qisqartir|qisqartiring|nechaga|teng|bo'ladi|boladi|qiymatini|natijasi|solve|calculate|compute)\b\s*:?",
        caseSensitive: false,
      ),
      ' ',
    );
    s = s.replaceAll('?', ' ').replaceAll('!', ' ').trim();
    // Strip leading punctuation like ":" or trailing "=" from "24 * 5 ="
    s = s.replaceFirst(RegExp(r'^[:\s]+'), '');
    s = s.replaceFirst(RegExp(r'=\s*$'), '');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }
}

/// Recursive-descent arithmetic expression evaluator with strict validation.
class _ArithmeticParser {
  final String _s;
  int _pos = 0;

  _ArithmeticParser(String input) : _s = input.replaceAll(' ', '');

  double parse() {
    if (_s.isEmpty) {
      throw const _SolverException('malformed', 'Ifoda bo‘sh.');
    }
    final val = _parseAddSub();
    if (_pos < _s.length) {
      throw const _SolverException(
          'malformed', 'Ifoda noto‘g‘ri yozilgan. Belgilar va qavslarni tekshiring.');
    }
    if (!val.isFinite) {
      throw const _SolverException(
          'overflow', 'Natija haddan tashqari katta yoki aniqlanmagan.');
    }
    return val;
  }

  double _parseAddSub() {
    var left = _parseMulDiv();
    while (_pos < _s.length) {
      final ch = _s[_pos];
      if (ch == '+') {
        _pos++;
        left += _parseMulDiv();
      } else if (ch == '-') {
        _pos++;
        left -= _parseMulDiv();
      } else {
        break;
      }
    }
    return left;
  }

  double _parseMulDiv() {
    var left = _parsePower();
    while (_pos < _s.length) {
      final ch = _s[_pos];
      if (ch == '*') {
        _pos++;
        left *= _parsePower();
      } else if (ch == '/') {
        _pos++;
        final right = _parsePower();
        if (right.abs() < 1e-12) {
          throw const _SolverException('div_zero', 'Nolga bo‘lish mumkin emas!');
        }
        left /= right;
      } else if (ch == '(' || _startsWithSqrt()) {
        // Implicit multiplication like 2(3+4) or 3sqrt(9)
        left *= _parsePower();
      } else {
        break;
      }
    }
    return left;
  }

  double _parsePower() {
    final base = _parseUnary();
    if (_pos < _s.length && _s[_pos] == '^') {
      _pos++;
      final exp = _parsePower(); // right-associative
      if (base < 0 && (exp - exp.roundToDouble()).abs() > 1e-9) {
        throw const _SolverException(
            'neg_root', 'Manfiy sondan kasr darajali haqiqiy ildiz chiqmaydi.');
      }
      final res = math.pow(base, exp).toDouble();
      if (!res.isFinite) {
        throw const _SolverException(
            'overflow', 'Daraja qiymati haddan tashqari katta.');
      }
      return res;
    }
    return base;
  }

  double _parseUnary() {
    if (_pos < _s.length && _s[_pos] == '+') {
      _pos++;
      return _parseUnary();
    }
    if (_pos < _s.length && _s[_pos] == '-') {
      _pos++;
      return -_parseUnary();
    }
    return _parsePrimary();
  }

  bool _startsWithSqrt() =>
      _pos + 4 <= _s.length && _s.substring(_pos, _pos + 4).toLowerCase() == 'sqrt';

  double _parsePrimary() {
    if (_startsWithSqrt()) {
      _pos += 4;
      if (_pos >= _s.length || _s[_pos] != '(') {
        throw const _SolverException(
            'malformed', 'Ildiz ifodasi noto‘g‘ri yozilgan. Masalan: sqrt(81)');
      }
      _pos++;
      final inside = _parseAddSub();
      if (_pos >= _s.length || _s[_pos] != ')') {
        throw const _SolverException('malformed', 'Yopilmagan qavs bor.');
      }
      _pos++;
      if (inside < -1e-12) {
        throw const _SolverException(
            'neg_root', 'Manfiy sondan haqiqiy kvadrat ildiz chiqmaydi!');
      }
      return math.sqrt(inside < 0 ? 0 : inside);
    }
    if (_pos < _s.length && _s[_pos] == '(') {
      _pos++;
      if (_pos < _s.length && _s[_pos] == ')') {
        throw const _SolverException('malformed', 'Bo‘sh qavs `()` mumkin emas.');
      }
      final val = _parseAddSub();
      if (_pos >= _s.length || _s[_pos] != ')') {
        throw const _SolverException('malformed', 'Yopilmagan qavs bor.');
      }
      _pos++;
      return val;
    }
    return _parseNumber();
  }

  double _parseNumber() {
    final start = _pos;
    var dotCount = 0;
    while (_pos < _s.length) {
      final ch = _s[_pos];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        _pos++;
      } else if (ch == '.') {
        dotCount++;
        if (dotCount > 1) {
          throw const _SolverException('malformed', 'Sonda ortiqcha nuqta bor.');
        }
        _pos++;
      } else {
        break;
      }
    }
    if (start == _pos || (_pos - start == 1 && _s[start] == '.')) {
      throw const _SolverException(
          'malformed', 'Ifoda noto‘g‘ri yozilgan. Son yoki amal yetishmayapti.');
    }
    return double.parse(_s.substring(start, _pos));
  }
}

/// Recursive-descent polynomial parser (degree <= 2) for linear & quadratic equations.
class _PolyParser {
  final String _s;
  final String _varName;
  int _pos = 0;

  _PolyParser(String input, this._varName) : _s = input.replaceAll(' ', '');

  _Poly parse() {
    if (_s.isEmpty) {
      throw const _SolverException('malformed', 'Tenglama tomoni bo‘sh.');
    }
    final val = _parseAddSub();
    if (_pos < _s.length) {
      throw const _SolverException(
          'malformed', 'Tenglama noto‘g‘ri yozilgan. Qavs va amallarni tekshiring.');
    }
    return val;
  }

  _Poly _parseAddSub() {
    var left = _parseMulDiv();
    while (_pos < _s.length) {
      final ch = _s[_pos];
      if (ch == '+') {
        _pos++;
        left = left + _parseMulDiv();
      } else if (ch == '-') {
        _pos++;
        left = left - _parseMulDiv();
      } else {
        break;
      }
    }
    return left;
  }

  _Poly _parseMulDiv() {
    var left = _parsePower();
    while (_pos < _s.length) {
      final ch = _s[_pos];
      if (ch == '*') {
        _pos++;
        left = left * _parsePower();
      } else if (ch == '/') {
        _pos++;
        left = left.divideBy(_parsePower());
      } else if (ch == '(' || ch.toLowerCase() == _varName) {
        // Implicit multiplication: 2x, 3(x-1), (x+1)(x-2)
        left = left * _parsePower();
      } else {
        break;
      }
    }
    return left;
  }

  _Poly _parsePower() {
    final base = _parseUnary();
    if (_pos < _s.length && _s[_pos] == '^') {
      _pos++;
      final exp = _parsePower();
      return base.power(exp);
    }
    return base;
  }

  _Poly _parseUnary() {
    if (_pos < _s.length && _s[_pos] == '+') {
      _pos++;
      return _parseUnary();
    }
    if (_pos < _s.length && _s[_pos] == '-') {
      _pos++;
      return -_parseUnary();
    }
    return _parsePrimary();
  }

  _Poly _parsePrimary() {
    if (_pos < _s.length && _s[_pos] == '(') {
      _pos++;
      if (_pos < _s.length && _s[_pos] == ')') {
        throw const _SolverException('malformed', 'Bo‘sh qavs `()` mumkin emas.');
      }
      final val = _parseAddSub();
      if (_pos >= _s.length || _s[_pos] != ')') {
        throw const _SolverException('malformed', 'Yopilmagan qavs bor.');
      }
      _pos++;
      return val;
    }
    if (_pos < _s.length && _s[_pos].toLowerCase() == _varName) {
      _pos++;
      return _Poly.variable();
    }
    final start = _pos;
    var dotCount = 0;
    while (_pos < _s.length) {
      final ch = _s[_pos];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        _pos++;
      } else if (ch == '.') {
        dotCount++;
        if (dotCount > 1) {
          throw const _SolverException('malformed', 'Sonda ortiqcha nuqta bor.');
        }
        _pos++;
      } else {
        break;
      }
    }
    if (start == _pos || (_pos - start == 1 && _s[start] == '.')) {
      throw const _SolverException(
          'malformed', 'Tenglama noto‘g‘ri yozilgan.');
    }
    return _Poly.constant(double.parse(_s.substring(start, _pos)));
  }
}

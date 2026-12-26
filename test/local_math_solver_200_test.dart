import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:mathcity_ai/features/ustoz_ai/local_math_solver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await GuestLocalLessons.ensureLoaded();
  });

  // ---------------------------------------------------------------------------
  // 1. FOUR OPERATIONS & ORDER OF OPERATIONS (40 cases)
  // ---------------------------------------------------------------------------
  group('1. Four operations & order of operations (40 cases)', () {
    final cases = <(String, String)>[
      ('2 + 3', '5'),
      ('15 + 27', '42'),
      ('100 - 37', '63'),
      ('12 - 25', '-13'),
      ('7 * 8', '56'),
      ('12 × 11', '132'),
      ('144 / 12', '12'),
      ('81 ÷ 9', '9'),
      ('2 + 3 * 4', '14'),
      ('(2 + 3) * 4', '20'),
      ('18 - 6 / 2', '15'),
      ('(18 - 6) / 2', '6'),
      ('50 - 3 * (4 + 6)', '20'),
      ('((2 + 3) * (4 + 5)) - 10', '35'),
      ('100 / (5 * 4) + 7', '12'),
      ('2(3 + 4)', '14'),
      ('(2 + 3)(4 + 1)', '25'),
      ('-5 + 12', '7'),
      ('-8 * -7', '56'),
      ('-24 / 6', '-4'),
      ('3.5 + 2.5', '6'),
      ('7,5 - 2,25', '5.25'),
      ('1.5 * 4', '6'),
      ('9.6 / 3', '3.2'),
      ('0 * 999', '0'),
      ('0 / 7', '0'),
      ('1 + 2 + 3 + 4 + 5 + 6 + 7 + 8 + 9 + 10', '55'),
      ('20 - 4 - 6 - 2', '8'),
      ('120 / 4 / 3', '10'),
      ('3 * 4 * 5', '60'),
      ('10 + 20 * 3 - 40 / 8', '65'),
      ('2 * (3 + 4 * (5 - 2))', '30'),
      ('-(3 + 5) * 2', '-16'),
      ('15 − 8 + 3', '10'),
      ('hisobla: 45 + 55', '100'),
      ('24 * 5 =', '120'),
      ('360 / 15 nechaga teng?', '24'),
      ('99 + 101 - 50', '150'),
      ('8 * (12 - 7) + 60 / 12', '45'),
      ('1000 - 250 * 3', '250'),
    ];

    for (var i = 0; i < cases.length; i++) {
      final (expr, expected) = cases[i];
      test('arith #${i + 1}: "$expr" -> $expected', () {
        final sol = LocalMathSolver.solve(expr);
        expect(sol.solved, isTrue, reason: 'Failed to solve "$expr": ${sol.reply}');
        expect(sol.shortAnswer, expected, reason: 'Input "$expr" reply:\n${sol.reply}');
        expect(sol.reply, contains('Javob:'));
        expect(sol.reply, contains('1-qadam'));
      });
    }
  });

  // ---------------------------------------------------------------------------
  // 2. FRACTIONS (30 cases)
  // ---------------------------------------------------------------------------
  group('2. Fractions (30 cases)', () {
    final cases = <(String, String)>[
      ('1/2 + 1/2', '1'),
      ('1/2 + 1/3', '5/6'),
      ('3/4 + 2/5', '23/20'),
      ('2/3 + 5/6', '3/2'),
      ('5/6 - 1/3', '1/2'),
      ('3/4 - 1/2', '1/4'),
      ('1/4 - 3/4', '-1/2'),
      ('2/3 * 3/4', '1/2'),
      ('5/8 * 4/15', '1/6'),
      ('3/5 * 10/9', '2/3'),
      ('3/4 / 1/2', '3/2'),
      ('2/3 : 4/9', '3/2'),
      ('5/6 ÷ 5/12', '2'),
      ('7/8 - 3/8', '1/2'),
      ('1/6 + 1/3', '1/2'),
      ('2/5 + 3/10', '7/10'),
      ('4/9 + 5/9', '1'),
      ('7/12 - 1/4', '1/3'),
      ('3/7 * 14/9', '2/3'),
      ('9/10 / 3/5', '3/2'),
      ('-1/2 + 3/4', '1/4'),
      ('-2/3 * -3/5', '2/5'),
      ('12/18', '2/3'),
      ('15/25', '3/5'),
      ('8/4', '2'),
      ('0/5 + 2/3', '2/3'),
      ('3/4 + 2/5 hisobla', '23/20'),
      ('1/3 + 1/6', '1/2'),
      ('5/12 + 7/12', '1'),
      ('11/15 - 2/5', '1/3'),
    ];

    for (var i = 0; i < cases.length; i++) {
      final (expr, expected) = cases[i];
      test('fraction #${i + 1}: "$expr" -> $expected', () {
        final sol = LocalMathSolver.solve(expr);
        expect(sol.solved, isTrue, reason: 'Failed "$expr": ${sol.reply}');
        expect(sol.shortAnswer, expected, reason: 'Input "$expr" reply:\n${sol.reply}');
        expect(sol.reply, contains('Javob:'));
      });
    }
  });

  // ---------------------------------------------------------------------------
  // 3. PERCENTAGES (25 cases)
  // ---------------------------------------------------------------------------
  group('3. Percentages (25 cases)', () {
    final cases = <(String, String)>[
      ('250 ning 20% i', '50'),
      ('100 ning 15% i', '15'),
      ('80 ning 25% i', '20'),
      ('500 ning 10% i', '50'),
      ('120 ning 50% i', '60'),
      ('200 ning 75% i', '150'),
      ('60 ning 5% i', '3'),
      ('400 ning 12.5% i', '50'),
      ('1000 ning 1% i', '10'),
      ('300 ning 0% i', '0'),
      ('20% of 250', '50'),
      ('15% of 200', '30'),
      ('25% of 80', '20'),
      ('50% of 90', '45'),
      ('200 ga 15% qo\'sh', '230'),
      ('100 ga 20% qo\'sh', '120'),
      ('500 + 10%', '550'),
      ('200 dan 15% ayir', '170'),
      ('100 dan 25% ayir', '75'),
      ('400 - 20%', '320'),
      ('15 soni 60 ning necha foizi', '25%'),
      ('30 soni 120 ning necha foizi', '25%'),
      ('45 soni 90 ning necha foizi', '50%'),
      ('12 soni 48 ning necha foizi', '25%'),
      ('250 ning 20% i nechaga teng?', '50'),
    ];

    for (var i = 0; i < cases.length; i++) {
      final (expr, expected) = cases[i];
      test('percent #${i + 1}: "$expr" -> $expected', () {
        final sol = LocalMathSolver.solve(expr);
        expect(sol.solved, isTrue, reason: 'Failed "$expr": ${sol.reply}');
        expect(sol.shortAnswer, expected, reason: 'Input "$expr" reply:\n${sol.reply}');
        expect(sol.reply, contains('Javob:'));
      });
    }
  });

  // ---------------------------------------------------------------------------
  // 4. POWERS & SQUARE ROOTS (25 cases)
  // ---------------------------------------------------------------------------
  group('4. Powers & square roots (25 cases)', () {
    final cases = <(String, String)>[
      ('2^3', '8'),
      ('2^8', '256'),
      ('2^10', '1024'),
      ('3^4', '81'),
      ('5^0', '1'),
      ('10^3', '1000'),
      ('5²', '25'),
      ('12²', '144'),
      ('3³', '27'),
      ('4³', '64'),
      ('2^3^2', '512'),
      ('(2^3)^2', '64'),
      ('3^2 + 4^2', '25'),
      ('2^5 - 2^4', '16'),
      ('√9', '3'),
      ('√16', '4'),
      ('√81', '9'),
      ('√144', '12'),
      ('√0', '0'),
      ('sqrt(25)', '5'),
      ('sqrt(169)', '13'),
      ('sqrt(225)', '15'),
      ('ildiz 64', '8'),
      ('ildiz(49)', '7'),
      ('√(3^2 + 4^2)', '5'),
    ];

    for (var i = 0; i < cases.length; i++) {
      final (expr, expected) = cases[i];
      test('power/root #${i + 1}: "$expr" -> $expected', () {
        final sol = LocalMathSolver.solve(expr);
        expect(sol.solved, isTrue, reason: 'Failed "$expr": ${sol.reply}');
        expect(sol.shortAnswer, expected, reason: 'Input "$expr" reply:\n${sol.reply}');
        expect(sol.reply, contains('Javob:'));
      });
    }
  });

  // ---------------------------------------------------------------------------
  // 5. LINEAR EQUATIONS (25 cases)
  // ---------------------------------------------------------------------------
  group('5. Linear equations (25 cases)', () {
    final cases = <(String, String)>[
      ('x + 5 = 12', 'x = 7'),
      ('x - 8 = 15', 'x = 23'),
      ('2x = 18', 'x = 9'),
      ('2x + 6 = 16', 'x = 5'),
      ('3x - 9 = 12', 'x = 7'),
      ('5x - 3 = 2x + 9', 'x = 4'),
      ('7x + 4 = 3x + 20', 'x = 4'),
      ('4x - 10 = 2x + 6', 'x = 8'),
      ('3(x - 2) = 15', 'x = 7'),
      ('2(x + 4) = 18', 'x = 5'),
      ('5(x - 1) = 3(x + 3)', 'x = 7'),
      ('x/4 + 2 = 7', 'x = 20'),
      ('x/3 - 1 = 4', 'x = 15'),
      ('2x + 10 = 0', 'x = -5'),
      ('-3x = 12', 'x = -4'),
      ('10 - 2x = 4', 'x = 3'),
      ('6x + 2 = 6x + 2', 'Cheksiz ko‘p yechim'),
      ('2(x + 3) = 2x + 6', 'Cheksiz ko‘p yechim'),
      ('0x = 5', 'Yechimi yo‘q'),
      ('3x + 1 = 3x + 7', 'Yechimi yo‘q'),
      ('2y + 8 = 20', 'y = 6'),
      ('4a - 12 = 0', 'a = 3'),
      ('tenglama yech: 9x - 18 = 27', 'x = 5'),
      ('0.5x + 1.5 = 4', 'x = 5'),
      ('10x - 5 = 5x + 20', 'x = 5'),
    ];

    for (var i = 0; i < cases.length; i++) {
      final (expr, expected) = cases[i];
      test('linear #${i + 1}: "$expr" -> $expected', () {
        final sol = LocalMathSolver.solve(expr);
        expect(sol.solved, isTrue, reason: 'Failed "$expr": ${sol.reply}');
        expect(sol.shortAnswer, expected, reason: 'Input "$expr" reply:\n${sol.reply}');
        expect(sol.reply, contains('Javob:'));
      });
    }
  });

  // ---------------------------------------------------------------------------
  // 6. QUADRATIC EQUATIONS (20 cases)
  // ---------------------------------------------------------------------------
  group('6. Quadratic equations (20 cases)', () {
    final cases = <(String, String)>[
      ('x^2 - 5x + 6 = 0', 'x1=2, x2=3'),
      ('x² - 5x + 6 = 0', 'x1=2, x2=3'),
      ('x^2 - 9 = 0', 'x1=-3, x2=3'),
      ('x^2 - 16 = 0', 'x1=-4, x2=4'),
      ('x^2 - 4x + 4 = 0', 'x = 2'),
      ('x^2 + 6x + 9 = 0', 'x = -3'),
      ('x^2 - 7x + 12 = 0', 'x1=3, x2=4'),
      ('x^2 + x - 6 = 0', 'x1=-3, x2=2'),
      ('x^2 - 2x - 8 = 0', 'x1=-2, x2=4'),
      ('2x^2 + 3x - 2 = 0', 'x1=-2, x2=0.5'),
      ('2x^2 - 8 = 0', 'x1=-2, x2=2'),
      ('3x^2 - 12x + 12 = 0', 'x = 2'),
      ('(x - 3)(x + 2) = 0', 'x1=-2, x2=3'),
      ('(x - 1)(x - 5) = 0', 'x1=1, x2=5'),
      ('x^2 = 25', 'x1=-5, x2=5'),
      ('x^2 + 4x = 0', 'x1=-4, x2=0'),
      ('x^2 + 1 = 0', 'Haqiqiy ildizi yo‘q'),
      ('x^2 + 2x + 5 = 0', 'Haqiqiy ildizi yo‘q'),
      ('2x^2 + 5 = 0', 'Haqiqiy ildizi yo‘q'),
      ('x^2 - 10x + 21 = 0', 'x1=3, x2=7'),
    ];

    for (var i = 0; i < cases.length; i++) {
      final (expr, expected) = cases[i];
      test('quadratic #${i + 1}: "$expr" -> $expected', () {
        final sol = LocalMathSolver.solve(expr);
        expect(sol.solved, isTrue, reason: 'Failed "$expr": ${sol.reply}');
        expect(sol.shortAnswer, expected, reason: 'Input "$expr" reply:\n${sol.reply}');
        expect(sol.reply, contains('Javob:'));
      });
    }
  });

  // ---------------------------------------------------------------------------
  // 7. PERIMETER & AREA (GEOMETRY) (20 cases)
  // ---------------------------------------------------------------------------
  group('7. Perimeter & area geometry (20 cases)', () {
    final cases = <(String, String)>[
      ('kvadrat tomoni 5 perimetri', '20'),
      ('kvadrat tomoni 6 yuzi', '36'),
      ('kvadrat a = 4', 'P=16, S=16'),
      ('kvadrat 10', 'P=40, S=100'),
      ('to\'rtburchak 6 va 4 perimetri', '20'),
      ('to\'rtburchak 6 va 4 yuzi', '24'),
      ('to\'rtburchak 8 va 5', 'P=26, S=40'),
      ('to‘rtburchak 10 va 3 yuzi', '30'),
      ('uchburchak 3, 4, 5 perimetri', '12'),
      ('uchburchak 3, 4, 5 yuzi', '6'),
      ('uchburchak 6, 8, 10', 'P=24, S=24'),
      ('uchburchak asosi 10 balandligi 6 yuzi', '30'),
      ('uchburchak asosi 8 balandligi 5', '20'),
      ('doira radiusi 5 yuzi', 'L=31.42, S=78.54'),
      ('aylana radiusi 5 uzunligi', 'L=31.42, S=78.54'),
      ('doira r = 10', 'L=62.83, S=314.16'),
      ('doira diametri 10 yuzi', 'L=31.42, S=78.54'),
      ('pifagor katetlari 3 va 4', '5'),
      ('pifagor 5 va 12', '13'),
      ('pifagor 6 va 8', '10'),
    ];

    for (var i = 0; i < cases.length; i++) {
      final (expr, expected) = cases[i];
      test('geometry #${i + 1}: "$expr" -> $expected', () {
        final sol = LocalMathSolver.solve(expr);
        expect(sol.solved, isTrue, reason: 'Failed "$expr": ${sol.reply}');
        expect(sol.shortAnswer, expected, reason: 'Input "$expr" reply:\n${sol.reply}');
        expect(sol.reply, contains('Javob:'));
      });
    }
  });

  // ---------------------------------------------------------------------------
  // 8. 411-LESSON OFFLINE TOPIC LOOKUP (15 cases)
  // ---------------------------------------------------------------------------
  group('8. 411-lesson offline topic lookup (15 cases)', () {
    final topicQueries = <String>[
      'Kasr nima?',
      'Pifagor teoremasi nima?',
      'Kvadrat tenglama haqida tushuntir',
      'Foiz nima?',
      'Perimetr nima?',
      'Yuza nima?',
      'Uchburchak haqida',
      'Tub sonlar nima?',
      'EKUB va EKUK nima?',
      'Proportsiya nima?',
      'Koordinata tekisligi nima?',
      'Daraja nima?',
      'Ildiz nima?',
      'O‘nli kasrlar nima?',
      'Chiziqli tenglama nima?',
    ];

    for (var i = 0; i < topicQueries.length; i++) {
      final query = topicQueries[i];
      test('topic #${i + 1}: "$query" matches 411-lesson catalog', () {
        final sol = LocalMathSolver.solve(query);
        expect(sol.solved, isTrue, reason: 'Topic lookup failed for "$query": ${sol.reply}');
        expect(sol.category, 'topic');
        expect(sol.reply, contains('dars bazasidan'));
        expect(sol.reply, contains('Javob:'));
      });
    }
  });

  // ---------------------------------------------------------------------------
  // 9. DIVISION BY ZERO, MALFORMED SYNTAX & UNKNOWN QUESTIONS (25 cases)
  // ---------------------------------------------------------------------------
  group('9. Division by zero, malformed syntax & unknown refusal (25 cases)', () {
    final divZeroCases = <String>[
      '10 / 0',
      '5 / (3 - 3)',
      '100 ÷ 0',
      '3/0 + 1/2',
      '1/2 / 0/3',
      '5/0',
      '10 soni 0 ning necha foizi',
      '2 / (4 - 2 * 2)',
    ];

    for (var i = 0; i < divZeroCases.length; i++) {
      final q = divZeroCases[i];
      test('div_zero #${i + 1}: "$q" safely reports zero division', () {
        final sol = LocalMathSolver.solve(q);
        expect(sol.solved, isFalse);
        expect(sol.category, 'error');
        expect(sol.reply.toLowerCase(), contains('nolga'));
      });
    }

    final domainErrorCases = <String>[
      'sqrt(-9)',
      '√(-16)',
      'ildiz -25',
      'kvadrat -5',
      'uchburchak 1, 2, 10',
      'doira r = -4',
      'x^3 - 1 = 0',
    ];

    for (var i = 0; i < domainErrorCases.length; i++) {
      final q = domainErrorCases[i];
      test('domain_err #${i + 1}: "$q" safely rejects invalid domain', () {
        final sol = LocalMathSolver.solve(q);
        expect(sol.solved, isFalse, reason: 'Should reject "$q", got: ${sol.reply}');
        expect(sol.category, anyOf('error', 'unknown'));
      });
    }

    final malformedCases = <String>[
      '2 + * 3',
      '(2 + 3',
      '2 + 3)',
      '()',
      '2..3 + 1',
      '2x + = 5',
    ];

    for (var i = 0; i < malformedCases.length; i++) {
      final q = malformedCases[i];
      test('malformed #${i + 1}: "$q" never crashes or fabricates', () {
        final sol = LocalMathSolver.solve(q);
        expect(sol.solved, isFalse, reason: 'Should reject malformed "$q"');
        expect(sol.category, anyOf('error', 'unknown'));
      });
    }

    final unknownCases = <String>[
      'Bugun ob-havo qanday?',
      'Menga she\'r yozib ber',
      'Toshkent tarixi haqida gapirib ber',
      'Futbol natijalari qanday?',
    ];

    for (var i = 0; i < unknownCases.length; i++) {
      final q = unknownCases[i];
      test('unknown #${i + 1}: "$q" replies honest refusal + examples', () {
        final sol = LocalMathSolver.solve(q);
        expect(sol.solved, isFalse);
        expect(sol.category, 'unknown');
        expect(sol.reply, contains('Bu savolni hali yecha olmayman'));
        expect(sol.reply.toLowerCase(), contains('namuna savol'));
      });
    }
  });
}

import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../../core/session/guest_session_manager.dart';
import '../../shared/models/lesson_model.dart';
import '../../shared/models/module_model.dart';
import 'course_lesson_sequence.dart';

/// Offline-first curriculum catalog for Guest Mode and offline fallback.
///
/// Loads ALL 26 modules, 411 lessons, and 6,299 verified questions + answer keys
/// from `assets/data/guest_curriculum_v1.json` (pure curriculum only — zero user data).
/// Falls back synchronously to core bundled lessons before asset preload completes.
class GuestLocalLessons {
  GuestLocalLessons._();

  static const String assetPath = 'assets/data/guest_curriculum_v1.json';

  static bool _loaded = false;
  static Future<void>? _loadFuture;
  static final Map<String, Map<String, dynamic>> _lessonsById = {};
  static final Map<String, List<Map<String, dynamic>>> _questionsByLesson = {};
  static final Map<String, Map<String, String>> _bundleAnswerKeys = {};
  static List<Map<String, dynamic>> _modules = const [];

  static bool get isFullBundleLoaded => _loaded;
  static int get loadedLessonCount => _lessonsById.length;
  static Iterable<String> get lessonIds => _lessonsById.keys;
  static int get loadedModuleCount => _modules.length;
  static int get loadedQuestionCount => _bundleAnswerKeys.length;
  static List<Map<String, dynamic>> get modules => List.unmodifiable(_modules);

  // Some bundled lessons have only a grade and course, without a module.
  // Make those lessons navigable without guessing a curriculum part.
  static String _catalogId(Map<String, dynamic> lesson) {
    final id = lesson['moduleId']?.toString() ?? '';
    return id.isEmpty ? "offline-grade-${lesson['grade']}" : id;
  }

  static int _modulePercent(List<Map<String, dynamic>> lessons, Map<String, dynamic> scores) {
    final guest = GuestSessionManager.instance;
    if (lessons.isEmpty) return 0;
    final sum = lessons.fold<int>(0, (total, lesson) {
      final result = guest.isActive ? guest.getTestResult(lesson['id'] as String)
          : scores[lesson['id']];
      return total + (result?['bestPercent'] as int? ?? 0);
    });
    return (sum / lessons.length).round();
  }

  static List<ModuleModel> modulesForGrade(int grade, {Map<String, dynamic> scores = const {}}) {
    final byId = <String, List<Map<String, dynamic>>>{};
    for (final lesson in _lessonsById.values) {
      if (lesson['grade'] == grade) {
        byId.putIfAbsent(_catalogId(lesson), () => []).add(lesson);
      }
    }
    return [
      for (final entry in byId.entries)
        ModuleModel.fromJson({
          'id': entry.key,
          'grade': grade,
          'title': '$grade-sinf · Matematika',
          ...?_modules.where((module) => module['id'] == entry.key).firstOrNull,
          'comingSoon': false,
          'lessonCount': entry.value.length,
          'percent': _modulePercent(entry.value, scores),
          'questionCount': entry.value.fold<int>(0, (total, lesson) =>
              total + (_questionsByLesson[lesson['id']]?.length ?? 0)),
          'totalMinutes': entry.value.fold<int>(0, (total, lesson) =>
              total + ((lesson['estMinutes'] as num?)?.toInt() ?? 6)),
        }),
    ];
  }

  static List<LessonModel> lessonsForModule(String id, {Map<String, dynamic> scores = const {}}) => [
        for (final lesson in _lessonsById.values)
          if (_catalogId(lesson) == id) resolve(lesson['id'] as String, scores: scores).lesson,
      ]..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

  static Future<CourseLessonTarget?> nextLesson(LessonModel lesson) async {
    await ensureLoaded();
    return findNextCourseLesson(
      modules: modulesForGrade(lesson.grade),
      currentLesson: lesson,
      loadModuleLessons: (id) async => lessonsForModule(id),
    );
  }

  static List<Map<String, dynamic>> search(int grade, String query) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) return [];
    return _lessonsById.values.where((lesson) {
      if (lesson['grade'] != grade) return false;
      return ['title', 'description', 'chapterTitle'].any(
        (field) => lesson[field]?.toString().toLowerCase().contains(term) ?? false,
      );
    }).map((lesson) => Map<String, dynamic>.from(lesson)).toList();
  }

  /// Searches across all 411 bundled offline lessons (grades 1–11) by keyword overlap.
  static List<Map<String, dynamic>> searchAllGrades(String query) {
    final normalized = query
        .toLowerCase()
        .replaceAll(RegExp(r"[‘’`ʻʼ']"), "'")
        .replaceAll('proportsiy', 'proporsiy')
        .replaceAll('o\'nli', 'onli')
        .replaceAll('o‘nli', 'onli')
        .replaceAll(RegExp(r'[^a-z0-9\s\u0400-\u04ff]'), ' ')
        .trim();
    if (normalized.isEmpty) return const [];
    const stopWords = {
      'nima', 'bu', 'haqida', 'tushuntir', 'tushuntiring', 'qanday', 'yoz',
      'yozib', 'ayt', 'ber', 'menga', 'degani', 'boladi', 'bo', 'va', 'yoki',
      'uchun', 'ning', 'ni', 'da', 'dan', 'ga', 'nimalar', 'misol', 'bilan',
      'qoidasi', 'qoida', 'mavzu', 'mavzusi', 'dars', 'darsi', 'bugun', 'gapirib',
    };
    final tokens = normalized
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 3 && !stopWords.contains(w))
        .toList();
    if (tokens.isEmpty) return const [];

    final scored = <({int score, Map<String, dynamic> lesson})>[];
    for (final lesson in _lessonsById.values) {
      final title = (lesson['title'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r"[‘’`ʻʼ']"), '');
      final chapter = (lesson['chapterTitle'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r"[‘’`ʻʼ']"), '');
      final desc = (lesson['description'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r"[‘’`ʻʼ']"), '');
      final intro = (lesson['intro'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r"[‘’`ʻʼ']"), '');
      int score = 0;
      int titleOrChapterHits = 0;
      for (final tok in tokens) {
        final stem = tok.length >= 5 && tok.endsWith('lar')
            ? tok.substring(0, tok.length - 3)
            : tok;
        if (title.contains(tok) || title.contains(stem)) {
          score += 6;
          titleOrChapterHits++;
        }
        if (chapter.contains(tok) || chapter.contains(stem)) {
          score += 4;
          titleOrChapterHits++;
        }
        if (desc.contains(tok)) score += 2;
        if (intro.contains(tok)) score += 1;
      }
      // Require at least one match in title or chapterTitle so non-math queries
      // ("Bugun ob-havo qanday?", "She'r yozib ber") never falsely match an intro word.
      if (titleOrChapterHits > 0) {
        scored.add((score: score, lesson: Map<String, dynamic>.from(lesson)));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(5).map((e) => e.lesson).toList();
  }

  static Map<String, Map<String, String>> get answerKeysByQuestionId => {
        ..._seedAnswerKeys,
        ..._bundleAnswerKeys,
      };

  static Map<String, String>? answerKeyFor(String id) =>
      _bundleAnswerKeys[id] ?? _seedAnswerKeys[id];

  static final Map<String, Map<String, String>> _seedAnswerKeys = {
    for (final q in _allRawSeedQuestions)
      (q['id'] as String): {
        'correctAnswer': q['correctAnswer'] as String,
        'explanation': q['explanation'] as String,
      },
  };

  /// Lazily loads the full 411-lesson / 6,299-question offline bundle once.
  static Future<void> ensureLoaded() {
    if (_loaded) return Future.value();
    return _loadFuture ??= _loadFromAsset();
  }

  static Future<void> _loadFromAsset() async {
    try {
      final raw = await rootBundle.loadString(assetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final mods = (decoded['modules'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final lessons = (decoded['lessons'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final rawQuestions =
          decoded['questions'] as Map<String, dynamic>? ?? const {};

      _modules = mods;
      _lessonsById.clear();
      _questionsByLesson.clear();
      _bundleAnswerKeys.clear();

      for (final lesson in lessons) {
        final id = lesson['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          // Early imports defaulted 15 unassigned lessons to grade one.
          // Reconcile locally only if course and lesson independently agree.
          if (lesson['moduleId'] == null && lesson['grade'] == 1) {
            final course = RegExp(r'^course-g(\d+)-').firstMatch(
              lesson['courseId']?.toString() ?? '',
            );
            final topic = RegExp(r'^lesson-[gkt](\d+)-').firstMatch(id);
            final grade = int.tryParse(course?.group(1) ?? '');
            if (grade != null && grade >= 2 && grade <= 11 &&
                course?.group(1) == topic?.group(1)) {
              lesson['grade'] = grade;
            }
          }
          _lessonsById[id] = lesson;
        }
      }

      rawQuestions.forEach((lessonId, listObj) {
        if (listObj is! List) return;
        final mapped = <Map<String, dynamic>>[];
        for (final entry in listObj) {
          if (entry is! Map) continue;
          final id = (entry['id'] ?? '').toString();
          final prompt = (entry['p'] ?? '').toString();
          final opts = (entry['o'] as List<dynamic>? ?? [])
              .map((e) => e.toString())
              .toList();
          final correct = (entry['a'] ?? '').toString();
          final explanation = (entry['e'] ?? '').toString();
          final kind = (entry['k'] ?? 'TEST').toString();
          mapped.add({
            'id': id,
            'prompt': prompt,
            'options': opts,
            'correctAnswer': correct,
            'explanation': explanation,
            'formulaLatex': entry['f'],
            'kind': kind,
          });
          if (id.isNotEmpty && correct.isNotEmpty) {
            _bundleAnswerKeys[id] = {
              'correctAnswer': correct,
              'explanation': explanation,
            };
          }
        }
        _questionsByLesson[lessonId] = mapped;
      });

      _loaded = _lessonsById.isNotEmpty;
    } catch (_) {
      _loadFuture = null;
    }
  }

  /// Resolves ANY of the 411 curriculum lessons + its verified questions/answer keys.
  static ({LessonModel lesson, List<Map<String, dynamic>> questions}) resolve(
    String lessonId, {Map<String, dynamic> scores = const {}}
  ) {
    final fullLesson = _lessonsById[lessonId];
    if (fullLesson != null) {
      final grade = (fullLesson['grade'] as num?)?.toInt() ?? 1;
      final keyPoints = LessonModel.parseStringList(fullLesson['keyPoints']);
      final qs = (_questionsByLesson[lessonId] ?? const [])
          .map((q) => Map<String, dynamic>.from(q))
          .where((q) {
            final opts = q['options'];
            return opts is List && opts.length >= 2;
          })
          .toList();
      final testOnly = qs
          .where((q) => (q['kind'] ?? 'test').toString().toLowerCase() == 'test')
          .toList();
      final practice = qs
          .where((q) => q['kind'].toString().toLowerCase() == 'practice')
          .map(QuestionModel.fromJson)
          .toList();
      final guest = GuestSessionManager.instance;
      final result = guest.isActive ? guest.getTestResult(lessonId) : scores[lessonId];
      final best = result?['bestPercent'] as int? ?? 0;

      return (
        lesson: LessonModel(
          id: lessonId,
          courseId: (fullLesson['courseId'] ?? 'course-g$grade').toString(),
          moduleId: fullLesson['moduleId']?.toString(),
          grade: grade,
          mode: grade <= 6 ? 'KIDS' : 'TEENS',
          chapterTitle: fullLesson['chapterTitle']?.toString(),
          title: (fullLesson['title'] ?? 'Matematika darsi').toString(),
          topicKey: (fullLesson['topicKey'] ?? lessonId).toString(),
          description: (fullLesson['description'] ?? '').toString(),
          formulaLatex: fullLesson['formulaLatex']?.toString(),
          contentMd: fullLesson['contentMd']?.toString(),
          emoji: fullLesson['emoji']?.toString() ?? '📘',
          intro: fullLesson['intro']?.toString(),
          keyPoints: keyPoints,
          miniExample: (fullLesson['miniExample'] ??
                  fullLesson['formulaLatex'] ??
                  qs.firstOrNull?['prompt'] ??
                  fullLesson['description'])
              ?.toString(),
          rewardCoins: 0,
          rewardXP: 0,
          orderIndex: (fullLesson['orderIndex'] as num?)?.toInt() ?? 1,
          sectionCount: 1,
          practice: practice,
          isCompleted: best >= 60,
          percent: best,
          lastPercent: result?['percent'] as int? ?? 0,
          attempts: result?['attempts'] as int? ?? 0,
          isReview: fullLesson['isReview'] == true,
          estMinutes: (fullLesson['estMinutes'] as num?)?.toInt() ?? 6,
        ),
        questions: testOnly,
      );
    }

    return _resolveSeedFallback(lessonId);
  }

  static final List<Map<String, dynamic>> _allRawSeedQuestions = [
    ..._propertiesQuestions,
    ..._additionQuestions,
    ..._fractionsQuestions,
    ..._equationsQuestions,
  ];

  static const List<Map<String, dynamic>> _propertiesQuestions = [
    {
      'id': 'q-lesson-g1-01-t1',
      'prompt': 'Quyidagilardan qaysi biri rang xossasini bildiradi?',
      'options': ['Sariq', 'Katta', 'Dumaloq', 'Og‘ir'],
      'correctAnswer': 'Sariq',
      'explanation': 'Sariq — bu narsaning rangini bildiruvchi xossa.',
    },
    {
      'id': 'q-lesson-g1-01-t2',
      'prompt': 'Quyidagilardan qaysi biri yashil rangda?',
      'options': ['Banan 🍌', 'Apelsin 🍊', 'Bodring 🥒', 'Qulupnay 🍓'],
      'correctAnswer': 'Bodring 🥒',
      'explanation': 'Bodring yashil rangda bo‘ladi.',
    },
    {
      'id': 'q-lesson-g1-01-t3',
      'prompt': 'Shakli kvadratga o‘xshash buyumni toping.',
      'options': [
        'Tuxum 🥚',
        'Shaxmat taxtasi ♟️',
        'Koptok ⚽',
        'Tarvuz 🍉'
      ],
      'correctAnswer': 'Shaxmat taxtasi ♟️',
      'explanation':
          'Shaxmat taxtasining barcha tomonlari teng — u kvadrat shaklida.',
    },
    {
      'id': 'q-lesson-g1-01-t4',
      'prompt': 'Olma 🍎 va pomidor 🍅 qaysi xossasi bo‘yicha bir xil?',
      'options': [
        'Ta’mi bo‘yicha',
        'Daraxtda o‘sishi bo‘yicha',
        'Bargi bo‘yicha',
        'Rangi bo‘yicha (ikkalasi ham qizil)'
      ],
      'correctAnswer': 'Rangi bo‘yicha (ikkalasi ham qizil)',
      'explanation': 'Olma ham, pomidor ham qizil rangda bo‘ladi.',
    },
    {
      'id': 'q-lesson-g1-01-t5',
      'prompt': 'Qaysi narsa shakli jihatidan uchburchakka o‘xshaydi?',
      'options': ['Tanga 🪙', 'Pitsa bo‘lagi 🍕', 'Daftar 📓', 'G‘ildirak 🛞'],
      'correctAnswer': 'Pitsa bo‘lagi 🍕',
      'explanation': 'Pitsa bo‘lagi uchta burchakka ega — uchburchakka o‘xshaydi.',
    },
  ];

  static const List<Map<String, dynamic>> _additionQuestions = [
    {
      'id': 'q-local-add-1',
      'prompt': '6 + 7 nechiga teng?',
      'options': ['12', '13', '14', '11'],
      'correctAnswer': '13',
      'explanation': '6 + 4 = 10, yana 3 qo‘shsak: 10 + 3 = 13.',
    },
    {
      'id': 'q-local-add-2',
      'prompt': '15 − 8 nechiga teng?',
      'options': ['6', '7', '8', '9'],
      'correctAnswer': '7',
      'explanation': '7 + 8 = 15 bo‘lgani uchun 15 − 8 = 7.',
    },
    {
      'id': 'q-local-add-3',
      'prompt': '9 + 8 yig‘indisini toping.',
      'options': ['16', '17', '18', '15'],
      'correctAnswer': '17',
      'explanation': '9 + 1 = 10, yana 7 qo‘shsak: 10 + 7 = 17.',
    },
    {
      'id': 'q-local-add-4',
      'prompt': '20 − 6 ayirmani hisoblang.',
      'options': ['12', '13', '14', '15'],
      'correctAnswer': '14',
      'explanation': '20 dan 6 ni ayirsak 14 qoladi.',
    },
  ];

  static const List<Map<String, dynamic>> _fractionsQuestions = [
    {
      'id': 'q-local-frac-1',
      'prompt': 'Kasrning chiziq ustidagi soni nima deb ataladi?',
      'options': ['Surat', 'Maxraj', 'Bo‘linuvchi', 'Ko‘paytuvchi'],
      'correctAnswer': 'Surat',
      'explanation':
          'Kasr chizig‘i ustidagi son surat bo‘lib, olingan teng bo‘laklar sonini bildiradi.',
    },
    {
      'id': 'q-local-frac-2',
      'prompt': 'Kasrning maxraji nimani bildiradi?',
      'options': [
        'Butun nechta teng bo‘lakka bo‘linganini',
        'Nechta qism olinganini',
        'Yig‘indini',
        'Ko‘paytmani'
      ],
      'correctAnswer': 'Butun nechta teng bo‘lakka bo‘linganini',
      'explanation':
          'Maxraj butun jami nechta teng qismga bo‘linganini ko‘rsatadi.',
    },
    {
      'id': 'q-local-frac-3',
      'prompt':
          'Pitsaning 4 ta teng bo‘lagidan 1 tasini yesak, qancha qismi qoladi?',
      'options': ['3/4', '1/4', '2/4', '4/4'],
      'correctAnswer': '3/4',
      'explanation':
          '4 ta bo‘lakdan 1 tasi yeyilsa, 3 ta bo‘lak qoladi, ya’ni 3/4 qismi.',
    },
  ];

  static const List<Map<String, dynamic>> _equationsQuestions = [
    {
      'id': 'q-local-eq-1',
      'prompt': 'x + 5 = 12 tenglamaning yechimi qaysi?',
      'options': ['x = 5', 'x = 6', 'x = 7', 'x = 8'],
      'correctAnswer': 'x = 7',
      'explanation': 'x = 12 − 5 = 7.',
    },
    {
      'id': 'q-local-eq-2',
      'prompt': '2x = 18 tenglamada x nechiga teng?',
      'options': ['7', '8', '9', '10'],
      'correctAnswer': '9',
      'explanation': 'x = 18 ÷ 2 = 9.',
    },
    {
      'id': 'q-local-eq-3',
      'prompt': 'x − 4 = 9 tenglamani yeching.',
      'options': ['x = 11', 'x = 12', 'x = 13', 'x = 14'],
      'correctAnswer': 'x = 13',
      'explanation': 'x = 9 + 4 = 13.',
    },
  ];

  static ({LessonModel lesson, List<Map<String, dynamic>> questions})
      _resolveSeedFallback(String lessonId) {
    final lower = lessonId.toLowerCase();
    if (lower.contains('g1-01') || lower.contains('k1')) {
      return (
        lesson: LessonModel(
          id: lessonId,
          courseId: 'course-g1-p1',
          grade: 1,
          mode: 'KIDS',
          chapterTitle: 'I bob. Narsalar va ularning xossalari',
          title: 'Narsalarning xossalari',
          topicKey: 'objects_properties',
          description:
              'Shakl, rang va o‘lcham bo‘yicha taqqoslash va katak daftarga chizish.',
          contentMd:
              'Narsalar o‘z shakli, rangi va o‘lchami bilan bir-biridan farq qiladi.',
          emoji: '🔷',
          intro:
              'Narsalar o‘z shakli, rangi va o‘lchami bilan bir-biridan farq qiladi.',
          keyPoints: const [
            'Narsalarni shakli, rangi va o‘lchamiga qarab guruhlaymiz.',
            'Shakllarni taqqoslab, o‘xshash va farqli tomonlarini topamiz.',
            'Katak daftarda shakllarni chizish qo‘lni mashq qildiradi.',
          ],
          miniExample:
              '🔴 🟦 Qizil doira va ko‘k kvadrat — shakli va rangi har xil!',
          rewardCoins: 0,
          rewardXP: 0,
          orderIndex: 1,
          sectionCount: 1,
          isCompleted: false,
        ),
        questions: _propertiesQuestions
            .map((q) => Map<String, dynamic>.from(q))
            .toList(),
      );
    }

    if (lower.contains('g1') || lower.contains('add') || lower.contains('qosh')) {
      return (
        lesson: LessonModel(
          id: lessonId,
          courseId: 'course-g1-p1',
          grade: 1,
          mode: 'KIDS',
          chapterTitle: 'Qo‘shish va ayirish',
          title: '20 ichida qo‘shish va ayirish',
          topicKey: 'addition_20',
          description: 'Sonlarni oson qo‘shish va ayirish usullari.',
          formulaLatex: 'a + b = c',
          contentMd:
              'O‘nlikka to‘ldirib qo‘shish va teskari amal orqali tekshirish juda qulay.',
          emoji: '➕',
          intro: 'Keling, 20 ichidagi misollarni tez va to‘g‘ri yechamiz.',
          keyPoints: const [
            'Qo‘shishda o‘nlikka to‘ldirish usulidan foydalaning.',
            'Ayirishni qo‘shish orqali tekshiring.',
          ],
          miniExample: '6 + 7 = (6 + 4) + 3 = 13',
          rewardCoins: 0,
          rewardXP: 0,
          orderIndex: 2,
          sectionCount: 1,
          isCompleted: false,
        ),
        questions: _additionQuestions
            .map((q) => Map<String, dynamic>.from(q))
            .toList(),
      );
    }

    if (lower.contains('teng') ||
        lower.contains('eq') ||
        lower.contains('g7') ||
        lower.contains('g8') ||
        lower.contains('g9')) {
      return (
        lesson: LessonModel(
          id: lessonId,
          courseId: 'course-g7-math',
          grade: 7,
          mode: 'TEENS',
          chapterTitle: 'Chiziqli tenglamalar',
          title: 'Noma’lum x ni topish',
          topicKey: 'linear_equations',
          description: 'Tenglamalarni bosqichma-bosqich yechish.',
          formulaLatex: 'x + a = b \\Rightarrow x = b - a',
          contentMd:
              'Hadni tenglikning boshqa tomoniga o‘tkazganda ishorasi qarama-qarshisiga o‘zgaradi.',
          emoji: '⚖️',
          intro: 'Tenglama taroziga o‘xshaydi: ikki tomon doim teng bo‘ladi.',
          keyPoints: const [
            'Hadni o‘tkazganda + ishora − ga aylanadi.',
            'Ko‘paytuvchini o‘tkazganda bo‘lish amaliga aylanadi.',
          ],
          miniExample: 'x + 5 = 12 → x = 12 − 5 = 7',
          rewardCoins: 0,
          rewardXP: 0,
          orderIndex: 1,
          sectionCount: 1,
          isCompleted: false,
        ),
        questions: _equationsQuestions
            .map((q) => Map<String, dynamic>.from(q))
            .toList(),
      );
    }

    return (
      lesson: LessonModel(
        id: lessonId,
        courseId: 'course-g4-math',
        grade: 4,
        mode: 'KIDS',
        chapterTitle: 'Kasrlar va Bo‘laklar',
        title: 'Oddiy kasrlar: Butunning bo‘laklari',
        topicKey: 'fractions_intro',
        description:
            'Kasr nima? Surat va maxraj ma’nosi hamda qismlarga ajratish.',
        formulaLatex: r'\frac{1}{4} = \text{to‘rtdan bir}',
        contentMd:
            'Kasr butunning bir yoki bir nechta teng bo‘laklarini ifodalaydi. Yuqoridagi son surat, pastdagi son esa maxraj deb ataladi.',
        emoji: '½',
        intro: 'Kasr butunning bir yoki bir nechta teng bo‘laklarini ifodalaydi.',
        keyPoints: const [
          'Kasr butunning teng bo‘laklarini ifodalaydi.',
          'Surat tepada, maxraj pastda bo‘ladi.',
        ],
        miniExample: '1/4 — to‘rtdan bir qism',
        rewardCoins: 0,
        rewardXP: 0,
        orderIndex: 1,
        sectionCount: 1,
        isCompleted: false,
      ),
      questions: _fractionsQuestions
          .map((q) => Map<String, dynamic>.from(q))
          .toList(),
    );
  }
}

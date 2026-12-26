import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../lessons/guest_local_lessons.dart';

/// A single unified offline knowledge search result from:
/// - `admin_ai_knowledge` (`assets/data/ai_knowledge_offline.json` / synced admin `rag_knowledge_docs`)
/// - `legacy_ustoz_rules` (extracted formulas & rules from previous Ustoz AI code)
/// - `lesson_411` (`assets/data/guest_curriculum_v1.json` — 411 lessons)
/// - `math_knowledge_2000` (`assets/data/math_knowledge.json` — 2,000 Q&A pairs)
class OfflineKnowledgeHit {
  final String id;
  final String source;
  final String title;
  final String reply;
  final String shortAnswer;
  final int score;

  const OfflineKnowledgeHit({
    required this.id,
    required this.source,
    required this.title,
    required this.reply,
    required this.shortAnswer,
    required this.score,
  });
}

/// 100% offline unified knowledge engine for Ustoz AI.
/// Zero external AI APIs (no Gemini, no OpenAI, no network calls).
/// Never fabricates answers: returns `null` when no high-confidence match exists.
class OfflineKnowledgeBase {
  OfflineKnowledgeBase._();

  static bool _loaded = false;
  static List<Map<String, dynamic>> _adminAndRules = const [];
  static List<Map<String, dynamic>> _mathQa2000 = const [];

  static bool get isLoaded => _loaded;
  static int get adminKnowledgeCount => _adminAndRules.length;
  static int get mathQaCount => _mathQa2000.length;

  static const Set<String> _stopWords = {
    'va',
    'yoki',
    'bu',
    'nima',
    'degani',
    'haqida',
    'qanday',
    'qilib',
    'uchun',
    'bilan',
    'ning',
    'dan',
    'ga',
    'ni',
    'da',
    'tushuntir',
    'tushuntiring',
    'ber',
    'bering',
    'ayt',
    'ayting',
    'formula',
    'formulani',
    'formulasi',
    'qoida',
    'qoidasi',
    'misol',
    'misollar',
    'yech',
    'yeching',
    'hisobla',
    'hisoblang',
    'top',
    'toping',
    'soni',
    'uning',
    'necha',
    'nechaga',
    'teng',
    'men',
    'menga',
    'siz',
    'iltimos',
  };

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    await Future.wait([
      GuestLocalLessons.ensureLoaded(),
      _loadCuratedAdminKnowledge(),
      _loadMathQa2000(),
    ]);
    _loaded = true;
  }

  static Future<void> _loadCuratedAdminKnowledge() async {
    try {
      final raw =
          await rootBundle.loadString('assets/data/ai_knowledge_offline.json');
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _adminAndRules = decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: true);
      }
    } catch (_) {
      _adminAndRules = [];
    }
  }

  static Future<void> _loadMathQa2000() async {
    try {
      final raw = await rootBundle.loadString('assets/data/math_knowledge.json');
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _mathQa2000 = decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: false);
      }
    } catch (_) {
      _mathQa2000 = [];
    }
  }

  /// Merges additional sanitized admin `ai_knowledge` entries into memory
  /// without touching disk or requiring any external AI provider.
  static void mergeAdminEntries(List<Map<String, dynamic>> entries) {
    final byId = <String, Map<String, dynamic>>{
      for (final item in _adminAndRules) (item['id'] ?? '').toString(): item,
    };
    for (final raw in entries) {
      if (raw['is_active'] == false) continue;
      final title = (raw['title'] ?? '').toString().trim();
      final content = (raw['content'] ?? '').toString().trim();
      if (title.length < 3 || content.length < 15) continue;
      final id = (raw['id'] ?? 'admin-${title.hashCode}').toString();
      byId[id] = {
        ...raw,
        'id': id,
        'source': 'admin_ai_knowledge',
      };
    }
    _adminAndRules = byId.values.toList(growable: true);
  }

  @visibleForTesting
  static void resetForTest() {
    _loaded = false;
    _adminAndRules = const [];
    _mathQa2000 = const [];
  }

  @visibleForTesting
  static void seedForTest({
    List<Map<String, dynamic>>? adminAndRules,
    List<Map<String, dynamic>>? mathQa,
  }) {
    _adminAndRules = adminAndRules != null
        ? List<Map<String, dynamic>>.from(adminAndRules)
        : _adminAndRules;
    _mathQa2000 = mathQa != null
        ? List<Map<String, dynamic>>.from(mathQa)
        : _mathQa2000;
    _loaded = true;
  }

  /// Unified offline search across:
  /// 1. Admin `ai_knowledge` + Legacy Ustoz rules
  /// 2. 411 bundled curriculum lessons
  /// 3. 2,000 bundled `math_knowledge.json` step-by-step items (strict number guard)
  ///
  /// Returns `null` when no confident match exists (zero fabrication).
  static OfflineKnowledgeHit? search(String original, String normalizedLower) {
    final queryTokens = _tokenize(normalizedLower);
    final queryNumbers = _extractNumbers(normalizedLower);
    if (queryTokens.isEmpty && queryNumbers.isEmpty) return null;

    OfflineKnowledgeHit? best;

    // 1. Admin ai_knowledge & curated legacy rules
    for (final doc in _adminAndRules) {
      final hit = _scoreAdminDoc(doc, normalizedLower, queryTokens);
      if (hit != null && (best == null || hit.score > best.score)) {
        best = hit;
      }
    }

    // 2. 2,000 bundled math_knowledge.json items (ONLY when numbers match strictly)
    if (_mathQa2000.isNotEmpty) {
      final qaHit = _searchMathQa(normalizedLower, queryTokens, queryNumbers);
      if (qaHit != null && (best == null || qaHit.score > best.score)) {
        best = qaHit;
      }
    }

    // 3. 411 bundled curriculum lessons
    final lessonHit = _searchLessons411(normalizedLower, queryTokens);
    if (lessonHit != null && (best == null || lessonHit.score > best.score)) {
      best = lessonHit;
    }

    // Strict honesty threshold: avoid returning irrelevant random lessons
    if (best == null || best.score < 6) return null;
    return best;
  }

  static OfflineKnowledgeHit? _scoreAdminDoc(
    Map<String, dynamic> doc,
    String qLower,
    List<String> qTokens,
  ) {
    final title = (doc['title'] ?? '').toString().trim();
    final topic = (doc['topic'] ?? '').toString().trim();
    final content = (doc['content'] ?? '').toString().trim();
    final formula = (doc['formulaLatex'] ?? '').toString().trim();
    final tags = (doc['tags'] is List)
        ? (doc['tags'] as List).map((e) => _normalize(e.toString())).toList()
        : const <String>[];
    if (title.isEmpty || content.isEmpty) return null;

    final nTitle = _normalize(title);
    final nTopic = _normalize(topic);
    final nContent = _normalize(content);
    final nQuery = _normalize(qLower);

    int score = 0;

    // Strong boost for exact tag match (e.g. "viyet", "diskriminant", "ekuk", "hosila")
    for (final tag in tags) {
      if (tag.isEmpty) continue;
      if (nQuery == tag || nQuery.contains(tag)) {
        score += tag.length >= 5 ? 16 : 12;
      }
    }

    if (nTitle.contains(nQuery) && nQuery.length >= 4) {
      score += 18;
    }
    for (final token in qTokens) {
      if (nTitle.contains(token)) score += 7;
      if (nTopic.contains(token)) score += 5;
      if (tags.any((t) => t.contains(token))) score += 6;
      if (nContent.contains(token)) score += 2;
    }

    if (score < 10) return null;

    final grade = doc['grade'];
    final source = (doc['source'] ?? 'admin_ai_knowledge').toString();
    final sourceLabel = source == 'admin_ai_knowledge'
        ? 'Bilim bazasi'
        : 'Matematika qoidalari';
    final gradePrefix = grade != null ? '$grade-sinf · ' : '';

    final buf = StringBuffer()
      ..writeln('$gradePrefix$sourceLabel: $title')
      ..writeln('1-qadam Qoida: $content');
    if (formula.isNotEmpty) {
      buf.writeln('Formula: \$$formula\$');
    }
    buf.write('Javob: $title');

    return OfflineKnowledgeHit(
      id: (doc['id'] ?? title).toString(),
      source: source,
      title: title,
      reply: buf.toString(),
      shortAnswer: title,
      score: score,
    );
  }

  static OfflineKnowledgeHit? _searchMathQa(
    String qLower,
    List<String> qTokens,
    List<String> qNumbers,
  ) {
    final nQuery = _normalize(qLower);
    Map<String, dynamic>? bestItem;
    int bestScore = 0;

    for (final item in _mathQa2000) {
      final question = (item['question'] ?? '').toString().trim();
      if (question.isEmpty) continue;
      final nQ = _normalize(question);

      // Exact question match (highest priority: concrete exercise solution)
      if (nQ == nQuery) {
        bestItem = item;
        bestScore = 100;
        break;
      }

      // If user query has numbers, NEVER match an item with different numbers!
      final itemNums = _extractNumbers(nQ);
      if (qNumbers.isNotEmpty) {
        if (qNumbers.length != itemNums.length) continue;
        var allMatch = true;
        for (int i = 0; i < qNumbers.length; i++) {
          if (qNumbers[i] != itemNums[i]) {
            allMatch = false;
            break;
          }
        }
        if (!allMatch) continue;
      } else {
        // Pure concept queries should prefer admin rules / 411 lessons rather than a random numeric exercise
        continue;
      }

      int score = 30; // exact numeric signature match
      for (final token in qTokens) {
        if (nQ.contains(token)) score += 6;
      }
      if (score > bestScore) {
        bestScore = score;
        bestItem = item;
      }
    }

    if (bestItem == null || bestScore < 36) return null;

    final question = (bestItem['question'] ?? '').toString().trim();
    final answer = (bestItem['answer'] ?? '').toString().trim();
    final grade = bestItem['grade'];
    final rawSteps = bestItem['steps'];
    final steps = rawSteps is List
        ? rawSteps
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    final buf = StringBuffer()
      ..writeln('${grade != null ? '$grade-sinf · ' : ''}Oflayn bilim bazasi yechimi: $question');
    for (int i = 0; i < steps.length; i++) {
      buf.writeln('${i + 1}-qadam ${steps[i]}');
    }
    buf.write('Javob: $answer');

    return OfflineKnowledgeHit(
      id: 'qa-${bestItem['id']}',
      source: 'math_knowledge_2000',
      title: question,
      reply: buf.toString(),
      shortAnswer: answer,
      score: bestScore,
    );
  }

  static OfflineKnowledgeHit? _searchLessons411(
    String qLower,
    List<String> qTokens,
  ) {
    final matches = GuestLocalLessons.searchAllGrades(qLower);
    if (matches.isEmpty) return null;

    Map<String, dynamic>? bestLesson;
    int bestScore = 0;
    final nQuery = _normalize(qLower);

    for (final lesson in matches.take(15)) {
      final title = _normalize((lesson['title'] ?? '').toString());
      final intro =
          _normalize((lesson['intro'] ?? lesson['description'] ?? '').toString());
      // GuestLocalLessons.searchAllGrades already filtered by fuzzy Uzbek match.
      int score = 6;
      if (title.contains(nQuery) && nQuery.length >= 4) score += 14;
      for (final token in qTokens) {
        if (title.contains(token)) score += 8;
        if (intro.contains(token)) score += 3;
      }
      if (score > bestScore) {
        bestScore = score;
        bestLesson = lesson;
      }
    }

    if (bestLesson == null || bestScore < 6) return null;

    final title = (bestLesson['title'] ?? 'Matematika mavzusi').toString();
    final grade = bestLesson['grade'] ?? 1;
    final intro =
        (bestLesson['intro'] ?? bestLesson['description'] ?? '').toString().trim();
    final miniExample = (bestLesson['miniExample'] ?? '').toString().trim();
    final formula = (bestLesson['formulaLatex'] ?? '').toString().trim();
    final rawKp = bestLesson['keyPoints'];
    final keyPoints = <String>[];
    if (rawKp is List) {
      for (final item in rawKp.take(2)) {
        final t = item.toString().trim();
        if (t.isNotEmpty) keyPoints.add(t);
      }
    }

    final buf = StringBuffer()
      ..writeln('$grade-sinf dars bazasidan mos mavzu topildi: $title')
      ..writeln('1-qadam Tushuntirish: ${intro.isNotEmpty ? intro : title}');
    if (keyPoints.isNotEmpty) {
      buf.writeln('2-qadam Asosiy qoida: ${keyPoints.join(' · ')}');
    }
    if (formula.isNotEmpty) {
      buf.writeln('Formula: \$$formula\$');
    }
    if (miniExample.isNotEmpty) {
      buf.writeln('Misol: $miniExample');
    }
    buf.write('Javob: $title ($grade-sinf darsi)');

    return OfflineKnowledgeHit(
      id: (bestLesson['id'] ?? title).toString(),
      source: 'lesson_411',
      title: title,
      reply: buf.toString(),
      shortAnswer: title,
      score: bestScore,
    );
  }

  static String _normalize(String s) {
    return s
        .toLowerCase()
        .replaceAll('²', '^2')
        .replaceAll('³', '^3')
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll('–', '-')
        .replaceAll(RegExp(r"[‘’`ʻʼ']"), "'")
        .replaceAll("o'", 'o')
        .replaceAll("g'", 'g')
        .replaceAll(RegExp(r'[^a-z0-9+\-*/=^%.\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> _tokenize(String s) {
    final norm = _normalize(s);
    return norm
        .split(' ')
        .where((w) => w.length >= 3 && !_stopWords.contains(w))
        .toList();
  }

  static List<String> _extractNumbers(String s) {
    return RegExp(r'-?\d+(?:\.\d+)?')
        .allMatches(s)
        .map((m) => m.group(0)!)
        .toList();
  }
}

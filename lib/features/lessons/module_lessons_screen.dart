import 'package:dio/dio.dart' show Options;
import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/families_policy.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/offline_lessons.dart';
import '../../core/responsive/app_responsive_scaffold.dart';
import '../../core/responsive/screen_size.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/coin_badge.dart';
import '../../shared/models/lesson_model.dart';
import '../../shared/models/module_model.dart';
import 'guest_local_lessons.dart';
import '../../shared/providers/student_provider.dart';

class ModuleLessonsScreen extends ConsumerStatefulWidget {
  final String moduleId;

  const ModuleLessonsScreen({super.key, required this.moduleId});

  @override
  ConsumerState<ModuleLessonsScreen> createState() => _ModuleLessonsScreenState();
}

class _ModuleLessonsScreenState extends ConsumerState<ModuleLessonsScreen> {
  
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  ModuleModel? _module;
  List<LessonModel> _lessons = [];
  bool _wasCurrent = false;

  @override
  void initState() {
    super.initState();
    if (ApiClient.isGuestModeActive) return;
    _changes = ref.read(studentProvider.notifier).lessonChanges.listen((_) {
      if (mounted && _wasCurrent) _fetchModuleData(silent: true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Next lesson replaces the reader route. The original push future cannot
    // tell us when the student returns from that chain of lessons.
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current && !_wasCurrent) {
      _fetchModuleData(silent: _module != null);
    }
    _wasCurrent = current;
  }

  StreamSubscription<void>? _changes;
  int _loadVersion = 0;

  @override
  void dispose() {
    _changes?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchModuleData({bool silent = false}) async {
    final version = ++_loadVersion;
    final session = ApiClient().sessionRevision;
    bool current() => mounted && version == _loadVersion &&
        session == ApiClient().sessionRevision;
    if (ApiClient.isGuestModeActive) {
      await GuestLocalLessons.ensureLoaded();
      if (!current() || !ApiClient.isGuestModeActive) return;
      final lessons = GuestLocalLessons.lessonsForModule(widget.moduleId);
      setState(() {
        _lessons = lessons;
        _module = lessons.isEmpty
            ? null
            : GuestLocalLessons.modulesForGrade(lessons.first.grade)
                .where((module) => module.id == widget.moduleId)
                .firstOrNull;
        _isLoading = false;
      });
      return;
    }
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTest) {
      _loadFallbackData();
      return;
    }

    if (!silent) {
      setState(() => _isLoading = true);
    }

    try {
      final res = await ApiClient().dio.get(
        '/modules/${widget.moduleId}/lessons',
        options: Options(extra: ApiClient.bundledRead),
      );
      if (res.data != null && res.data['success'] == true) {
        final list = (res.data['data'] as List<dynamic>? ?? [])
            .map((item) => LessonModel.fromJson(item as Map<String, dynamic>))
            .toList();

        // Also fetch module meta
        final modRes = await ApiClient().dio.get(
          '/modules/${widget.moduleId}',
          options: Options(extra: ApiClient.bundledRead),
        );
        ModuleModel? mod;
        if (modRes.data != null && modRes.data['success'] == true) {
          mod = ModuleModel.fromJson(modRes.data['data']);
        }

        if (current()) {
          setState(() {
            _lessons = list;
            _module = mod ?? _createFallbackModule();
            _isLoading = false;
          });
          return;
        }
      }
    } catch (_) {}

    if (!current()) return;
    final owner = ref.read(studentProvider).student?.id;
    await GuestLocalLessons.ensureLoaded();
    final scores = owner == null ? <String,dynamic>{} : await OfflineLessons.scores(owner);
    if (!current() || owner != ref.read(studentProvider).student?.id) return;
    final local = GuestLocalLessons.lessonsForModule(widget.moduleId, scores: scores);
    if (local.isEmpty) {
      _loadFallbackData();
      return;
    }
    setState(() {
      _lessons = local;
      _module = _createFallbackModule();
      _isLoading = false;
    });
  }

  ModuleModel _createFallbackModule() {
    final isG2P2 = widget.moduleId == 'module-g2-p2';
    final isG2P1 = widget.moduleId == 'module-g2-p1' || (!isG2P2 && widget.moduleId.contains('g2'));
    final isP4 = widget.moduleId.contains('p4');
    final isP3 = widget.moduleId.contains('p3');
    final isP2 = widget.moduleId.contains('p2');
    final completedCount = _lessons.where((l) => l.isCompleted || l.bestPercent >= 60).length;

    if (isG2P2) {
      final total = _lessons.isEmpty ? 35 : _lessons.length;
      final sumBest = _lessons.fold<int>(0, (acc, l) => acc + l.bestPercent);
      final pct = _lessons.isNotEmpty ? (sumBest / total).round() : 0;
      final earnedXp = _lessons.fold<int>(0, (acc, l) => acc + (l.earnedXp > 0 ? l.earnedXp : ((l.rewardXP * l.bestPercent) / 100).round()));
      final totalXp = _lessons.fold<int>(0, (acc, l) => acc + l.rewardXP);
      return ModuleModel(
        id: widget.moduleId,
        grade: 2,
        subject: 'Matematika',
        part: 2,
        title: 'Matematika · 2-qism',
        orderIndex: 2,
        comingSoon: false,
        lessonCount: total,
        questionCount: 700,
        totalMinutes: 260,
        percent: pct,
        earnedXp: earnedXp,
        totalXp: totalXp > 0 ? totalXp : 3150,
      );
    }

    if (isG2P1) {
      final total = _lessons.isEmpty ? 44 : _lessons.length;
      final sumBest = _lessons.fold<int>(0, (acc, l) => acc + l.bestPercent);
      final pct = _lessons.isNotEmpty ? (sumBest / total).round() : (completedCount / total * 100).round();
      final earnedXp = _lessons.fold<int>(0, (acc, l) => acc + (l.earnedXp > 0 ? l.earnedXp : ((l.rewardXP * l.bestPercent) / 100).round()));
      final totalXp = _lessons.fold(0, (acc, l) => acc + l.rewardXP);
      return ModuleModel(
        id: widget.moduleId,
        grade: 2,
        subject: 'Matematika',
        part: 1,
        title: 'Matematika · 1-qism',
        orderIndex: 1,
        comingSoon: false,
        lessonCount: total,
        questionCount: 880,
        totalMinutes: 318,
        percent: pct,
        earnedXp: earnedXp,
        totalXp: totalXp > 0 ? totalXp : 4095,
      );
    }

    final total = _lessons.isEmpty ? (isP4 ? 33 : (isP3 ? 40 : (isP2 ? 33 : 41))) : _lessons.length;
    final sumBest = _lessons.fold<int>(0, (acc, l) => acc + l.bestPercent);
    final pct = _lessons.isNotEmpty ? (sumBest / total).round() : (completedCount / total * 100).round();
    final earnedXp = _lessons.fold<int>(0, (acc, l) => acc + (l.earnedXp > 0 ? l.earnedXp : ((l.rewardXP * l.bestPercent) / 100).round()));
    final defaultTotalXp = isP4 ? 3275 : (isP3 ? 4060 : (isP2 ? 3160 : 3440));
    final totalXp = _lessons.fold(0, (acc, l) => acc + l.rewardXP);

    return ModuleModel(
      id: widget.moduleId,
      grade: 1,
      subject: 'Matematika',
      part: isP4 ? 4 : (isP3 ? 3 : (isP2 ? 2 : 1)),
      title: isP4
          ? 'Matematika · 4-qism'
          : (isP3
              ? 'Matematika · 3-qism'
              : (isP2 ? 'Matematika · 2-qism' : 'Matematika · 1-qism')),
      orderIndex: isP4 ? 4 : (isP3 ? 3 : (isP2 ? 2 : 1)),
      comingSoon: false,
      lessonCount: total,
      questionCount: isP4 ? 660 : (isP3 ? 800 : (isP2 ? 660 : 820)),
      totalMinutes: isP4 ? 266 : (isP3 ? 341 : (isP2 ? 217 : 244)),
      percent: pct,
      earnedXp: earnedXp,
      totalXp: totalXp > 0 ? totalXp : defaultTotalXp,
    );
  }

  void _loadFallbackData() {
    final isG2P2 = widget.moduleId == 'module-g2-p2';
    final isG2P1 = widget.moduleId == 'module-g2-p1' || (!isG2P2 && widget.moduleId.contains('g2'));
    final isP4 = widget.moduleId.contains('p4');
    final isP3 = widget.moduleId.contains('p3');
    final isP2 = widget.moduleId.contains('p2');

    if (isG2P2) {
      const partG2P2Titles = [
        'Yuzlik. Yuzliklar bilan hisoblash',
        'Uch xonali sonlarning nomlanishi va yozilishi (1)',
        'Uch xonali sonlarning nomlanishi va yozilishi (2)',
        'Uch xonali sonlarning nomlanishi va yozilishi (3)',
        'Uch xonali sonlarning nomlanishi va yozilishi (4)',
        'Uch xonali sonlarni taqqoslash (1)',
        'Uch xonali sonlarni taqqoslash (2)',
        'Uch xonali sonlarni taqqoslash (3)',
        'Uch xonali sonlarni qo‘shish (1)',
        'Uch xonali sonlarni qo‘shish (2)',
        'Uch xonali sonlarni ayirish (1)',
        'Uch xonali sonlarni ayirish (2)',
        'Uch xonali sonlarni ayirish (3)',
        'Uch xonali sonlarni qo‘shish va ayirish',
        'Bir nechta sonni ustun ko‘rinishida qo‘shish',
        'Masalalar yechish',
        'Mavzu bo‘yicha yakuniy dars (1-bo‘lim: uch xonali sonlar)',
        'Metr, detsimetr, santimetr (1)',
        'Metr, detsimetr, santimetr (2)',
        'Metr, detsimetr, santimetr (3)',
        'Metr, detsimetr, santimetr (4)',
        'Detsimetr, santimetr, millimetr',
        'Siniq chiziq uzunligi, ko‘pburchak perimetri',
        'Qo‘shish va ayirish operatsiyalari, ularning bog‘liqligi (1)',
        'Qo‘shish va ayirish operatsiyalari, ularning bog‘liqligi (2)',
        'Qo‘shish va ayirish operatsiyalari, ularning bog‘liqligi (3)',
        'Uch xonali sonlar ustida amallar',
        'Masalalar yechish (1)',
        'Masalalar yechish (2)',
        'Masalalar yechish (3)',
        'Masalalar yechish (4)',
        'Mavzu bo‘yicha yakuniy dars (2-bo‘lim: amallar)',
        'Qiziqarli masalalar',
        'Qadimiy o‘lchov birliklari',
        'Mantiqiy masalalar (boshqotirmalar, blits so‘rov, tarozi, qum soati)',
      ];
      final list = List.generate(partG2P2Titles.length, (index) {
        final order = index + 1;
        final bookLessonNum = order + 41;
        final pad = order.toString().padLeft(2, '0');
        final ch = order <= 17
            ? 'I bo‘lim. Uch xonali sonlar'
            : (order <= 23
                ? 'II bo‘lim. Uzunlik va perimetr'
                : (order <= 32 ? 'III bo‘lim. Amallar va masalalar' : 'IV bo‘lim. Mantiqiy va qiziqarli masalalar'));
        return LessonModel(
          id: 'lesson-g2-p2-$pad',
          courseId: 'course-g2-p2',
          moduleId: widget.moduleId,
          grade: 2,
          mode: 'KIDS',
          title: partG2P2Titles[index],
          chapterTitle: ch,
          topicKey: 'topic-lesson-g2-p2-$pad',
          description: 'Darslik: $bookLessonNum-dars · $ch',
          emoji: order == 17 || order == 32 ? '🏆' : '📘',
          rewardXP: 90,
          rewardCoins: 10,
          orderIndex: order,
          bookNumber: order,
          isReview: false,
          sectionCount: 20,
          isCompleted: false,
          isLocked: order > 1,
          completedSteps: 0,
          percent: 0,
          bestPercent: 0,
          estMinutes: order <= 15 ? 8 : 7,
        );
      });
      setState(() {
        _lessons = list;
        _module = _createFallbackModule();
        _isLoading = false;
      });
      return;
    }

    if (isG2P1) {
      final partG2P1Def = [
        {'order': 1, 'num': 1, 'rev': false, 'title': 'Takrorlash', 'emoji': '🎒', 'ch': 'I bob. Takrorlash'},
        {'order': 2, 'num': 2, 'rev': false, 'title': 'Bir xonali sonlarni qo‘shish', 'emoji': '🧮', 'ch': 'I bob. Takrorlash'},
        {'order': 3, 'num': 3, 'rev': false, 'title': 'Bir xonali sonlarni ayirish', 'emoji': '➖', 'ch': 'I bob. Takrorlash'},
        {'order': 4, 'num': 4, 'rev': false, 'title': 'Geometrik shakllar', 'emoji': '📐', 'ch': 'I bob. Takrorlash'},
        {'order': 5, 'num': 5, 'rev': false, 'title': '20 ichida qo‘shish va ayirish', 'emoji': '🎯', 'ch': 'I bob. Takrorlash'},
        {'order': 6, 'num': 6, 'rev': false, 'title': '20 ichida qo‘shish va ayirish', 'emoji': '⚽', 'ch': 'I bob. Takrorlash'},
        {'order': 7, 'num': 7, 'rev': false, 'title': 'Sonlarni taqqoslash', 'emoji': '⚖️', 'ch': 'I bob. Takrorlash'},
        {'order': 8, 'num': 8, 'rev': false, 'title': 'Masalalar yechish', 'emoji': '📝', 'ch': 'I bob. Takrorlash'},
        {'order': 9, 'num': 9, 'rev': false, 'title': 'Sonlarni qo‘shish va ayirish', 'emoji': '🐪', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 10, 'num': 10, 'rev': false, 'title': 'O‘nliklar', 'emoji': '🗺️', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 11, 'num': 11, 'rev': false, 'title': '100 ichida sonlar', 'emoji': '🦩', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 12, 'num': 12, 'rev': false, 'title': '100 ichida sonlar', 'emoji': '💧', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 13, 'num': 13, 'rev': false, 'title': 'Sonlarni taqqoslash', 'emoji': '⛸️', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 14, 'num': 14, 'rev': false, 'title': 'Sonlarni ayirish (30 - 7)', 'emoji': '📅', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 15, 'num': 15, 'rev': false, 'title': 'Sonlarni qo‘shish (21 + 39)', 'emoji': '🤝', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 16, 'num': 16, 'rev': false, 'title': 'Sonlarni qo‘shish (21 + 39)', 'emoji': '⛏️', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 17, 'num': 17, 'rev': false, 'title': 'Ayirish (50 - 22)', 'emoji': '🧭', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 18, 'num': 18, 'rev': false, 'title': 'Ayirish (50 - 22)', 'emoji': '🌱', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar'},
        {'order': 19, 'num': 0, 'rev': true, 'title': 'Mavzu bo‘yicha yakuniy dars', 'emoji': '🌍', 'ch': 'II bob. Xona birliklari va yaxlit sonlar bilan amallar', 'xp': 130, 'coin': 15},
        {'order': 20, 'num': 20, 'rev': false, 'title': 'Sonlarni qo‘shish (25 + 6)', 'emoji': '🏗️', 'ch': 'III bob. Xonadan o‘tib qo‘shish va ayirish'},
        {'order': 21, 'num': 21, 'rev': false, 'title': 'Sonlarni qo‘shish (25 + 6)', 'emoji': '🚇', 'ch': 'III bob. Xonadan o‘tib qo‘shish va ayirish'},
        {'order': 22, 'num': 22, 'rev': false, 'title': 'Sonlarni qo‘shish (6 + 25)', 'emoji': '🍳', 'ch': 'III bob. Xonadan o‘tib qo‘shish va ayirish'},
        {'order': 23, 'num': 23, 'rev': false, 'title': 'Sonlarni ayirish (33 - 7)', 'emoji': '🏫', 'ch': 'III bob. Xonadan o‘tib qo‘shish va ayirish'},
        {'order': 24, 'num': 24, 'rev': false, 'title': 'Sonlarni ayirish (43 - 7)', 'emoji': '🧸', 'ch': 'III bob. Xonadan o‘tib qo‘shish va ayirish'},
        {'order': 25, 'num': 25, 'rev': false, 'title': 'Sonlarni ayirish (43 - 7)', 'emoji': '🎲', 'ch': 'III bob. Xonadan o‘tib qo‘shish va ayirish'},
        {'order': 26, 'num': 26, 'rev': false, 'title': 'Sonlarni qo‘shish (28 + 14)', 'emoji': '📱', 'ch': 'III bob. Xonadan o‘tib qo‘shish va ayirish'},
        {'order': 27, 'num': 26, 'rev': false, 'title': 'Sonlarni qo‘shish (28 + 14)', 'emoji': '💻', 'ch': 'III bob. Xonadan o‘tib qo‘shish va ayirish'},
        {'order': 28, 'num': 27, 'rev': false, 'title': 'Ustun ko‘rinishida qo‘shish va ayirish', 'emoji': '🤖', 'ch': 'IV bob. Ustun ko‘rinishida hisoblash'},
        {'order': 29, 'num': 28, 'rev': false, 'title': 'Sonlarni ayirish (43 - 16)', 'emoji': '🎨', 'ch': 'IV bob. Ustun ko‘rinishida hisoblash'},
        {'order': 30, 'num': 29, 'rev': false, 'title': 'Sonlarni ayirish (43 - 16)', 'emoji': '🍰', 'ch': 'IV bob. Ustun ko‘rinishida hisoblash'},
        {'order': 31, 'num': 30, 'rev': false, 'title': 'Ustun ko‘rinishida qo‘shish', 'emoji': '🗣️', 'ch': 'IV bob. Ustun ko‘rinishida hisoblash'},
        {'order': 32, 'num': 31, 'rev': false, 'title': 'Qo‘shishning xossalari', 'emoji': '🌳', 'ch': 'IV bob. Ustun ko‘rinishida hisoblash'},
        {'order': 33, 'num': 32, 'rev': false, 'title': 'Ustun ko‘rinishida ayirish', 'emoji': '🛎️', 'ch': 'IV bob. Ustun ko‘rinishida hisoblash'},
        {'order': 34, 'num': 33, 'rev': false, 'title': 'Og‘zaki hisoblash usullari', 'emoji': '🧠', 'ch': 'IV bob. Ustun ko‘rinishida hisoblash'},
        {'order': 35, 'num': 34, 'rev': false, 'title': 'Yig‘indidan sonni ayirish', 'emoji': '✈️', 'ch': 'V bob. Yig‘indi va ayirma xossalari, masalalar'},
        {'order': 36, 'num': 35, 'rev': false, 'title': 'Yig‘indidan sonni ayirish', 'emoji': '🐮', 'ch': 'V bob. Yig‘indi va ayirma xossalari, masalalar'},
        {'order': 37, 'num': 36, 'rev': false, 'title': 'Sondan yig‘indini ayirish', 'emoji': '🖥️', 'ch': 'V bob. Yig‘indi va ayirma xossalari, masalalar'},
        {'order': 38, 'num': 37, 'rev': false, 'title': 'Sondan yig‘indini ayirish', 'emoji': '🎓', 'ch': 'V bob. Yig‘indi va ayirma xossalari, masalalar'},
        {'order': 39, 'num': 38, 'rev': false, 'title': 'Masalalar yechish va o‘tilgan mavzularni mustahkamlash', 'emoji': '🏥', 'ch': 'V bob. Yig‘indi va ayirma xossalari, masalalar'},
        {'order': 40, 'num': 39, 'rev': false, 'title': 'Masalalar yechish', 'emoji': '💳', 'ch': 'V bob. Yig‘indi va ayirma xossalari, masalalar'},
        {'order': 41, 'num': 0, 'rev': true, 'title': 'Mavzu bo‘yicha yakuniy dars', 'emoji': '💡', 'ch': 'V bob. Yig‘indi va ayirma xossalari, masalalar', 'xp': 130, 'coin': 15},
        {'order': 42, 'num': 40, 'rev': false, 'title': 'Amaliy topshiriqlar', 'emoji': '🏃', 'ch': 'VI bob. Amaliy topshiriqlar'},
        {'order': 43, 'num': 41, 'rev': false, 'title': 'Amaliy topshiriqlar', 'emoji': '🏅', 'ch': 'VI bob. Amaliy topshiriqlar'},
        {'order': 44, 'num': 0, 'rev': true, 'title': 'Amaliy topshiriqlar', 'emoji': '🧩', 'ch': 'VI bob. Amaliy topshiriqlar', 'xp': 140, 'coin': 15},
      ];

      final list = List.generate(partG2P1Def.length, (index) {
        final item = partG2P1Def[index];
        final order = item['order'] as int;
        final bookNum = item['num'] as int;
        final isRev = item['rev'] as bool;
        final title = item['title'] as String;
        final emoji = item['emoji'] as String;
        final ch = item['ch'] as String;
        final xp = (item['xp'] as int?) ?? 90;
        final coin = (item['coin'] as int?) ?? 10;
        final pad = order.toString().padLeft(2, '0');

        return LessonModel(
          id: 'lesson-g2-$pad',
          courseId: 'course-g2-p1',
          moduleId: widget.moduleId,
          grade: 2,
          mode: 'KIDS',
          title: title,
          chapterTitle: ch,
          topicKey: 'topic-g2-$pad',
          description: isRev
              ? 'Mavzular bo‘yicha 20 ta savolli yakuniy test.'
              : '2-sinf matematika 1-qism bo‘yicha $order-dars.',
          emoji: emoji,
          rewardXP: xp,
          rewardCoins: coin,
          orderIndex: order,
          bookNumber: bookNum,
          isReview: isRev,
          sectionCount: 20,
          isCompleted: false,
          isLocked: order > 1,
          completedSteps: 0,
          percent: 0,
          bestPercent: 0,
          estMinutes: isRev ? 10 : 7,
        );
      });

      setState(() {
        _lessons = list;
        _module = _createFallbackModule();
        _isLoading = false;
      });
      return;
    }

    if (isP4) {
      final part4Def = [
        {'num': 112, 'title': 'Kesma va uning uzunligi', 'emoji': '📏'},
        {'num': 113, 'title': 'Berilgan uzunlikda kesma chizish', 'emoji': '✏️'},
        {'num': 114, 'title': 'Kesma xossalari', 'emoji': '⚖️'},
        {'num': 115, 'title': 'Siniq chiziqning uzunligi', 'emoji': '📈'},
        {'num': 116, 'title': 'Ko‘pburchak', 'emoji': '🔷'},
        {'num': 117, 'title': 'Ko‘pburchakning perimetri', 'emoji': '📐'},
        {'num': 118, 'title': 'Ko‘pburchakning perimetri (2)', 'emoji': '📏'},
        {'num': 119, 'title': 'To‘g‘ri to‘rtburchak va kvadrat', 'emoji': '🟨'},
        {'num': 120, 'title': 'To‘g‘ri to‘rtburchak va kvadrat (2)', 'emoji': '🟧'},
        {'num': 121, 'title': 'Burchak', 'emoji': '📐'},
        {'num': 122, 'title': 'To‘rtburchaklar', 'emoji': '🔷'},
        {'num': 123, 'title': 'Sohalar va chegaralar', 'emoji': '🗺️'},
        {'num': 124, 'title': 'Teng shakllar', 'emoji': '🟰'},
        {'num': 125, 'title': 'Alohida berilgan qismlardan shakllar tuzish', 'emoji': '🧩'},
        {'num': 126, 'title': 'Simmetriya', 'emoji': '🦋'},
        {'num': 127, 'title': 'Simmetriya o‘qlariga ega bo‘lgan yassi shakllar', 'emoji': '🔶'},
        {'num': 128, 'title': 'Hajmli shakllar', 'emoji': '🧊'},
        {'num': 129, 'title': 'Tenglik va tengsizliklar', 'emoji': '⚖️'},
        {'num': 130, 'title': 'Sonli va harfiy ifodalar', 'emoji': '🔤'},
        {'num': 131, 'title': 'Ifoda', 'emoji': '✍️'},
        {'num': 132, 'title': 'Ifodalarning qiymatlarini taqqoslash', 'emoji': '🔍'},
        {'num': 133, 'title': 'Ifodaning qiymatini hisoblash', 'emoji': '🧮'},
        {'num': 134, 'title': 'Matematik amallarning xossalari', 'emoji': '🔁'},
        {'num': 135, 'title': 'Sonli va harfiy tengsizliklar', 'emoji': '↔️'},
        {'num': 136, 'title': 'Rim raqamlari', 'emoji': '🏛️'},
        {'num': 137, 'title': 'Tenglamalar', 'emoji': '🧩'},
        {'num': 138, 'title': 'Tenglamalar (2)', 'emoji': '🪜'},
        {'num': 139, 'title': 'Tenglamalar (3)', 'emoji': '🌳'},
        {'num': 140, 'title': 'Masalalarni tenglamalar yordamida yechish', 'emoji': '🏅'},
        {'num': 141, 'title': 'Masalalarni tenglamalar yordamida yechish (2)', 'emoji': '🎳'},
        {'num': 142, 'title': 'Takrorlash (1)', 'emoji': '🏪'},
        {'num': 143, 'title': 'Takrorlash (2)', 'emoji': '📚'},
        {'num': 144, 'title': 'Takrorlash (3)', 'emoji': '🎓'},
      ];

      final list = List.generate(part4Def.length, (index) {
        final item = part4Def[index];
        final order = index + 1;
        final bookNum = item['num'] as int;
        final isRev = bookNum >= 142;
        return LessonModel(
          id: 'lesson-g1-p4-$bookNum',
          courseId: 'course-g1-p4',
          moduleId: widget.moduleId,
          grade: 1,
          mode: 'KIDS',
          title: item['title'] as String,
          chapterTitle: _getPart4Chapter(bookNum),
          topicKey: 'topic-g1-p4-$bookNum',
          description: '1-sinf matematika 4-qism $bookNum-mavzu.',
          emoji: item['emoji'] as String,
          rewardXP: (isRev || bookNum >= 137 || bookNum == 133 || bookNum == 135) ? 115 : 95,
          rewardCoins: (isRev || bookNum >= 137 || bookNum == 133 || bookNum == 135) ? 12 : 10,
          orderIndex: order,
          bookNumber: bookNum,
          sectionCount: 20,
          isCompleted: false,
          isLocked: order > 1,
          completedSteps: 0,
          percent: 0,
          bestPercent: 0,
          estMinutes: 8,
        );
      });

      setState(() {
        _lessons = list;
        _module = _createFallbackModule();
        _isLoading = false;
      });
      return;
    }

    if (isP3) {
      final part3Def = [
        // I bob (1-11) + Nazorat (12)
        {'num': 1, 'rev': false, 'title': 'Masalaning tarkibi'},
        {'num': 2, 'rev': false, 'title': 'Masala yechish'},
        {'num': 3, 'rev': false, 'title': 'Masala yechish (2)'},
        {'num': 4, 'rev': false, 'title': 'Teskari masalalar'},
        {'num': 5, 'rev': false, 'title': 'Teskari masalalar (2)'},
        {'num': 6, 'rev': false, 'title': 'Masalalar yechish (mustahkamlash)'},
        {'num': 7, 'rev': false, 'title': 'Bir necha birlikka orttirish'},
        {'num': 8, 'rev': false, 'title': 'Bir necha birlikka kamaytirish'},
        {'num': 9, 'rev': false, 'title': 'Qavsli ifodalar'},
        {'num': 10, 'rev': false, 'title': 'Qavsli ifodalar (2)'},
        {'num': 11, 'rev': false, 'title': 'Masalalar yechish (takrorlash)'},
        {'num': 12, 'rev': true, 'title': '1-nazorat ishi'},
        // II bob (14-26) + Nazorat (27)
        {'num': 14, 'rev': false, 'title': 'Bir necha birlik ortiq sonni topish'},
        {'num': 15, 'rev': false, 'title': 'Bir necha birlik ortiq sonni topish (2)'},
        {'num': 16, 'rev': false, 'title': 'Bir necha birlik kam sonni topish'},
        {'num': 17, 'rev': false, 'title': 'Bir necha birlik kam sonni topish (2)'},
        {'num': 18, 'rev': false, 'title': 'Taqqoslashga doir masalalar'},
        {'num': 19, 'rev': false, 'title': 'Taqqoslashga doir masalalar (2)'},
        {'num': 20, 'rev': false, 'title': 'Taqqoslashga doir masalalar (3)'},
        {'num': 21, 'rev': false, 'title': 'Taqqoslashga doir masalalar (4)'},
        {'num': 22, 'rev': false, 'title': 'Vaqt. Hafta kunlari'},
        {'num': 23, 'rev': false, 'title': 'Soat. Minut'},
        {'num': 24, 'rev': false, 'title': 'Soat. Minut (2)'},
        {'num': 25, 'rev': false, 'title': 'Kombinatorik masalalar'},
        {'num': 26, 'rev': false, 'title': 'Masalalar yechish (takrorlash)'},
        {'num': 27, 'rev': true, 'title': '2-nazorat ishi'},
        // III bob (30-42) + Nazorat (43)
        {'num': 30, 'rev': false, 'title': 'Uzunlik va uzunlik birliklari'},
        {'num': 31, 'rev': false, 'title': 'Santimetr va detsimetr'},
        {'num': 32, 'rev': false, 'title': 'Detsimetr ustida amallar'},
        {'num': 33, 'rev': false, 'title': 'Massa va massa birliklari'},
        {'num': 34, 'rev': false, 'title': 'Massa va massa birliklari (2)'},
        {'num': 35, 'rev': false, 'title': 'Kilogramm ustida amallar'},
        {'num': 36, 'rev': false, 'title': 'Tarozi va toshlar'},
        {'num': 37, 'rev': false, 'title': 'Hajm va hajm birliklari'},
        {'num': 38, 'rev': false, 'title': 'Hajm va hajm birliklari (2)'},
        {'num': 39, 'rev': false, 'title': 'Kattaliklar: uzunlik, massa, hajm'},
        {'num': 40, 'rev': false, 'title': 'Kattaliklar va ularning xossalari'},
        {'num': 41, 'rev': false, 'title': 'Kattaliklar va ularning xossalari (2)'},
        {'num': 42, 'rev': false, 'title': 'Masalalar yechish (takrorlash)'},
        {'num': 43, 'rev': true, 'title': '3-nazorat ishi'},
      ];

      final list = List.generate(part3Def.length, (index) {
        final item = part3Def[index];
        final order = index + 1;
        final bookNum = item['num'] as int;
        final isRev = item['rev'] as bool;
        final title = item['title'] as String;

        return LessonModel(
          id: 'lesson-g1-p3-${bookNum.toString().padLeft(2, '0')}',
          courseId: 'course-g1-p3',
          moduleId: widget.moduleId,
          grade: 1,
          mode: 'KIDS',
          title: title,
          chapterTitle: _getPart3Chapter(bookNum),
          topicKey: 'topic-g1-p3-$bookNum',
          description: isRev
              ? 'Mavzular bo‘yicha 20 ta savolli nazorat testi.'
              : '1-sinf matematika 3-qism bo‘yicha $bookNum-mavzu.',
          emoji: isRev ? '📝' : _getPart3Emoji(bookNum),
          rewardXP: isRev ? 120 : 100,
          rewardCoins: isRev ? 12 : 10,
          orderIndex: order,
          bookNumber: bookNum,
          isReview: isRev,
          sectionCount: 20,
          isCompleted: false,
          isLocked: order > 1,
          completedSteps: 0,
          percent: 0,
          bestPercent: 0,
          estMinutes: isRev ? 15 : 8,
        );
      });

      setState(() {
        _lessons = list;
        _module = _createFallbackModule();
        _isLoading = false;
      });
      return;
    }

    final count = isP2 ? 33 : 41;
    final startBookNum = isP2 ? 42 : 1;

    final list = List.generate(count, (index) {
      final order = index + 1;
      final bookNum = startBookNum + index;
      return LessonModel(
        id: 'lesson-g1-${bookNum.toString().padLeft(2, '0')}',
        courseId: isP2 ? 'course-g1-p2' : 'course-g1-p1',
        moduleId: widget.moduleId,
        grade: 1,
        mode: 'KIDS',
        title: _getFallbackTitle(bookNum),
        chapterTitle: _getFallbackChapter(bookNum),
        topicKey: 'topic-g1-$bookNum',
        description: '1-sinf matematika fani bo‘yicha $bookNum-mavzu.',
        emoji: _getFallbackEmoji(bookNum),
        rewardXP: (bookNum == 50 || bookNum == 51 || bookNum >= 70) ? 100 : 90,
        rewardCoins: (bookNum >= 70) ? 12 : 10,
        orderIndex: order,
        bookNumber: bookNum,
        sectionCount: 20,
        isCompleted: !isP2 && order == 1,
        isLocked: isP2 ? true : (order > 2),
        completedSteps: (!isP2 && order == 1) ? 5 : 0,
        percent: (!isP2 && order == 1) ? 100 : 0,
        bestPercent: (!isP2 && order == 1) ? 100 : 0,
        estMinutes: 7,
      );
    });

    setState(() {
      _lessons = list;
      _module = _createFallbackModule();
      _isLoading = false;
    });
  }

  String _getPart4Chapter(int bookNum) {
    if (bookNum <= 115) return 'I bob. Kesma va siniq chiziq';
    if (bookNum <= 128) return 'II bob. Geometrik shakllar';
    if (bookNum <= 136) return 'III bob. Ifodalar va tengsizliklar';
    if (bookNum <= 141) return 'IV bob. Tenglamalar';
    return 'V bob. Takrorlash';
  }

  String _getPart3Chapter(int bookNum) {
    if (bookNum <= 11) return 'I bob. Masala va uning yechilishi';
    if (bookNum == 12) return 'I bob. 1-nazorat ishi';
    if (bookNum <= 26) return 'II bob. Orttirish, kamaytirish va taqqoslash';
    if (bookNum == 27) return 'II bob. 2-nazorat ishi';
    if (bookNum <= 42) return 'III bob. Kattaliklar (uzunlik, massa, hajm)';
    return 'III bob. 3-nazorat ishi';
  }

  String _getPart3Emoji(int bookNum) {
    const emojis = {
      1: '🧩', 2: '💡', 3: '✍️', 4: '🔄', 5: '🔁',
      6: '🏆', 7: '➕', 8: '➖', 9: '🧮', 10: '🎯',
      11: '📚', 12: '📝', 14: '📈', 15: '📊', 16: '📉',
      17: '📉', 18: '🔍', 19: '🔎', 20: '⚖️', 21: '🔍',
      22: '📅', 23: '⏰', 24: '⏱️', 25: '🎲', 26: '🏆',
      27: '📝', 30: '📏', 31: '📐', 32: '📏', 33: '⚖️',
      34: '⚖️', 35: '🎒', 36: '⚖️', 37: '🛢️', 38: '🥤',
      39: '📦', 40: '🎂', 41: '🧪', 42: '🏆', 43: '📝',
    };
    return emojis[bookNum] ?? '📘';
  }

  String _getFallbackChapter(int bookNum) {
    if (bookNum <= 8) return 'I bob. Narsalar va ularning xossalari';
    if (bookNum <= 29) return 'II bob. 1 dan 10 gacha bo‘lgan sonlar';
    if (bookNum <= 41) return 'III bob. Ifodalar, tengliklar va xossalar';
    if (bookNum <= 57) return 'IV bob. 11 dan 20 gacha bo‘lgan sonlar va amallar';
    if (bookNum <= 62) return 'V bob. 21 dan 100 gacha bo‘lgan sonlar';
    return 'VI bob. Ikki xonali sonlar ustida amallar va ifodalar';
  }

  String _getFallbackEmoji(int order) {
    const emojis = [
      '🔷', '🗼', '🧭', '🥕', '🧊', '⏰', '🍎', '⚖️',
      '🔢', '🐣', '➕', '➖', '🔍', '1️⃣', '2️⃣', '3️⃣', '4️⃣', '5️⃣', '✋', '🧮',
      '6️⃣', '7️⃣', '8️⃣', '9️⃣', '0️⃣', '🔟', '📊', '🌱', '🏠',
      '✏️', '📐', '🧩', '🧩', '❓', '❓', '❓', '🔄', '🔁', '📋', '⚖️', '🧠'
    ];
    if (order >= 1 && order <= emojis.length) {
      return emojis[order - 1];
    }
    return '📘';
  }

  String _getFallbackTitle(int order) {
    const titles = [
      // 1-qism (1–41)
      'Narsalarning xossalari', 'Narsalarning o‘lchamlari', 'Fazoviy tasavvurlar',
      'Taqqoslash va tenglashtirish', 'Geometrik shakllar', 'Vaqt tushunchasi',
      'Narsalarni sanash', 'Narsalarni guruhlash',
      '1 dan 10 gacha sonlar', 'Oldin, keyin, o‘rtasida', 'Qo‘shish amali',
      'Ayirish amali', 'Sonlarni taqqoslash', '1 soni va raqami',
      '2 soni va raqami', '3 soni va raqami', '4 soni va raqami',
      '5 soni va raqami', '5 ichida qo‘shish va ayirish', 'Sonlar tarkibi',
      '6 soni va raqami', '7 soni va raqami', '8 soni va raqami',
      '9 soni va raqami', '0 soni va raqami', '10 soni',
      '10 ichida qo‘shish va ayirish', 'Ketma-ketlik va qonuniyatlar', 'Masala va uning qismlari',
      'To‘g‘ri chiziq, nur, kesma', 'Kesma uzunligini o‘lchash', 'Siniq chiziq va ko‘pburchak',
      'Qo‘shishning hadlari va yig‘indi', 'Noma’lum qo‘shiluvchini topish', 'Ayirishning hadlari',
      'Noma’lum kamayuvchini topish', 'Noma’lum ayriluvchini topish', 'Qo‘shishning o‘rin almashtirish qonuni',
      'Qavsli ifodalar', 'Jadval asosida hisoblash', 'Ifodalar',
      // 2-qism (42–74)
      '11 dan 20 gacha bo‘lgan sonlar', '11 dan 20 gacha sonlarning o‘nlik tarkibi', '11 dan 20 gacha sonlarning tarkibi (2)',
      'Sonlar qatori (1–20)', '11 dan 20 gacha sonlarni taqqoslash', 'O‘nlikdan o‘tmasdan qo‘shish',
      'O‘nlikdan o‘tmasdan ayirish', 'Qo‘shish va ayirish amallari', 'Qavslar',
      'Qavslar (amallar tartibi)', 'Bir xonali sonlarni o‘nlikdan o‘tib qo‘shish', 'Bir xonali sonlarni o‘nlikdan o‘tib qo‘shish (2)',
      'Bir xonali sonlarni o‘nlikdan o‘tib qo‘shish (3)', 'Sonlarni ayirish', 'Sonlarni bo‘laklab ayirish',
      'O‘nlikdan ayirish usuli', 'Yaxlit sonlar (10–100)', '21 dan 100 gacha bo‘lgan sonlar',
      '21 dan 100 gacha sonlarning o‘qilishi va yozilishi', 'Cho‘t va o‘ylangan son', 'Ikki xonali sonlarni taqqoslash',
      'Ikki xonali sonlarni qo‘shish (1)', 'Ikki xonali sonlarni qo‘shish (2)', 'Ikki xonali sonlarni qo‘shish (3)',
      'Ikki xonali sonlarni ayirish (1)', 'Ikki xonali sonlarni ayirish (2)', 'Ikki xonali sonlarni ayirish (3)',
      'Qo‘shish va ayirishning o‘zaro bog‘lanishi', 'Ko‘p komponentli qo‘shish', 'Guruhlash xossasi',
      'Tarkibli ifodalar', 'Qavsli tarkibli ifodalar', 'Misol va masalalar yechish'
    ];
    if (order >= 1 && order <= titles.length) {
      return titles[order - 1];
    }
    return '$order-dars';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final studentState = ref.watch(studentProvider);
    final isPro = studentState.student?.isPro ?? false;
    final coinBalance = studentState.student?.coinBalance ?? 0;

    final filteredLessons = _lessons.where((l) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return l.title.toLowerCase().contains(q) ||
          (l.chapterTitle ?? '').toLowerCase().contains(q) ||
          l.description.toLowerCase().contains(q);
    }).toList();

    final completedLessons = _lessons.where((l) => l.isCompleted || l.bestPercent >= 60).length;
    final totalLessons = _lessons.isEmpty ? (_module?.lessonCount ?? (widget.moduleId == 'module-g2-p2' ? 35 : 41)) : _lessons.length;
    final sumBest = _lessons.fold<int>(0, (acc, l) => acc + l.bestPercent);
    final percent = _lessons.isNotEmpty
        ? (sumBest / _lessons.length).round()
        : (_module?.percent ?? 0);
    final earnedXp = _lessons.isNotEmpty
        ? _lessons.fold<int>(0, (acc, l) => acc + (l.earnedXp > 0 ? l.earnedXp : ((l.rewardXP * l.bestPercent) / 100).round()))
        : (_module?.earnedXp ?? 0);
    final totalXp = _lessons.isNotEmpty
        ? _lessons.fold(0, (acc, l) => acc + l.rewardXP)
        : (_module?.totalXp ?? 3150);

    return AppResponsiveScaffold(
      currentNavIndex: -1,
      phoneBody: Scaffold(
        backgroundColor: AtelierColors.bg(isDark),
        body: SafeArea(
          child: Column(
            children: [
              // Warm Atelier Top App Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => context.pop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AtelierColors.card(isDark),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AtelierColors.border(isDark),
                          ),
                        ),
                        child: Icon(
                          Icons.chevron_left_rounded,
                          size: 22,
                          color: AtelierColors.ink(isDark),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _module?.title ?? 'Matematika · 1-qism',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AtelierColors.ink(isDark),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${_module?.grade ?? (widget.moduleId.contains('g2') ? 2 : 1)}-sinf • Barcha $totalLessons ta mavzu',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AtelierColors.muted(isDark),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CoinBadge(count: coinBalance),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: _isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: AtelierColors.tealAccent(isDark),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _fetchModuleData(silent: true),
                        color: AtelierColors.teal,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                          children: [
                            // 1. Deep Emerald Module Summary Card with 3D Textbook
                            _buildSummaryCard(
                              colors,
                              isDark,
                              completedLessons,
                              totalLessons,
                              percent,
                              earnedXp,
                              totalXp,
                            ),
                            const SizedBox(height: 14),

                            // 2. Pill Search Field
                            Container(
                              decoration: BoxDecoration(
                                color: AtelierColors.card(isDark),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AtelierColors.border(isDark),
                                  width: 1.2,
                                ),
                              ),
                              child: TextField(
                                controller: _searchController,
                                onChanged: (val) {
                                  setState(() {
                                    _searchQuery = val.trim();
                                  });
                                },
                                style: TextStyle(
                                  color: AtelierColors.ink(isDark),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      'Mavzuni qidirish (masalan: sanash, qo‘shish)...',
                                  hintStyle: TextStyle(
                                    color: AtelierColors.muted(isDark),
                                    fontSize: 13,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    color: AtelierColors.tealAccent(isDark),
                                    size: 21,
                                  ),
                                  suffixIcon: _searchQuery.isNotEmpty
                                      ? IconButton(
                                          icon: Icon(
                                            Icons.clear_rounded,
                                            color: AtelierColors.muted(isDark),
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() => _searchQuery = '');
                                          },
                                        )
                                      : null,
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 13,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // 3. Lessons Section Header
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Darslar (${filteredLessons.length})',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: AtelierColors.ink(isDark),
                                  ),
                                ),
                                if (isPro)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 3.5),
                                    decoration: BoxDecoration(
                                      color: AtelierColors.copperSoftFor(isDark),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'PRO: Barchasi ochiq',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        color: AtelierColors.copperFor(isDark),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // 4. Lessons List
                            if (filteredLessons.isEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 28),
                                child: Center(
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.search_off_rounded,
                                        size: 40,
                                        color: AtelierColors.muted(isDark),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Mavzu topilmadi',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AtelierColors.ink(isDark),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else if (context.isCompact)
                              ...filteredLessons.map((lesson) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _buildLessonCard(
                                    context,
                                    colors,
                                    isDark,
                                    lesson,
                                    isPro,
                                  ),
                                );
                              })
                            else
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: context.isExpanded ? 3 : 2,
                                  crossAxisSpacing: 14,
                                  mainAxisSpacing: 14,
                                  mainAxisExtent: 196 +
                                      (MediaQuery.textScalerOf(context)
                                                  .scale(16) -
                                              16)
                                          .clamp(0, 48) *
                                          8,
                                ),
                                itemCount: filteredLessons.length,
                                itemBuilder: (context, idx) => _buildLessonCard(
                                  context,
                                  colors,
                                  isDark,
                                  filteredLessons[idx],
                                  isPro,
                                ),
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

  String _moduleBookAsset(int part) {
    switch (part) {
      case 2:
        return 'assets/images/atelier/book_part_2.jpg';
      case 3:
        return 'assets/images/atelier/book_part_3.png';
      case 4:
        return 'assets/images/atelier/book_part_4.png';
      default:
        return 'assets/images/atelier/book_part_1.jpg';
    }
  }

  String _lessonThumbAsset(int orderIndex) {
    const assets = [
      'assets/images/atelier/lesson_1.jpg',
      'assets/images/atelier/lesson_2.jpg',
      'assets/images/atelier/lesson_3.png',
      'assets/images/atelier/lesson_4.png',
    ];
    final idx = (orderIndex <= 0 ? 0 : orderIndex - 1) % assets.length;
    return assets[idx];
  }

  Widget _buildSummaryCard(
    AppThemeColors colors,
    bool isDark,
    int completedCount,
    int totalCount,
    int percent,
    int earnedXp,
    int totalXp,
  ) {
    final part = _module?.part ?? 1;
    final progress =
        totalCount > 0 ? (completedCount / totalCount).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AtelierColors.emeraldHeroGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AtelierColors.tealDeep.withValues(alpha: 0.24),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 68,
                height: 76,
                decoration: BoxDecoration(
                  color: AtelierColors.tintLight,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                    width: 2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    _moduleBookAsset(part),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.menu_book_rounded,
                      color: AtelierColors.teal,
                      size: 32,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '$completedCount/$totalCount mavzu • $percent%',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        if (!ApiClient.isGuestModeActive) ...[
                          const SizedBox(width: 6),
                          Text(
                            '$earnedXp XP',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AtelierColors.copperSoft,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress < 0.05 ? 0.05 : progress,
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AtelierColors.copperSoft,
                        ),
                        minHeight: 7,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (!ApiClient.isGuestModeActive)
                      Text(
                        'Maqsad: $totalXp XP',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AtelierColors.tealSoft,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildMiniChip(
                icon: Icons.auto_stories_rounded,
                text: '$totalCount ta mavzu',
              ),
              _buildMiniChip(
                icon: Icons.help_outline_rounded,
                text: '${_module?.questionCount ?? (totalCount * 20)} ta savol',
              ),
              _buildMiniChip(
                icon: Icons.timer_outlined,
                text:
                    '~${_module?.totalMinutes ?? (totalCount == 35 ? 260 : (totalCount == 40 ? 341 : (totalCount == 33 ? 217 : 244)))} daqiqa',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniChip({required IconData icon, required String text}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AtelierColors.tealSoft),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLessonCard(
    BuildContext context,
    AppThemeColors colors,
    bool isDark,
    LessonModel lesson,
    bool isPro,
  ) {
    final effectiveLocked =
        (isPro || FamiliesPolicy.hidePurchases) ? false : lesson.isLocked;

    String actionText = 'Boshlash';
    Color actionBg = AtelierColors.teal;
    Color actionTextColor = Colors.white;
    IconData actionIcon = Icons.play_arrow_rounded;

    Color ringColor = AtelierColors.border(isDark);
    if (lesson.percent >= 90) {
      ringColor = AtelierColors.tealAccent(isDark);
    } else if (lesson.percent >= 60) {
      ringColor = AtelierColors.teal;
    } else if (lesson.percent > 0) {
      ringColor = AtelierColors.copperFor(isDark);
    }

    if (effectiveLocked) {
      actionText = 'Qulflangan';
      actionBg = AtelierColors.tint(isDark);
      actionTextColor = AtelierColors.muted(isDark);
      actionIcon = Icons.lock_rounded;
    } else if (lesson.percent >= 90) {
      actionText = 'Qayta ko‘rish';
      actionBg = AtelierColors.tealSoftFor(isDark);
      actionTextColor = AtelierColors.tealAccent(isDark);
      actionIcon = Icons.check_circle_rounded;
    } else if (lesson.percent >= 60) {
      actionText = 'Qayta ko‘rish';
      actionBg = AtelierColors.tealSoftFor(isDark);
      actionTextColor = AtelierColors.tealAccent(isDark);
      actionIcon = Icons.check_circle_outline_rounded;
    } else if (lesson.attempts > 0 ||
        (lesson.percent > 0 && lesson.percent < 60)) {
      actionText = 'Qayta urinish';
      actionBg = AtelierColors.copperSoftFor(isDark);
      actionTextColor = AtelierColors.copperFor(isDark);
      actionIcon = Icons.refresh_rounded;
    } else if (lesson.completedSteps > 0) {
      actionText = 'Davom etish (${lesson.completedSteps}/5)';
      actionBg = AtelierColors.teal;
      actionTextColor = Colors.white;
      actionIcon = Icons.fast_forward_rounded;
    }

    return GestureDetector(
      onTap: () {
        if (effectiveLocked) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Ushbu dars qulflangan. Oldingi darsni yakunlang yoki Pro obunani faollashtiring!'),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }
        context.push('/kids/lesson/${lesson.id}');
      },
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AtelierColors.card(isDark),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: lesson.isCompleted
                ? AtelierColors.teal.withValues(alpha: 0.40)
                : (lesson.isReview
                    ? AtelierColors.copperFor(isDark).withValues(alpha: 0.40)
                    : AtelierColors.border(isDark)),
            width: lesson.isCompleted || lesson.isReview ? 1.4 : 1.0,
          ),
          boxShadow: AtelierColors.cardShadow(isDark),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Circular 3D Lesson Thumbnail
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AtelierColors.tint(isDark),
                    border: Border.all(color: AtelierColors.border(isDark)),
                  ),
                  child: effectiveLocked
                      ? Icon(
                          Icons.lock_rounded,
                          color: AtelierColors.muted(isDark),
                          size: 22,
                        )
                      : ClipOval(
                          child: Image.asset(
                            _lessonThumbAsset(lesson.orderIndex),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(
                              child: Text(
                                lesson.emoji ?? '📘',
                                style: const TextStyle(fontSize: 22),
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 12),

                // Title + Short Description
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (lesson.bookNumber > 0)
                            ? '${lesson.bookNumber}. ${lesson.title}'
                            : (lesson.isReview
                                ? lesson.title
                                : '${lesson.orderIndex}. ${lesson.title}'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: effectiveLocked
                              ? AtelierColors.muted(isDark)
                              : AtelierColors.ink(isDark),
                          height: 1.25,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        lesson.description,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AtelierColors.muted(isDark),
                          height: 1.32,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (lesson.isReview) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AtelierColors.copperSoftFor(isDark),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Nazorat ishi',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AtelierColors.copperFor(isDark),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Circular Progress Ring
                if (!effectiveLocked)
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: (lesson.percent / 100).clamp(0.0, 1.0),
                          backgroundColor: AtelierColors.border(isDark),
                          valueColor: AlwaysStoppedAnimation<Color>(ringColor),
                          strokeWidth: 3.0,
                        ),
                        Text(
                          '${lesson.percent}%',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AtelierColors.ink(isDark),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Bottom Row: Rewards + Emerald Pill Action
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (ApiClient.isGuestModeActive)
                  Flexible(
                    child: Text(
                      lesson.attempts == 0
                          ? '~${lesson.estMinutes} daqiqa'
                          : '${lesson.attempts} ta urinish',
                      style: TextStyle(
                        color: AtelierColors.muted(isDark),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  Flexible(
                    flex: 1,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: AtelierColors.tealSoftFor(isDark),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '+${lesson.rewardXP} XP',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AtelierColors.tealAccent(isDark),
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: AtelierColors.copperSoftFor(isDark),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '+${lesson.rewardCoins} coin',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AtelierColors.copperFor(isDark),
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: actionBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(actionIcon, size: 14, color: actionTextColor),
                          const SizedBox(width: 4),
                          Text(
                            actionText,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: actionTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/kids_shell_layout.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../shared/models/lesson_model.dart';
import '../../shared/widgets/glass_bottom_nav.dart';
import '../lessons/guest_local_lessons.dart';

/// Offline, deterministic step-by-step math explanations & worked examples
/// sourced strictly from the bundled curriculum (`guest_curriculum_v1.json`).
///
/// Zero generative AI, zero Gemini, zero external network requests.
class UstozPanelScreen extends StatefulWidget {
  const UstozPanelScreen({super.key});

  @override
  State<UstozPanelScreen> createState() => _UstozPanelScreenState();
}

class _UstozPanelScreenState extends State<UstozPanelScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _selectedGrade = 1;
  bool _loading = true;
  List<LessonModel> _lessons = const [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await GuestLocalLessons.ensureLoaded();
    if (!mounted) return;
    _refreshList();
  }

  void _refreshList() {
    final trimmed = _query.trim().toLowerCase();
    final modules = GuestLocalLessons.modulesForGrade(_selectedGrade);
    final collected = <LessonModel>[];
    for (final m in modules) {
      for (final lesson in GuestLocalLessons.lessonsForModule(m.id)) {
        if (trimmed.isEmpty) {
          collected.add(lesson);
        } else {
          final hay = [
            lesson.title,
            lesson.description,
            lesson.intro,
            lesson.miniExample,
          ].map((e) => (e ?? '').toLowerCase()).join(' ');
          if (hay.contains(trimmed)) {
            collected.add(lesson);
          }
        }
      }
    }
    setState(() {
      _lessons = collected;
      _loading = false;
    });
  }

  void _openExplanationSheet(LessonModel lesson) {
    final title = lesson.title.isNotEmpty ? lesson.title : 'Dars tushuntirishi';
    final intro = ((lesson.intro?.isNotEmpty == true ? lesson.intro : lesson.description) ?? '').trim();
    final miniExample = (lesson.miniExample ?? '').trim();
    final keyPoints = lesson.keyPoints
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final lessonId = lesson.id;
    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1538) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: colors.primary.withValues(alpha: isDark ? 0.30 : 0.14),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.muted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.school_rounded,
                            color: colors.primary,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: colors.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close_rounded, color: colors.muted),
                        ),
                      ],
                    ),
                    if (intro.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _StepCard(
                        stepNumber: 1,
                        title: 'Qisqa tushuntirish',
                        body: intro,
                        colors: colors,
                        isDark: isDark,
                      ),
                    ],
                    if (keyPoints.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _StepCard(
                        stepNumber: 2,
                        title: 'Asosiy qoidalar',
                        body: keyPoints.map((p) => '• $p').join('\n'),
                        colors: colors,
                        isDark: isDark,
                      ),
                    ],
                    if (miniExample.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _StepCard(
                        stepNumber: 3,
                        title: 'Tayyor misol',
                        body: miniExample,
                        colors: colors,
                        isDark: isDark,
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        if (lessonId.isNotEmpty)
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                context.push('/kids/lesson/$lessonId');
                              },
                              icon: const Icon(Icons.menu_book_rounded, size: 18),
                              label: const Text('Darsni ochish'),
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.primary,
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                        if (lessonId.isNotEmpty) const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              context.push('/kids/exercise');
                            },
                            icon: const Icon(Icons.calculate_rounded, size: 18),
                            label: const Text('Mashq qilish'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.primary,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);
    final bottomPad = KidsNavShellScope.of(context)
        ? GlassBottomNav.scrollBottomPadding(context, extra: 12)
        : 24.0;

    return Scaffold(
      backgroundColor:
          isDark ? LiquidGlassPalette.deepNight : LiquidGlassPalette.snowWhite,
      body: Stack(
        children: [
          NewYearBackground(isDark: isDark, seasonalOverride: true),
          SafeArea(
            bottom: !KidsNavShellScope.of(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              colors.primary,
                              LiquidGlassPalette.royalPurple,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.school_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ustoz',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: colors.ink,
                              ),
                            ),
                            Text(
                              'Oflayn bosqichma-bosqich tushuntirishlar',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => context.push('/kids/exercise'),
                        icon: const Icon(Icons.calculate_rounded, size: 18),
                        label: const Text('Mashqlar'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF231E46).withValues(alpha: 0.90)
                          : Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: colors.primary
                            .withValues(alpha: isDark ? 0.28 : 0.14),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) {
                        _query = v;
                        _refreshList();
                      },
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.ink,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Mavzu qidirish (masalan: qo‘shish, kasr)...',
                        hintStyle: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 13.5,
                          color: colors.muted,
                        ),
                        icon: Icon(Icons.search_rounded, color: colors.primary),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear_rounded,
                                    size: 18, color: colors.muted),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _query = '';
                                  _refreshList();
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: 11,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final grade = idx + 1;
                      final selected = grade == _selectedGrade;
                      return ChoiceChip(
                        label: Text('$grade-sinf'),
                        selected: selected,
                        onSelected: (_) {
                          _selectedGrade = grade;
                          _refreshList();
                        },
                        selectedColor: colors.primary,
                        labelStyle: TextStyle(
                          fontFamily: 'Nunito',
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : colors.ink,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _lessons.isEmpty
                          ? Center(
                              child: Text(
                                'Mos mavzu topilmadi.',
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: colors.muted,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: EdgeInsets.fromLTRB(
                                  16, 4, 16, bottomPad),
                              physics: const BouncingScrollPhysics(),
                              itemCount: _lessons.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final lesson = _lessons[i];
                                final title = lesson.title.isNotEmpty
                                    ? lesson.title
                                    : 'Mavzu';
                                final desc = lesson.description.isNotEmpty
                                    ? lesson.description
                                    : (lesson.intro ?? '');
                                return LiquidGlassCard(
                                  onTap: () => _openExplanationSheet(lesson),
                                  borderRadius: 20,
                                  blurSigma: 14,
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: colors.primary
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          Icons.lightbulb_outline_rounded,
                                          color: colors.primary,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'Nunito',
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w900,
                                                color: colors.ink,
                                              ),
                                            ),
                                            if (desc.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                desc,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Nunito',
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: colors.muted,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: colors.muted,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final int stepNumber;
  final String title;
  final String body;
  final AppThemeColors colors;
  final bool isDark;

  const _StepCard({
    required this.stepNumber,
    required this.title,
    required this.body,
    required this.colors,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF251F4C).withValues(alpha: 0.78)
            : const Color(0xFFF6F4FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.primary.withValues(alpha: isDark ? 0.25 : 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: colors.primary,
                child: Text(
                  '$stepNumber',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: colors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colors.ink.withValues(alpha: 0.88),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

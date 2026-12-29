import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/theme/games_pro_theme.dart';
import 'locked_lesson_card.dart';

/// Module container with circular progress, chips (darslar soni, vaqt, daraja),
/// and smooth AnimatedSize expanding/collapsing.
class ModuleCard extends StatefulWidget {
  final Map<String, dynamic> module;
  final bool isLocked;
  final void Function(Map<String, dynamic> lesson) onLessonTap;

  const ModuleCard({
    super.key,
    required this.module,
    required this.isLocked,
    required this.onLessonTap,
  });

  @override
  State<ModuleCard> createState() => _ModuleCardState();
}

class _ModuleCardState extends State<ModuleCard> {
  bool _isExpanded = true;

  Color _getDifficultyColor(String diff) {
    final lower = diff.toLowerCase();
    if (lower.contains('oson')) return const Color(0xFF059669);
    if (lower.contains('o‘rta') || lower.contains('orta')) return const Color(0xFFD97706);
    return const Color(0xFFDC2626); // Qiyin / Ilg'or / Ekspert
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;

    final title = widget.module['title'] as String? ?? '';
    final desc = widget.module['description'] as String? ?? '';
    final lessonsCount = widget.module['lessonsCount'] as int? ?? 4;
    final durationMinutes = widget.module['durationMinutes'] as int? ?? 60;
    final difficulty = widget.module['difficulty'] as String? ?? 'O‘rta';
    final progressPercent = widget.module['progressPercent'] as int? ?? (widget.isLocked ? 0 : 25);
    final List<dynamic> lessons = widget.module['lessons'] as List<dynamic>? ?? [];

    final diffColor = _getDifficultyColor(difficulty);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AtelierColors.card(isDark),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AtelierColors.border(isDark), width: 1.1),
        boxShadow: AtelierColors.cardShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScaleTap(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            scaleDown: 0.99,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(
                          value: widget.isLocked ? 0.0 : (progressPercent / 100.0),
                          strokeWidth: 3.5,
                          backgroundColor: AtelierColors.border(isDark),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            widget.isLocked
                                ? AtelierColors.muted(isDark)
                                : AtelierColors.tealAccent(isDark),
                          ),
                        ),
                      ),
                      if (widget.isLocked)
                        Icon(
                          Icons.lock_rounded,
                          size: 18,
                          color: AtelierColors.copperFor(isDark),
                        )
                      else
                        Text(
                          '$progressPercent%',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: AtelierColors.ink(isDark),
                            fontFamily: 'Nunito',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color: AtelierColors.ink(isDark),
                            letterSpacing: -0.2,
                            fontFamily: 'Nunito',
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          desc,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AtelierColors.muted(isDark),
                            fontFamily: 'Nunito',
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: [
                            _buildMetaChip(
                              '$lessonsCount ta dars',
                              AtelierColors.tealSoftFor(isDark),
                              AtelierColors.tealAccent(isDark),
                            ),
                            _buildMetaChip(
                              '$durationMinutes daqiqa',
                              AtelierColors.tint(isDark),
                              AtelierColors.muted(isDark),
                            ),
                            _buildMetaChip(
                              difficulty,
                              diffColor.withValues(alpha: 0.14),
                              diffColor,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _isExpanded ? 0.0 : 0.5,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(
                      Icons.keyboard_arrow_up_rounded,
                      color: AtelierColors.muted(isDark),
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            child: _isExpanded
                ? Column(
                    children: [
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: AtelierColors.border(isDark),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                        child: Column(
                          children: lessons.map((l) {
                            final lessonMap =
                                Map<String, dynamic>.from(l as Map);
                            return LockedLessonCard(
                              lesson: lessonMap,
                              isLocked: widget.isLocked,
                              onTap: () => widget.onLessonTap(lessonMap),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip(String label, Color bg, Color textCol) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: textCol,
          fontFamily: 'Nunito',
        ),
      ),
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/theme/games_pro_theme.dart';

/// Dars qatori: chapda raqam kvadrat (01, 02...), nom (2 qator gacha),
/// ostida vaqt va "Qulflangan"/"Ochiq" chip, o'ngda dumaloq tugma: qulf (sariq) yoki play (binafsha).
class LockedLessonCard extends StatelessWidget {
  final Map<String, dynamic> lesson;
  final bool isLocked;
  final VoidCallback onTap;

  const LockedLessonCard({
    super.key,
    required this.lesson,
    required this.isLocked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;

    final orderNumber = lesson['orderNumber'] as String? ?? '01';
    final title = lesson['title'] as String? ?? '';
    final duration = lesson['duration'] as String? ?? '20 daqiqa';
    final status = lesson['status'] as String? ?? (isLocked ? 'Qulflangan' : 'Ochiq');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ScaleTap(
        onTap: onTap,
        scaleDown: 0.98,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1F2B) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isLocked
                  ? (isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFE2E5EF))
                  : const Color(0xFF7C3AED).withValues(alpha: 0.3),
              width: 1.0,
            ),
            boxShadow: GamesProTheme.softShadow(isDark),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Row(
                    children: [
                      // Chapda raqam kvadrat (01, 02...)
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isLocked
                              ? (isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9))
                              : const Color(0xFF7C3AED).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isLocked
                                ? Colors.transparent
                                : const Color(0xFF7C3AED).withValues(alpha: 0.25),
                            width: 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          orderNumber,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: isLocked
                                ? GamesProTheme.textMuted(isDark)
                                : const Color(0xFF7C3AED),
                            fontFamily: 'Nunito',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Dars nomi va vaqt + status chip
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: GamesProTheme.textInk(isDark),
                                height: 1.25,
                                fontFamily: 'Nunito',
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 12,
                                    color: GamesProTheme.textMuted(isDark),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    duration,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: GamesProTheme.textMuted(isDark),
                                      fontFamily: 'Nunito',
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isLocked
                                          ? (isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9))
                                          : const Color(0xFF10B981).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: isLocked
                                            ? GamesProTheme.textMuted(isDark)
                                            : const Color(0xFF059669),
                                        fontFamily: 'Nunito',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // O'ngda dumaloq tugma: qulf (sariq) yoki play (binafsha)
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isLocked
                              ? const Color(0xFFFEF3C7)
                              : const Color(0xFF7C3AED),
                          shape: BoxShape.circle,
                          boxShadow: isLocked
                              ? null
                              : GamesProTheme.glowShadow(const Color(0xFF7C3AED), opacity: 0.3, blur: 8),
                        ),
                        child: Icon(
                          isLocked ? Icons.lock_rounded : Icons.play_arrow_rounded,
                          size: 17,
                          color: isLocked ? const Color(0xFFD97706) : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                // Yengil xiralashtirish (blur overlay) agar qulflangan bo'lsa
                if (isLocked)
                  Positioned.fill(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 0.4, sigmaY: 0.4),
                      child: Container(color: Colors.transparent),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

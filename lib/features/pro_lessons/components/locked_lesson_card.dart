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
            color: AtelierColors.card(isDark),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isLocked
                  ? AtelierColors.border(isDark)
                  : AtelierColors.teal.withValues(alpha: 0.35),
              width: isLocked ? 1.0 : 1.3,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isLocked
                          ? AtelierColors.tint(isDark)
                          : AtelierColors.tealSoftFor(isDark),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      orderNumber,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: isLocked
                            ? AtelierColors.muted(isDark)
                            : AtelierColors.tealAccent(isDark),
                        fontFamily: 'Nunito',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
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
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AtelierColors.ink(isDark),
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
                                color: AtelierColors.muted(isDark),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                duration,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AtelierColors.muted(isDark),
                                  fontFamily: 'Nunito',
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isLocked
                                      ? AtelierColors.tint(isDark)
                                      : AtelierColors.tealSoftFor(isDark),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: isLocked
                                        ? AtelierColors.muted(isDark)
                                        : AtelierColors.tealAccent(isDark),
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
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isLocked
                          ? AtelierColors.tint(isDark)
                          : AtelierColors.teal,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isLocked
                          ? Icons.lock_outline_rounded
                          : Icons.play_arrow_rounded,
                      size: 18,
                      color:
                          isLocked ? AtelierColors.muted(isDark) : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

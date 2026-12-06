import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';

class ResultHeader extends StatelessWidget {
  final int percent;
  final int correctCount;
  final int totalCount;
  final bool isPassed;

  const ResultHeader({
    super.key,
    required this.percent,
    required this.correctCount,
    required this.totalCount,
    required this.isPassed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeColors.of(context);
    final ringColors = isPassed
        ? [AppColors.resultSuccess, AppColors.resultSuccess.withOpacity(0.72)]
        : [AppColors.resultDanger, AppColors.resultOrange];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppThemeMetrics.resultCardPadding),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(AppThemeMetrics.resultCardRadius),
        border: Border.all(color: theme.border),
        boxShadow: [
          BoxShadow(
            color: theme.primary.withOpacity(theme.isDark ? 0.12 : 0.06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: (percent / 100).clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, progress, _) {
              return SizedBox.square(
                dimension: AppThemeMetrics.resultRingSize,
                child: CustomPaint(
                  painter: _ResultRingPainter(
                    progress: progress,
                    trackColor: theme.border.withOpacity(0.78),
                    gradientColors: ringColors,
                    markerColor: theme.card,
                    thresholdColor: theme.muted,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$percent%',
                          style: AppTextStyles.resultScore.copyWith(
                            color: isPassed
                                ? AppColors.resultSuccess
                                : AppColors.resultDanger,
                          ),
                        ),
                        Text(
                          '$correctCount / $totalCount',
                          style: AppTextStyles.resultCaption.copyWith(
                            color: theme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppThemeMetrics.resultSectionGap),
          Text(
            isPassed ? 'Tabriklaymiz! 🎉' : 'Yana bir urinib ko‘ring 💪',
            textAlign: TextAlign.center,
            style: AppTextStyles.resultHeadline.copyWith(color: theme.ink),
          ),
          const SizedBox(height: AppThemeMetrics.resultTightGap),
          Text(
            isPassed
                ? 'Ajoyib natija! Keyingi dars sizni kutmoqda.'
                : 'O‘tish uchun kamida 60% natija kerak. Yana urinib ko‘ring!',
            textAlign: TextAlign.center,
            style: AppTextStyles.resultBody.copyWith(color: theme.muted),
          ),
        ],
      ),
    );
  }
}

class _ResultRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final List<Color> gradientColors;
  final Color markerColor;
  final Color thresholdColor;

  const _ResultRingPainter({
    required this.progress,
    required this.trackColor,
    required this.gradientColors,
    required this.markerColor,
    required this.thresholdColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - AppThemeMetrics.resultRingInset;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const strokeWidth = AppThemeMetrics.resultRingStroke;
    const startAngle = -math.pi / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, startAngle, math.pi * 2, false, trackPaint);

    final progressPaint = Paint()
      ..shader = LinearGradient(
        colors: gradientColors,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    if (progress > 0) {
      canvas.drawArc(
          rect, startAngle, math.pi * 2 * progress, false, progressPaint);
    }

    const threshold = 0.6;
    final markerAngle = startAngle + math.pi * 2 * threshold;
    final inner = Offset(
      center.dx + math.cos(markerAngle) * (radius - strokeWidth / 2 - 2),
      center.dy + math.sin(markerAngle) * (radius - strokeWidth / 2 - 2),
    );
    final outer = Offset(
      center.dx +
          math.cos(markerAngle) *
              (radius + AppThemeMetrics.resultRingMarkerExtent),
      center.dy +
          math.sin(markerAngle) *
              (radius + AppThemeMetrics.resultRingMarkerExtent),
    );
    canvas.drawLine(
      inner,
      outer,
      Paint()
        ..color = markerColor
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      inner,
      outer,
      Paint()
        ..color = thresholdColor.withOpacity(0.82)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ResultRingPainter oldDelegate) {
    return progress != oldDelegate.progress ||
        trackColor != oldDelegate.trackColor ||
        markerColor != oldDelegate.markerColor ||
        thresholdColor != oldDelegate.thresholdColor ||
        !listEquals(gradientColors, oldDelegate.gradientColors);
  }
}

class ResultStatsRow extends StatelessWidget {
  final int correctCount;
  final int incorrectCount;

  const ResultStatsRow({
    super.key,
    required this.correctCount,
    required this.incorrectCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeColors.of(context);
    return Row(
      children: [
        Expanded(
          child: _ResultStatCard(
            icon: Icons.check_circle_rounded,
            value: correctCount,
            label: 'To‘g‘ri javob',
            accent: AppColors.resultSuccess,
            theme: theme,
          ),
        ),
        const SizedBox(width: AppThemeMetrics.resultSectionGap),
        Expanded(
          child: _ResultStatCard(
            icon: Icons.cancel_rounded,
            value: incorrectCount,
            label: 'Noto‘g‘ri javob',
            accent: AppColors.resultDanger,
            theme: theme,
          ),
        ),
      ],
    );
  }
}

class _ResultStatCard extends StatelessWidget {
  final IconData icon;
  final int value;
  final String label;
  final Color accent;
  final AppThemeColors theme;

  const _ResultStatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.accent,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints:
          const BoxConstraints(minHeight: AppThemeMetrics.resultStatMinHeight),
      padding: const EdgeInsets.all(AppThemeMetrics.resultCardInset),
      decoration: BoxDecoration(
        color: Color.lerp(theme.card, accent, theme.isDark ? 0.15 : 0.07),
        borderRadius:
            BorderRadius.circular(AppThemeMetrics.resultControlRadius),
        border:
            Border.all(color: accent.withOpacity(theme.isDark ? 0.35 : 0.22)),
      ),
      child: Row(
        children: [
          Icon(icon, size: AppThemeMetrics.resultIconMedium, color: accent),
          const SizedBox(width: AppThemeMetrics.resultInlineGap),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value',
                  style:
                      AppTextStyles.resultStatValue.copyWith(color: theme.ink),
                ),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.resultStatLabel
                      .copyWith(color: theme.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class XpCard extends StatelessWidget {
  final int xpAwarded;
  final int coinsAwarded;
  final bool isPassed;

  const XpCard({
    super.key,
    required this.xpAwarded,
    required this.coinsAwarded,
    required this.isPassed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeColors.of(context);
    final accent = theme.primary;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppThemeMetrics.resultCardRadius),
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppThemeMetrics.resultCardPadding),
            decoration: BoxDecoration(
              color: Color.lerp(theme.card, accent, theme.isDark ? 0.14 : 0.07),
              borderRadius:
                  BorderRadius.circular(AppThemeMetrics.resultCardRadius),
              border: Border.all(color: accent.withOpacity(0.24)),
              boxShadow: isPassed
                  ? [
                      BoxShadow(
                        color: AppColors.resultSuccess.withOpacity(0.12),
                        blurRadius: 20,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.bolt_rounded,
                  color: accent,
                  size: AppThemeMetrics.resultIconLarge,
                ),
                const SizedBox(width: AppThemeMetrics.resultInlineGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '+$xpAwarded XP',
                        style: AppTextStyles.resultXpValue.copyWith(
                          color: accent,
                        ),
                      ),
                      if (coinsAwarded > 0)
                        Text(
                          '+$coinsAwarded tanga',
                          style: AppTextStyles.resultCaption.copyWith(
                            color: theme.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (isPassed)
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: theme.gold,
                    size: AppThemeMetrics.resultIconMedium,
                  ),
              ],
            ),
          ),
          if (isPassed) ...[
            Positioned(
              top: 9,
              right: 48,
              child: _RewardSparkle(
                color: theme.gold,
                size: AppThemeMetrics.resultCardInset,
              ),
            ),
            Positioned(
              bottom: 10,
              right: 20,
              child: _RewardSparkle(
                color: accent,
                size: AppThemeMetrics.resultTightGap,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RewardSparkle extends StatelessWidget {
  final Color color;
  final double size;

  const _RewardSparkle({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.55, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeInOut,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.scale(scale: value, child: child),
      ),
      child: Icon(Icons.auto_awesome_rounded, color: color, size: size),
    );
  }
}

class QuestionProgressChips extends StatelessWidget {
  final List<bool?> statuses;
  final ValueChanged<int> onSelected;

  const QuestionProgressChips({
    super.key,
    required this.statuses,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeColors.of(context);
    return SizedBox(
      height: AppThemeMetrics.resultProgressHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: statuses.length,
        separatorBuilder: (_, __) =>
            const SizedBox(width: AppThemeMetrics.resultInlineGap),
        itemBuilder: (context, index) {
          final status = statuses[index];
          final color = status == null
              ? theme.inactive
              : status
                  ? AppColors.resultSuccess
                  : AppColors.resultDanger;
          return Tooltip(
            message: 'Savol ${index + 1}',
            child: Material(
              color: Color.lerp(theme.card, color, theme.isDark ? 0.2 : 0.1),
              shape: CircleBorder(
                side: BorderSide(color: color.withOpacity(0.5)),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onSelected(index),
                child: SizedBox(
                  width: AppThemeMetrics.resultProgressChipSize,
                  height: AppThemeMetrics.resultProgressChipSize,
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: AppTextStyles.resultCaption.copyWith(
                        color: status == null ? theme.muted : color,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class QuestionReviewCard extends StatelessWidget {
  final int questionNumber;
  final String prompt;
  final List<String> options;
  final int selectedOptionIndex;
  final int correctOptionIndex;
  final bool isCorrect;
  final String explanation;

  const QuestionReviewCard({
    super.key,
    required this.questionNumber,
    required this.prompt,
    required this.options,
    required this.selectedOptionIndex,
    required this.correctOptionIndex,
    required this.isCorrect,
    required this.explanation,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeColors.of(context);
    final accent = isCorrect ? AppColors.resultSuccess : AppColors.resultDanger;

    return Material(
      color: theme.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppThemeMetrics.resultCardRadius),
        side: BorderSide(color: accent.withOpacity(theme.isDark ? 0.45 : 0.25)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey('question-review-$questionNumber'),
          initiallyExpanded: !isCorrect,
          maintainState: true,
          tilePadding: const EdgeInsets.symmetric(
            horizontal: AppThemeMetrics.resultPagePadding,
            vertical: AppThemeMetrics.resultTightGap,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppThemeMetrics.resultPagePadding,
            0,
            AppThemeMetrics.resultPagePadding,
            AppThemeMetrics.resultPagePadding,
          ),
          iconColor: theme.primary,
          collapsedIconColor: theme.muted,
          leading: Icon(
            isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: accent,
          ),
          title: Text(
            '$questionNumber. $prompt',
            style: AppTextStyles.resultQuestion.copyWith(color: theme.ink),
          ),
          children: [
            for (var index = 0; index < options.length; index++)
              _buildOption(theme, index),
            if (explanation.trim().isNotEmpty) ...[
              const SizedBox(height: AppThemeMetrics.resultTightGap),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppThemeMetrics.resultCardInset),
                decoration: BoxDecoration(
                  color: theme.isDark
                      ? AppColors.resultExplanationDark
                      : AppColors.resultExplanation,
                  borderRadius: BorderRadius.circular(
                      AppThemeMetrics.resultControlRadius),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_rounded,
                      size: AppThemeMetrics.resultIconSmall,
                      color: theme.isDark
                          ? AppColors.resultOrange
                          : AppColors.coinGoldDark,
                    ),
                    const SizedBox(width: AppThemeMetrics.resultInlineGap),
                    Expanded(
                      child: Text(
                        explanation,
                        style: AppTextStyles.resultBody.copyWith(
                          color: theme.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOption(AppThemeColors theme, int index) {
    final isSelected = selectedOptionIndex == index;
    final isAnswer = correctOptionIndex == index;
    final accent = isAnswer
        ? AppColors.resultSuccess
        : isSelected
            ? AppColors.resultDanger
            : theme.border;
    final fill = isAnswer || isSelected
        ? Color.lerp(theme.card, accent, theme.isDark ? 0.18 : 0.08)!
        : theme.field;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppThemeMetrics.resultTightGap),
      padding: const EdgeInsets.all(AppThemeMetrics.resultFieldInset),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppThemeMetrics.resultChipRadius),
        border: Border.all(
          color: (isAnswer || isSelected)
              ? accent.withOpacity(0.55)
              : theme.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isAnswer
                ? Icons.check_circle_rounded
                : isSelected
                    ? Icons.cancel_rounded
                    : Icons.circle_outlined,
            size: AppThemeMetrics.resultIconSmall,
            color: isAnswer || isSelected ? accent : theme.inactive,
          ),
          const SizedBox(width: AppThemeMetrics.resultInlineGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  options[index],
                  style: AppTextStyles.resultOption.copyWith(
                    color: isAnswer || isSelected ? accent : theme.ink,
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(height: AppThemeMetrics.resultTightGap / 2),
                  Text(
                    'Sizning javobingiz',
                    style: AppTextStyles.resultCaption.copyWith(color: accent),
                  ),
                ],
                if (isAnswer && !isSelected) ...[
                  const SizedBox(height: AppThemeMetrics.resultTightGap / 2),
                  Text(
                    'To‘g‘ri javob',
                    style: AppTextStyles.resultCaption.copyWith(color: accent),
                  ),
                ],
              ],
            ),
          ),
          if (isAnswer)
            Icon(
              Icons.verified_rounded,
              size: AppThemeMetrics.resultIconSmall,
              color: accent,
            ),
        ],
      ),
    );
  }
}

class ResultActionBar extends StatelessWidget {
  final bool resultSaved;
  final bool isSavingResult;
  final bool isPassed;
  final bool isResolvingNext;
  final bool courseFinished;
  final String? nextLessonTitle;
  final String? nextLessonId;
  final String? resolutionError;
  final VoidCallback onRetry;
  final VoidCallback? onRetrySave;
  final VoidCallback onBackToTopics;
  final VoidCallback? onNext;
  final VoidCallback? onResolveNext;

  const ResultActionBar({
    super.key,
    required this.resultSaved,
    required this.isSavingResult,
    required this.isPassed,
    required this.isResolvingNext,
    required this.courseFinished,
    required this.nextLessonTitle,
    required this.nextLessonId,
    required this.resolutionError,
    required this.onRetry,
    required this.onRetrySave,
    required this.onBackToTopics,
    required this.onNext,
    required this.onResolveNext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppThemeColors.of(context);
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(
          AppThemeMetrics.resultPagePadding,
          12,
          AppThemeMetrics.resultPagePadding,
          10,
        ),
        decoration: BoxDecoration(
          color: theme.card,
          border: Border(top: BorderSide(color: theme.border)),
          boxShadow: [
            BoxShadow(
              color: theme.ink.withOpacity(theme.isDark ? 0.18 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!resultSaved) ...[
              _AnimatedResultButton(
                label: isSavingResult
                    ? 'Natija saqlanmoqda…'
                    : 'Natijani qayta yuborish',
                icon: Icons.sync_rounded,
                gradient: AppColors.kidsPrimaryGradient,
                foregroundColor: Colors.white,
                isLoading: isSavingResult,
                onPressed: isSavingResult ? null : onRetrySave,
              ),
              const SizedBox(height: AppThemeMetrics.resultInlineGap),
              _AnimatedResultButton(
                label: 'Mavzularga qaytish',
                icon: Icons.list_alt_rounded,
                foregroundColor: theme.ink,
                backgroundColor: theme.card,
                borderColor: theme.border,
                onPressed: onBackToTopics,
              ),
            ] else if (isPassed) ...[
              if (resolutionError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    resolutionError!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.resultCaption.copyWith(
                      color: AppColors.resultDanger,
                    ),
                  ),
                ),
              _AnimatedResultButton(
                label: isResolvingNext
                    ? 'Keyingi dars aniqlanmoqda…'
                    : courseFinished
                        ? 'Kurs yakunlandi →'
                        : resolutionError != null
                            ? 'Keyingi darsni qayta tekshirish'
                            : nextLessonTitle ?? 'Keyingi mavzu →',
                detail: nextLessonId,
                icon: isResolvingNext
                    ? null
                    : courseFinished
                        ? Icons.emoji_events_rounded
                        : Icons.arrow_forward_rounded,
                gradient: AppColors.kidsPrimaryGradient,
                foregroundColor: Colors.white,
                isLoading: isResolvingNext,
                onPressed: isResolvingNext
                    ? null
                    : resolutionError != null
                        ? onResolveNext
                        : onNext,
              ),
              const SizedBox(height: AppThemeMetrics.resultInlineGap),
              _AnimatedResultButton(
                label: 'Mavzularga qaytish',
                icon: Icons.list_alt_rounded,
                foregroundColor: theme.ink,
                backgroundColor: theme.card,
                borderColor: theme.border,
                onPressed: onBackToTopics,
              ),
            ] else ...[
              _AnimatedResultButton(
                label: 'Qayta urinish',
                icon: Icons.refresh_rounded,
                gradient: AppColors.kidsPrimaryGradient,
                foregroundColor: Colors.white,
                onPressed: onRetry,
              ),
              const SizedBox(height: AppThemeMetrics.resultInlineGap),
              _AnimatedResultButton(
                label: 'Mavzularga qaytish',
                icon: Icons.list_alt_rounded,
                foregroundColor: theme.ink,
                backgroundColor: theme.card,
                borderColor: theme.border,
                onPressed: onBackToTopics,
              ),
              const SizedBox(height: AppThemeMetrics.resultInlineGap),
              _AnimatedResultButton(
                label: 'Keyingi mavzu →',
                detail: 'Testdan o‘tish kerak (60%)',
                icon: Icons.lock_rounded,
                foregroundColor: theme.muted,
                backgroundColor: theme.field,
                borderColor: theme.border,
                onPressed: null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnimatedResultButton extends StatefulWidget {
  final String label;
  final String? detail;
  final IconData? icon;
  final LinearGradient? gradient;
  final Color? backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final bool isLoading;
  final VoidCallback? onPressed;

  const _AnimatedResultButton({
    required this.label,
    required this.foregroundColor,
    required this.onPressed,
    this.detail,
    this.icon,
    this.gradient,
    this.backgroundColor,
    this.borderColor,
    this.isLoading = false,
  });

  @override
  State<_AnimatedResultButton> createState() => _AnimatedResultButtonState();
}

class _AnimatedResultButtonState extends State<_AnimatedResultButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _isPressed && widget.onPressed != null ? 0.97 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Material(
        color: widget.backgroundColor ?? Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(AppThemeMetrics.resultControlRadius),
          side: BorderSide(color: widget.borderColor ?? Colors.transparent),
        ),
        child: Ink(
          decoration: BoxDecoration(
            gradient: widget.onPressed == null ? null : widget.gradient,
            color: widget.gradient == null ? widget.backgroundColor : null,
            borderRadius:
                BorderRadius.circular(AppThemeMetrics.resultControlRadius),
            border: widget.borderColor == null
                ? null
                : Border.all(color: widget.borderColor!),
          ),
          child: InkWell(
            borderRadius:
                BorderRadius.circular(AppThemeMetrics.resultControlRadius),
            onTapDown: widget.onPressed == null
                ? null
                : (_) => setState(() => _isPressed = true),
            onTapCancel: () => setState(() => _isPressed = false),
            onTap: widget.onPressed == null
                ? null
                : () {
                    setState(() => _isPressed = false);
                    HapticFeedback.selectionClick();
                    widget.onPressed!();
                  },
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppThemeMetrics.resultButtonHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppThemeMetrics.resultPagePadding,
                  vertical: AppThemeMetrics.resultTightGap + 3,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.isLoading)
                      SizedBox(
                        width: AppThemeMetrics.resultIconSmall,
                        height: AppThemeMetrics.resultIconSmall,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: widget.foregroundColor,
                        ),
                      )
                    else if (widget.icon != null)
                      Icon(
                        widget.icon,
                        size: AppThemeMetrics.resultIconSmall,
                        color: widget.foregroundColor,
                      ),
                    if (widget.icon != null || widget.isLoading)
                      const SizedBox(width: AppThemeMetrics.resultInlineGap),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.label,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.resultActionCompact.copyWith(
                              color: widget.foregroundColor,
                            ),
                          ),
                          if (widget.detail != null) ...[
                            const SizedBox(
                              height: AppThemeMetrics.resultTightGap / 3,
                            ),
                            Text(
                              widget.detail!,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.resultCaption.copyWith(
                                color: widget.foregroundColor.withOpacity(0.82),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ResultStaggeredItem extends StatefulWidget {
  final int index;
  final Widget child;

  const ResultStaggeredItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<ResultStaggeredItem> createState() => _ResultStaggeredItemState();
}

class _ResultStaggeredItemState extends State<ResultStaggeredItem> {
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _scheduleEntrance();
  }

  @override
  void didUpdateWidget(covariant ResultStaggeredItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _timer?.cancel();
      _visible = false;
      _scheduleEntrance();
    }
  }

  void _scheduleEntrance() {
    _timer = Timer(Duration(milliseconds: widget.index * 60), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: _visible ? 1 : 0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: widget.child,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}

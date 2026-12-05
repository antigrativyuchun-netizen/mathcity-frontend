import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Unified plan tier badge across Home, Profile, AI Ustoz, Tariflar & Leaderboard.
class PlanBadge extends StatefulWidget {
  final String plan; // 'FREE' | 'PRO' | 'MAX'
  final bool compact;
  final bool showFree;
  final bool animate;
  final VoidCallback? onTap;

  const PlanBadge({
    super.key,
    required this.plan,
    this.compact = false,
    this.showFree = false,
    this.animate = true,
    this.onTap,
  });

  @override
  State<PlanBadge> createState() => _PlanBadgeState();
}

class _PlanBadgeState extends State<PlanBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.plan.toUpperCase() == 'MAX' && widget.animate) {
      _shimmerController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PlanBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldAnimate = widget.plan.toUpperCase() == 'MAX' && widget.animate;
    if (shouldAnimate && !_shimmerController.isAnimating) {
      _shimmerController.repeat();
    } else if (!shouldAnimate && _shimmerController.isAnimating) {
      _shimmerController.stop();
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalized = widget.plan.toUpperCase();
    final isMax = normalized == 'MAX';
    final isPro = normalized == 'PRO';

    if (!isMax && !isPro && !widget.showFree) {
      return const SizedBox.shrink();
    }

    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final horizontalPad = widget.compact ? 8.0 : 11.0;
    final verticalPad = widget.compact ? 3.5 : 5.5;
    final fontSize = widget.compact ? 10.5 : 12.0;
    final iconSize = widget.compact ? 12.0 : 14.0;

    final List<Color> gradientColors = isMax
        ? const [Color(0xFF6D28D9), Color(0xFF9333EA), Color(0xFFEC4899)]
        : isPro
            ? const [Color(0xFFF59E0B), Color(0xFFFBBF24), Color(0xFFD97706)]
            : const [Color(0xFF64748B), Color(0xFF475569)];

    final Color textColor = isPro ? const Color(0xFF1E1B18) : Colors.white;
    final IconData iconData = isMax
        ? Icons.workspace_premium_rounded
        : (isPro ? Icons.bolt_rounded : Icons.person_outline_rounded);

    Widget badgeBody = AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, child) {
        final t = disableAnim || !isMax ? 0.0 : _shimmerController.value;
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPad,
            vertical: verticalPad,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              begin: Alignment(-1.4 + t * 2.4, -0.4),
              end: Alignment(0.6 + t * 2.4, 0.8),
              colors: gradientColors,
            ),
            border: Border.all(
              color: isMax
                  ? Colors.white.withValues(alpha: 0.48)
                  : (isPro
                      ? Colors.white.withValues(alpha: 0.55)
                      : Colors.white.withValues(alpha: 0.25)),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: (isMax
                        ? const Color(0xFFEC4899)
                        : (isPro
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF64748B)))
                    .withValues(alpha: isMax ? 0.38 : 0.26),
                blurRadius: widget.compact ? 7 : 11,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: child,
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconData, size: iconSize, color: textColor),
          SizedBox(width: widget.compact ? 3 : 4),
          Text(
            normalized,
            style: TextStyle(
              color: textColor,
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
              height: 1.0,
            ),
          ),
        ],
      ),
    );

    if (widget.onTap == null) return badgeBody;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32, minWidth: 44),
          child: Center(widthFactor: 1, heightFactor: 1, child: badgeBody),
        ),
      ),
    );
  }
}

/// Active/Free plan summary card with expiry date, remaining days progress bar,
/// and 3-day/1-day expiry warning banner.
class PlanStatusCard extends StatelessWidget {
  final String plan; // 'FREE' | 'PRO' | 'MAX'
  final String? planName;
  final String? expiresAt;
  final int daysRemaining;
  final int totalDays;
  final String? warningMessage;
  final VoidCallback? onManageTap;
  final VoidCallback? onUpgradeTap;
  final bool isDark;

  const PlanStatusCard({
    super.key,
    required this.plan,
    this.planName,
    this.expiresAt,
    this.daysRemaining = 0,
    this.totalDays = 30,
    this.warningMessage,
    this.onManageTap,
    this.onUpgradeTap,
    this.isDark = false,
  });

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return 'Faol';
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return raw;
    const months = [
      'yanvar',
      'fevral',
      'mart',
      'aprel',
      'may',
      'iyun',
      'iyul',
      'avgust',
      'sentabr',
      'oktabr',
      'noyabr',
      'dekabr',
    ];
    return '${parsed.day}-${months[parsed.month - 1]}, ${parsed.year}';
  }

  @override
  Widget build(BuildContext context) {
    final normalized = plan.toUpperCase();
    final isMax = normalized == 'MAX';
    final isPro = normalized == 'PRO';

    if (!isMax && !isPro) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: isDark ? const Color(0xFF171C36) : Colors.white,
          border: Border.all(
            color: isDark ? const Color(0xFF2B3258) : const Color(0xFFE4E7F5),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const PlanBadge(plan: 'FREE', showFree: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bepul tarif faol',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF141838),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Kuniga 5 ta AI savol va 1x Coin/XP mukofoti. Pro yoki Max bilan imkoniyatlarni oshiring!',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.72)
                    : const Color(0xFF5C6286),
              ),
            ),
            if (onUpgradeTap != null) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: onUpgradeTap,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text(
                    'Pro yoki Max ga o‘tish',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5B4CF0),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    final titleTag = isMax ? 'MAX FAOL' : 'PRO FAOL';
    final headline = isMax ? 'MathCity Max faol' : 'MathCity Pro faol';
    final btnText =
        isMax ? 'Max obunani boshqarish' : 'Pro obunani boshqarish';
    final safeTotal = totalDays <= 0 ? 30 : totalDays;
    final progress = (daysRemaining / safeTotal).clamp(0.05, 1.0);
    final dateText = _formatDate(expiresAt);

    final gradientColors = isMax
        ? const [Color(0xFF4C1D95), Color(0xFF7C3AED), Color(0xFFDB2777)]
        : const [Color(0xFF3730A3), Color(0xFF5B4CF0), Color(0xFFF59E0B)];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isMax ? 0.35 : 0.28),
        ),
        boxShadow: [
          BoxShadow(
            color: (isMax ? const Color(0xFF9333EA) : const Color(0xFF5B4CF0))
                .withValues(alpha: 0.34),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isMax
                          ? Icons.workspace_premium_rounded
                          : Icons.bolt_rounded,
                      color: isMax
                          ? const Color(0xFFFDE047)
                          : const Color(0xFFFDE68A),
                      size: 14,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      titleTag,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              PlanBadge(plan: normalized, compact: true),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            headline,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tugash sanasi: $dateText ($daysRemaining kun qoldi)',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(
                isMax ? const Color(0xFFFDE047) : const Color(0xFFFCD34D),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isMax
                    ? 'Cheksiz AI Ustoz · 5x Coin va XP'
                    : 'Kuniga 50 AI savol · 2x Coin va XP',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '$daysRemaining kun',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (warningMessage != null && warningMessage!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFB45309),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      warningMessage!,
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (onManageTap != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: onManageTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: isMax
                      ? const Color(0xFF7C3AED)
                      : const Color(0xFF4338CA),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  btnText,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact circular progress indicator for AI Ustoz daily quota ("3/5", "42/50", "∞").
class AiLimitIndicator extends StatelessWidget {
  final int used;
  final int limit;
  final bool isUnlimited;
  final String plan;
  final VoidCallback? onTap;
  final bool isDark;

  const AiLimitIndicator({
    super.key,
    required this.used,
    required this.limit,
    this.isUnlimited = false,
    this.plan = 'FREE',
    this.onTap,
    this.isDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final safeLimit = limit <= 0 ? 5 : limit;
    final ratio = isUnlimited ? 1.0 : (used / safeLimit).clamp(0.0, 1.0);
    final exhausted = !isUnlimited && used >= safeLimit;
    final nearLimit = !isUnlimited && !exhausted && ratio >= 0.8;

    final Color accentColor = isUnlimited
        ? const Color(0xFFEC4899)
        : exhausted
            ? const Color(0xFFEF4444)
            : (nearLimit
                ? const Color(0xFFF59E0B)
                : const Color(0xFF10B981));

    final label = isUnlimited ? '∞' : '$used/$safeLimit';

    final widgetBody = Container(
      constraints: const BoxConstraints(minHeight: 36, minWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? accentColor.withValues(alpha: 0.16)
            : accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.42),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              value: isUnlimited ? 1.0 : ratio,
              strokeWidth: 2.6,
              backgroundColor: accentColor.withValues(alpha: 0.22),
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: isDark ? Colors.white : const Color(0xFF1E1B4B),
              fontSize: isUnlimited ? 15 : 12,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return widgetBody;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: widgetBody,
      ),
    );
  }
}

/// Shows an instant pop + confetti celebration overlay when a user upgrades to PRO or MAX.
void showPlanUpgradeCelebration(BuildContext context, String newPlan) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _PlanUpgradeCelebrationOverlay(
      newPlan: newPlan.toUpperCase(),
      reduceMotion: disableAnim,
      onFinish: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _PlanUpgradeCelebrationOverlay extends StatefulWidget {
  final String newPlan;
  final bool reduceMotion;
  final VoidCallback onFinish;

  const _PlanUpgradeCelebrationOverlay({
    required this.newPlan,
    required this.reduceMotion,
    required this.onFinish,
  });

  @override
  State<_PlanUpgradeCelebrationOverlay> createState() =>
      _PlanUpgradeCelebrationOverlayState();
}

class _PlanUpgradeCelebrationOverlayState
    extends State<_PlanUpgradeCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _autoDismiss;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.reduceMotion ? 10 : 1800),
    );
    _controller.forward();
    _autoDismiss = Timer(const Duration(milliseconds: 2500), widget.onFinish);
  }

  @override
  void dispose() {
    _autoDismiss?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMax = widget.newPlan == 'MAX';
    return IgnorePointer(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            if (!widget.reduceMotion)
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, __) => CustomPaint(
                    painter: _ConfettiPainter(
                      progress: _controller.value,
                      isMax: isMax,
                    ),
                  ),
                ),
              ),
            Align(
              alignment: const Alignment(0, -0.55),
              child: ScaleTransition(
                scale: CurvedAnimation(
                  parent: _controller,
                  curve: const Interval(0.0, 0.35, curve: Curves.elasticOut),
                ),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      colors: isMax
                          ? const [Color(0xFF6D28D9), Color(0xFFEC4899)]
                          : const [Color(0xFF4F46E5), Color(0xFFF59E0B)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (isMax
                                ? const Color(0xFFEC4899)
                                : const Color(0xFF5B4CF0))
                            .withValues(alpha: 0.45),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isMax
                            ? Icons.workspace_premium_rounded
                            : Icons.bolt_rounded,
                        color: const Color(0xFFFDE047),
                        size: 30,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isMax
                                  ? 'MathCity Max faollashtirildi!'
                                  : 'MathCity Pro faollashtirildi!',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isMax
                                  ? 'Cheksiz AI Ustoz va 5x Coin/XP ochildi'
                                  : 'Kuniga 50 AI savol va 2x Coin/XP ochildi',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final bool isMax;

  _ConfettiPainter({required this.progress, required this.isMax});

  @override
  void paint(Canvas canvas, Size size) {
    final palette = isMax
        ? const [
            Color(0xFFEC4899),
            Color(0xFFA855F7),
            Color(0xFFFDE047),
            Color(0xFF38BDF8),
            Colors.white,
          ]
        : const [
            Color(0xFFF59E0B),
            Color(0xFFFDE047),
            Color(0xFF6366F1),
            Color(0xFF10B981),
            Colors.white,
          ];
    final paint = Paint()..style = PaintingStyle.fill;
    final opacity = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    if (opacity <= 0.01) return;

    const count = 34;
    for (int i = 0; i < count; i++) {
      final seed = i * 137.5;
      final angle = (seed % 360) * math.pi / 180;
      final speed = 90 + (i % 7) * 42.0;
      final cx = size.width * 0.5 + math.cos(angle) * speed * progress * 1.4;
      final cy = size.height * 0.28 +
          math.sin(angle) * speed * progress +
          260 * progress * progress;
      paint.color = palette[i % palette.length].withValues(alpha: opacity);
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(progress * 6.0 + i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -2.5, 8, 5),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

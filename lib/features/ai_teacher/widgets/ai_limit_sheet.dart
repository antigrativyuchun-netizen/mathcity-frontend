import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Shows the daily AI Ustoz quota exhaustion bottom sheet with a live
/// countdown timer until Asia/Tashkent midnight (00:00) and plan upgrade CTA.
/// For MAX plan, quota is unlimited so this sheet is never shown as exhausted.
Future<void> showAiLimitExhaustedBottomSheet({
  required BuildContext context,
  required String currentPlan, // 'FREE' | 'PRO' | 'MAX'
  required int limit,
  required bool isDark,
  VoidCallback? onUpgradeTap,
}) {
  final upperPlan = currentPlan.toUpperCase();
  if (upperPlan == 'MAX') {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('AI Ustoz Max — Cheksiz foydalanish (∞)'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
    return Future.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _AiLimitExhaustedSheetContent(
      currentPlan: upperPlan,
      limit: limit,
      isDark: isDark,
      onUpgradeTap: onUpgradeTap,
    ),
  );
}

class _AiLimitExhaustedSheetContent extends StatefulWidget {
  final String currentPlan;
  final int limit;
  final bool isDark;
  final VoidCallback? onUpgradeTap;

  const _AiLimitExhaustedSheetContent({
    required this.currentPlan,
    required this.limit,
    required this.isDark,
    this.onUpgradeTap,
  });

  @override
  State<_AiLimitExhaustedSheetContent> createState() =>
      _AiLimitExhaustedSheetContentState();
}

class _AiLimitExhaustedSheetContentState
    extends State<_AiLimitExhaustedSheetContent> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _timeUntilTashkentMidnight();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _remaining = _timeUntilTashkentMidnight();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Duration _timeUntilTashkentMidnight() {
    final tashNow = DateTime.now().toUtc().add(const Duration(hours: 5));
    final nextMidnight =
        DateTime.utc(tashNow.year, tashNow.month, tashNow.day + 1);
    final diff = nextMidnight.difference(tashNow);
    return diff.isNegative ? Duration.zero : diff;
  }

  String _formatCountdown(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.isDark ? const Color(0xFF151933) : Colors.white;
    final textPrimary =
        widget.isDark ? const Color(0xFFEEF0FF) : const Color(0xFF141838);
    final textSecondary =
        widget.isDark ? const Color(0xFF94A3B8) : const Color(0xFF5C6286);
    final isFree = widget.currentPlan == 'FREE';
    final isPro = widget.currentPlan == 'PRO';

    final ctaText = isPro ? "Max'ga o'tish" : 'Pro/Max ga o‘tish';
    final ctaRoute = isPro ? '/kids/pro?plan=MAX' : '/kids/pro';
    final bodyMessage = isPro
        ? "Bugungi ${widget.limit} ta limit tugadi. Ertaga yangilanadi yoki Max'ga o'ting"
        : 'Bugungi ${widget.limit} ta AI savol limitingiz tugadi. Limit ertaga 00:00 da yangilanadi.';

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: textSecondary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEF4444), Color(0xFFF59E0B)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.hourglass_bottom_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Bugungi limit tugadi',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                bodyMessage,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF5B4CF0).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF5B4CF0).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.timer_outlined,
                        color: Color(0xFF5B4CF0), size: 18),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Yangilanishgacha: ${_formatCountdown(_remaining)}',
                          style: const TextStyle(
                            color: Color(0xFF5B4CF0),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (isFree || isPro)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      if (widget.onUpgradeTap != null) {
                        widget.onUpgradeTap!();
                      } else {
                        context.push(ctaRoute);
                      }
                    },
                    icon: const Icon(Icons.workspace_premium_rounded, size: 20),
                    label: Text(
                      ctaText,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isPro
                          ? const Color(0xFF7C3AED)
                          : const Color(0xFF5B4CF0),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Yopish',
                    style: TextStyle(
                      color: textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

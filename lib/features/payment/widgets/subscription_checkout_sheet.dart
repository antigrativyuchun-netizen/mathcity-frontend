import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/billing/play_billing_service.dart';
import '../../../shared/providers/student_provider.dart';

/// Minimalist, Light/Dark & tablet-responsive Google Play subscription checkout sheet.
/// - Displays ONLY Play Store localized pricing (or unavailable state).
/// - Clearly shows first-payment offer vs recurring renewal price, auto-renewal,
///   parental consent notice, and legal links with zero manipulative urgency timers.
class SubscriptionCheckoutSheet extends ConsumerWidget {
  final String planId;
  final String planTitle;
  final bool isYearly;
  final bool isUpgradeFromPro;

  const SubscriptionCheckoutSheet({
    super.key,
    required this.planId,
    required this.planTitle,
    required this.isYearly,
    this.isUpgradeFromPro = false,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String planId,
    required String planTitle,
    required bool isYearly,
    bool isUpgradeFromPro = false,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SubscriptionCheckoutSheet(
        planId: planId,
        planTitle: planTitle,
        isYearly: isYearly,
        isUpgradeFromPro: isUpgradeFromPro,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playState = ref.watch(playBillingProvider);
    final student = ref.watch(studentProvider).student;
    final offer = playState.offersByPlanId[planId];
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTabletOrDesktop = screenWidth >= 600;

    final currentPlan = (student?.plan ?? 'FREE').toUpperCase();
    final hasPaidSub = student?.isMax == true || student?.isPro == true;
    final isDuplicateSameTier = hasPaidSub &&
        ((currentPlan == 'MAX' && planId.startsWith('max_')) ||
            (currentPlan == 'PRO' && planId.startsWith('pro_')));
    final isDowngradeBlocked =
        currentPlan == 'MAX' && planId.startsWith('pro_');
    final canCheckout = offer != null &&
        offer.canPurchase &&
        !isDuplicateSameTier &&
        !isDowngradeBlocked &&
        !playState.isLoading;

    final now = DateTime.now();
    final nextRenewal = isYearly
        ? DateTime(now.year + 1, now.month, now.day)
        : now.add(const Duration(days: 30));
    final renewalDateText = DateFormat('dd.MM.yyyy').format(nextRenewal);

    final bgColors = isDark
        ? const [Color(0xFF1F1646), Color(0xFF120C2B)]
        : const [Color(0xFFFFFFFF), Color(0xFFF5F3FF)];
    final ink = isDark ? Colors.white : const Color(0xFF1E1B4B);
    final muted = isDark ? const Color(0xFFB4B0D6) : const Color(0xFF475569);
    final surface = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFEEF2FF).withValues(alpha: 0.75);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFCBD5E1);

    return Center(
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isTabletOrDesktop ? 540 : double.infinity,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: bgColors,
            ),
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: borderColor, width: 1.1),
            boxShadow: const [
              BoxShadow(
                color: Colors.black38,
                blurRadius: 28,
                offset: Offset(0, -8),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: muted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Google Play safe billing header (text badge only per branding policy)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        size: 18,
                        color: isDark
                            ? const Color(0xFF34D399)
                            : const Color(0xFF059669),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Google Play orqali xavfsiz to‘lov',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFF34D399)
                              : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Text(
                    isUpgradeFromPro ? '$planTitle (Yangilash)' : planTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Price & Renewal breakdown box
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: offer == null || !offer.canPurchase
                        ? Column(
                            children: [
                              Icon(Icons.storefront_outlined,
                                  color: muted, size: 28),
                              const SizedBox(height: 8),
                              Text(
                                'Narx hozir mavjud emas',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Google Play do‘konidan narx ma’lumotini olishning iloji bo‘lmadi.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (offer.hasDiscountOffer &&
                                  offer.firstPaymentPrice !=
                                      offer.recurringPrice) ...[
                                _PriceRow(
                                  label: 'Birinchi to‘lov (chegirma):',
                                  value: offer.firstPaymentPrice,
                                  ink: ink,
                                  highlight: true,
                                  isDark: isDark,
                                ),
                                const SizedBox(height: 8),
                                _PriceRow(
                                  label: isYearly
                                      ? 'Keyingi yillik yangilanish:'
                                      : 'Keyingi oylik yangilanish:',
                                  value: offer.recurringPrice,
                                  ink: ink,
                                  isDark: isDark,
                                ),
                              ] else ...[
                                _PriceRow(
                                  label: isYearly
                                      ? 'Yillik tarif narxi:'
                                      : 'Oylik tarif narxi:',
                                  value: offer.recurringPrice,
                                  ink: ink,
                                  highlight: true,
                                  isDark: isDark,
                                ),
                              ],
                              const SizedBox(height: 8),
                              _PriceRow(
                                label: 'Keyingi yangilanish sanasi:',
                                value: renewalDateText,
                                ink: muted,
                                isDark: isDark,
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),

                  // Child safety & parental permission notice
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.family_restroom_rounded,
                          size: 18,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Xarid qilish uchun ota-ona yoki vasiy roziligi kerak',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? const Color(0xFFFDE68A)
                                  : const Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Auto-renewal disclosure
                  Text(
                    isYearly
                        ? 'Obuna har yil avtomatik yangilanadi. Istalgan vaqtda Google Play\'da bekor qilish mumkin.'
                        : 'Obuna har oy avtomatik yangilanadi. Istalgan vaqtda Google Play\'da bekor qilish mumkin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Animated feedback banner (pending / success / error)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: (playState.errorMessage != null ||
                            playState.statusMessage != null)
                        ? Container(
                            key: ValueKey(
                              playState.errorMessage ?? playState.statusMessage,
                            ),
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (playState.errorMessage != null
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFF10B981))
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: (playState.errorMessage != null
                                        ? const Color(0xFFEF4444)
                                        : const Color(0xFF10B981))
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              playState.errorMessage ??
                                  playState.statusMessage!,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: playState.errorMessage != null
                                    ? (isDark
                                        ? const Color(0xFFFCA5A5)
                                        : const Color(0xFFB91C1C))
                                    : (isDark
                                        ? const Color(0xFF6EE7B7)
                                        : const Color(0xFF047857)),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  // Primary Checkout Button
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFFD66B),
                        foregroundColor: const Color(0xFF1C1450),
                        disabledBackgroundColor:
                            muted.withValues(alpha: 0.22),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(27),
                        ),
                      ),
                      onPressed: canCheckout
                          ? () async {
                              final started = await ref
                                  .read(playBillingProvider.notifier)
                                  .purchasePlan(
                                    planId: planId,
                                    currentUserPlan: currentPlan,
                                    hasActivePaidSubscription: hasPaidSub,
                                  );
                              if (started &&
                                  context.mounted &&
                                  ref.read(playBillingProvider).flowStatus ==
                                      PlayPurchaseFlowStatus.purchased) {
                                Navigator.of(context).pop(true);
                              }
                            }
                          : null,
                      child: playState.isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Color(0xFF1C1450),
                              ),
                            )
                          : Text(
                              isDuplicateSameTier
                                  ? 'Faol obuna mavjud'
                                  : (offer == null || !offer.canPurchase
                                      ? 'Narx hozir mavjud emas'
                                      : (isUpgradeFromPro
                                          ? 'Google Play’da yangilash • ${offer.firstPaymentPrice}'
                                          : 'Google Play orqali to‘lash • ${offer.firstPaymentPrice}')),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                              textAlign: TextAlign.center,
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Secondary restore / manage actions + Legal Links
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    children: [
                      TextButton(
                        onPressed: playState.isLoading
                            ? null
                            : () => ref
                                .read(playBillingProvider.notifier)
                                .restorePurchases(),
                        child: Text(
                          'Xaridlarni tiklash',
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ),
                      TextButton(
                        onPressed: () => ref
                            .read(playBillingProvider.notifier)
                            .openManageSubscriptions(
                                productId: offer?.productId),
                        child: Text(
                          'Obunani boshqarish',
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    children: [
                      GestureDetector(
                        onTap: () => context.push('/privacy'),
                        child: Text(
                          'Maxfiylik siyosati',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: muted,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                      Text('·', style: TextStyle(color: muted)),
                      GestureDetector(
                        onTap: () => context.push('/terms'),
                        child: Text(
                          'Foydalanish va obuna shartlari',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: muted,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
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

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final Color ink;
  final bool highlight;
  final bool isDark;

  const _PriceRow({
    required this.label,
    required this.value,
    required this.ink,
    this.highlight = false,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ink.withValues(alpha: 0.85),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: highlight ? 15.5 : 13.5,
            fontWeight: highlight ? FontWeight.w900 : FontWeight.w700,
            color: highlight
                ? (isDark ? const Color(0xFFFFD66B) : const Color(0xFF4C1D95))
                : ink,
          ),
        ),
      ],
    );
  }
}

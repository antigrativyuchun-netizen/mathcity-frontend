import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/billing/play_billing_service.dart';
import '../../../core/pricing/payment_policy.dart';
import '../../../shared/providers/student_provider.dart';

/// Unified "To'lov usulini tanlang" bottom sheet in the deep-purple glass + yellow accent design.
///
/// - Play flavor: shows Google Play card payment ONLY (localized Store `ProductDetails` price or
///   `"Narx hozir mavjud emas"`). Click/Payme elements (even `"Tez kunda"`) are completely hidden.
/// - Standalone / Web (`EXTERNAL_PAYMENTS_MODE=coming_soon`, default): shows the Google Play card
///   notice plus disabled `"Payme — Tez kunda"` and `"Click — Tez kunda"` cards with zero tap actions.
///   The primary button stays disabled with an Android Google Play notice.
/// - Never collects card numbers, expiry dates, or CVC inside MathCity AI.
class SubscriptionCheckoutSheet extends ConsumerWidget {
  final String planId;
  final String planTitle;
  final bool isYearly;
  final bool isUpgradeFromPro;
  final bool? googlePlayBuildOverride;
  final String? externalPaymentsModeOverride;
  final bool? playUiPreviewOverride;
  final bool? debugOverride;

  const SubscriptionCheckoutSheet({
    super.key,
    required this.planId,
    required this.planTitle,
    required this.isYearly,
    this.isUpgradeFromPro = false,
    this.googlePlayBuildOverride,
    this.externalPaymentsModeOverride,
    this.playUiPreviewOverride,
    this.debugOverride,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String planId,
    required String planTitle,
    required bool isYearly,
    bool isUpgradeFromPro = false,
    bool? googlePlayBuildOverride,
    String? externalPaymentsModeOverride,
    bool? playUiPreviewOverride,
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
        googlePlayBuildOverride: googlePlayBuildOverride,
        externalPaymentsModeOverride: externalPaymentsModeOverride,
        playUiPreviewOverride: playUiPreviewOverride,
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

    final isPlayBuild = PaymentPolicy.isGooglePlayDistribution(
      googlePlayOverride: googlePlayBuildOverride,
    );
    final isPreview = PaymentPolicy.isPlayUiPreview(
      previewOverride: playUiPreviewOverride,
      debugOverride: debugOverride,
    );
    final showComingSoonExternalCards =
        PaymentPolicy.shouldShowExternalComingSoon(
      googlePlayOverride: googlePlayBuildOverride,
      modeOverride: externalPaymentsModeOverride,
    );

    final currentPlan = (student?.plan ?? 'FREE').toUpperCase();
    final hasPaidSub = student?.isMax == true || student?.isPro == true;
    final isDuplicateSameTier = hasPaidSub &&
        ((currentPlan == 'MAX' && planId.startsWith('max_')) ||
            (currentPlan == 'PRO' && planId.startsWith('pro_')));
    final isDowngradeBlocked =
        currentPlan == 'MAX' && planId.startsWith('pro_');

    final bool hasValidStorePrice = offer != null && offer.canPurchase;
    final bool canCheckout = isPlayBuild &&
        !isPreview &&
        hasValidStorePrice &&
        !isDuplicateSameTier &&
        !isDowngradeBlocked &&
        !playState.isLoading;

    final String? unavailableReason = hasValidStorePrice
        ? null
        : playState.unavailableReasonForPlan(
            planId,
            googlePlayOverride: isPlayBuild,
          );

    final tierLabel = planId.startsWith('max_') ? 'MAX' : 'PRO';
    final periodLabel = isYearly ? '1 yillik' : '1 oylik';
    final pillPriceText =
        hasValidStorePrice ? offer.firstPaymentPrice : 'Narx hozir mavjud emas';

    final now = DateTime.now();
    final nextRenewal = isYearly
        ? DateTime(now.year + 1, now.month, now.day)
        : now.add(const Duration(days: 30));
    final renewalDateText = DateFormat('dd.MM.yyyy').format(nextRenewal);

    // Screenshot 1 deep-purple glass palette (adapted cleanly for Light mode too)
    final bgColors = isDark
        ? const [Color(0xFF261868), Color(0xFF160E42)]
        : const [Color(0xFFFFFFFF), Color(0xFFF3F0FF)];
    final ink = isDark ? Colors.white : const Color(0xFF1C1450);
    final muted = isDark ? const Color(0xFFA9A4CF) : const Color(0xFF475569);
    final surface = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFEEF2FF).withValues(alpha: 0.78);
    final selectedCardFill = isDark
        ? const Color(0xFF2E2070).withValues(alpha: 0.85)
        : const Color(0xFFFFFBEB);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFCBD5E1);
    final accentYellow = const Color(0xFFFFD66B);
    final pillBorderColor = isDark
        ? accentYellow.withValues(alpha: 0.42)
        : const Color(0xFFD97706).withValues(alpha: 0.45);
    final pillBgColor = isDark
        ? accentYellow.withValues(alpha: 0.12)
        : const Color(0xFFFEF3C7);
    final pillInkColor = isDark ? accentYellow : const Color(0xFF92400E);

    return Center(
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isTabletOrDesktop ? 540 : double.infinity,
          maxHeight: MediaQuery.of(context).size.height * 0.92,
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
            border: Border.all(color: borderColor, width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Colors.black45,
                blurRadius: 30,
                offset: Offset(0, -8),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: muted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 1. Title & selected tariff pill
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          'To‘lov usulini tanlang',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: ink,
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      if (isPreview) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1)
                                .withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFF818CF8),
                            ),
                          ),
                          child: Text(
                            'Preview',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF3730A3),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),

                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: pillBgColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: pillBorderColor, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isYearly
                                ? Icons.stars_rounded
                                : Icons.calendar_today_rounded,
                            size: 15,
                            color: pillInkColor,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              isUpgradeFromPro
                                  ? '$tierLabel (Yangilash) • $periodLabel tarif • $pillPriceText'
                                  : '$tierLabel • $periodLabel tarif • $pillPriceText',
                              style: TextStyle(
                                color: pillInkColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 2. Primary Selected Card: Google Play Card Payment
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: selectedCardFill,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: accentYellow,
                        width: 2.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accentYellow.withValues(alpha: 0.22),
                          blurRadius: 16,
                          spreadRadius: 1,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1A1146)
                                : const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: accentYellow.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.credit_card_rounded,
                                size: 22,
                                color: isDark
                                    ? accentYellow
                                    : const Color(0xFF1C1450),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Play',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: isDark
                                      ? accentYellow
                                      : const Color(0xFF1C1450),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Karta orqali (Google Play)',
                                      style: TextStyle(
                                        color: ink,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accentYellow,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 12,
                                          color: Color(0xFF1C1450),
                                        ),
                                        SizedBox(width: 3),
                                        Text(
                                          'Tanlangan',
                                          style: TextStyle(
                                            color: Color(0xFF1C1450),
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Google hisobingizdagi karta orqali xavfsiz to‘lov',
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Karta ma’lumotlari faqat Google’ning rasmiy oynasida kiritiladi, MathCity ularni ko‘rmaydi va saqlamaydi.',
                                style: TextStyle(
                                  color: muted.withValues(alpha: 0.9),
                                  fontSize: 11,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 3. Disabled external provider cards (ONLY outside Play flavor in coming_soon mode)
                  if (showComingSoonExternalCards) ...[
                    const SizedBox(height: 12),
                    _DisabledExternalProviderCard(
                      title: 'Payme — Tez kunda',
                      subtitle: 'Uzcard, Humo, Visa, Mastercard',
                      logoAsset: 'assets/images/payme_logo.png',
                      fallbackIcon: Icons.credit_card_rounded,
                      ink: ink,
                      muted: muted,
                      surface: surface,
                      borderColor: borderColor,
                    ),
                    const SizedBox(height: 10),
                    _DisabledExternalProviderCard(
                      title: 'Click — Tez kunda',
                      subtitle: 'Click Up, Uzcard, Humo',
                      logoAsset: 'assets/images/click_logo.png',
                      fallbackIcon: Icons.touch_app_rounded,
                      ink: ink,
                      muted: muted,
                      surface: surface,
                      borderColor: borderColor,
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Price & Renewal breakdown box
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: !hasValidStorePrice
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  playState.isLoading
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: accentYellow,
                                          ),
                                        )
                                      : Icon(Icons.storefront_outlined,
                                          color: muted, size: 22),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      playState.isLoading
                                          ? 'Google Play narxlari yuklanmoqda...'
                                          : 'Narx hozir mavjud emas',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (!playState.isLoading &&
                                  unavailableReason != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  unavailableReason,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                              if (isPlayBuild && !playState.isLoading) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      final notifier =
                                          ref.read(playBillingProvider.notifier);
                                      if (playState.isInitialized) {
                                        notifier.refreshCatalogAndPrices();
                                      } else {
                                        notifier.initialize();
                                      }
                                    },
                                    icon: Icon(
                                      Icons.refresh_rounded,
                                      size: 16,
                                      color: isDark
                                          ? accentYellow
                                          : const Color(0xFF4F46E5),
                                    ),
                                    label: Text(
                                      'Qayta urinish',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? accentYellow
                                            : const Color(0xFF4F46E5),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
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
                                const SizedBox(height: 6),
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
                              const SizedBox(height: 6),
                              _PriceRow(
                                label: 'Keyingi yangilanish sanasi:',
                                value: renewalDateText,
                                ink: muted,
                                isDark: isDark,
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 10),

                  // 4. Auto-renewal disclosure
                  Text(
                    isYearly
                        ? 'Obuna har yil avtomatik yangilanadi. Google Play’da istalgan vaqtda bekor qilish mumkin.'
                        : 'Obuna har oy avtomatik yangilanadi. Google Play’da istalgan vaqtda bekor qilish mumkin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),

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

                  // 6. Primary Checkout Button (Gold gradient when enabled; disabled on Web/Standalone/Preview/Missing price)
                  SizedBox(
                    height: 56,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: canCheckout
                            ? const LinearGradient(
                                colors: [Color(0xFFFFD66B), Color(0xFFF5A623)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                        color: canCheckout
                            ? null
                            : muted.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: canCheckout
                            ? [
                                BoxShadow(
                                  color: accentYellow.withValues(alpha: 0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 5),
                                ),
                              ]
                            : null,
                      ),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          disabledBackgroundColor: Colors.transparent,
                          foregroundColor: const Color(0xFF1C1450),
                          disabledForegroundColor:
                              isDark ? Colors.white60 : const Color(0xFF475569),
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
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
                                    : (isPreview
                                        ? 'Google Play orqali to‘lash (Preview)'
                                        : 'Google Play orqali to‘lash'),
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                ),
                                textAlign: TextAlign.center,
                              ),
                      ),
                    ),
                  ),

                  // 7. Web / Standalone / Desktop / Preview unavailable message
                  if (!isPlayBuild || isPreview) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Obunani rasmiy MathCity AI Android ilovasida (Google Play) sotib olish mumkin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                  ],

                  if (isPlayBuild) ...[
                    const SizedBox(height: 8),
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
                  ] else
                    const SizedBox(height: 10),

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
                  if (kDebugMode) ...[
                    const SizedBox(height: 12),
                    _PlayBillingDiagnosticsCard(
                      playState: playState,
                      targetPlanId: planId,
                      isPlayBuild: isPlayBuild,
                      ink: ink,
                      muted: muted,
                      surface: surface,
                      borderColor: borderColor,
                      onRetry: () {
                        final notifier =
                            ref.read(playBillingProvider.notifier);
                        if (playState.isInitialized) {
                          notifier.refreshCatalogAndPrices();
                        } else {
                          notifier.initialize();
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayBillingDiagnosticsCard extends StatelessWidget {
  final PlayBillingState playState;
  final String targetPlanId;
  final bool isPlayBuild;
  final Color ink;
  final Color muted;
  final Color surface;
  final Color borderColor;
  final VoidCallback onRetry;

  const _PlayBillingDiagnosticsCard({
    required this.playState,
    required this.targetPlanId,
    required this.isPlayBuild,
    required this.ink,
    required this.muted,
    required this.surface,
    required this.borderColor,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final offer = playState.offersByPlanId[targetPlanId];
    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          dense: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          title: Text(
            'Play Billing diagnostikasi (Debug)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          children: [
            _diagLine('Play distribution', '$isPlayBuild'),
            _diagLine('Billing available', '${playState.isStoreAvailable}'),
            _diagLine('Install source', playState.installSource ?? 'noma’lum'),
            _diagLine(
              'Requested productIds',
              playState.requestedProductIds.isEmpty
                  ? '—'
                  : playState.requestedProductIds.join(', '),
            ),
            _diagLine(
              'Found productIds',
              playState.foundProductIds.isEmpty
                  ? 'yo‘q'
                  : playState.foundProductIds.join(', '),
            ),
            _diagLine(
              'Not found IDs',
              playState.notFoundProductIds.isEmpty
                  ? 'yo‘q'
                  : playState.notFoundProductIds.join(', '),
            ),
            _diagLine(
              'Offers (basePlan/offerId)',
              playState.foundOfferKeys.isEmpty
                  ? 'topilmadi'
                  : playState.foundOfferKeys.join(' | '),
            ),
            _diagLine(
              'Target offer ($targetPlanId)',
              offer != null
                  ? '${offer.productId}/${offer.basePlanId} (offer: ${offer.offerId ?? 'base'})'
                  : 'mavjud emas',
            ),
            _diagLine('Error type', playState.catalogErrorType.name),
            if (playState.storeQueryError != null)
              _diagLine('Store error', playState.storeQueryError!),
            if (playState.errorMessage != null)
              _diagLine('Message', playState.errorMessage!),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: playState.isLoading ? null : onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('Katalogni qayta yuklash'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _diagLine(String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$key: ',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: muted,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DisabledExternalProviderCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String logoAsset;
  final IconData fallbackIcon;
  final Color ink;
  final Color muted;
  final Color surface;
  final Color borderColor;

  const _DisabledExternalProviderCard({
    required this.title,
    required this.subtitle,
    required this.logoAsset,
    required this.fallbackIcon,
    required this.ink,
    required this.muted,
    required this.surface,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      enabled: false,
      button: false,
      label: title,
      child: Opacity(
        opacity: 0.52,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: null,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor, width: 1.1),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: Image.asset(
                      logoAsset,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(
                        fallbackIcon,
                        color: muted,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: ink,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: muted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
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
    required this.isDark,
    this.highlight = false,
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
              color: ink.withValues(alpha: 0.85),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: highlight ? 15 : 13.5,
            fontWeight: FontWeight.w900,
            color: highlight
                ? (isDark
                    ? const Color(0xFFFFD66B)
                    : const Color(0xFF4F46E5))
                : ink,
          ),
        ),
      ],
    );
  }
}

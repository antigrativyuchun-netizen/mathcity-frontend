import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/billing/play_billing_service.dart';
import '../../../core/config/families_policy.dart';
import '../../../core/pricing/payment_policy.dart';
import '../../../core/subscription/subscription_service.dart';
import '../../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../../shared/models/student_model.dart';
import '../../../shared/providers/student_provider.dart';
import '../../settings/mathcity_pro_screen.dart';

enum ProfileSubscriptionVisualState {
  free,
  proActive,
  maxActive,
  gracePeriod,
  canceledUntilExpiry,
  expiredOrOnHold,
}

/// Redesigned Profile subscription card supporting Free, Pro, Max, Grace Period,
/// Canceled-until-expiry, and Expired / On Hold states across Light/Dark and phone/tablet.
///
/// - Displays localized Google Play [ProductDetails] price when running `play` flavor
///   (or `"Narx hozir mavjud emas"` with disabled payment/upgrade button if unavailable).
/// - All payment/upgrade actions go strictly through [SubscriptionCheckoutSheet] / [PlayBillingNotifier].
/// - Zero card form inputs, zero countdown timers, zero manipulative urgency cues.
class ProfileSubscriptionCard extends ConsumerStatefulWidget {
  final StudentModel? studentOverride;
  final bool? googlePlayBuildOverride;
  final String? externalPaymentsModeOverride;

  const ProfileSubscriptionCard({
    super.key,
    this.studentOverride,
    this.googlePlayBuildOverride,
    this.externalPaymentsModeOverride,
  });

  static ProfileSubscriptionVisualState resolveVisualState(
      StudentModel? student) {
    final sub = student?.subscription;
    if (sub == null) return ProfileSubscriptionVisualState.free;

    if (sub.isOnHoldOrPaused) {
      return ProfileSubscriptionVisualState.expiredOrOnHold;
    }
    if (sub.isGracePeriod) {
      return ProfileSubscriptionVisualState.gracePeriod;
    }

    final isMax = student!.isMax;
    final isPro = student.isPro;
    final isExpired = (!isMax && !isPro) &&
        (sub.status.toUpperCase() == 'PRO_EXPIRED' ||
            sub.status.toUpperCase() == 'EXPIRED' ||
            (sub.subscriptionState ?? '').toUpperCase() ==
                'SUBSCRIPTION_STATE_EXPIRED' ||
            student.isPlanExpired);

    if (isExpired) {
      return ProfileSubscriptionVisualState.expiredOrOnHold;
    }
    if ((isMax || isPro) && sub.isCanceledUntilExpiry) {
      return ProfileSubscriptionVisualState.canceledUntilExpiry;
    }
    if (isMax) return ProfileSubscriptionVisualState.maxActive;
    if (isPro) return ProfileSubscriptionVisualState.proActive;
    return ProfileSubscriptionVisualState.free;
  }

  @override
  ConsumerState<ProfileSubscriptionCard> createState() =>
      _ProfileSubscriptionCardState();
}

class _ProfileSubscriptionCardState
    extends ConsumerState<ProfileSubscriptionCard> {
  bool _isRestoring = false;
  String? _localFeedback;
  bool _localFeedbackIsError = false;

  Future<void> _handleRestorePurchases() async {
    if (_isRestoring) return;
    setState(() {
      _isRestoring = true;
      _localFeedback = null;
    });
    await ref.read(playBillingProvider.notifier).restorePurchases();
    if (!mounted) return;
    final afterState = ref.read(playBillingProvider);
    final hasError = afterState.flowStatus == PlayPurchaseFlowStatus.error ||
        (afterState.errorMessage?.isNotEmpty ?? false);
    setState(() {
      _isRestoring = false;
      _localFeedback = afterState.errorMessage ??
          afterState.statusMessage ??
          'Google Play xaridlari tekshirildi.';
      _localFeedbackIsError = hasError;
    });
  }

  Future<void> _handleManageSubscriptions() async {
    await ref.read(playBillingProvider.notifier).openManageSubscriptions();
  }

  void _openPlanSelectionScreen({required String initialPlan}) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/kids/pro?plan=$initialPlan');
      return;
    }
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => MathCityProScreen(
          initialPlan: initialPlan,
          googlePlayBuildOverride: widget.googlePlayBuildOverride,
          externalPaymentsModeOverride: widget.externalPaymentsModeOverride,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final student =
        widget.studentOverride ?? ref.watch(studentProvider).student;
    final sub = student?.subscription;
    final snap = widget.studentOverride != null
        ? SubscriptionSnapshot.fromStudent(widget.studentOverride)
        : ref.watch(subscriptionSnapshotProvider);
    final playState = ref.watch(playBillingProvider);
    final isPlay = PaymentPolicy.isGooglePlayDistribution(
      googlePlayOverride: widget.googlePlayBuildOverride,
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visualState = ProfileSubscriptionCard.resolveVisualState(student);

    final isMax = snap.isMax ||
        (sub?.isMaxActive == true && !(sub?.isOnHoldOrPaused ?? false));
    final isPro = (snap.isPro || (sub?.isProActive == true && !isMax)) &&
        !(sub?.isOnHoldOrPaused ?? false);
    final isPaidTier = isMax || isPro;

    final cycleLabel = snap.billingCycle == 'YEARLY' ? 'Yillik' : 'Oylik';
    final progress = snap.cycleProgress.clamp(0.04, 1.0);

    final proMonthlyOffer = playState.offersByPlanId['pro_monthly'];
    final maxMonthlyOffer = playState.offersByPlanId['max_monthly'];

    // Localized Store price strictly from Google Play ProductDetails
    final String? upgradePriceText = maxMonthlyOffer?.firstPaymentPrice;
    final String? freeOfferPriceText = proMonthlyOffer?.firstPaymentPrice ??
        maxMonthlyOffer?.firstPaymentPrice;
    final bool hasTargetPlayOffer = isPro
        ? (maxMonthlyOffer != null &&
            maxMonthlyOffer.firstPaymentPrice.isNotEmpty)
        : ((proMonthlyOffer ?? maxMonthlyOffer) != null &&
            (freeOfferPriceText?.isNotEmpty ?? false));

    final bool purchaseButtonDisabled =
        playState.isLoading || (isPlay && !hasTargetPlayOffer);

    final _CardVisualSpec spec = _resolveSpec(
      visualState: visualState,
      isMax: isMax,
      isPro: isPro,
      isDark: isDark,
      isOnHold: sub?.isOnHoldOrPaused ?? false,
    );

    final List<String> featureChips = _buildFeatureChips(
      visualState: visualState,
      isMax: isMax,
      isPro: isPro,
      isGrandfatheredPro: sub?.isGrandfatheredPro ?? false,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 560;
        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(isTablet ? 22 : 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: spec.gradientColors,
            ),
            border: Border.all(
              color: spec.borderColor,
              width: isMax ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: spec.shadowColor,
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Badge + Plan Cycle + Tier Icon
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: isTablet ? 56 : 50,
                    height: isTablet ? 56 : 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        colors: spec.iconGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Icon(
                      spec.icon,
                      color: spec.iconForeground,
                      size: isTablet ? 30 : 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _StatusPill(
                              text: spec.badgeText,
                              bgColor: spec.badgeBg,
                              textColor: spec.badgeFg,
                            ),
                            if (isPaidTier &&
                                visualState !=
                                    ProfileSubscriptionVisualState
                                        .expiredOrOnHold)
                              _StatusPill(
                                text: cycleLabel,
                                bgColor: Colors.white.withValues(alpha: 0.16),
                                textColor: Colors.white,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          spec.title,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isTablet ? 20 : 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          spec.subtitle,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Warning / status banner for Grace, Canceled, Expired/On Hold
              if (spec.alertBanner != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: spec.alertBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: spec.alertBorder ??
                          Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(spec.alertIcon, size: 18, color: spec.alertFg),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          spec.alertBanner!,
                          style: TextStyle(
                            color: spec.alertFg,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Active progress bar & date
              if (isPaidTier &&
                  visualState !=
                      ProfileSubscriptionVisualState.expiredOrOnHold) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor:
                        AlwaysStoppedAnimation<Color>(spec.progressColor),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        snap.renewalOrExpiryLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.90),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          snap.formatCountdownFull(),
                          style: TextStyle(
                            color: spec.progressColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  visualState ==
                          ProfileSubscriptionVisualState.canceledUntilExpiry
                      ? 'Avtomatik yangilanish o‘chirilgan'
                      : 'Avtomatik yangilanish faol • Google Play',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],

              // Concise feature chips
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: featureChips
                    .map((label) => _FeatureChip(label: label))
                    .toList(),
              ),

              // Store price label for Free / Expired / Pro upgrade
              if (!FamiliesPolicy.hidePurchases &&
                  (!isMax ||
                      visualState ==
                          ProfileSubscriptionVisualState.expiredOrOnHold)) ...[
                const SizedBox(height: 12),
                Text(
                  isPlay
                      ? ((isPro ? upgradePriceText : freeOfferPriceText) ??
                          (playState.isLoading
                              ? 'Google Play narxlari yuklanmoqda...'
                              : 'Narx hozir mavjud emas'))
                      : 'Google Play orqali rasmiy obuna',
                  style: TextStyle(
                    color: (isPlay && !hasTargetPlayOffer)
                        ? const Color(0xFFFDE68A)
                        : Colors.white.withValues(alpha: 0.9),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isPlay && !hasTargetPlayOffer && !playState.isLoading) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          playState.unavailableReasonForPlan(
                                isPro ? 'max_monthly' : 'pro_monthly',
                                googlePlayOverride: isPlay,
                              ) ??
                              'Obuna hozircha mavjud emas, keyinroq urinib ko‘ring',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFFDE68A),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
                        icon: const Icon(Icons.refresh_rounded, size: 15),
                        label: const Text(
                          'Qayta urinish',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],

              // Smooth loading / feedback pill
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: (_isRestoring || _localFeedback != null)
                      ? Padding(
                          key: ValueKey('$_isRestoring:$_localFeedback'),
                          padding: const EdgeInsets.only(top: 10),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                if (_isRestoring)
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                else
                                  Icon(
                                    _localFeedbackIsError
                                        ? Icons.info_outline_rounded
                                        : Icons.check_circle_outline_rounded,
                                    size: 16,
                                    color: _localFeedbackIsError
                                        ? const Color(0xFFFDE68A)
                                        : const Color(0xFF6EE7B7),
                                  ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _isRestoring
                                        ? 'Google Play xaridlari tekshirilmoqda...'
                                        : (_localFeedback ?? ''),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),

              const SizedBox(height: 16),

              // Action Buttons (hidden in free Families build)
              if (FamiliesPolicy.hidePurchases) ...[
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.verified_rounded,
                          color: Color(0xFF6EE7B7), size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Barcha darslar bepul ochiq',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else
                ..._buildActionButtons(
                  visualState: visualState,
                  isMax: isMax,
                  isPro: isPro,
                  isTablet: isTablet,
                  isOnHold: sub?.isOnHoldOrPaused ?? false,
                  purchaseButtonDisabled: purchaseButtonDisabled,
                ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildActionButtons({
    required ProfileSubscriptionVisualState visualState,
    required bool isMax,
    required bool isPro,
    required bool isTablet,
    required bool isOnHold,
    required bool purchaseButtonDisabled,
  }) {
    final List<Widget> buttons = [];

    if (visualState == ProfileSubscriptionVisualState.free) {
      buttons.add(
        _PrimaryCtaButton(
          label: "Premium'ga o'tish",
          icon: Icons.auto_awesome_rounded,
          onPressed: purchaseButtonDisabled
              ? null
              : () => _openPlanSelectionScreen(initialPlan: 'MAX'),
        ),
      );
      buttons.add(const SizedBox(height: 8));
      buttons.add(
        _SecondaryTextAction(
          label: 'Xaridlarni tiklash',
          icon: Icons.restore_rounded,
          onPressed: _isRestoring ? null : _handleRestorePurchases,
        ),
      );
      return buttons;
    }

    if (visualState == ProfileSubscriptionVisualState.expiredOrOnHold) {
      buttons.add(
        _PrimaryCtaButton(
          label: isOnHold ? 'Obunani boshqarish' : "Google Play orqali to'lash",
          icon: isOnHold ? Icons.settings_rounded : Icons.payment_rounded,
          onPressed: isOnHold
              ? _handleManageSubscriptions
              : (purchaseButtonDisabled
                  ? null
                  : () => _openPlanSelectionScreen(
                        initialPlan: isMax ? 'MAX' : 'PRO',
                      )),
        ),
      );
      buttons.add(const SizedBox(height: 8));
      buttons.add(
        _SecondaryTextAction(
          label: 'Xaridlarni tiklash',
          icon: Icons.restore_rounded,
          onPressed: _isRestoring ? null : _handleRestorePurchases,
        ),
      );
      return buttons;
    }

    // Active / Grace / Canceled-until-expiry states
    if (isPro && !isMax) {
      buttons.add(
        PremiumGlassButton(
          label: "Max'ga o'tish",
          icon: Icons.workspace_premium_rounded,
          height: 50,
          borderRadius: 16,
          onPressed: purchaseButtonDisabled
              ? null
              : () => _openPlanSelectionScreen(initialPlan: 'MAX'),
        ),
      );
      buttons.add(const SizedBox(height: 10));
    } else {
      buttons.add(
        _PrimaryCtaButton(
          label: 'Obunani boshqarish',
          icon: Icons.open_in_new_rounded,
          onPressed: _handleManageSubscriptions,
        ),
      );
      buttons.add(const SizedBox(height: 8));
    }

    buttons.add(
      Wrap(
        spacing: 12,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        children: [
          if (isPro && !isMax)
            _SecondaryTextAction(
              label: 'Obunani boshqarish',
              icon: Icons.open_in_new_rounded,
              onPressed: _handleManageSubscriptions,
            ),
          _SecondaryTextAction(
            label: 'Xaridlarni tiklash',
            icon: Icons.restore_rounded,
            onPressed: _isRestoring ? null : _handleRestorePurchases,
          ),
        ],
      ),
    );
    return buttons;
  }

  List<String> _buildFeatureChips({
    required ProfileSubscriptionVisualState visualState,
    required bool isMax,
    required bool isPro,
    required bool isGrandfatheredPro,
  }) {
    if (isMax &&
        visualState != ProfileSubscriptionVisualState.expiredOrOnHold) {
      return const [
        'Premium darslar',
        'Mavzular bo‘yicha mini-testlar',
        '5x Coin & XP',
      ];
    }
    if (isPro &&
        visualState != ProfileSubscriptionVisualState.expiredOrOnHold) {
      return [
        'Mustaqil mashqlar',
        '2x Coin & XP',
        if (isGrandfatheredPro) 'Premium darslar muddatgacha ochiq',
      ];
    }
    return const [
      'Mini-testlar',
      '1x Coin & XP',
      '1–11-sinf darslari',
    ];
  }

  _CardVisualSpec _resolveSpec({
    required ProfileSubscriptionVisualState visualState,
    required bool isMax,
    required bool isPro,
    required bool isDark,
    required bool isOnHold,
  }) {
    switch (visualState) {
      case ProfileSubscriptionVisualState.maxActive:
        return _CardVisualSpec(
          title: 'MathCity Max faol',
          subtitle: 'Barcha Premium darslar va 5x Coin ochiq',
          badgeText: 'MAX FAOL',
          badgeBg: const Color(0xFFFEF3C7),
          badgeFg: const Color(0xFFB45309),
          gradientColors: const [
            Color(0xFF064E3B),
            Color(0xFF047857),
            Color(0xFF059669),
          ],
          borderColor: const Color(0xFFFEF3C7).withValues(alpha: 0.45),
          shadowColor: const Color(0xFF047857).withValues(alpha: 0.35),
          iconGradient: const [Color(0xFFFEF3C7), Color(0xFFFDE68A)],
          iconForeground: const Color(0xFFB45309),
          icon: Icons.workspace_premium_rounded,
          progressColor: const Color(0xFFFEF3C7),
        );
      case ProfileSubscriptionVisualState.proActive:
        return _CardVisualSpec(
          title: 'MathCity Pro faol',
          subtitle: '2x Coin faol',
          badgeText: 'PRO FAOL',
          badgeBg: const Color(0xFFD1FAE5),
          badgeFg: const Color(0xFF064E3B),
          gradientColors: const [
            Color(0xFF064E3B),
            Color(0xFF047857),
            Color(0xFF059669),
          ],
          borderColor: Colors.white.withValues(alpha: 0.22),
          shadowColor: const Color(0xFF047857).withValues(alpha: 0.30),
          iconGradient: const [Color(0xFFD1FAE5), Color(0xFF6EE7B7)],
          iconForeground: const Color(0xFF064E3B),
          icon: Icons.bolt_rounded,
          progressColor: const Color(0xFF6EE7B7),
        );
      case ProfileSubscriptionVisualState.gracePeriod:
        return _CardVisualSpec(
          title: isMax
              ? 'MathCity Max (Imtiyozli davr)'
              : 'MathCity Pro (Imtiyozli davr)',
          subtitle: 'Kirish vaqtincha saqlanib turibdi',
          badgeText: 'IMTIYOZLI DAVR',
          badgeBg: const Color(0xFFF59E0B),
          badgeFg: const Color(0xFF451A03),
          gradientColors: isMax
              ? const [Color(0xFF4C1D95), Color(0xFF78350F)]
              : const [Color(0xFF1E3A8A), Color(0xFF78350F)],
          borderColor: const Color(0xFFFBBF24),
          shadowColor: const Color(0xFFF59E0B).withValues(alpha: 0.25),
          iconGradient: const [Color(0xFFFDE68A), Color(0xFFF59E0B)],
          iconForeground: const Color(0xFF451A03),
          icon: Icons.warning_amber_rounded,
          progressColor: const Color(0xFFFDE047),
          alertBanner: "To‘lovni Google Play’da yangilang",
          alertBg: const Color(0xFFFEF3C7),
          alertBorder: const Color(0xFFF59E0B),
          alertFg: const Color(0xFF92400E),
          alertIcon: Icons.credit_card_off_rounded,
        );
      case ProfileSubscriptionVisualState.canceledUntilExpiry:
        return _CardVisualSpec(
          title: isMax
              ? 'MathCity Max (Bekor qilingan)'
              : 'MathCity Pro (Bekor qilingan)',
          subtitle: 'Muddat tugaguncha faol qoladi',
          badgeText: 'BEKOR QILINGAN',
          badgeBg: Colors.white.withValues(alpha: 0.2),
          badgeFg: Colors.white,
          gradientColors: isMax
              ? const [Color(0xFF31105E), Color(0xFF4C1D95)]
              : const [Color(0xFF1E293B), Color(0xFF334155)],
          borderColor: Colors.white.withValues(alpha: 0.28),
          shadowColor: Colors.black.withValues(alpha: 0.25),
          iconGradient: const [Color(0xFFE2E8F0), Color(0xFF94A3B8)],
          iconForeground: const Color(0xFF0F172A),
          icon: Icons.event_available_rounded,
          progressColor: const Color(0xFFCBD5E1),
          alertBanner: "Avtomatik yangilanish o‘chirilgan",
          alertBg: Colors.white.withValues(alpha: 0.12),
          alertBorder: Colors.white.withValues(alpha: 0.24),
          alertFg: Colors.white,
          alertIcon: Icons.info_outline_rounded,
        );
      case ProfileSubscriptionVisualState.expiredOrOnHold:
        return _CardVisualSpec(
          title: isOnHold ? 'Obuna to‘xtatilgan' : 'Obuna muddati tugagan',
          subtitle: isOnHold
              ? 'To‘lov usulini Google Play’da tekshiring'
              : 'Hozir Bepul tarif faol',
          badgeText: isOnHold ? 'TO‘XTATILGAN' : 'TUGAGAN',
          badgeBg: const Color(0xFFFCA5A5),
          badgeFg: const Color(0xFF7F1D1D),
          gradientColors: const [
            Color(0xFF334155),
            Color(0xFF1E293B),
          ],
          borderColor: const Color(0xFFF87171).withValues(alpha: 0.55),
          shadowColor: Colors.black.withValues(alpha: 0.25),
          iconGradient: const [Color(0xFFFCA5A5), Color(0xFFEF4444)],
          iconForeground: Colors.white,
          icon: Icons.lock_clock_rounded,
          progressColor: const Color(0xFFFCA5A5),
          alertBanner: isOnHold
              ? "To‘lovni Google Play’da yangilang"
              : 'Obuna muddati tugagan. Istalgan vaqtda qayta ulanishingiz mumkin.',
          alertBg: const Color(0xFFFEF2F2),
          alertBorder: const Color(0xFFFCA5A5),
          alertFg: const Color(0xFF991B1B),
          alertIcon: Icons.history_rounded,
        );
      case ProfileSubscriptionVisualState.free:
        return _CardVisualSpec(
          title: 'MathCity Bepul tarif',
          subtitle: 'Pro yoki Max bilan o‘qishni tezlashtiring',
          badgeText: 'FREE',
          badgeBg: const Color(0xFFFEF3C7),
          badgeFg: const Color(0xFFB45309),
          gradientColors: const [
            Color(0xFF064E3B),
            Color(0xFF047857),
            Color(0xFF059669),
          ],
          borderColor: Colors.white.withValues(alpha: 0.18),
          shadowColor: const Color(0xFF047857).withValues(alpha: 0.32),
          iconGradient: const [Color(0xFFFEF3C7), Color(0xFFFDE68A)],
          iconForeground: const Color(0xFFB45309),
          icon: Icons.star_rounded,
          progressColor: const Color(0xFFFEF3C7),
        );
    }
  }
}

class _CardVisualSpec {
  final String title;
  final String subtitle;
  final String badgeText;
  final Color badgeBg;
  final Color badgeFg;
  final List<Color> gradientColors;
  final Color borderColor;
  final Color shadowColor;
  final List<Color> iconGradient;
  final Color iconForeground;
  final IconData icon;
  final Color progressColor;
  final String? alertBanner;
  final Color? alertBg;
  final Color? alertBorder;
  final Color? alertFg;
  final IconData? alertIcon;

  const _CardVisualSpec({
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeBg,
    required this.badgeFg,
    required this.gradientColors,
    required this.borderColor,
    required this.shadowColor,
    required this.iconGradient,
    required this.iconForeground,
    required this.icon,
    required this.progressColor,
    this.alertBanner,
    this.alertBg,
    this.alertBorder,
    this.alertFg,
    this.alertIcon,
  });
}

class _StatusPill extends StatelessWidget {
  final String text;
  final Color bgColor;
  final Color textColor;

  const _StatusPill({
    required this.text,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final String label;

  const _FeatureChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_rounded,
            size: 13,
            color: Color(0xFFFFD66B),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryCtaButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  const _PrimaryCtaButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFFFD66B),
          foregroundColor: const Color(0xFF2A1B7A),
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.18),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.55),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

class _SecondaryTextAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  const _SecondaryTextAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15, color: Colors.white.withValues(alpha: 0.9)),
      label: Text(
        label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.92),
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

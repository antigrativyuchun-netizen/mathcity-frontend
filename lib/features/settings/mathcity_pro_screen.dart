import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/branding/app_branding.dart';
import '../../core/config/families_policy.dart';
import '../../core/billing/play_billing_service.dart';
import '../../core/pricing/payment_policy.dart';
import '../../core/pricing/pricing_provider.dart';
import '../../core/pricing/pricing_model.dart';
import '../../core/responsive/screen_size.dart';
import '../../core/subscription/subscription_service.dart';
import '../../core/widgets/flip_countdown_banner.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/promo_dialog_controller.dart';
import '../../shared/providers/student_provider.dart';
import '../payment/widgets/subscription_checkout_sheet.dart';

class MathCityProScreen extends ConsumerStatefulWidget {
  final String? initialPlan;
  final bool? googlePlayBuildOverride;
  final String? externalPaymentsModeOverride;
  final bool? playUiPreviewOverride;
  @visibleForTesting
  final bool? seasonalBrandingOverride;
  const MathCityProScreen({
    super.key,
    this.initialPlan,
    this.googlePlayBuildOverride,
    this.externalPaymentsModeOverride,
    this.playUiPreviewOverride,
    this.seasonalBrandingOverride,
  });

  @override
  ConsumerState<MathCityProScreen> createState() => _MathCityProScreenState();
}

class _MathCityProScreenState extends ConsumerState<MathCityProScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _mascotController;
  late AnimationController _starController;
  late AnimationController _pulseController;

  bool _isLoading = false;
  int _selectedPlanIndex = 2; // Default: Max 1 oylik (index 2)

  bool get _isGooglePlayBuild => PaymentPolicy.isGooglePlayDistribution(
        googlePlayOverride: widget.googlePlayBuildOverride,
      );

  String get _brandLogoAsset => widget.seasonalBrandingOverride == null
      ? AppBranding.logo
      : AppBranding.logoFor(isNewYear: widget.seasonalBrandingOverride!);

  void _setBillingCycle({required bool yearly}) {
    final isMaxSelected = _selectedPlanIndex >= 2;
    setState(() {
      if (isMaxSelected) {
        _selectedPlanIndex = yearly ? 3 : 2;
      } else {
        _selectedPlanIndex = yearly ? 1 : 0;
      }
    });
  }

  void _selectTier({required bool isMaxTier}) {
    final isYearly = _selectedPlanIndex == 1 || _selectedPlanIndex == 3;
    setState(() {
      if (isMaxTier) {
        _selectedPlanIndex = isYearly ? 3 : 2;
      } else {
        _selectedPlanIndex = isYearly ? 1 : 0;
      }
    });
  }

  bool get _isYearlySelected =>
      _selectedPlanIndex == 1 || _selectedPlanIndex == 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_isGooglePlayBuild) {
      Future.microtask(() {
        if (mounted) {
          unawaited(ref.read(playBillingProvider.notifier).initialize());
        }
      });
    }

    if (widget.initialPlan != null) {
      final p = widget.initialPlan!.toUpperCase();
      final isProExplicit = p.contains('PRO') && !p.contains('MAX');
      final isYearly = p.contains('YEAR') || p.contains('YILLIK');
      if (isProExplicit) {
        _selectedPlanIndex = isYearly ? 1 : 0;
      } else {
        _selectedPlanIndex = isYearly ? 3 : 2;
      }
    } else {
      _selectedPlanIndex = 2;
    }

    // Entering the Pro screen cancels remaining auto-promos
    PromoDialogController.instance.cancelPromoFlow();

    _mascotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);

    _starController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(studentProvider.notifier).refreshProfile());
      unawaited(ref.read(pricingProvider.notifier).refreshPricing());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mascotController.dispose();
    _starController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _handlePurchase() {
    final student = ref.read(studentProvider).student;
    if (student?.isMax == true) return;
    if (student?.isPro == true && _selectedPlanIndex < 2) {
      setState(() {
        _selectedPlanIndex = _isYearlySelected ? 3 : 2;
      });
    }
    unawaited(_startGooglePlayPurchase());
  }

  String _selectedGooglePlayPlanId() {
    switch (_selectedPlanIndex) {
      case 0:
        return 'pro_monthly';
      case 1:
        return 'pro_yearly';
      case 2:
        return 'max_monthly';
      default:
        return 'max_yearly';
    }
  }

  PlayPlanOffer? _playOffer(String planId) {
    return ref.read(playBillingProvider).offersByPlanId[planId];
  }

  bool _hasPlayPrice(String planId) => _playOffer(planId)?.canPurchase ?? false;

  bool _isCtaEnabled(bool isPro, bool isMax) {
    final playLoading =
        _isGooglePlayBuild && ref.read(playBillingProvider).isLoading;
    if (_isLoading || playLoading) return false;
    if (isMax) return false;
    if (_isGooglePlayBuild) {
      if (!_hasPlayPrice(_selectedGooglePlayPlanId())) return false;
      if (isPro && _selectedPlanIndex < 2) return false;
    }
    return true;
  }

  /// Builds the unified tariff flow shared by phone, tablet, and desktop layouts:
  /// - Active Max banner (hides upgrade CTAs)
  /// - Active Pro banner + Max upgrade note
  /// - Discount header ribbon (free users only)
  /// - Segmented Oylik / Yillik switch
  /// - Pro & Max animated selection cards bound strictly to Google [ProductDetails]
  Widget _buildTariffSelectionFlow({
    required dynamic student,
    required bool isPro,
    required bool isMax,
    required bool disableAnim,
    required PricingData pricing,
    required bool hasActiveDiscount,
  }) {
    final planSuffix = _isYearlySelected ? 'yearly' : 'monthly';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isMax)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF381566), Color(0xFF1E0E36)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
            ),
            child: Column(
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.stars_rounded,
                        color: Color(0xFFFFD700), size: 24),
                    SizedBox(width: 8),
                    Text(
                      'MathCity Max faol',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Builder(
                  builder: (context) {
                    final snap = ref.watch(subscriptionSnapshotProvider);
                    return Column(
                      children: [
                        Text(
                          snap.renewalOrExpiryLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFFFD66B),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'MAX obunasi yangilanishiga: ${snap.formatCountdownFull()}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFE9D5FF),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 4),
                const Text(
                  'Premium darslar • 5x Coinlar',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFFA9A4CF), fontSize: 11.5),
                ),
              ],
            ),
          )
        else ...[
          if (isPro) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF10B981), width: 1.2),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_rounded,
                      color: Color(0xFF10B981), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MathCity Pro faol',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        Builder(
                          builder: (context) {
                            final snap = ref.watch(subscriptionSnapshotProvider);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  snap.renewalOrExpiryLabel,
                                  style: const TextStyle(
                                    color: Color(0xFFFFD66B),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'PRO obunasi yangilanishiga: ${snap.formatCountdownFull()}',
                                  style: const TextStyle(
                                    color: Color(0xFFD1FAE5),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF6C47FF).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF6C47FF).withValues(alpha: 0.4),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      color: Color(0xFFFFD66B), size: 15),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Max ga o‘tilganda Pro obuna Google Play orqali almashtiriladi va Premium darslar darhol ochiladi.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (hasActiveDiscount) ...[
            _buildDiscountHeaderRibbon(pricing),
            const SizedBox(height: 14),
          ],
          _buildBillingPeriodSegmentedControl(disableAnim),
          const SizedBox(height: 14),
          if (!isPro) ...[
            _buildAnimatedTierCard(
              isMaxTier: false,
              isSelected: _selectedPlanIndex < 2,
              disableAnim: disableAnim,
              planId: 'pro_$planSuffix',
              onTap: () => _selectTier(isMaxTier: false),
            ),
            const SizedBox(height: 12),
          ],
          _buildAnimatedTierCard(
            isMaxTier: true,
            isSelected: _selectedPlanIndex >= 2,
            disableAnim: disableAnim,
            planId: 'max_$planSuffix',
            onTap: () => _selectTier(isMaxTier: true),
          ),
        ],
      ],
    );
  }

  Widget _buildStickyMobileCtaBar({
    required bool isPro,
    required bool isMax,
    required bool disableAnim,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0A26).withValues(alpha: 0.96),
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (!disableAnim && !isPro && _isCtaEnabled(isPro, isMax))
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final pulseValue = _pulseController.value;
                  final pulseScale = 1.0 + (pulseValue * 0.04);
                  final pulseOpacity = (1.0 - pulseValue) * 0.4;
                  return Positioned.fill(
                    child: Transform.scale(
                      scale: pulseScale,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: const Color(0xFFFFD66B)
                                .withValues(alpha: pulseOpacity),
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            _buildPrimaryCtaButton(
              isPro: isPro,
              isMax: isMax,
              disableAnim: disableAnim,
            ),
          ],
        ),
      ),
    );
  }

  String _formatUzs(int amount) {
    final raw = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) buf.write(' ');
      buf.write(raw[i]);
    }
    return '$buf UZS';
  }

  PricingPlan _catalogPlanFor(PricingData pricing, String planId) {
    switch (planId) {
      case 'pro_monthly':
        return pricing.monthlyPlan;
      case 'pro_yearly':
        return pricing.yearlyPlan;
      case 'max_monthly':
        return pricing.maxMonthlyPlan;
      default:
        return pricing.maxYearlyPlan;
    }
  }

  String _ctaLabel({required bool isPro, required bool isMax}) {
    if (isMax) return 'Max faol ✓';
    final planId = _selectedGooglePlayPlanId();
    final offer = ref.watch(playBillingProvider).offersByPlanId[planId];
    String? price =
        (offer != null && offer.canPurchase) ? offer.firstPaymentPrice : null;
    if (price == null && !_isGooglePlayBuild) {
      final catalogPlan =
          _catalogPlanFor(ref.watch(pricingProvider).data, planId);
      price = _formatUzs(catalogPlan.finalPrice);
    }

    if (isPro) {
      return price != null ? 'Max ga o‘tish • $price' : 'Max ga o‘tish';
    }
    if (_selectedPlanIndex >= 2) {
      return price != null ? 'Max ga ulanish • $price' : 'Max ga ulanish';
    }
    return price != null ? 'Pro olish • $price' : 'Pro olish';
  }

  Future<void> _startGooglePlayPurchase() async {
    final planId = _selectedGooglePlayPlanId();
    final student = ref.read(studentProvider).student;
    if (student != null && student.isGuest) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              'Obuna xarid qilish uchun avval hisobingizga kiring (Google yoki login/parol).'),
          backgroundColor: const Color(0xFF6A4CFF),
          action: SnackBarAction(
            label: 'Kirish',
            textColor: Colors.white,
            onPressed: () => context.push('/login'),
          ),
        ),
      );
      return;
    }
    final isProUpgrade = student?.isPro == true && planId.startsWith('max_');
    final String planTitle;
    switch (planId) {
      case 'pro_monthly':
        planTitle = 'MathCity Pro • 1 Oylik';
        break;
      case 'pro_yearly':
        planTitle = 'MathCity Pro • 1 Yillik';
        break;
      case 'max_monthly':
        planTitle = 'MathCity Max • 1 Oylik';
        break;
      default:
        planTitle = 'MathCity Max • 1 Yillik';
    }
    final completed = await SubscriptionCheckoutSheet.show(
      context,
      planId: planId,
      planTitle: planTitle,
      isYearly: planId.endsWith('_yearly'),
      isUpgradeFromPro: isProUpgrade,
      googlePlayBuildOverride: widget.googlePlayBuildOverride,
      externalPaymentsModeOverride: widget.externalPaymentsModeOverride,
      playUiPreviewOverride: widget.playUiPreviewOverride,
    );
    if (completed == true && mounted && context.canPop()) {
      context.pop(true);
    }
  }

  Widget _buildPlayPriceStatusNotice(bool isPro, bool isMax) {
    if (isMax || !_isGooglePlayBuild) return const SizedBox.shrink();
    final playState = ref.watch(playBillingProvider);
    final planId = _selectedGooglePlayPlanId();
    if (!playState.isLoading && _hasPlayPrice(planId)) {
      return const SizedBox.shrink();
    }
    final reason = playState.isLoading
        ? 'Google Play narxlari yuklanmoqda...'
        : (playState.unavailableReasonForPlan(
              planId,
              googlePlayOverride: _isGooglePlayBuild,
            ) ??
            'Obuna hozircha mavjud emas, keyinroq urinib ko‘ring');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFFD66B).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          if (playState.isLoading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFFFD66B),
              ),
            )
          else
            const Icon(
              Icons.info_outline_rounded,
              color: Color(0xFFFFD66B),
              size: 18,
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              reason,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          if (_isGooglePlayBuild && !playState.isLoading)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFFFD66B),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                final notifier = ref.read(playBillingProvider.notifier);
                if (playState.isInitialized) {
                  notifier.refreshCatalogAndPrices();
                } else {
                  notifier.initialize();
                }
              },
              child: const Text(
                'Qayta urinish',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBillingPeriodSegmentedControl(bool disableAnim) {
    final isYearly = _isYearlySelected;
    final dur = disableAnim ? Duration.zero : const Duration(milliseconds: 220);

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: dur,
            curve: Curves.easeOutCubic,
            alignment: isYearly ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD66B), Color(0xFFF5A623)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFD66B).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  selected: !isYearly,
                  label: 'Oylik tarif',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _setBillingCycle(yearly: false),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: dur,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: !isYearly
                              ? const Color(0xFF1C1450)
                              : Colors.white70,
                        ),
                        child: const Text('Oylik'),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: isYearly,
                  label: 'Yillik tarif',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _setBillingCycle(yearly: true),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: dur,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: isYearly
                              ? const Color(0xFF1C1450)
                              : Colors.white70,
                        ),
                        child: const Text('Yillik'),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedTierCard({
    required bool isMaxTier,
    required bool isSelected,
    required bool disableAnim,
    required String planId,
    required VoidCallback onTap,
  }) {
    final dur = disableAnim ? Duration.zero : const Duration(milliseconds: 220);
    final playState = ref.watch(playBillingProvider);
    final pricing = ref.watch(pricingProvider).data;
    final offer = playState.offersByPlanId[planId];
    final catalogPlan = _catalogPlanFor(pricing, planId);

    final bool hasPlayPrice = offer != null && offer.canPurchase;
    final bool hasCatalogPrice = !_isGooglePlayBuild;
    final bool hasPrice = hasPlayPrice || hasCatalogPrice;

    final String priceText;
    String? oldPriceText;
    int discountPercent = 0;

    if (hasPlayPrice) {
      priceText = offer.firstPaymentPrice;
      if (offer.hasDiscountOffer &&
          offer.firstPaymentPrice != offer.recurringPrice) {
        oldPriceText = offer.recurringPrice;
        discountPercent = 30;
      }
    } else if (hasCatalogPrice) {
      priceText = _formatUzs(catalogPlan.finalPrice);
      if (catalogPlan.isDiscounted &&
          catalogPlan.finalPrice < catalogPlan.basePrice) {
        oldPriceText = _formatUzs(catalogPlan.basePrice);
        discountPercent = catalogPlan.discountPercent > 0
            ? catalogPlan.discountPercent
            : 30;
      }
    } else {
      priceText =
          playState.isLoading ? 'Yuklanmoqda...' : 'Narx hozir mavjud emas';
    }

    // On Google Play builds, _buildPlayPriceStatusNotice already displays the
    // unavailability reason with a retry button right above the CTA so avoid
    // duplicating the exact same text inside every tier card.
    final unavailableReason = !hasPlayPrice &&
            !_isGooglePlayBuild &&
            !playState.isLoading
        ? playState.unavailableReasonForPlan(
            planId,
            googlePlayOverride: _isGooglePlayBuild,
          )
        : null;
    final periodUnit = _isYearlySelected ? '/ yil' : '/ oy';

    final cardGradient = isMaxTier
        ? (isSelected
            ? const [Color(0xFF4C1D95), Color(0xFF28105C)]
            : const [Color(0xFF2A1550), Color(0xFF180B32)])
        : (isSelected
            ? const [Color(0xFF2E1C7A), Color(0xFF1E1452)]
            : const [Color(0xFF211654), Color(0xFF150F38)]);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: (!disableAnim && isSelected) ? 1.015 : 1.0,
          duration: dur,
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: dur,
            curve: Curves.easeOutCubic,
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: cardGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFFFFD700)
                    : (isMaxTier
                        ? const Color(0xFF7C3AED).withValues(alpha: 0.5)
                        : Colors.white.withValues(alpha: 0.18)),
                width: isSelected ? 2.2 : 1.2,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: const Color(0xFFFFD66B).withValues(alpha: 0.25),
                        blurRadius: 18,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isMaxTier
                              ? const [Color(0xFFFFB800), Color(0xFFFF8A00)]
                              : const [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isMaxTier
                            ? Icons.stars_rounded
                            : Icons.workspace_premium_rounded,
                        color: isMaxTier ? Colors.black : Colors.white,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          isMaxTier ? 'MathCity Max' : 'MathCity Pro',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedContainer(
                      duration: dur,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFFFD66B)
                            : Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isSelected) ...[
                            const Icon(Icons.check_circle_rounded,
                                size: 13, color: Color(0xFF1C1450)),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            isSelected ? 'Tanlandi' : 'Tanlash',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: isSelected
                                  ? const Color(0xFF1C1450)
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isMaxTier
                              ? const [Color(0xFFFFB800), Color(0xFFFF8A00)]
                              : const [Color(0xFF3B82F6), Color(0xFF7C3AED)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isMaxTier ? 'Maksimal imkoniyatlar' : 'Eng ommabop',
                        maxLines: 1,
                        style: TextStyle(
                          color: isMaxTier ? Colors.black : Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.25,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  isMaxTier
                      ? '📚 Premium darslar • 🪙 5x Coinlar'
                      : '📖 1–11-sinf darslari • 🪙 2x Coinlar',
                  style: TextStyle(
                    color: isMaxTier
                        ? const Color(0xFFFFD66B)
                        : const Color(0xFFC7D2FE),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: dur,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: child,
                  ),
                  child: Column(
                    key: ValueKey('$planId:$priceText'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasPrice &&
                          oldPriceText != null &&
                          discountPercent > 0) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              oldPriceText,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.lineThrough,
                                decorationColor: const Color(0xFFEF4444),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFD700),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '-$discountPercent%',
                                style: const TextStyle(
                                  color: Color(0xFF3B1700),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: Text(
                              priceText,
                              style: TextStyle(
                                color: hasPrice
                                    ? (isSelected
                                        ? const Color(0xFFFFD66B)
                                        : Colors.white)
                                    : const Color(0xFFFDE68A),
                                fontSize: hasPrice ? 20 : 14.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (hasPrice) ...[
                            const SizedBox(width: 6),
                            Text(
                              periodUnit,
                              style: const TextStyle(
                                color: Color(0xFFA9A4CF),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (hasCatalogPrice && catalogPlan.isDiscounted && catalogPlan.savings > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Tejaysiz: ${_formatUzs(catalogPlan.savings)}',
                          style: const TextStyle(
                            color: Color(0xFF34D399),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                      if (unavailableReason != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          unavailableReason,
                          style: const TextStyle(
                            color: Color(0xFFA9A4CF),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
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
    );
  }

  Widget _buildPrimaryCtaButton({
    required bool isPro,
    required bool isMax,
    required bool disableAnim,
  }) {
    final enabled = _isCtaEnabled(isPro, isMax);
    final label = _ctaLabel(isPro: isPro, isMax: isMax);
    final dur = disableAnim ? Duration.zero : const Duration(milliseconds: 200);

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: enabled
              ? const LinearGradient(
                  colors: [Color(0xFFFFD66B), Color(0xFFF5A623)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: enabled ? null : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(28),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: const Color(0xFFFFD66B).withValues(alpha: 0.42),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: const Color(0xFF1C1450),
            disabledForegroundColor: Colors.white60,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          onPressed: enabled ? _handlePurchase : null,
          child: _isLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: Color(0xFF1C1450),
                    strokeWidth: 2.5,
                  ),
                )
              : AnimatedSwitcher(
                  duration: dur,
                  child: FittedBox(
                    key: ValueKey(label),
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.bolt_rounded, size: 21),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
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

  Widget _buildDebugDiagnosticsSection() {
    if (!kDebugMode) return const SizedBox.shrink();
    final playState = ref.watch(playBillingProvider);
    final planId = _selectedGooglePlayPlanId();
    final offer = playState.offersByPlanId[planId];

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: Colors.white.withValues(alpha: 0.05),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            dense: true,
            collapsedIconColor: Colors.white70,
            iconColor: const Color(0xFFFFD66B),
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            title: const Text(
              'Play Billing diagnostikasi',
              style: TextStyle(
                color: Color(0xFFFFD66B),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            children: [
              _diagRow(
                  'Distribution', _isGooglePlayBuild ? 'play' : 'non-play'),
              _diagRow('Billing available', '${playState.isStoreAvailable}'),
              _diagRow('Install source', playState.installSource ?? 'noma’lum'),
              _diagRow(
                'Requested IDs',
                playState.requestedProductIds.isEmpty
                    ? '—'
                    : playState.requestedProductIds.join(', '),
              ),
              _diagRow(
                'Found IDs',
                playState.foundProductIds.isEmpty
                    ? 'yo‘q'
                    : playState.foundProductIds.join(', '),
              ),
              _diagRow(
                'Not found IDs',
                playState.notFoundProductIds.isEmpty
                    ? 'yo‘q'
                    : playState.notFoundProductIds.join(', '),
              ),
              _diagRow(
                'Offers',
                playState.foundOfferKeys.isEmpty
                    ? 'topilmadi'
                    : playState.foundOfferKeys.join(' | '),
              ),
              _diagRow(
                'Selected ($planId)',
                offer != null
                    ? '${offer.productId}:${offer.basePlanId} (offer: ${offer.offerId ?? 'base'})'
                    : 'narx yo‘q',
              ),
              _diagRow('Error type', playState.catalogErrorType.name),
              if (playState.storeQueryError != null)
                _diagRow('Store error', playState.storeQueryError!),
              if (playState.errorMessage != null)
                _diagRow('Message', playState.errorMessage!),
            ],
          ),
        ),
      ),
    );
  }

  Widget _diagRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              color: Color(0xFFA9A4CF),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreGooglePlayPurchases() async {
    await ref.read(playBillingProvider.notifier).restorePurchases();
    if (!mounted) return;
    final playState = ref.read(playBillingProvider);
    final msg = playState.errorMessage ?? playState.statusMessage;
    if (msg != null && msg.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = ref.watch(studentProvider).student;
    final isMax = student?.isMax == true;
    final isPro = student?.isPro == true;
    if (FamiliesPolicy.hidePurchases) {
      return _buildFamiliesFreeScreen(context, isPro: isPro, isMax: isMax);
    }
    final disableAnim = MediaQuery.of(context).disableAnimations;
    final pricing = ref.watch(pricingProvider).data;
    final hasActiveDiscount = !isMax && pricing.hasActiveDiscount;
    final screenWidth = MediaQuery.of(context).size.width;
    if (!context.isCompact) {
      return _buildWideProScreen(
        context,
        student: student,
        isPro: isPro,
        isMax: isMax,
        disableAnim: disableAnim,
        pricing: pricing,
        hasActiveDiscount: hasActiveDiscount,
        screenWidth: screenWidth,
      );
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.0, -0.4),
            radius: 1.2,
            colors: [
              Color(0xFF4A2BD6), // vibrant purple center glow
              Color(0xFF1C1450), // deep violet
              Color(0xFF0C0A22), // cosmic dark background
            ],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: Stack(
          children: [
            if (hasActiveDiscount && pricing.festiveThemeEnabled)
              const Positioned.fill(
                child: SnowfallOverlay(
                  flakeCount: 30,
                  opacity: 0.55,
                  isDark: true,
                ),
              ),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
              // Scrollable Body (never overlapped by sticky CTA bar)
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Column(
                    children: [
                      // Top Bar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Semantics(
                            label: 'Yopish',
                            button: true,
                            child: InkWell(
                              onTap: () => context.pop(),
                              borderRadius: BorderRadius.circular(22),
                              child: Container(
                                width: 44,
                                height: 44,
                                alignment: Alignment.center,
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.12),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.15),
                                      width: 1,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Text(
                            'MathCity PRO',
                            style: TextStyle(
                              color: Color(0xFFFFD66B),
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(width: 44), // Balancer
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Mascot Robot Hero with Halo and Stars (Balanced EdTech Size)
                      SizedBox(
                        width: 180,
                        height: 140,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Radial Halo Glow behind robot
                            RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _mascotController,
                                builder: (context, child) {
                                  final scale = disableAnim
                                      ? 1.0
                                      : (1.0 + _mascotController.value * 0.08);
                                  final opacity = disableAnim
                                      ? 0.7
                                      : (0.55 + _mascotController.value * 0.45);
                                  return Transform.scale(
                                    scale: scale,
                                    child: Container(
                                      width: 140,
                                      height: 140,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                          colors: [
                                            const Color(0xFFFFD66B)
                                                .withOpacity(opacity * 0.4),
                                            const Color(0xFF6C47FF)
                                                .withOpacity(opacity * 0.25),
                                            Colors.transparent,
                                          ],
                                          stops: const [0.0, 0.45, 1.0],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),

                            // Sparkling Star 1 (Top-Left)
                            Positioned(
                              top: 14,
                              left: 16,
                              child: _buildSparkle(
                                  14, _starController, 0.0, disableAnim),
                            ),

                            // Sparkling Star 2 (Top-Right)
                            Positioned(
                              top: 18,
                              right: 18,
                              child: _buildSparkle(
                                  12, _starController, 0.4, disableAnim),
                            ),

                            // Circular Golden Brand Logo (1:1 aspect ratio, ClipOval, soft glow)
                            _CircularGoldenBrandLogo(
                              assetPath: _brandLogoAsset,
                              size: 112,
                              animation: _mascotController,
                              disableAnim: disableAnim,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 10),

                      // Title & Subtitle
                      RichText(
                        textAlign: TextAlign.center,
                        text: const TextSpan(
                          text: 'MathCity ',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                          children: [
                            TextSpan(
                              text: 'Pro',
                              style: TextStyle(
                                color: Color(0xFFFFD66B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Matematikani o‘ynab va tushunib o‘rganing',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFA9A4CF),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Three Metrics Panel (New Year 2027 Frosted Glass)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                vertical: 14, horizontal: 10),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.white.withValues(alpha: 0.14),
                                  Colors.white.withValues(alpha: 0.05),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.22),
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                    child: _buildMetricCol(
                                        'Mashqlar', 'Mustaqil ish')),
                                Container(
                                    width: 1,
                                    height: 32,
                                    color: Colors.white.withValues(alpha: 0.18)),
                                Expanded(
                                    child:
                                        _buildMetricCol('Full', 'darsliklar')),
                                Container(
                                    width: 1,
                                    height: 32,
                                    color: Colors.white.withValues(alpha: 0.18)),
                                Expanded(
                                    child: _buildMetricCol('0', 'reklama')),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // 6 Pro Benefits List
                      _buildAllBenefitCards(isWide: false),

                      const SizedBox(height: 18),

                      // Active Max / Pro banner OR Tariff selection flow
                      _buildTariffSelectionFlow(
                        student: student,
                        isPro: isPro,
                        isMax: isMax,
                        disableAnim: disableAnim,
                        pricing: pricing,
                        hasActiveDiscount: hasActiveDiscount,
                      ),

                      const SizedBox(height: 18),

                      // Transparent renewal disclosure
                      if (hasActiveDiscount) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.04),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Colors.white.withOpacity(0.08)),
                          ),
                          child: const Text(
                            'Chegirma birinchi to‘lov davri uchun amal qiladi. Keyingi davrlarda standart tarif narxida yangilanadi. Istalgan vaqtda bekor qilish mumkin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFFA9A4CF),
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Footer disclaimer
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Istalgan vaqtda bekor qilish mumkin · ',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF9C96C8),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => context.push('/terms'),
                            child: const Text(
                              'Shartlar',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                          const Text(
                            ' · ',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF9C96C8),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => context.push('/privacy-policy'),
                            child: const Text(
                              'Maxfiylik',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildPlayPriceStatusNotice(isPro, isMax),
                      if (_isGooglePlayBuild)
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: _isLoading
                                  ? null
                                  : _restoreGooglePlayPurchases,
                              child: const Text(
                                'Google Play xaridlarini tiklash',
                                style: TextStyle(color: Colors.white70),
                              ),
                            ),
                            TextButton(
                              onPressed: () => ref
                                  .read(playBillingProvider.notifier)
                                  .openManageSubscriptions(),
                              child: const Text(
                                'Obunani boshqarish',
                                style: TextStyle(color: Colors.white70),
                              ),
                            ),
                          ],
                        ),
                      if (kDebugMode && _isGooglePlayBuild)
                        _buildDebugDiagnosticsSection(),
                    ],
                  ),
                ),
              ),

              if (!isMax)
                _buildStickyMobileCtaBar(
                  isPro: isPro,
                  isMax: isMax,
                  disableAnim: disableAnim,
                )
              else
                const SafeArea(top: false, child: SizedBox.shrink()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscountHeaderRibbon(PricingData pricing) {
    return FlipCountdownBanner(pricing: pricing, compact: false);
  }

  Widget _buildSparkle(double size, AnimationController controller,
      double offset, bool disableAnim) {
    if (disableAnim) {
      return Icon(Icons.auto_awesome,
          color: const Color(0xFFFFD66B).withOpacity(0.85), size: size);
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final val = (controller.value + offset) % 1.0;
          final scale = 0.7 + (math.sin(val * math.pi * 2) + 1.0) * 0.22;
          final opacity = 0.25 + (math.sin(val * math.pi * 2) + 1.0) * 0.35;
          return Transform.scale(
            scale: scale,
            child: Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Icon(
                Icons.auto_awesome,
                color: const Color(0xFFFFD66B),
                size: size,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricCol(String top, String bottom) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            top,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            bottom,
            style: const TextStyle(
              color: Color(0xFFA9A4CF),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAllBenefitCards({required bool isWide}) {
    final benefits = [
      (
        icon: Icons.smart_toy_rounded,
        tileColor: const Color(0x2BFFD66B),
        iconColor: const Color(0xFFFFD66B),
        title: 'Pro: Max: Cheksiz',
        description:
            'Mavzularni takrorlang va mini-test orqali bilimni tekshiring.',
      ),
      (
        icon: Icons.menu_book_rounded,
        tileColor: const Color(0x338B6BFF),
        iconColor: const Color(0xFFB8A6FF),
        title: 'To‘liq matematika darsliklari',
        description:
            '1–11-sinf barcha mavzulari ochiq. SAT va Mental arifmetika (Premium darslar) esa Max tarifida.',
      ),
      (
        icon: Icons.calculate_rounded,
        tileColor: const Color(0x333B82F6),
        iconColor: const Color(0xFF60A5FA),
        title: 'Cheksiz mashqlar',
        description:
            'Kunlik cheklovlarsiz mashq qiling va o‘z tempingizda rivojlaning.',
      ),
      (
        icon: Icons.verified_user_rounded,
        tileColor: const Color(0x3310B981),
        iconColor: const Color(0xFF34D399),
        title: 'Reklamasiz o‘qish muhiti',
        description:
            'Hech qanday reklama va to‘xtatishlarsiz, toza o‘qish maydoni.',
      ),
      (
        icon: Icons.monetization_on_rounded,
        tileColor: const Color(0x33F59E0B),
        iconColor: const Color(0xFFFBBF24),
        title: 'Pro: 2x · Max: 5x Coin va XP',
        description:
            'Pro da 2 baravar (2 coin / 20 XP), Max da 5 baravar (5 coin / 50 XP) mukofot!',
      ),
      (
        icon: Icons.workspace_premium_rounded,
        tileColor: const Color(0x33EC4899),
        iconColor: const Color(0xFFF472B6),
        title: 'Qo‘shimcha premium imkoniyatlar',
        description:
            'Uy qurishdagi eksklyuziv buyumlar va maxsus reyting sovrinlari.',
      ),
    ];

    return Column(
      children: benefits.map((b) {
        return Padding(
          padding: EdgeInsets.only(bottom: isWide ? 16 : 12),
          child: _buildBenefitItem(
            icon: b.icon,
            tileColor: b.tileColor,
            iconColor: b.iconColor,
            title: b.title,
            description: b.description,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildBenefitItem({
    required IconData icon,
    required Color tileColor,
    required Color iconColor,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tileColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFFA9A4CF),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFamiliesFreeScreen(
    BuildContext context, {
    required bool isPro,
    required bool isMax,
  }) {
    final statusTitle = isMax
        ? 'MathCity Max faol'
        : (isPro ? 'MathCity Pro faol' : 'Barcha darslar bepul ochiq');
    return Scaffold(
      appBar: AppBar(
        title: const Text('MathCity AI'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/kids');
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      size: 48,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      statusTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'MathCity AI Families talqinida barcha matematika, SAT va Mental arifmetika darslari bepul ochiq. Ilova ichida to‘lovlar o‘chirilgan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, height: 1.45),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.menu_book_rounded),
                        label: const Text('Darslarga qaytish'),
                        onPressed: () => context.go('/kids/lessons'),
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

  Widget _buildWideProScreen(
    BuildContext context, {
    required dynamic student,
    required bool isPro,
    required bool isMax,
    required bool disableAnim,
    required PricingData pricing,
    required bool hasActiveDiscount,
    required double screenWidth,
  }) {
    final isDesktop = screenWidth >= 1024;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.0, -0.4),
            radius: 1.4,
            colors: [
              Color(0xFF4A2BD6),
              Color(0xFF1C1450),
              Color(0xFF0C0A22),
            ],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: Stack(
          children: [
            if (hasActiveDiscount && pricing.festiveThemeEnabled)
              const Positioned.fill(
                child: SnowfallOverlay(
                  flakeCount: 34,
                  opacity: 0.50,
                  isDark: true,
                ),
              ),
            SafeArea(
              child: Column(
                children: [
              // Top Bar with Close button
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Semantics(
                      label: 'Yopish',
                      button: true,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: InkWell(
                          onTap: () => context.pop(),
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.18),
                                width: 1.2,
                              ),
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Row(
                      children: [
                        Icon(Icons.star_rounded,
                            color: Color(0xFFFFD66B), size: 22),
                        SizedBox(width: 8),
                        Text(
                          'MathCity PRO',
                          style: TextStyle(
                            color: Color(0xFFFFD66B),
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),

              // Main content
              Expanded(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isDesktop ? 1080 : 680,
                      ),
                      child: isDesktop
                          ? _buildDesktopProLayout(
                              student: student,
                              isPro: isPro,
                              isMax: isMax,
                              disableAnim: disableAnim,
                              pricing: pricing,
                              hasActiveDiscount: hasActiveDiscount,
                            )
                          : _buildTabletProLayout(
                              student: student,
                              isPro: isPro,
                              isMax: isMax,
                              disableAnim: disableAnim,
                              pricing: pricing,
                              hasActiveDiscount: hasActiveDiscount,
                            ),
                    ),
                  ),
                ),
              ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopProLayout({
    required dynamic student,
    required bool isPro,
    required bool isMax,
    required bool disableAnim,
    required PricingData pricing,
    required bool hasActiveDiscount,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Column: Hero, Features, Metrics, Guarantee
        Expanded(
          flex: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _CircularGoldenBrandLogo(
                    assetPath: _brandLogoAsset,
                    size: 92,
                    animation: _mascotController,
                    disableAnim: disableAnim,
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: const TextSpan(
                            text: 'MathCity ',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                            children: [
                              TextSpan(
                                text: 'Pro',
                                style: TextStyle(
                                  color: Color(0xFFFFD66B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Matematikani o‘ynab va tushunib o‘rganing — barcha cheklovlarsiz',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFA9A4CF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Metrics Panel
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.12),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(child: _buildMetricCol('Mashqlar', 'Mustaqil ish')),
                    Container(
                        width: 1,
                        height: 36,
                        color: Colors.white.withOpacity(0.12)),
                    Expanded(child: _buildMetricCol('Full', 'darsliklar')),
                    Container(
                        width: 1,
                        height: 36,
                        color: Colors.white.withOpacity(0.12)),
                    Expanded(child: _buildMetricCol('0', 'reklama')),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 6 Pro Benefits
              _buildAllBenefitCards(isWide: true),
              const SizedBox(height: 24),

              // Guarantee Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined,
                        color: Color(0xFFFFD66B), size: 30),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '100% Xavfsiz to‘lov kafolati',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 3),
                          const Text(
                            'Google Play rasmiy shlyuzi orqali xavfsiz himoyalangan to‘lov.',
                            style: TextStyle(
                              color: Color(0xFFA9A4CF),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 36),

        // Right Column: Tariffs, Checkout & Status
        Expanded(
          flex: 5,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF261868), Color(0xFF160E42)],
              ),
              borderRadius: BorderRadius.circular(28),
              border:
                  Border.all(color: Colors.white.withOpacity(0.14), width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isMax) ...[
                  const Text(
                    'Obuna rejasini tanlang',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                _buildTariffSelectionFlow(
                  student: student,
                  isPro: isPro,
                  isMax: isMax,
                  disableAnim: disableAnim,
                  pricing: pricing,
                  hasActiveDiscount: hasActiveDiscount,
                ),
                if (hasActiveDiscount && !isMax) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: const Text(
                      'Chegirma birinchi to‘lov davri uchun amal qiladi. Keyingi davrlarda standart tarif narxida yangilanadi. Istalgan vaqtda bekor qilish mumkin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFFA9A4CF),
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _buildPlayPriceStatusNotice(isPro, isMax),
                if (!isMax) ...[
                  _buildPrimaryCtaButton(
                    isPro: isPro,
                    isMax: isMax,
                    disableAnim: disableAnim,
                  ),
                  const SizedBox(height: 14),
                ],
                if (_isGooglePlayBuild)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed:
                            _isLoading ? null : _restoreGooglePlayPurchases,
                        child: const Text(
                          'Google Play xaridlarini tiklash',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                      TextButton(
                        onPressed: () => ref
                            .read(playBillingProvider.notifier)
                            .openManageSubscriptions(),
                        child: const Text(
                          'Obunani boshqarish',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.lock_outline_rounded,
                          color: Color(0xFF9C96C8), size: 14),
                      const SizedBox(width: 6),
                      Text(
                        _isGooglePlayBuild
                            ? 'Google Play orqali xavfsiz to‘lov'
                            : 'Google Play orqali rasmiy to‘lov (Android ilova)',
                        style: const TextStyle(
                          color: Color(0xFF9C96C8),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Istalgan vaqtda bekor qilish mumkin · ',
                        style:
                            TextStyle(fontSize: 11, color: Color(0xFF9C96C8)),
                      ),
                      GestureDetector(
                        onTap: () => context.push('/privacy-policy'),
                        child: const Text(
                          'Maxfiylik',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (kDebugMode && _isGooglePlayBuild)
                  _buildDebugDiagnosticsSection(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabletProLayout({
    required dynamic student,
    required bool isPro,
    required bool isMax,
    required bool disableAnim,
    required PricingData pricing,
    required bool hasActiveDiscount,
  }) {
    return Column(
      children: [
        // Circular Golden Brand Logo
        _CircularGoldenBrandLogo(
          assetPath: _brandLogoAsset,
          size: 128,
          animation: _mascotController,
          disableAnim: disableAnim,
        ),
        const SizedBox(height: 10),
        RichText(
          textAlign: TextAlign.center,
          text: const TextSpan(
            text: 'MathCity ',
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
            children: [
              TextSpan(
                text: 'Pro',
                style: TextStyle(color: Color(0xFFFFD66B)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Matematikani o‘ynab va tushunib o‘rganing',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Color(0xFFA9A4CF),
          ),
        ),
        const SizedBox(height: 20),

        // Metrics
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: Colors.white.withOpacity(0.1), width: 1.2),
          ),
          child: Row(
            children: [
              Expanded(child: _buildMetricCol('Mashqlar', 'Mustaqil ish')),
              Container(
                  width: 1, height: 32, color: Colors.white.withOpacity(0.12)),
              Expanded(child: _buildMetricCol('Full', 'darsliklar')),
              Container(
                  width: 1, height: 32, color: Colors.white.withOpacity(0.12)),
              Expanded(child: _buildMetricCol('0', 'reklama')),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 6 Pro Benefits
        _buildAllBenefitCards(isWide: false),
        const SizedBox(height: 24),

        _buildTariffSelectionFlow(
          student: student,
          isPro: isPro,
          isMax: isMax,
          disableAnim: disableAnim,
          pricing: pricing,
          hasActiveDiscount: hasActiveDiscount,
        ),
        const SizedBox(height: 14),

        if (hasActiveDiscount && !isMax) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: const Text(
              'Chegirma birinchi to‘lov davri uchun amal qiladi. Keyingi davrlarda standart tarif narxida yangilanadi. Istalgan vaqtda bekor qilish mumkin.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Color(0xFFA9A4CF),
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        _buildPlayPriceStatusNotice(isPro, isMax),
        if (!isMax) ...[
          _buildPrimaryCtaButton(
            isPro: isPro,
            isMax: isMax,
            disableAnim: disableAnim,
          ),
          const SizedBox(height: 12),
        ],
        if (_isGooglePlayBuild)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              TextButton(
                onPressed: _isLoading ? null : _restoreGooglePlayPurchases,
                child: const Text(
                  'Google Play xaridlarini tiklash',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              TextButton(
                onPressed: () => ref
                    .read(playBillingProvider.notifier)
                    .openManageSubscriptions(),
                child: const Text(
                  'Obunani boshqarish',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ],
          ),
        const SizedBox(height: 8),

        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Istalgan vaqtda bekor qilish mumkin · ',
                style: TextStyle(fontSize: 12, color: Color(0xFF9C96C8)),
              ),
              GestureDetector(
                onTap: () => context.push('/privacy-policy'),
                child: const Text(
                  'Maxfiylik',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (kDebugMode && _isGooglePlayBuild) _buildDebugDiagnosticsSection(),
      ],
    );
  }
}

/// Circular 1:1 MathCity AI brand logo with golden gradient ring, soft golden
/// glow, and gentle floating + pulse motion (respecting Reduce Motion).
class _CircularGoldenBrandLogo extends StatelessWidget {
  final String assetPath;
  final double size;
  final AnimationController animation;
  final bool disableAnim;

  const _CircularGoldenBrandLogo({
    required this.assetPath,
    required this.size,
    required this.animation,
    required this.disableAnim,
  });

  @override
  Widget build(BuildContext context) {
    final logoCore = Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFE58F),
            Color(0xFFFFBE23),
            Color(0xFF7047F9),
            Color(0xFFFFD66B),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFBE23).withValues(alpha: 0.42),
            blurRadius: size * 0.24,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: const Color(0xFF7047F9).withValues(alpha: 0.36),
            blurRadius: size * 0.28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Container(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF1C1450),
        ),
        child: ClipOval(
          child: AspectRatio(
            aspectRatio: 1.0,
            child: Image.asset(
              assetPath,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );

    if (disableAnim) return logoCore;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final dy = math.sin(animation.value * math.pi) * 5.5;
          final scale = 1.0 + math.sin(animation.value * math.pi) * 0.025;
          return Transform.translate(
            offset: Offset(0, -dy),
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: logoCore,
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/billing/play_billing_service.dart';
import '../../../core/config/families_policy.dart';
import '../../../core/network/api_client.dart';
import '../../../core/pricing/payment_policy.dart';
import '../../../core/pricing/pricing_model.dart';
import '../../../core/pricing/pricing_provider.dart';
import '../../../core/widgets/flip_countdown_banner.dart';
import '../../../core/widgets/parental_gate_dialog.dart';
import '../../../shared/providers/student_provider.dart';

/// Formats up to 16 digits into `0000 0000 0000 0000`.
/// Used strictly in debug-only sandbox format testing; never stored or sent.
class CardNumberInputFormatter extends TextInputFormatter {
  const CardNumberInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final clamped = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buf = StringBuffer();
    for (int i = 0; i < clamped.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(clamped[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Formats up to 4 digits into `MM/YY` with automatic `/` after month digits.
class ExpiryDateInputFormatter extends TextInputFormatter {
  const ExpiryDateInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final clamped = digits.length > 4 ? digits.substring(0, 4) : digits;
    final String formatted;
    if (clamped.length > 2) {
      formatted = '${clamped.substring(0, 2)}/${clamped.substring(2)}';
    } else {
      formatted = clamped;
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Returns an Uzbek validation error message for `MM/YY`, or `null` if valid.
String? validateCardExpiry(String raw, {DateTime? nowOverride}) {
  final cleaned = raw.trim();
  if (cleaned.isEmpty) return null;
  if (!RegExp(r'^\d{2}/\d{2}$').hasMatch(cleaned)) {
    return 'MM/YY formatida kiriting';
  }
  final month = int.tryParse(cleaned.substring(0, 2)) ?? 0;
  final yearTwo = int.tryParse(cleaned.substring(3, 5)) ?? -1;
  if (month < 1 || month > 12) {
    return 'Oy 01–12 oralig‘ida bo‘lsin';
  }
  final now = nowOverride ?? DateTime.now();
  final fullYear = 2000 + yearTwo;
  if (fullYear < now.year || (fullYear == now.year && month < now.month)) {
    return 'Karta muddati tugagan';
  }
  return null;
}

/// Returns an Uzbek validation error message for 16-digit card number test input.
String? validateCardNumberFormat(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return null;
  if (digits.length < 16) {
    return '16 xonali raqam kiriting (${digits.length}/16)';
  }
  return null;
}

class AppliedPromoCode {
  final String code;
  final String discountType; // PERCENT | FIXED
  final int discountPercent;
  final int discountAmountUzs;
  final String? description;
  final String? expiresAt;
  final int? basePriceUzs;
  final int? afterCampaignPriceUzs;
  final int? campaignDiscountAmountUzs;
  final int? codeDiscountAmountUzs;
  final int? totalSavingsUzs;
  final int? effectiveDiscountPercent;
  final int? discountedPriceUzs;
  final bool stackableWithPromo;

  const AppliedPromoCode({
    required this.code,
    this.discountType = 'PERCENT',
    required this.discountPercent,
    this.discountAmountUzs = 0,
    this.description,
    this.expiresAt,
    this.basePriceUzs,
    this.afterCampaignPriceUzs,
    this.campaignDiscountAmountUzs,
    this.codeDiscountAmountUzs,
    this.totalSavingsUzs,
    this.effectiveDiscountPercent,
    this.discountedPriceUzs,
    this.stackableWithPromo = true,
  });
}

/// Premium Apple-inspired "To'lov usulini tanlang" bottom sheet.
///
/// - Play flavor: strictly Google Play Billing ONLY (localized Store `ProductDetails`
///   price or `"Narx hozir mavjud emas"` with Retry). Payme/Click/external promo input
///   are completely hidden for Play Billing policy compliance.
/// - Non-Play / Web (`EXTERNAL_PAYMENTS_MODE=coming_soon`, default): shows the
///   decorative read-only bank card visual (VISA / Mastercard / TBC VISA), server-backed
///   promo code validator (`POST /promo/validate`), and disabled `Tez kunda` Payme/Click cards.
/// - Zero interactive card number, expiry, or CVV/CVC input fields exist anywhere in the app.
class SubscriptionCheckoutSheet extends ConsumerStatefulWidget {
  final String planId;
  final String planTitle;
  final bool isYearly;
  final bool isUpgradeFromPro;
  final bool? googlePlayBuildOverride;
  final String? externalPaymentsModeOverride;
  final bool? playUiPreviewOverride;
  final bool? playBillingEnabledOverride;
  final bool? debugOverride;
  @visibleForTesting
  final bool? debugEditableCardTestOverride;

  const SubscriptionCheckoutSheet({
    super.key,
    required this.planId,
    required this.planTitle,
    required this.isYearly,
    this.isUpgradeFromPro = false,
    this.googlePlayBuildOverride,
    this.externalPaymentsModeOverride,
    this.playUiPreviewOverride,
    this.playBillingEnabledOverride,
    this.debugOverride,
    this.debugEditableCardTestOverride,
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
    if (ApiClient.isGuestModeActive) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Mehmon rejimida obuna mavjud emas.')),
      );
      return Future.value(false);
    }
    return showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SpringCheckoutEntrance(
        child: SubscriptionCheckoutSheet(
          planId: planId,
          planTitle: planTitle,
          isYearly: isYearly,
          isUpgradeFromPro: isUpgradeFromPro,
          googlePlayBuildOverride: googlePlayBuildOverride,
          externalPaymentsModeOverride: externalPaymentsModeOverride,
          playUiPreviewOverride: playUiPreviewOverride,
        ),
      ),
    );
  }

  @override
  ConsumerState<SubscriptionCheckoutSheet> createState() =>
      _SubscriptionCheckoutSheetState();
}

class _SubscriptionCheckoutSheetState
    extends ConsumerState<SubscriptionCheckoutSheet>
    with TickerProviderStateMixin {
  final TextEditingController _promoCtrl = TextEditingController();
  late final AnimationController _confettiCtrl;
  late final AnimationController _shakeCtrl;

  bool _promoLoading = false;
  String? _promoError;
  AppliedPromoCode? _appliedPromo;
  Timer? _countdownTimer;
  Timer? _campaignTicker;
  Duration _promoRemaining = Duration.zero;
  bool? _hadActiveDiscountOnOpen;
  bool _expiryDialogShown = false;

  static const _googlePlayAsset = 'assets/images/payments/google_play.png';
  static const _visaAsset = 'assets/images/payments/visa.png';
  static const _mastercardAsset = 'assets/images/payments/mastercard.png';
  static const _tbcVisaAsset = 'assets/images/payments/tbc_visa.png';
  static const _brandLogoAsset = 'assets/branding/mathcity_logo_newyear.png';

  @override
  void initState() {
    super.initState();
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    final isPlayBuild = PaymentPolicy.isGooglePlayDistribution(
      googlePlayOverride: widget.googlePlayBuildOverride,
    );
    if (!isPlayBuild) {
      _campaignTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final pricing = ref.read(pricingProvider).data;
        if (_hadActiveDiscountOnOpen == true &&
            !pricing.hasActiveDiscount &&
            !_expiryDialogShown) {
          _expiryDialogShown = true;
          _showCampaignExpiredDialog(pricing);
        }
        if (pricing.hasActiveDiscount && pricing.countdownEnabled) {
          setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _campaignTicker?.cancel();
    _promoCtrl.dispose();
    _confettiCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  Future<void> _showCampaignExpiredDialog(PricingData pricing) async {
    final basePlan = pricing.effectivePlanFor(widget.planId);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Aksiya muddati tugadi',
          style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900),
        ),
        content: Text(
          'Aksiya tugaganligi sababli tarif narxi yangilandi. Endi to‘lov miqdori: ${_formatUzs(basePlan.basePrice)}. Davom etishdan oldin yangi narxni tasdiqlang.',
          style: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w600),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              if (mounted) Navigator.of(context).pop();
            },
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              if (mounted) setState(() => _hadActiveDiscountOnOpen = false);
            },
            child: const Text('Yangi narxga roziman'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmPriceBeforeCheckout(PricingData pricing) async {
    if (_hadActiveDiscountOnOpen == true && !pricing.hasActiveDiscount) {
      final basePlan = pricing.effectivePlanFor(widget.planId);
      final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Text(
            'Narx yangilandi',
            style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900),
          ),
          content: Text(
            'Aksiya tugadi. Yangi to‘lov narxi: ${_formatUzs(basePlan.basePrice)}. Ushbu narxda davom etasizmi?',
            style: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w600),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Bekor qilish'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Tasdiqlash'),
            ),
          ],
        ),
      );
      return ok == true;
    }
    return true;
  }

  void _startPromoCountdown(String? expiresAtRaw) {
    _countdownTimer?.cancel();
    if (expiresAtRaw == null || expiresAtRaw.isEmpty) {
      _promoRemaining = Duration.zero;
      return;
    }
    final target = DateTime.tryParse(expiresAtRaw)?.toUtc();
    if (target == null) return;

    void tick() {
      if (!mounted) return;
      final diff = target.difference(DateTime.now().toUtc());
      if (diff.isNegative) {
        _countdownTimer?.cancel();
        setState(() {
          _promoRemaining = Duration.zero;
          _appliedPromo = null;
          _promoError = 'Promokodning amal qilish muddati tugadi.';
        });
      } else {
        setState(() => _promoRemaining = diff);
      }
    }

    tick();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  Future<void> _applyPromoCode() async {
    final code = _promoCtrl.text.trim().toUpperCase();
    if (code.length < 2) {
      HapticFeedback.lightImpact();
      setState(() => _promoError = 'Promokodni kiriting.');
      _shakeCtrl.forward(from: 0);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _promoLoading = true;
      _promoError = null;
    });
    try {
      final res = await ApiClient().dio.post(
        '/promo/validate',
        data: {'code': code, 'planId': widget.planId},
        options: Options(validateStatus: (s) => s != null && s < 500),
      );
      if (!mounted) return;
      final body = res.data;
      if (res.statusCode == 200 &&
          body is Map &&
          body['success'] == true &&
          body['data'] is Map) {
        final d = body['data'] as Map;
        final promo = AppliedPromoCode(
          code: (d['code'] ?? code).toString().toUpperCase(),
          discountType: (d['discountType'] ?? 'PERCENT').toString().toUpperCase(),
          discountPercent: (d['discountPercent'] as num?)?.toInt() ?? 0,
          discountAmountUzs: (d['discountAmountUzs'] as num?)?.toInt() ?? 0,
          description: d['description']?.toString(),
          expiresAt: d['expiresAt']?.toString(),
          basePriceUzs: (d['basePriceUzs'] as num?)?.toInt(),
          afterCampaignPriceUzs:
              (d['afterPromotionPriceUzs'] ?? d['afterCampaignPriceUzs']) is num
                  ? ((d['afterPromotionPriceUzs'] ?? d['afterCampaignPriceUzs']) as num).toInt()
                  : null,
          campaignDiscountAmountUzs:
              (d['promotionDiscountAmountUzs'] ?? d['campaignDiscountAmountUzs']) is num
                  ? ((d['promotionDiscountAmountUzs'] ?? d['campaignDiscountAmountUzs']) as num).toInt()
                  : null,
          codeDiscountAmountUzs:
              (d['promoDiscountAmountUzs'] ?? d['codeDiscountAmountUzs']) is num
                  ? ((d['promoDiscountAmountUzs'] ?? d['codeDiscountAmountUzs']) as num).toInt()
                  : null,
          totalSavingsUzs: (d['totalSavingsUzs'] as num?)?.toInt(),
          effectiveDiscountPercent:
              (d['effectiveDiscountPercent'] as num?)?.toInt(),
          discountedPriceUzs:
              (d['finalPriceUzs'] ?? d['discountedPriceUzs']) is num
                  ? ((d['finalPriceUzs'] ?? d['discountedPriceUzs']) as num).toInt()
                  : null,
          stackableWithPromo: d['stackableWithPromo'] != false,
        );
        HapticFeedback.mediumImpact();
        setState(() {
          _appliedPromo = promo;
          _promoError = null;
          _promoLoading = false;
        });
        _startPromoCountdown(promo.expiresAt);
        final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        if (!reduceMotion) _confettiCtrl.forward(from: 0);
        return;
      }

      String msg = '❌ Promokod noto‘g‘ri.';
      String errCode = '';
      if (body is Map && body['error'] is Map) {
        errCode = (body['error']['code'] ?? '').toString().toUpperCase();
        final rawMsg = (body['error']['message'] ?? '').toString();
        msg = _mapPromoErrorMessage(errCode, rawMsg);
      } else if (body is Map && body['error'] is String) {
        msg = _mapPromoErrorMessage('', body['error'].toString());
      }
      HapticFeedback.heavyImpact();
      setState(() {
        _appliedPromo = null;
        _promoError = msg;
        _promoLoading = false;
      });
      _shakeCtrl.forward(from: 0);
    } catch (_) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _appliedPromo = null;
        _promoError = 'Tarmoq xatosi. Qayta urinib ko‘ring.';
        _promoLoading = false;
      });
      _shakeCtrl.forward(from: 0);
    }
  }

  String _mapPromoErrorMessage(String code, String raw) {
    final lower = '$code $raw'.toLowerCase();
    if (lower.contains('expired') || lower.contains('muddat') || lower.contains('tugagan')) {
      return '⏰ Promokod muddati tugagan.';
    }
    if (lower.contains('limit') ||
        lower.contains('exhaust') ||
        lower.contains('max_uses') ||
        lower.contains('tugadi')) {
      return '⚠️ Promokoddan foydalanish limiti tugagan.';
    }
    if (lower.contains('plan') ||
        lower.contains('tier') ||
        lower.contains('cycle') ||
        lower.contains('tarif') ||
        lower.contains('amal qilmaydi')) {
      return '⚠️ Ushbu promokod tanlangan tarif uchun amal qilmaydi.';
    }
    if (lower.contains('not_found') ||
        lower.contains('invalid') ||
        lower.contains('topilmadi') ||
        lower.contains('noto‘g‘ri')) {
      return '❌ Promokod noto‘g‘ri.';
    }
    return raw.isNotEmpty ? raw : '❌ Promokod noto‘g‘ri.';
  }

  void _clearPromoCode() {
    HapticFeedback.selectionClick();
    _countdownTimer?.cancel();
    _promoCtrl.clear();
    setState(() {
      _appliedPromo = null;
      _promoError = null;
      _promoRemaining = Duration.zero;
    });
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

  String _formatDurationUz(Duration d) {
    final days = d.inDays;
    final hours = d.inHours % 24;
    final mins = d.inMinutes % 60;
    final secs = d.inSeconds % 60;
    if (days > 0) return '$days kun $hours soat $mins daq';
    return '${hours.toString().padLeft(2, '0')}:'
        '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final planId = widget.planId;
    final isYearly = widget.isYearly;
    final isUpgradeFromPro = widget.isUpgradeFromPro;
    final googlePlayBuildOverride = widget.googlePlayBuildOverride;
    final externalPaymentsModeOverride = widget.externalPaymentsModeOverride;
    final playUiPreviewOverride = widget.playUiPreviewOverride;
    final debugOverride = widget.debugOverride;

    final playState = ref.watch(playBillingProvider);
    final student = ref.watch(studentProvider).student;
    final offer = playState.offersByPlanId[planId];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final isWide = media.size.width >= 600;
    final reduceMotion = media.disableAnimations;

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

    final bool playBillingEnabled = PaymentPolicy.isPlayBillingEnabled(
      override: widget.playBillingEnabledOverride,
    );
    final bool hasValidStorePrice = offer != null && offer.canPurchase;
    final bool canCheckout = playBillingEnabled &&
        isPlayBuild &&
        !isPreview &&
        hasValidStorePrice &&
        !isDuplicateSameTier &&
        !isDowngradeBlocked &&
        !playState.isLoading;

    final String? unavailableReason = !playBillingEnabled && isPlayBuild
        ? 'Google Play to‘lovlari vaqtincha o‘chirilgan — tez kunda faollashtiriladi.'
        : (hasValidStorePrice
            ? null
            : playState.unavailableReasonForPlan(
                planId,
                googlePlayOverride: isPlayBuild,
                billingEnabledOverride: playBillingEnabled,
              ));

    final isMaxTier = planId.startsWith('max_');
    final tierLabel = isMaxTier ? 'MAX' : 'PRO';
    final tierTitle = isMaxTier ? 'MAX Premium' : 'PRO Tarif';
    final periodLabel = isYearly ? '1 yillik' : '1 oylik';
    final periodShort = isYearly ? '/ yil' : '/ oy';

    int? baseOriginalPrice;
    int? prePromoFinalPrice;
    int? displayFinalPrice;
    int campaignDiscountPct = 0;
    int campaignDiscountAmt = 0;
    int codeDiscountAmt = 0;
    int totalSavingsAmt = 0;
    int totalDiscountPct = 0;
    PricingData? nonPlayPricing;

    if (!isPlayBuild) {
      final pricing = ref.watch(pricingProvider).data;
      nonPlayPricing = pricing;
      if (_hadActiveDiscountOnOpen == null &&
          pricing.eligibilityReason != 'INITIAL') {
        _hadActiveDiscountOnOpen = pricing.hasActiveDiscount;
      }
      final plan = pricing.effectivePlanFor(planId);
      campaignDiscountPct = pricing.hasActiveDiscount ? plan.discountPercent : 0;
      final seq = PricingPlan.calculateSequential(
        originalPrice: plan.basePrice,
        promotionPercent: campaignDiscountPct,
        promoCodePercent: _appliedPromo?.discountType == 'PERCENT'
            ? (_appliedPromo?.discountPercent ?? 0)
            : 0,
        promoCodeFixedUzs: _appliedPromo?.discountType == 'FIXED'
            ? (_appliedPromo?.discountAmountUzs ?? 0)
            : 0,
        stackable: _appliedPromo?.stackableWithPromo ?? pricing.stackableWithPromo,
      );
      baseOriginalPrice = _appliedPromo?.basePriceUzs ?? seq.originalPrice;
      campaignDiscountAmt =
          _appliedPromo?.campaignDiscountAmountUzs ?? seq.promoAmount;
      prePromoFinalPrice =
          _appliedPromo?.afterCampaignPriceUzs ?? seq.afterPromoPrice;
      codeDiscountAmt = _appliedPromo != null
          ? (_appliedPromo!.codeDiscountAmountUzs ?? seq.codeAmount)
          : 0;
      displayFinalPrice = _appliedPromo?.discountedPriceUzs ?? seq.finalPrice;
      totalSavingsAmt = _appliedPromo?.totalSavingsUzs ??
          math.max(0, baseOriginalPrice - displayFinalPrice);
      totalDiscountPct = _appliedPromo?.effectiveDiscountPercent ??
          (baseOriginalPrice > 0 && displayFinalPrice < baseOriginalPrice
              ? (((baseOriginalPrice - displayFinalPrice) / baseOriginalPrice) *
                      100)
                  .round()
              : 0);
    }

    final String summaryPriceText = hasValidStorePrice
        ? offer.firstPaymentPrice
        : (!isPlayBuild && displayFinalPrice != null
            ? _formatUzs(displayFinalPrice)
            : 'Narx hozir mavjud emas');

    final String? summaryStrikePrice = hasValidStorePrice
        ? (offer.hasDiscountOffer &&
                offer.firstPaymentPrice != offer.recurringPrice
            ? offer.recurringPrice
            : null)
        : (!isPlayBuild &&
                baseOriginalPrice != null &&
                displayFinalPrice != null &&
                displayFinalPrice < baseOriginalPrice
            ? _formatUzs(baseOriginalPrice)
            : null);

    final now = DateTime.now();
    final nextRenewal = isYearly
        ? DateTime(now.year + 1, now.month, now.day)
        : now.add(const Duration(days: 30));
    final renewalDateText = DateFormat('dd.MM.yyyy').format(nextRenewal);

    // Apple-inspired deep glass palette (Light & Dark Mode)
    final sheetColors = isDark
        ? const [Color(0xF519123B), Color(0xF7100B26)]
        : const [Color(0xFAFFFFFF), Color(0xF7F5F3FF)];
    final ink = isDark ? Colors.white : const Color(0xFF141033);
    final muted = isDark ? const Color(0xFFB4B0D6) : const Color(0xFF5B5E7E);
    final glassFill = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.white.withValues(alpha: 0.90);
    final borderCol = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFE4E2F5);
    const primaryPurple = Color(0xFF6C47FF);
    const accentGold = Color(0xFFFFC93C);
    const emerald = Color(0xFF10B981);

    if (FamiliesPolicy.hidePurchases) {
      return Center(
        heightFactor: 1.0,
        child: Container(
          constraints: BoxConstraints(maxWidth: isWide ? 480 : double.infinity),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF19123B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.verified_rounded,
                  size: 42,
                  color: Color(0xFF10B981),
                ),
                const SizedBox(height: 12),
                Text(
                  'Barcha darslar bepul ochiq',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : const Color(0xFF141033),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'MathCity AI Families talqinida ilova ichida xaridlar o‘chirilgan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: isDark ? Colors.white70 : const Color(0xFF5B5E7E),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Yopish'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final ctaText = !playBillingEnabled && isPlayBuild
        ? 'To‘lovlar tez kunda faollashtiriladi'
        : (isDuplicateSameTier
            ? 'Faol obuna mavjud'
            : (isPreview
                ? 'Google Play orqali to‘lash (Preview)'
                : (hasValidStorePrice
                    ? 'Google Play orqali to‘lash • ${offer.firstPaymentPrice}'
                    : 'Google Play orqali to‘lash')));

    return Center(
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isWide ? 520 : double.infinity,
          maxHeight: media.size.height * 0.93,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: sheetColors,
                    ),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border.all(color: borderCol, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.16),
                        blurRadius: 32,
                        offset: const Offset(0, -10),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Header (Drag handle + title + X close button)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 12, 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 42,
                                height: 4.5,
                                decoration: BoxDecoration(
                                  color: muted.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  const SizedBox(width: 36),
                                  Expanded(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'To‘lov usulini tanlang',
                                            textAlign: TextAlign.center,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Nunito',
                                              color: ink,
                                              fontSize: 19,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                        ),
                                        if (isPreview) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: primaryPurple
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Text(
                                              'Preview',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: primaryPurple,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Semantics(
                                    button: true,
                                    label: 'Yopish',
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(20),
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        Navigator.of(context).pop();
                                      },
                                      child: Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isDark
                                              ? Colors.white.withValues(alpha: 0.10)
                                              : const Color(0xFFEDEAFD),
                                        ),
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 19,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Scrollable content body
                        Flexible(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 1. Premium Tariff Summary Card
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: isDark
                                          ? const [
                                              Color(0xFF2D1E6E),
                                              Color(0xFF1D134B),
                                            ]
                                          : const [
                                              Color(0xFFF3EFFF),
                                              Color(0xFFFFF8E6),
                                            ],
                                    ),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: isDark
                                          ? accentGold.withValues(alpha: 0.40)
                                          : primaryPurple.withValues(alpha: 0.24),
                                      width: 1.3,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: primaryPurple.withValues(
                                            alpha: isDark ? 0.24 : 0.08),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      // Circular MathCity AI logo (50% border radius)
                                      Container(
                                        width: 54,
                                        height: 54,
                                        padding: const EdgeInsets.all(2.5),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: const LinearGradient(
                                            colors: [accentGold, primaryPurple],
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: accentGold.withValues(alpha: 0.30),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                        child: ClipOval(
                                          child: Image.asset(
                                            _brandLogoAsset,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                Container(
                                              color: primaryPurple,
                                              child: const Icon(
                                                Icons.calculate_rounded,
                                                color: Colors.white,
                                                size: 26,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  tierTitle,
                                                  style: TextStyle(
                                                    fontFamily: 'Nunito',
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w900,
                                                    color: ink,
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: isUpgradeFromPro
                                                        ? emerald.withValues(
                                                            alpha: 0.16)
                                                        : primaryPurple
                                                            .withValues(
                                                                alpha: 0.14),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            99),
                                                  ),
                                                  child: Text(
                                                    isUpgradeFromPro
                                                        ? 'Yangilanish'
                                                        : 'Yangi obuna',
                                                    style: TextStyle(
                                                      fontFamily: 'Nunito',
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: isUpgradeFromPro
                                                          ? emerald
                                                          : (isDark
                                                              ? const Color(
                                                                  0xFFC4B5FD)
                                                              : primaryPurple),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '$periodLabel obuna • ${hasValidStorePrice ? offer.recurringPrice : "Google Play"}',
                                              style: TextStyle(
                                                fontFamily: 'Nunito',
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: muted,
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            AnimatedSwitcher(
                                              duration: reduceMotion
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 280),
                                              child: Column(
                                                key: ValueKey(
                                                    '$summaryPriceText:$summaryStrikePrice'),
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  if (summaryStrikePrice != null)
                                                    Row(
                                                      children: [
                                                        Text(
                                                          summaryStrikePrice,
                                                          style: TextStyle(
                                                            fontFamily: 'Nunito',
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: muted,
                                                            decoration:
                                                                TextDecoration
                                                                    .lineThrough,
                                                            decorationColor:
                                                                const Color(
                                                                    0xFFEF4444),
                                                          ),
                                                        ),
                                                        if (totalDiscountPct >
                                                            0) ...[
                                                          const SizedBox(
                                                              width: 6),
                                                          Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 6,
                                                              vertical: 1.5,
                                                            ),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: emerald,
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          6),
                                                            ),
                                                            child: Text(
                                                              '-$totalDiscountPct%',
                                                              style:
                                                                  const TextStyle(
                                                                fontFamily:
                                                                    'Nunito',
                                                                fontSize: 9.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w900,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  Text(
                                                    hasValidStorePrice ||
                                                            (!isPlayBuild &&
                                                                displayFinalPrice !=
                                                                    null)
                                                        ? '$summaryPriceText $periodShort'
                                                        : summaryPriceText,
                                                    style: TextStyle(
                                                      fontFamily: 'Nunito',
                                                      fontSize: hasValidStorePrice ||
                                                              !isPlayBuild
                                                          ? 19
                                                          : 14,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: isDark
                                                          ? accentGold
                                                          : primaryPurple,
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

                                const SizedBox(height: 14),

                                // 1b. Live compact campaign countdown banner (non-Play)
                                if (!isPlayBuild &&
                                    nonPlayPricing != null &&
                                    nonPlayPricing.hasActiveDiscount &&
                                    nonPlayPricing.countdownEnabled) ...[
                                  FlipCountdownBanner(
                                    pricing: nonPlayPricing,
                                    compact: true,
                                  ),
                                  const SizedBox(height: 12),
                                ],

                                // 1c. Itemized receipt breakdown (non-Play)
                                if (!isPlayBuild &&
                                    baseOriginalPrice != null &&
                                    displayFinalPrice != null) ...[
                                  _PriceBreakdownCard(
                                    periodLabel: periodLabel,
                                    originalPriceText:
                                        _formatUzs(baseOriginalPrice),
                                    campaignPercent: campaignDiscountAmt > 0
                                        ? campaignDiscountPct
                                        : 0,
                                    campaignAmountText: campaignDiscountAmt > 0
                                        ? '−${_formatUzs(campaignDiscountAmt)}'
                                        : null,
                                    promoCode: _appliedPromo?.code,
                                    promoLabel: _appliedPromo == null
                                        ? null
                                        : (_appliedPromo!.discountType == 'FIXED'
                                            ? 'Promokod (${_appliedPromo!.code})'
                                            : 'Promokod −${_appliedPromo!.discountPercent}% (${_appliedPromo!.code})'),
                                    promoAmountText: codeDiscountAmt > 0
                                        ? '−${_formatUzs(codeDiscountAmt)}'
                                        : null,
                                    totalSavingsText: totalSavingsAmt > 0
                                        ? _formatUzs(totalSavingsAmt)
                                        : null,
                                    totalSavingsPercent: totalDiscountPct,
                                    finalPriceText: _formatUzs(displayFinalPrice),
                                    isDark: isDark,
                                    ink: ink,
                                    muted: muted,
                                    fill: glassFill,
                                    borderColor: borderCol,
                                  ),
                                  const SizedBox(height: 12),
                                ],

                                // 2. Apple-inspired Input-Style Google Play Card Panel
                                // Strictly read-only in production/release/Google Play builds;
                                // debug-only format testing allowed ONLY with explicit flag/toggle.
                                _GooglePlayCardInputPanel(
                                  isDark: isDark,
                                  isPlayBuild: isPlayBuild,
                                  googlePlayAsset: _googlePlayAsset,
                                  visaAsset: _visaAsset,
                                  mastercardAsset: _mastercardAsset,
                                  tbcVisaAsset: _tbcVisaAsset,
                                  initialTestEditable:
                                      !isPlayBuild &&
                                      kDebugMode &&
                                      !kReleaseMode &&
                                      (widget.debugEditableCardTestOverride ??
                                          false),
                                  onTapCheckout: canCheckout
                                      ? () async {
                                          final st =
                                              ref.read(studentProvider).student;
                                          final gateOk = await ParentalGateDialog
                                              .verifyIfMinor(
                                            context,
                                            age: st?.age,
                                            isGuest: st?.isGuest ?? true,
                                            parentalConsentRequired: st
                                                    ?.parentalConsentRequired ??
                                                true,
                                          );
                                          if (!gateOk || !context.mounted) {
                                            return;
                                          }
                                          HapticFeedback.mediumImpact();
                                          final started = await ref
                                              .read(playBillingProvider.notifier)
                                              .purchasePlan(
                                                planId: planId,
                                                currentUserPlan: currentPlan,
                                                hasActivePaidSubscription:
                                                    hasPaidSub,
                                              );
                                          if (started &&
                                              context.mounted &&
                                              ref
                                                      .read(playBillingProvider)
                                                      .flowStatus ==
                                                  PlayPurchaseFlowStatus
                                                      .purchased) {
                                            Navigator.of(context).pop(true);
                                          }
                                        }
                                      : null,
                                ),

                                // 3. Promo Code Section (hidden on Play flavor for Play Billing compliance)
                                if (!isPlayBuild) ...[
                                  const SizedBox(height: 12),
                                  AnimatedBuilder(
                                    animation: _shakeCtrl,
                                    builder: (context, child) {
                                      final t = _shakeCtrl.value;
                                      final dx = (t > 0 && t < 1 && !reduceMotion)
                                          ? math.sin(t * math.pi * 6) *
                                              6 *
                                              (1 - t)
                                          : 0.0;
                                      return Transform.translate(
                                        offset: Offset(dx, 0),
                                        child: child,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: glassFill,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: _appliedPromo != null
                                              ? emerald.withValues(alpha: 0.65)
                                              : (_promoError != null
                                                  ? const Color(0xFFEF4444)
                                                      .withValues(alpha: 0.55)
                                                  : borderCol),
                                          width: _appliedPromo != null ||
                                                  _promoError != null
                                              ? 1.4
                                              : 1.0,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: TextField(
                                                  key: const Key(
                                                      'promo_code_input'),
                                                  controller: _promoCtrl,
                                                  enabled: !_promoLoading &&
                                                      _appliedPromo == null,
                                                  textCapitalization:
                                                      TextCapitalization
                                                          .characters,
                                                  style: TextStyle(
                                                    fontFamily: 'Nunito',
                                                    color: ink,
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.7,
                                                  ),
                                                  decoration: InputDecoration(
                                                    isDense: true,
                                                    prefixIcon: Icon(
                                                      Icons
                                                          .confirmation_number_rounded,
                                                      size: 19,
                                                      color: _appliedPromo !=
                                                              null
                                                          ? emerald
                                                          : primaryPurple,
                                                    ),
                                                    hintText:
                                                        'Promokodni kiriting',
                                                    hintStyle: TextStyle(
                                                      fontFamily: 'Nunito',
                                                      color: muted.withValues(
                                                          alpha: 0.78),
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      letterSpacing: 0,
                                                    ),
                                                    filled: true,
                                                    fillColor: isDark
                                                        ? Colors.white
                                                            .withValues(
                                                                alpha: 0.05)
                                                        : const Color(
                                                            0xFFF7F6FD),
                                                    contentPadding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                      horizontal: 10,
                                                      vertical: 11,
                                                    ),
                                                    border: OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              13),
                                                      borderSide: BorderSide(
                                                          color: borderCol),
                                                    ),
                                                    enabledBorder:
                                                        OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              13),
                                                      borderSide: BorderSide(
                                                          color: borderCol),
                                                    ),
                                                    focusedBorder:
                                                        OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              13),
                                                      borderSide:
                                                          const BorderSide(
                                                        color: primaryPurple,
                                                        width: 1.5,
                                                      ),
                                                    ),
                                                  ),
                                                  onSubmitted: (_) =>
                                                      _applyPromoCode(),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              SizedBox(
                                                height: 44,
                                                child: _appliedPromo != null
                                                    ? OutlinedButton(
                                                        onPressed:
                                                            _clearPromoCode,
                                                        style: OutlinedButton
                                                            .styleFrom(
                                                          foregroundColor:
                                                              const Color(
                                                                  0xFFEF4444),
                                                          side:
                                                              const BorderSide(
                                                            color: Color(
                                                                0xFFEF4444),
                                                          ),
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        13),
                                                          ),
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      12),
                                                        ),
                                                        child: const Text(
                                                          'Bekor',
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Nunito',
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      )
                                                    : ElevatedButton(
                                                        onPressed: _promoLoading
                                                            ? null
                                                            : _applyPromoCode,
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              primaryPurple,
                                                          foregroundColor:
                                                              Colors.white,
                                                          elevation: 0,
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        13),
                                                          ),
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      16),
                                                        ),
                                                        child: _promoLoading
                                                            ? const SizedBox(
                                                                width: 16,
                                                                height: 16,
                                                                child:
                                                                    CircularProgressIndicator(
                                                                  strokeWidth:
                                                                      2.2,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                              )
                                                            : const Text(
                                                                'Qo‘llash',
                                                                style:
                                                                    TextStyle(
                                                                  fontFamily:
                                                                      'Nunito',
                                                                  fontSize: 13,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w900,
                                                                ),
                                                              ),
                                                      ),
                                              ),
                                            ],
                                          ),
                                          if (_appliedPromo != null) ...[
                                            const SizedBox(height: 8),
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Padding(
                                                  padding: EdgeInsets.only(top: 1),
                                                  child: Icon(
                                                    Icons.check_circle_rounded,
                                                    size: 17,
                                                    color: emerald,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      const Text(
                                                        '✅ Promokod muvaffaqiyatli qo‘llandi!',
                                                        style: TextStyle(
                                                          fontFamily: 'Nunito',
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w900,
                                                          color: emerald,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        _appliedPromo!.discountType ==
                                                                'FIXED'
                                                            ? '🎉 Siz qo‘shimcha ${_formatUzs(_appliedPromo!.discountAmountUzs)} chegirma oldingiz!'
                                                            : '🎉 Siz qo‘shimcha ${_appliedPromo!.discountPercent}% chegirma oldingiz!'
                                                                '${prePromoFinalPrice != null && displayFinalPrice != null ? ' (${_formatUzs(prePromoFinalPrice)} → ${_formatUzs(displayFinalPrice)})' : ''}',
                                                        style: TextStyle(
                                                          fontFamily: 'Nunito',
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: isDark
                                                              ? const Color(0xFF6EE7B7)
                                                              : const Color(0xFF047857),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (_promoRemaining >
                                                Duration.zero) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                'Tugashigacha: ${_formatDurationUz(_promoRemaining)}',
                                                style: TextStyle(
                                                  fontFamily: 'Nunito',
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: muted,
                                                ),
                                              ),
                                            ],
                                          ] else if (_promoError != null) ...[
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    _promoError!,
                                                    style: const TextStyle(
                                                      fontFamily: 'Nunito',
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Color(0xFFEF4444),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ],

                                // 4. Minimal Payme & Click Coming Soon cards (hidden on Play flavor)
                                if (showComingSoonExternalCards) ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _DisabledExternalProviderCard(
                                          semanticsLabel: 'Payme — Tez kunda',
                                          fallbackBrandText: 'Payme',
                                          logoAsset:
                                              'assets/images/payme_logo.png',
                                          isDarkLogoBg: false,
                                          ink: ink,
                                          muted: muted,
                                          surface: glassFill,
                                          borderColor: borderCol,
                                          isDark: isDark,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _DisabledExternalProviderCard(
                                          semanticsLabel: 'Click — Tez kunda',
                                          fallbackBrandText: 'Click',
                                          logoAsset:
                                              'assets/images/click_logo.png',
                                          isDarkLogoBg: true,
                                          ink: ink,
                                          muted: muted,
                                          surface: glassFill,
                                          borderColor: borderCol,
                                          isDark: isDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],

                                // 5. Store price unavailable status with Retry button (no duplicate copy!)
                                if (!hasValidStorePrice && isPlayBuild) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 13, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: glassFill,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: borderCol),
                                    ),
                                    child: Row(
                                      children: [
                                        playState.isLoading
                                            ? const SizedBox(
                                                width: 17,
                                                height: 17,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: primaryPurple,
                                                ),
                                              )
                                            : Icon(
                                                Icons.storefront_outlined,
                                                size: 19,
                                                color: muted,
                                              ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            playState.isLoading
                                                ? 'Google Play narxlari yuklanmoqda...'
                                                : (unavailableReason ??
                                                    'Narx hozir mavjud emas'),
                                            style: TextStyle(
                                              fontFamily: 'Nunito',
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: ink,
                                            ),
                                          ),
                                        ),
                                        if (!playState.isLoading)
                                          TextButton(
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            onPressed: () {
                                              final n = ref.read(
                                                  playBillingProvider.notifier);
                                              if (playState.isInitialized) {
                                                n.refreshCatalogAndPrices();
                                              } else {
                                                n.initialize();
                                              }
                                            },
                                            child: const Text(
                                              'Qayta urinish',
                                              style: TextStyle(
                                                fontFamily: 'Nunito',
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                                color: primaryPurple,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],

                                // 6. Animated Feedback Banner (Success / Error)
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child: (playState.errorMessage != null ||
                                          playState.statusMessage != null)
                                      ? Padding(
                                          padding:
                                              const EdgeInsets.only(top: 10),
                                          child: _CheckoutFeedbackBanner(
                                            key: ValueKey(
                                              playState.errorMessage ??
                                                  playState.statusMessage,
                                            ),
                                            isError:
                                                playState.errorMessage != null,
                                            message: playState.errorMessage ??
                                                playState.statusMessage!,
                                            isDark: isDark,
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),

                                const SizedBox(height: 12),

                                // 7. Single clean clickable "Tarif haqida batafsil ma’lumotlar"
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _TariffDetailsSheet.show(
                                        context,
                                        tierLabel: tierLabel,
                                        tierTitle: tierTitle,
                                        periodLabel: periodLabel,
                                        priceText: summaryPriceText,
                                        recurringPrice: hasValidStorePrice
                                            ? offer.recurringPrice
                                            : summaryPriceText,
                                        startDate: DateFormat('dd.MM.yyyy')
                                            .format(now),
                                        renewalDate: renewalDateText,
                                        isYearly: isYearly,
                                        isMaxTier: isMaxTier,
                                        isDark: isDark,
                                        promo: _appliedPromo,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 13, vertical: 11),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.white.withValues(alpha: 0.05)
                                            : const Color(0xFFF3F1FC),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: borderCol),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.info_outline_rounded,
                                            size: 18,
                                            color: primaryPurple,
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Text(
                                              'Tarif haqida batafsil ma’lumotlar',
                                              style: TextStyle(
                                                fontFamily: 'Nunito',
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: ink,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            size: 20,
                                            color: muted,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                // Debug-only diagnostics (NEVER shown in release/production)
                                if (kDebugMode && !kReleaseMode && isPlayBuild) ...[
                                  const SizedBox(height: 10),
                                  _PlayBillingDiagnosticsCard(
                                    playState: playState,
                                    targetPlanId: planId,
                                    isPlayBuild: isPlayBuild,
                                    ink: ink,
                                    muted: muted,
                                    surface: glassFill,
                                    borderColor: borderCol,
                                    onRetry: () {
                                      final n = ref
                                          .read(playBillingProvider.notifier);
                                      if (playState.isInitialized) {
                                        n.refreshCatalogAndPrices();
                                      } else {
                                        n.initialize();
                                      }
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),

                        // Sticky Bottom Payment Action Bar (Google Play required concise disclosure + Primary Button)
                        Container(
                          padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xE8130D30)
                                : const Color(0xF5FFFFFF),
                            border: Border(top: BorderSide(color: borderCol)),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                isYearly
                                    ? 'Obuna har yil avtomatik yangilanadi. Google Play’da istalgan vaqtda bekor qilish mumkin.'
                                    : 'Obuna har oy avtomatik yangilanadi. Google Play’da istalgan vaqtda bekor qilish mumkin.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 9),
                              _TactileCheckoutScale(
                                enabled: canCheckout,
                                child: SizedBox(
                                  height: 54,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: canCheckout
                                          ? const LinearGradient(
                                              colors: [
                                                Color(0xFF7047F9),
                                                Color(0xFF4F2EE0),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            )
                                          : null,
                                      color: canCheckout
                                          ? null
                                          : muted.withValues(alpha: 0.20),
                                      borderRadius: BorderRadius.circular(18),
                                      boxShadow: canCheckout
                                          ? [
                                              BoxShadow(
                                                color: primaryPurple
                                                    .withValues(alpha: 0.40),
                                                blurRadius: 16,
                                                offset: const Offset(0, 6),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Colors.transparent,
                                        disabledBackgroundColor:
                                            Colors.transparent,
                                        foregroundColor: Colors.white,
                                        disabledForegroundColor: isDark
                                            ? Colors.white60
                                            : const Color(0xFF64748B),
                                        shadowColor: Colors.transparent,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                      ),
                                      onPressed: canCheckout
                                          ? () async {
                                              final st = ref
                                                  .read(studentProvider)
                                                  .student;
                                              final gateOk =
                                                  await ParentalGateDialog
                                                      .verifyIfMinor(
                                                context,
                                                age: st?.age,
                                                isGuest: st?.isGuest ?? true,
                                                parentalConsentRequired: st
                                                        ?.parentalConsentRequired ??
                                                    true,
                                              );
                                              if (!gateOk || !context.mounted) {
                                                return;
                                              }
                                              if (nonPlayPricing != null &&
                                                  !await _confirmPriceBeforeCheckout(
                                                      nonPlayPricing)) {
                                                return;
                                              }
                                              HapticFeedback.mediumImpact();
                                              final started = await ref
                                                  .read(playBillingProvider
                                                      .notifier)
                                                  .purchasePlan(
                                                    planId: planId,
                                                    currentUserPlan:
                                                        currentPlan,
                                                    hasActivePaidSubscription:
                                                        hasPaidSub,
                                                  );
                                              if (started &&
                                                  context.mounted &&
                                                  ref
                                                          .read(
                                                              playBillingProvider)
                                                          .flowStatus ==
                                                      PlayPurchaseFlowStatus
                                                          .purchased) {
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
                                                color: Colors.white,
                                              ),
                                            )
                                          : Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Image.asset(
                                                  _googlePlayAsset,
                                                  width: 20,
                                                  height: 20,
                                                  fit: BoxFit.contain,
                                                  errorBuilder: (_, __, ___) =>
                                                      const Icon(
                                                    Icons.play_arrow_rounded,
                                                    size: 22,
                                                  ),
                                                ),
                                                const SizedBox(width: 9),
                                                Flexible(
                                                  child: Text(
                                                    ctaText,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontFamily: 'Nunito',
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                const Icon(
                                                  Icons.verified_user_rounded,
                                                  size: 16,
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                              if (!isPlayBuild || isPreview) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Obunani rasmiy Android ilovasida (Google Play) sotib olish mumkin.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: muted,
                                  ),
                                ),
                              ],
                              if (isPlayBuild) ...[
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        minimumSize: Size.zero,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: playState.isLoading
                                          ? null
                                          : () => ref
                                              .read(
                                                  playBillingProvider.notifier)
                                              .restorePurchases(),
                                      child: Text(
                                        'Xaridlarni tiklash',
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 11.5,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                    Text('·', style: TextStyle(color: muted)),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        minimumSize: Size.zero,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () => ref
                                          .read(playBillingProvider.notifier)
                                          .openManageSubscriptions(
                                              productId: offer?.productId),
                                      child: Text(
                                        'Obunani boshqarish',
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 11.5,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Promo applied celebration confetti burst
                if (!reduceMotion)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _confettiCtrl,
                        builder: (_, __) {
                          if (_confettiCtrl.value <= 0 ||
                              _confettiCtrl.value >= 1) {
                            return const SizedBox.shrink();
                          }
                          return CustomPaint(
                            painter: _PromoConfettiPainter(
                              progress: _confettiCtrl.value,
                            ),
                          );
                        },
                      ),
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

/// Apple-inspired input-style Google Play card payment panel.
/// In production/release/Google Play builds, all three fields are strictly
/// read-only and tapping them launches the official Google Play checkout sheet.
/// In debug non-Play builds ONLY, a subtle "Format testi" toggle lets developers
/// test `0000 0000 0000 0000`, `MM/YY` validation, and obscured 3–4 digit CVV/CVC
/// strictly in ephemeral memory (never stored, logged, or sent over network).
class _GooglePlayCardInputPanel extends StatefulWidget {
  final bool isDark;
  final bool isPlayBuild;
  final String googlePlayAsset;
  final String visaAsset;
  final String mastercardAsset;
  final String tbcVisaAsset;
  final bool initialTestEditable;
  final VoidCallback? onTapCheckout;

  const _GooglePlayCardInputPanel({
    required this.isDark,
    required this.isPlayBuild,
    required this.googlePlayAsset,
    required this.visaAsset,
    required this.mastercardAsset,
    required this.tbcVisaAsset,
    this.initialTestEditable = false,
    this.onTapCheckout,
  });

  @override
  State<_GooglePlayCardInputPanel> createState() =>
      _GooglePlayCardInputPanelState();
}

class _GooglePlayCardInputPanelState extends State<_GooglePlayCardInputPanel> {
  late bool _testEditable;
  TextEditingController? _cardCtrl;
  TextEditingController? _expiryCtrl;
  TextEditingController? _cvvCtrl;
  String? _cardError;
  String? _expiryError;
  String? _cvvError;

  bool get _canShowTestToggle =>
      kDebugMode && !kReleaseMode && !widget.isPlayBuild;

  @override
  void initState() {
    super.initState();
    _testEditable = _canShowTestToggle && widget.initialTestEditable;
    if (_testEditable) _initTestControllers();
  }

  void _initTestControllers() {
    _cardCtrl ??= TextEditingController();
    _expiryCtrl ??= TextEditingController();
    _cvvCtrl ??= TextEditingController();
  }

  void _clearAndDisposeTestControllers() {
    _cardCtrl?.clear();
    _expiryCtrl?.clear();
    _cvvCtrl?.clear();
    _cardCtrl?.dispose();
    _expiryCtrl?.dispose();
    _cvvCtrl?.dispose();
    _cardCtrl = null;
    _expiryCtrl = null;
    _cvvCtrl = null;
    _cardError = null;
    _expiryError = null;
    _cvvError = null;
  }

  void _toggleTestEditable() {
    if (!_canShowTestToggle) return;
    HapticFeedback.selectionClick();
    setState(() {
      _testEditable = !_testEditable;
      if (_testEditable) {
        _initTestControllers();
      } else {
        _clearAndDisposeTestControllers();
      }
    });
  }

  @override
  void dispose() {
    _clearAndDisposeTestControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final panelBg = isDark ? const Color(0xFF1D173D) : Colors.white;
    final panelBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFE5E7EB);
    final ink = isDark ? Colors.white : const Color(0xFF111827);
    final muted = isDark ? const Color(0xFFB4B0D6) : const Color(0xFF6B7280);
    final fieldBg = isDark ? const Color(0xFF282150) : const Color(0xFFF3F4F6);
    final fieldBorder = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFE5E7EB);
    final labelColor =
        isDark ? const Color(0xFFD1D5DB) : const Color(0xFF374151);
    final placeholderColor =
        isDark ? const Color(0xFF9CA3AF) : const Color(0xFF9CA3AF);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panelBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? const Color(0xFFFFD66B).withValues(alpha: 0.45)
              : panelBorder,
          width: isDark ? 1.3 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: Google Play logo + Title + "Tanlangan" badge
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white : const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: isDark
                        ? Colors.transparent
                        : const Color(0xFFE5E7EB),
                  ),
                ),
                child: Image.asset(
                  widget.googlePlayAsset,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.play_arrow_rounded,
                    color: Color(0xFF1C1450),
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Karta orqali (Google Play)',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: ink,
                      ),
                    ),
                    Text(
                      'Google hisobingizdagi karta orqali xavfsiz to‘lov',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFFFFD66B)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(99),
                  border: isDark
                      ? null
                      : Border.all(
                          color:
                              const Color(0xFFF59E0B).withValues(alpha: 0.35),
                        ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 12.5,
                      color: isDark
                          ? const Color(0xFF1C1450)
                          : const Color(0xFF92400E),
                    ),
                    const SizedBox(width: 3.5),
                    Text(
                      'Tanlangan',
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: isDark
                            ? const Color(0xFF1C1450)
                            : const Color(0xFF92400E),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (_canShowTestToggle) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: _toggleTestEditable,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: _testEditable
                        ? const Color(0xFF6C47FF).withValues(alpha: 0.14)
                        : fieldBg,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: _testEditable
                          ? const Color(0xFF6C47FF).withValues(alpha: 0.45)
                          : fieldBorder,
                    ),
                  ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _testEditable
                                  ? Icons.lock_open_rounded
                                  : Icons.science_outlined,
                              size: 12,
                              color: _testEditable
                                  ? const Color(0xFF6C47FF)
                                  : muted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _testEditable
                                    ? 'Test rejimi (saqlanmaydi)'
                                    : 'Format testi (Debug)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: _testEditable
                                      ? const Color(0xFF6C47FF)
                                      : muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Row 1: Full-width "Karta raqami" (`0000 0000 0000 0000`)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _testEditable && _cardCtrl != null
                ? _EditableTestCardInputBox(
                    key: const ValueKey('editable_card_num'),
                    fieldKey: const Key('debug_test_card_number'),
                    label: 'Karta raqami',
                    placeholder: '0000 0000 0000 0000',
                    icon: Icons.credit_card_rounded,
                    controller: _cardCtrl!,
                    inputFormatters: const [CardNumberInputFormatter()],
                    errorText: _cardError,
                    backgroundColor: fieldBg,
                    borderColor: fieldBorder,
                    labelColor: labelColor,
                    textColor: ink,
                    placeholderColor: placeholderColor,
                    letterSpacing: 1.0,
                    onChanged: (v) {
                      setState(() => _cardError = validateCardNumberFormat(v));
                    },
                  )
                : _ReadOnlyPaymentInputBox(
                    key: const ValueKey('readonly_card_num'),
                    label: 'Karta raqami',
                    placeholder: '0000 0000 0000 0000',
                    icon: Icons.credit_card_rounded,
                    backgroundColor: fieldBg,
                    borderColor: fieldBorder,
                    labelColor: labelColor,
                    placeholderColor: placeholderColor,
                    letterSpacing: 1.0,
                    onTap: widget.onTapCheckout,
                  ),
          ),

          const SizedBox(height: 12),

          // Row 2: Equal-width side-by-side "Muddati" (MM/YY) and "CVV/CVC" (•••)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _testEditable && _expiryCtrl != null
                    ? _EditableTestCardInputBox(
                        key: const ValueKey('editable_expiry'),
                        fieldKey: const Key('debug_test_card_expiry'),
                        label: 'Muddati',
                        placeholder: 'MM/YY',
                        icon: Icons.calendar_today_rounded,
                        controller: _expiryCtrl!,
                        inputFormatters: const [ExpiryDateInputFormatter()],
                        errorText: _expiryError,
                        backgroundColor: fieldBg,
                        borderColor: fieldBorder,
                        labelColor: labelColor,
                        textColor: ink,
                        placeholderColor: placeholderColor,
                        onChanged: (v) {
                          setState(() => _expiryError = validateCardExpiry(v));
                        },
                      )
                    : _ReadOnlyPaymentInputBox(
                        key: const ValueKey('readonly_expiry'),
                        label: 'Muddati',
                        placeholder: 'MM/YY',
                        icon: Icons.calendar_today_rounded,
                        backgroundColor: fieldBg,
                        borderColor: fieldBorder,
                        labelColor: labelColor,
                        placeholderColor: placeholderColor,
                        onTap: widget.onTapCheckout,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _testEditable && _cvvCtrl != null
                    ? _EditableTestCardInputBox(
                        key: const ValueKey('editable_cvv'),
                        fieldKey: const Key('debug_test_card_cvv'),
                        label: 'CVV/CVC',
                        placeholder: '•••',
                        icon: Icons.lock_outline_rounded,
                        controller: _cvvCtrl!,
                        obscureText: true,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        errorText: _cvvError,
                        backgroundColor: fieldBg,
                        borderColor: fieldBorder,
                        labelColor: labelColor,
                        textColor: ink,
                        placeholderColor: placeholderColor,
                        letterSpacing: 1.6,
                        onChanged: (v) {
                          setState(() {
                            _cvvError = (v.isNotEmpty && v.length < 3)
                                ? '3–4 ta raqam'
                                : null;
                          });
                        },
                      )
                    : _ReadOnlyPaymentInputBox(
                        key: const ValueKey('readonly_cvv'),
                        label: 'CVV/CVC',
                        placeholder: '•••',
                        icon: Icons.lock_outline_rounded,
                        backgroundColor: fieldBg,
                        borderColor: fieldBorder,
                        labelColor: labelColor,
                        placeholderColor: placeholderColor,
                        letterSpacing: 1.6,
                        onTap: widget.onTapCheckout,
                      ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Supported bank card logos row (VISA, Mastercard, TBC VISA — NO HUMO/UZCARD)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: fieldBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: fieldBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Qo‘llab-quvvatlanadigan bank kartalari',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: labelColor,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _CardBrandLogoPill(asset: widget.visaAsset, label: 'VISA'),
                    const SizedBox(width: 8),
                    _CardBrandLogoPill(
                        asset: widget.mastercardAsset, label: 'Mastercard'),
                    const SizedBox(width: 8),
                    _CardBrandLogoPill(
                        asset: widget.tbcVisaAsset, label: 'TBC VISA'),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),
          Text(
            _testEditable
                ? 'Faqat debug format testi: kiritilgan soxta raqamlar hech qayerga saqlanmaydi va yuborilmaydi.'
                : 'Karta ma’lumotlari faqat Google’ning rasmiy oynasida kiritiladi, MathCity ularni ko‘rmaydi va saqlamaydi. Karta mosligi Google Play va emitent bank tomonidan aniqlanadi.',
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 10.8,
              fontWeight: FontWeight.w600,
              color: _testEditable ? const Color(0xFF6C47FF) : muted,
              height: 1.32,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ephemeral debug-only input box styled identically to `_ReadOnlyPaymentInputBox`.
class _EditableTestCardInputBox extends StatelessWidget {
  final Key fieldKey;
  final String label;
  final String placeholder;
  final IconData icon;
  final TextEditingController controller;
  final List<TextInputFormatter> inputFormatters;
  final bool obscureText;
  final String? errorText;
  final Color backgroundColor;
  final Color borderColor;
  final Color labelColor;
  final Color textColor;
  final Color placeholderColor;
  final double letterSpacing;
  final ValueChanged<String> onChanged;

  const _EditableTestCardInputBox({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.placeholder,
    required this.icon,
    required this.controller,
    required this.inputFormatters,
    this.obscureText = false,
    this.errorText,
    required this.backgroundColor,
    required this.borderColor,
    required this.labelColor,
    required this.textColor,
    required this.placeholderColor,
    this.letterSpacing = 0.2,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasError ? const Color(0xFFEF4444) : const Color(0xFF6C47FF),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 13.5,
                color: labelColor.withValues(alpha: 0.78),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: labelColor,
                  ),
                ),
              ),
            ],
          ),
          TextField(
            key: fieldKey,
            controller: controller,
            obscureText: obscureText,
            obscuringCharacter: '•',
            keyboardType: TextInputType.number,
            inputFormatters: inputFormatters,
            onChanged: onChanged,
            autocorrect: false,
            enableSuggestions: false,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              letterSpacing: letterSpacing,
              color: textColor,
            ),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 3),
              hintText: placeholder,
              hintStyle: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                letterSpacing: letterSpacing,
                color: placeholderColor,
              ),
            ),
          ),
          if (hasError) ...[
            const SizedBox(height: 1),
            Text(
              errorText!,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFFEF4444),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReadOnlyPaymentInputBox extends StatefulWidget {
  final String label;
  final String placeholder;
  final IconData icon;
  final Color backgroundColor;
  final Color borderColor;
  final Color labelColor;
  final Color placeholderColor;
  final double letterSpacing;
  final VoidCallback? onTap;

  const _ReadOnlyPaymentInputBox({
    super.key,
    required this.label,
    required this.placeholder,
    required this.icon,
    required this.backgroundColor,
    required this.borderColor,
    required this.labelColor,
    required this.placeholderColor,
    this.letterSpacing = 0.2,
    this.onTap,
  });

  @override
  State<_ReadOnlyPaymentInputBox> createState() =>
      _ReadOnlyPaymentInputBoxState();
}

class _ReadOnlyPaymentInputBoxState extends State<_ReadOnlyPaymentInputBox> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Semantics(
      label: '${widget.label}: ${widget.placeholder}',
      button: widget.onTap != null,
      readOnly: true,
      child: GestureDetector(
        onTapDown: widget.onTap != null
            ? (_) => setState(() => _pressed = true)
            : null,
        onTapUp: widget.onTap != null
            ? (_) => setState(() => _pressed = false)
            : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: (!reduceMotion && _pressed) ? 0.98 : 1.0,
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: widget.backgroundColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: widget.borderColor, width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      widget.icon,
                      size: 13.5,
                      color: widget.labelColor.withValues(alpha: 0.78),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: widget.labelColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  widget.placeholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: widget.letterSpacing,
                    color: widget.placeholderColor,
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

class _CardBrandLogoPill extends StatelessWidget {
  final String asset;
  final String label;

  const _CardBrandLogoPill({required this.asset, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        label: label,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFE5E7EB),
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Image.asset(
            asset,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, __, ___) => Center(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1434CB),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DisabledExternalProviderCard extends StatelessWidget {
  final String semanticsLabel;
  final String fallbackBrandText;
  final String logoAsset;
  final bool isDarkLogoBg;
  final Color ink;
  final Color muted;
  final Color surface;
  final Color borderColor;
  final bool isDark;

  const _DisabledExternalProviderCard({
    required this.semanticsLabel,
    required this.fallbackBrandText,
    required this.logoAsset,
    required this.isDarkLogoBg,
    required this.ink,
    required this.muted,
    required this.surface,
    required this.borderColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      enabled: false,
      button: true,
      child: InkWell(
        onTap: null,
        borderRadius: BorderRadius.circular(16),
        child: Opacity(
          opacity: 0.68,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 1.1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : const Color(0xFFEBE8FB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Tez kunda',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: muted,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 36,
                  padding: EdgeInsets.symmetric(
                    horizontal: isDarkLogoBg ? 10 : 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDarkLogoBg ? Colors.black : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDarkLogoBg
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Image.asset(
                    logoAsset,
                    height: 24,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Text(
                      fallbackBrandText,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: isDarkLogoBg
                            ? Colors.white
                            : const Color(0xFF1C1450),
                      ),
                    ),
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

class _TariffDetailsSheet extends StatelessWidget {
  final String tierLabel;
  final String tierTitle;
  final String periodLabel;
  final String priceText;
  final String recurringPrice;
  final String startDate;
  final String renewalDate;
  final bool isYearly;
  final bool isMaxTier;
  final bool isDark;
  final AppliedPromoCode? promo;

  const _TariffDetailsSheet({
    required this.tierLabel,
    required this.tierTitle,
    required this.periodLabel,
    required this.priceText,
    required this.recurringPrice,
    required this.startDate,
    required this.renewalDate,
    required this.isYearly,
    required this.isMaxTier,
    required this.isDark,
    this.promo,
  });

  static Future<void> show(
    BuildContext context, {
    required String tierLabel,
    required String tierTitle,
    required String periodLabel,
    required String priceText,
    required String recurringPrice,
    required String startDate,
    required String renewalDate,
    required bool isYearly,
    required bool isMaxTier,
    required bool isDark,
    AppliedPromoCode? promo,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TariffDetailsSheet(
        tierLabel: tierLabel,
        tierTitle: tierTitle,
        periodLabel: periodLabel,
        priceText: priceText,
        recurringPrice: recurringPrice,
        startDate: startDate,
        renewalDate: renewalDate,
        isYearly: isYearly,
        isMaxTier: isMaxTier,
        isDark: isDark,
        promo: promo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF161036) : Colors.white;
    final ink = isDark ? Colors.white : const Color(0xFF141033);
    final muted = isDark ? const Color(0xFFB4B0D6) : const Color(0xFF5B5E7E);
    final surface = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFF5F3FF);
    const primary = Color(0xFF6C47FF);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4.5,
              decoration: BoxDecoration(
                color: muted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 14, 6),
              child: Row(
                children: [
                  const Icon(Icons.workspace_premium_rounded,
                      color: primary, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$tierTitle — batafsil ma’lumot',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: ink,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: muted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _detailBox(surface, [
                      _detailRow('Tarif nomi', tierTitle, ink, muted),
                      _detailRow('Obuna davri', periodLabel, ink, muted),
                      _detailRow('To‘lov narxi', priceText, ink, muted),
                      _detailRow('Keyingi yangilanish narxi', recurringPrice,
                          ink, muted),
                      _detailRow('Boshlanish sanasi', startDate, ink, muted),
                      _detailRow('Tugash / yangilanish', renewalDate, ink,
                          muted),
                      if (promo != null)
                        _detailRow(
                          'Promokod',
                          '${promo!.code} (-${promo!.discountType == 'FIXED' ? '${promo!.discountAmountUzs} UZS' : '${promo!.discountPercent}%'})',
                          const Color(0xFF10B981),
                          muted,
                        ),
                    ]),
                    const SizedBox(height: 12),
                    _detailBox(surface, [
                      _detailRow(
                        'Coin va XP bonusi',
                        isMaxTier ? '5x (besh baravar)' : '2x (ikki baravar)',
                        ink,
                        muted,
                      ),
                      _detailRow(
                        'Mustaqil mashqlar',
                        'Ochiq',
                        ink,
                        muted,
                      ),
                      _detailRow(
                        'Kunlik vazifalar',
                        isMaxTier ? '9 ta vazifa' : '5 ta vazifa',
                        ink,
                        muted,
                      ),
                      _detailRow(
                        'Premium darslar',
                        isMaxTier
                            ? 'Ochiq (SAT & Mental)'
                            : 'Faqat Max tarifida',
                        ink,
                        muted,
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Text(
                      'Avtomatik yangilanish va bekor qilish:\nObuna har ${isYearly ? "yil" : "oy"} avtomatik yangilanadi. Google Play ilovasidagi "Obunalar" bo‘limi orqali istalgan vaqtda bekor qilish mumkin. Chegirma faqat birinchi davr yoki Google Play offer shartlariga muvofiq amal qiladi.',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 12,
                        color: muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            context.push('/privacy');
                          },
                          child: const Text('Maxfiylik siyosati'),
                        ),
                        Text('·', style: TextStyle(color: muted)),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            context.push('/terms');
                          },
                          child: const Text('Foydalanish shartlari'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailBox(Color surface, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(children: children),
    );
  }

  Widget _detailRow(String label, String value, Color ink, Color muted) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ),
        ],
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
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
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
            _diagLine('Selected plan', targetPlanId),
            _diagLine('Product ID', offer?.productId ?? '—'),
            _diagLine('Base Plan ID', offer?.basePlanId ?? '—'),
            _diagLine('Offer ID', offer?.offerId ?? '—'),
            _diagLine(
              'Offer Token',
              (offer?.offerToken ?? '').isEmpty ? 'yo‘q' : 'mavjud',
            ),
            if (playState.errorMessage != null)
              _diagLine('Oxirgi xato', playState.errorMessage!),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('Qayta yuklash'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _diagLine(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              k,
              style: TextStyle(
                fontSize: 11,
                color: muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                fontSize: 11,
                color: ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpringCheckoutEntrance extends StatefulWidget {
  final Widget child;
  const _SpringCheckoutEntrance({required this.child});

  @override
  State<_SpringCheckoutEntrance> createState() =>
      _SpringCheckoutEntranceState();
}

class _SpringCheckoutEntranceState extends State<_SpringCheckoutEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 0.0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduceMotion) {
        _controller.value = 1.0;
      } else {
        const spring =
            SpringDescription(mass: 1.0, stiffness: 300.0, damping: 24.0);
        _controller.animateWith(SpringSimulation(spring, 0.0, 1.0, 0.0));
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value.clamp(0.0, 1.05);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * 26),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _CheckoutFeedbackBanner extends StatelessWidget {
  final bool isError;
  final String message;
  final bool isDark;

  const _CheckoutFeedbackBanner({
    super.key,
    required this.isError,
    required this.message,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final accent =
        isError ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            color: accent,
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isError
                    ? (isDark
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFFB91C1C))
                    : (isDark
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFF047857)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TactileCheckoutScale extends StatefulWidget {
  final bool enabled;
  final Widget child;
  const _TactileCheckoutScale({
    required this.enabled,
    required this.child,
  });

  @override
  State<_TactileCheckoutScale> createState() => _TactileCheckoutScaleState();
}

class _TactileCheckoutScaleState extends State<_TactileCheckoutScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Listener(
      onPointerDown:
          widget.enabled ? (_) => setState(() => _pressed = true) : null,
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: (!reduceMotion && _pressed) ? 0.97 : 1.0,
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class _PromoConfettiPainter extends CustomPainter {
  final double progress;
  const _PromoConfettiPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(2027);
    const colors = [
      Color(0xFF10B981),
      Color(0xFFFFC93C),
      Color(0xFF6C47FF),
      Color(0xFF38BDF8),
      Color(0xFFEF4444),
    ];
    for (var i = 0; i < 32; i++) {
      final sx = size.width * (0.12 + rng.nextDouble() * 0.76);
      final vx = (rng.nextDouble() - 0.5) * 190;
      final vy = -110 - rng.nextDouble() * 140;
      final x = sx + vx * progress;
      final y = size.height * 0.42 + vy * progress + 170 * progress * progress;
      final paint = Paint()
        ..color = colors[i % colors.length]
            .withValues(alpha: (1 - progress).clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * (i.isEven ? 6 : -6));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -2, 8, 4),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PromoConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _PriceBreakdownCard extends StatelessWidget {
  final String periodLabel;
  final String originalPriceText;
  final int campaignPercent;
  final String? campaignAmountText;
  final String? promoCode;
  final String? promoLabel;
  final String? promoAmountText;
  final String? totalSavingsText;
  final int totalSavingsPercent;
  final String finalPriceText;
  final bool isDark;
  final Color ink;
  final Color muted;
  final Color fill;
  final Color borderColor;

  const _PriceBreakdownCard({
    required this.periodLabel,
    required this.originalPriceText,
    required this.campaignPercent,
    this.campaignAmountText,
    this.promoCode,
    this.promoLabel,
    this.promoAmountText,
    this.totalSavingsText,
    required this.totalSavingsPercent,
    required this.finalPriceText,
    required this.isDark,
    required this.ink,
    required this.muted,
    required this.fill,
    required this.borderColor,
  });

  Widget _row(
    String label,
    String value, {
    Color? valueColor,
    bool bold = false,
    bool strike = false,
    double fontSize = 12.5,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: fontSize,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                color: bold ? ink : muted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: bold ? fontSize + 1.5 : fontSize,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w800,
              color: valueColor ?? ink,
              decoration: strike ? TextDecoration.lineThrough : null,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const emerald = Color(0xFF10B981);
    const gold = Color(0xFFF59E0B);
    return Container(
      key: const Key('checkout_price_breakdown'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row('Obuna muddati', periodLabel),
          _row(
            'Asl narx',
            originalPriceText,
            strike: campaignAmountText != null || promoAmountText != null,
            valueColor: (campaignAmountText != null || promoAmountText != null)
                ? muted
                : ink,
          ),
          if (campaignAmountText != null && campaignPercent > 0)
            _row(
              'Yangi yil −$campaignPercent%',
              campaignAmountText!,
              valueColor: gold,
            ),
          if (promoAmountText != null && promoLabel != null)
            _row(
              promoLabel!,
              promoAmountText!,
              valueColor: emerald,
            ),
          if (totalSavingsText != null) ...[
            const SizedBox(height: 2),
            _row(
              totalSavingsPercent > 0
                  ? 'Siz tejadingiz ($totalSavingsPercent%)'
                  : 'Siz tejadingiz',
              totalSavingsText!,
              valueColor: emerald,
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Divider(height: 1, color: borderColor),
          ),
          _row(
            'Jami to‘lov',
            finalPriceText,
            bold: true,
            valueColor:
                isDark ? const Color(0xFFFFD66B) : const Color(0xFF5928E5),
            fontSize: 14,
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mathcity_ai/core/billing/play_billing_service.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/core/theme/games_pro_theme.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import '../../payment/widgets/subscription_checkout_sheet.dart';

/// Modal Paywall Bottom Sheet ("Pro kerak") when tapping a locked Pro Lesson
class PaywallSheet extends ConsumerStatefulWidget {
  final String? lessonTitle;

  const PaywallSheet({
    super.key,
    this.lessonTitle,
  });

  static Future<void> show(BuildContext context, {String? lessonTitle}) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PaywallSheet(lessonTitle: lessonTitle),
    );
  }

  @override
  ConsumerState<PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends ConsumerState<PaywallSheet> {
  int _selectedPlanIndex = 1; // 0: monthly, 1: yearly (recommended)

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;
    final playOffers = ref.watch(playBillingProvider).offersByPlanId;
    final monthlyOffer = playOffers['max_monthly'];
    final yearlyOffer = playOffers['max_yearly'];
    final monthlyPriceText = (monthlyOffer != null && monthlyOffer.canPurchase)
        ? monthlyOffer.firstPaymentPrice
        : 'Narx hozir mavjud emas';
    final yearlyPriceText = (yearlyOffer != null && yearlyOffer.canPurchase)
        ? yearlyOffer.firstPaymentPrice
        : 'Narx hozir mavjud emas';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1F2B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: const Color(0xFFFFD700).withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Crown Header & Icon
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: GamesProTheme.glowShadow(const Color(0xFFFFD700), opacity: 0.4, blur: 14),
                  ),
                  child: const Center(
                    child: Text('👑', style: TextStyle(fontSize: 26)),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Title & Subtitle
              Text(
                'MathCity Max ga ulaning',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: GamesProTheme.textInk(isDark),
                  letterSpacing: -0.3,
                  fontFamily: 'Nunito',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.lessonTitle != null
                    ? '«${widget.lessonTitle}» va barcha Premium darslarni to‘liq ochish uchun Max tarifiga ulaning.'
                    : 'Barcha Premium darslar (SAT va Mental arifmetika), 5x Coin siz uchun ochiladi.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: GamesProTheme.textMuted(isDark),
                  height: 1.35,
                  fontFamily: 'Nunito',
                ),
              ),
              const SizedBox(height: 16),

              // Benefits List
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  children: [
                    _buildBenefitItem('🎓 SAT Tayyorlov: 4 ta to‘liq modul va mock testlar', isDark),
                    _buildBenefitItem('🧠 Mental Arifmetika: Soroban & Flash Anzan formulalari', isDark),
                    _buildBenefitItem('⚡ Cheksiz o‘yinlar: 1/1 kunlik cheklov olib tashlanadi', isDark),
                    _buildBenefitItem('💎 +500 boshlang‘ich coin bonusi', isDark),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tariff Cards (Monthly & Yearly)
              Row(
                children: [
                  // Oylik
                  Expanded(
                    child: _buildPlanCard(
                      index: 0,
                      title: 'Oylik',
                      price: monthlyPriceText,
                      period: (monthlyOffer != null && monthlyOffer.canPurchase)
                          ? '/oy'
                          : '',
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Yillik
                  Expanded(
                    child: _buildPlanCard(
                      index: 1,
                      title: 'Yillik',
                      price: yearlyPriceText,
                      period: (yearlyOffer != null && yearlyOffer.canPurchase)
                          ? '/yil'
                          : '',
                      badge: 'Tejamkor',
                      isDark: isDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // "Max sotib olish" CTA Button
              ScaleTap(
                onTap: () {
                  final hostContext =
                      Navigator.of(context, rootNavigator: true).context;
                  final isYearly = _selectedPlanIndex == 1;
                  final student = ref.read(studentProvider).student;
                  final isUpgradeFromPro =
                      student?.isPro == true && student?.isMax != true;
                  Navigator.of(context).pop();
                  SubscriptionCheckoutSheet.show(
                    hostContext,
                    planId: isYearly ? 'max_yearly' : 'max_monthly',
                    planTitle: isYearly
                        ? 'MathCity Max • 1 Yillik'
                        : 'MathCity Max • 1 Oylik',
                    isYearly: isYearly,
                    isUpgradeFromPro: isUpgradeFromPro,
                  );
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: GamesProTheme.glowShadow(const Color(0xFFFFD700), opacity: 0.4, blur: 14),
                  ),
                  alignment: Alignment.center,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bolt_rounded, color: Color(0xFF4C1D95), size: 20),
                      SizedBox(width: 6),
                      Text(
                        'Max sotib olish',
                        style: TextStyle(
                          color: Color(0xFF4C1D95),
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'Nunito',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Keyinroq',
                    style: TextStyle(
                      color: GamesProTheme.textMuted(isDark),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Nunito',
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

  Widget _buildBenefitItem(String text, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 15),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: GamesProTheme.textInk(isDark),
                fontFamily: 'Nunito',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard({
    required int index,
    required String title,
    required String price,
    required String period,
    String? badge,
    required bool isDark,
  }) {
    final isSelected = _selectedPlanIndex == index;

    return ScaleTap(
      onTap: () => setState(() => _selectedPlanIndex = index),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isSelected
                  ? (isDark ? const Color(0xFF321A63) : const Color(0xFFF5F3FF))
                  : (isDark ? const Color(0xFF1E1F2B) : Colors.white),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFF7C3AED)
                    : (isDark ? Colors.white.withValues(alpha: 0.1) : const Color(0xFFE2E5EF)),
                width: isSelected ? 2 : 1,
              ),
              boxShadow: isSelected
                  ? GamesProTheme.glowShadow(const Color(0xFF7C3AED), opacity: 0.25, blur: 8)
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: GamesProTheme.textMuted(isDark),
                    fontFamily: 'Nunito',
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    price,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: isSelected ? const Color(0xFF7C3AED) : GamesProTheme.textInk(isDark),
                      fontFamily: 'Nunito',
                    ),
                  ),
                ),
                Text(
                  period,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: GamesProTheme.textMuted(isDark),
                    fontFamily: 'Nunito',
                  ),
                ),
              ],
            ),
          ),

          if (badge != null)
            Positioned(
              top: -8,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD700), Color(0xFFFF8A00)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF4C1D95),
                    fontFamily: 'Nunito',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

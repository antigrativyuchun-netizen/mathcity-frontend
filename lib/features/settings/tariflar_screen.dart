import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/billing/play_billing_service.dart';
import '../../core/config/families_policy.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../core/pricing/payment_policy.dart';
import '../../core/subscription/subscription_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/custom_button.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/plan_widgets.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../shared/providers/student_provider.dart';
import '../payment/widgets/subscription_checkout_sheet.dart';

class TariflarScreen extends ConsumerStatefulWidget {
  final bool? googlePlayBuildOverride;
  const TariflarScreen({super.key, this.googlePlayBuildOverride});

  @override
  ConsumerState<TariflarScreen> createState() => _TariflarScreenState();
}

class _TariflarScreenState extends ConsumerState<TariflarScreen> {
  bool _isLoading = false;

  bool get _isPlayBuild => PaymentPolicy.isGooglePlayDistribution(
        googlePlayOverride: widget.googlePlayBuildOverride,
      );

  void _upgradeToPro({
    String planId = 'pro_monthly',
    String planTitle = 'MathCity Pro • 1 Oylik',
    bool isUpgradeFromPro = false,
  }) {
    SubscriptionCheckoutSheet.show(
      context,
      planId: planId,
      planTitle: planTitle,
      isYearly: planId.endsWith('_yearly'),
      isUpgradeFromPro: isUpgradeFromPro,
      googlePlayBuildOverride: widget.googlePlayBuildOverride,
    );
  }

  void _cancelSubscription() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Obunani bekor qilish',
          style:
              TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E1742)),
        ),
        content: const Text(
          'Haqiqatan ham MathCity Pro obunasini bekor qilmoqchimisiz? To‘langan muddat yakuniga qadar barcha Pro imkoniyatlar saqlanadi.',
          style: TextStyle(color: Color(0xFF64748B), height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Yo‘q, qolsin',
                style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ha, bekor qilinsin',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoading = true);
    try {
      final res = await ApiClient().dio.post('/subscriptions/cancel');
      if (res.data['success'] == true) {
        await ref.read(studentProvider.notifier).refreshProfile();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Obuna muvaffaqiyatli bekor qilindi.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Obunani bekor qilishda xatolik yuz berdi.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _restorePurchases() async {
    setState(() => _isLoading = true);
    if (_isPlayBuild) {
      await ref.read(playBillingProvider.notifier).restorePurchases();
      if (!mounted) return;
      setState(() => _isLoading = false);
      final playState = ref.read(playBillingProvider);
      final isErr = playState.flowStatus == PlayPurchaseFlowStatus.error ||
          (playState.errorMessage?.isNotEmpty ?? false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            playState.errorMessage ??
                playState.statusMessage ??
                'Faol xaridlar topilmadi.',
          ),
          backgroundColor: isErr ? Colors.grey[800] : Colors.green,
        ),
      );
      return;
    }

    final success = await ref.read(studentProvider.notifier).restorePurchases();
    if (!mounted) return;
    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Xaridlar muvaffaqiyatli tiklandi!'
              : 'Faol xaridlar topilmadi.',
        ),
        backgroundColor: success ? Colors.green : Colors.grey[800],
      ),
    );
  }

  String _formatDate(String? isoString) {
    if (isoString == null || isoString.isEmpty) return 'Belgilanmagan';
    try {
      final date = DateTime.parse(isoString);
      return DateFormat('d-MMMM, yyyy', 'uz').format(date);
    } catch (_) {
      return isoString;
    }
  }

  @override
  Widget build(BuildContext context) {
    final studentState = ref.watch(studentProvider);
    final student = studentState.student;
    final sub = student?.subscription;
    final snap = ref.watch(subscriptionSnapshotProvider);

    final isMax = student?.isMax == true;
    final isPro = student?.isPro == true;
    final isProOrMax = isMax || isPro;
    final effectivePlan = student?.effectivePlan ?? 'FREE';
    final trialDays = sub?.trialDaysRemaining ?? 30;
    final isTrialExpired = (sub?.status == 'FREE_TRIAL_EXPIRED');
    final trialExpiresAt = sub?.trialExpiresAt;
    final remainingDays = snap.remainingDays;

    final planName = isMax
        ? 'MathCity Max faol'
        : (isPro
            ? 'MathCity Pro faol'
            : (isTrialExpired
                ? 'Bepul sinov tugagan'
                : '30 Kunlik Bepul Sinov'));

    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;

    if (FamiliesPolicy.hidePurchases) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: isDark
              ? const Color(0xFF1A1436).withValues(alpha: 0.92)
              : Colors.white.withValues(alpha: 0.88),
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: colors.ink),
            onPressed: () => context.pop(),
          ),
          title: Text(
            'Obuna holati',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: colors.ink,
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 48,
                        color: Color(0xFF10B981),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        isMax
                            ? 'MathCity Max faol'
                            : (isPro
                                ? 'MathCity Pro faol'
                                : 'Barcha darslar bepul ochiq'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'MathCity AI Families talqinida ilova ichida xaridlar o‘chirilgan. Barcha darslardan bepul foydalanishingiz mumkin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.muted,
                          height: 1.45,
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: isDark
            ? const Color(0xFF1A1436).withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.88),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: colors.ink),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Tariflar va Obuna',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: colors.ink,
          ),
        ),
      ),
      body: NewYearBackground(
        isDark: isDark,
        seasonalOverride: true,
        child: SafeArea(
          child: SingleChildScrollView(
            child: ResponsiveContentContainer(
              maxWidth: 640,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LiquidGlassPill(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    backgroundColor: const Color(0xFFFFBE23)
                        .withValues(alpha: isDark ? 0.20 : 0.14),
                    borderColor: const Color(0xFFFFBE23)
                        .withValues(alpha: isDark ? 0.55 : 0.65),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome_rounded,
                            size: 15, color: Color(0xFFE09F00)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Yangi yil 2027 • Qishki tariflar',
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Current Plan Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: isMax
                        ? const LinearGradient(
                            colors: [
                              Color(0xFF4C1D95),
                              Color(0xFF7C3AED),
                              Color(0xFFDB2777),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : isPro
                            ? const LinearGradient(
                                colors: [Color(0xFF5B4CF0), Color(0xFF9B7CFF)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : (isTrialExpired
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF64748B),
                                      Color(0xFF475569)
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )
                                : const LinearGradient(
                                    colors: [
                                      Color(0xFF2E7D32),
                                      Color(0xFF4CAF50)
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: (isMax
                                ? const Color(0xFF9333EA)
                                : isPro
                                    ? const Color(0xFF5B4CF0)
                                    : (isTrialExpired
                                        ? const Color(0xFF475569)
                                        : const Color(0xFF2E7D32)))
                            .withValues(alpha: 0.3),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              isMax
                                  ? 'MAX FAOL'
                                  : isPro
                                      ? 'PRO FAOL'
                                      : (isTrialExpired
                                          ? 'MUDDATI TUGAGAN'
                                          : 'BEPUL SINOV'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                          PlanBadge(
                            plan: effectivePlan,
                            compact: true,
                            showFree: !isProOrMax,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        planName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isMax
                            ? '5x Coin/XP faol · $remainingDays kun qoldi'
                            : isPro
                                ? '2x Coin/XP faol · $remainingDays kun qoldi'
                                : (isTrialExpired
                                    ? '30 kunlik bepul sinov muddati tugadi.'
                                    : 'Sinov muddatiga $trialDays kun qoldi.'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isProOrMax
                            ? '${snap.renewalOrExpiryLabel} (${snap.formatCountdownFull()})'
                            : 'Sinov muddati tugaydi: ${_formatDate(trialExpiresAt)}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (isProOrMax &&
                          sub?.expiryWarningMessage != null &&
                          sub!.expiryWarningMessage!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.warning_amber_rounded,
                                  color: Color(0xFFB45309), size: 16),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  sub.expiryWarningMessage!,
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
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Pro Plan Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: isPro
                          ? const Color(0xFF6C5CE7)
                          : colors.border,
                      width: isPro ? 2 : 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.ink.withValues(alpha: isDark ? 0.25 : 0.04),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'MathCity Pro',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: colors.ink,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF9E6),
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: const Color(0xFFFFD54F)),
                            ),
                            child: const Text(
                              'TAVSIYA ETILADI',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF7A4800),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: Text(
                              ref
                                      .watch(playBillingProvider)
                                      .offersByPlanId['pro_monthly']
                                      ?.firstPaymentPrice ??
                                  'Narx hozir mavjud emas',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF6C5CE7),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Divider(height: 1, color: colors.border),
                      const SizedBox(height: 20),

                      // Feature list
                      _buildFeatureItem(
                        Icons.check_circle_rounded,
                        '1-dan 11-sinfgacha barcha matematika darslari',
                      ),
                      const SizedBox(height: 12),
                      _buildFeatureItem(
                        Icons.workspace_premium_rounded,
                        'Premium darslar (SAT & Mental arifmetika) — faqat Max tarifda',
                      ),
                      const SizedBox(height: 12),
                      _buildFeatureItem(
                        Icons.check_circle_rounded,
                        'Mavzular bo‘yicha mustaqil mashqlar',
                      ),
                      const SizedBox(height: 12),
                      _buildFeatureItem(
                        Icons.check_circle_rounded,
                        'Coin va XP — Pro: 2x, Max: 5x ko‘p mukofot',
                      ),
                      const SizedBox(height: 12),
                      _buildFeatureItem(
                        Icons.check_circle_rounded,
                        'To‘liq o‘quv statistikasi va tahlillar',
                      ),
                      const SizedBox(height: 12),
                      _buildFeatureItem(
                        Icons.check_circle_rounded,
                        'Oflayn rejimda misollar yechish imkoniyati',
                      ),
                      const SizedBox(height: 24),

                      // Action Button
                      if (isMax) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3E8FF),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFF9333EA)
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.workspace_premium_rounded,
                                  color: Color(0xFF7C3AED), size: 20),
                              SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Sizda Max faol, Pro kerak emas ✓',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF5B21B6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        CustomButton(
                          text: 'Max ni uzaytirish / boshqarish',
                          backgroundColor: const Color(0xFF7C3AED),
                          borderRadius: 18,
                          icon: const Icon(Icons.auto_awesome_rounded,
                              color: Colors.white),
                          onPressed: _isLoading
                              ? null
                              : () {
                                  if (_isPlayBuild) {
                                    ref
                                        .read(playBillingProvider.notifier)
                                        .openManageSubscriptions();
                                  } else {
                                    _upgradeToPro(
                                      planId: 'max_monthly',
                                      planTitle: 'MathCity Max • 1 Oylik',
                                    );
                                  }
                                },
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: TextButton(
                            onPressed: _isLoading ? null : _cancelSubscription,
                            child: const Text(
                              'Obunani bekor qilish',
                              style: TextStyle(
                                color: Color(0xFFEF4444),
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ] else if (isPro) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F8EE),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.verified_rounded,
                                  color: AppColors.kidsGreen, size: 20),
                              SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Sizda MathCity Pro tarifi faol',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF13533E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        CustomButton(
                          text: 'Max ga o‘tish (5x Coin)',
                          backgroundColor: const Color(0xFF7C3AED),
                          borderRadius: 18,
                          icon: const Icon(Icons.stars_rounded,
                              color: Colors.white),
                          onPressed: _isLoading
                              ? null
                              : () => _upgradeToPro(
                                    planId: 'max_monthly',
                                    planTitle: 'MathCity Max • 1 Oylik',
                                    isUpgradeFromPro: true,
                                  ),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: TextButton(
                            onPressed: _isLoading ? null : _cancelSubscription,
                            child: const Text(
                              'Obunani bekor qilish',
                              style: TextStyle(
                                color: Color(0xFFEF4444),
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        CustomButton(
                          text: _isLoading
                              ? 'Yuklanmoqda...'
                              : (() {
                                  final offer = ref
                                      .watch(playBillingProvider)
                                      .offersByPlanId['pro_monthly'];
                                  if (offer != null && offer.canPurchase) {
                                    return 'Pro tarifiga o‘tish (${offer.firstPaymentPrice})';
                                  }
                                  return 'Pro tarifiga o‘tish';
                                })(),
                          backgroundColor: const Color(0xFF6C5CE7),
                          borderRadius: 18,
                          icon: const Icon(Icons.flash_on_rounded,
                              color: Colors.white),
                          onPressed: _isLoading ? null : _upgradeToPro,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Restore Purchases
                Center(
                  child: TextButton.icon(
                    onPressed: _isLoading ? null : _restorePurchases,
                    icon: Icon(Icons.restore_rounded,
                        size: 18, color: colors.muted),
                    label: Text(
                      'Xaridlarni tiklash (Restore Purchases)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Payment options & terms note
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'To‘lov shartlari',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: colors.ink),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _isPlayBuild
                            ? 'Obuna Google Play hisobingiz orqali rasmiylashtiriladi va Play Store shartlariga muvofiq boshqariladi.'
                            : 'Obunani rasmiy MathCity AI Android ilovasida (Google Play) sotib olish mumkin. Payme va Click tez kunda.',
                        style: TextStyle(
                            fontSize: 11,
                            color: colors.muted,
                            height: 1.45),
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

  Widget _buildFeatureItem(IconData icon, String text) {
    final colors = AppThemeColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.kidsGreen, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.ink,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

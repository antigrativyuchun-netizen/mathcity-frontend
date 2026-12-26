import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/families_policy.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/xp_coin.dart';
import '../../shared/providers/student_provider.dart';
import 'daily_rewards_service.dart';

/// Christmas / New Year palette constants used exclusively by Daily Rewards.
class _ChristmasPalette {
  const _ChristmasPalette._();

  static const Color redPrimary = Color(0xFFD62828);
  static const Color redDark = Color(0xFF991B1B);
  static const Color redDeep = Color(0xFF6B0F1A);
  static const Color goldBright = Color(0xFFFFD84D);
  static const Color goldPrimary = Color(0xFFFFBE23);
  static const Color goldDeep = Color(0xFFD97706);
  static const Color emeraldBright = Color(0xFF16C784);
  static const Color emeraldPrimary = Color(0xFF0E7C5B);
  static const Color emeraldDark = Color(0xFF064E3B);
  static const Color snowWhite = Color(0xFFF8FAFF);
  static const Color frostTint = Color(0xFFE0F2FE);
  static const Color frostBorder = Color(0xFFBAE6FD);
  static const Color darkNight = Color(0xFF0F1B2D);
  static const Color darkEvergreen = Color(0xFF0B2520);
  static const Color inkDark = Color(0xFF182230);
  static const Color inkMuted = Color(0xFF475467);
}

/// Opens the Daily Rewards modal popup manually (from Dashboard, Profile, or Tasks)
/// or automatically once per server calendar day.
Future<void> showDailyRewardsPopup(
  BuildContext context, {
  bool isAutoLaunch = false,
}) async {
  HapticFeedback.lightImpact();
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Yangi yil mukofotlari!',
    barrierColor: Colors.black.withValues(alpha: 0.60),
    transitionDuration:
        reduceMotion ? Duration.zero : const Duration(milliseconds: 380),
    pageBuilder: (ctx, _, __) => DailyRewardsDialog(isAutoLaunch: isAutoLaunch),
    transitionBuilder: (ctx, anim, _, child) {
      if (reduceMotion) return child;
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class DailyRewardsDialog extends ConsumerStatefulWidget {
  final bool isAutoLaunch;

  const DailyRewardsDialog({super.key, this.isAutoLaunch = false});

  @override
  ConsumerState<DailyRewardsDialog> createState() => _DailyRewardsDialogState();
}

class _DailyRewardsDialogState extends ConsumerState<DailyRewardsDialog> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref.read(dailyRewardsProvider.notifier).loadStatus(force: true),
        );
      }
    });
  }

  void _closeDialog() {
    final student = ref.read(studentProvider).student;
    final status = ref.read(dailyRewardsProvider).status;
    if (student != null && status != null) {
      unawaited(
        ref.read(dailyRewardsProvider.notifier).markAutoShownForDate(
              student.id,
              status.serverDate,
            ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final horizontalPad = screenWidth < 360 ? 10.0 : 16.0;
    final cardPad = screenWidth < 360 ? 14.0 : 18.0;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          final student = ref.read(studentProvider).student;
          final status = ref.read(dailyRewardsProvider).status;
          if (student != null && status != null) {
            unawaited(
              ref.read(dailyRewardsProvider.notifier).markAutoShownForDate(
                    student.id,
                    status.serverDate,
                  ),
            );
          }
        }
      },
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: 16,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 468,
                maxHeight: media.size.height * 0.92,
              ),
              child: Material(
                color: Colors.transparent,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: Stack(
                    children: [
                      LiquidGlassCard(
                        borderRadius: 32,
                        blurSigma: 26,
                        padding: EdgeInsets.fromLTRB(
                          cardPad,
                          0,
                          cardPad,
                          cardPad + 2,
                        ),
                        gradientColors: isDark
                            ? const [
                                Color(0xF51A1320),
                                Color(0xF00D2A24),
                                Color(0xF0111B30),
                              ]
                            : const [
                                Color(0xFAFFFFFF),
                                Color(0xF5FFF8F6),
                                Color(0xF2EFFAF5),
                              ],
                        borderColor:
                            _ChristmasPalette.goldPrimary.withValues(
                          alpha: isDark ? 0.62 : 0.72,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _ChristmasPalette.redDark
                                .withValues(alpha: 0.30),
                            blurRadius: 36,
                            offset: const Offset(0, 16),
                          ),
                          BoxShadow(
                            color: _ChristmasPalette.goldPrimary
                                .withValues(alpha: 0.22),
                            blurRadius: 24,
                          ),
                        ],
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: DailyRewardsPanelContent(
                              onClose: _closeDialog,
                              showCloseButton: true,
                              showGarland: true,
                            ),
                          ),
                        ),
                      ),
                      const Positioned.fill(
                        child: IgnorePointer(
                          child: SnowfallOverlay(
                            flakeCount: 20,
                            opacity: 0.42,
                            isDark: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DailyRewardsScreen extends ConsumerStatefulWidget {
  const DailyRewardsScreen({super.key});

  @override
  ConsumerState<DailyRewardsScreen> createState() => _DailyRewardsScreenState();
}

class _DailyRewardsScreenState extends ConsumerState<DailyRewardsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref.read(dailyRewardsProvider.notifier).loadStatus(force: true),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final cardPad = screenWidth < 360 ? 14.0 : 20.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Festive evergreen / crimson night or snowy winter sky backdrop
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [
                          Color(0xFF1F0C14),
                          _ChristmasPalette.darkEvergreen,
                          _ChristmasPalette.darkNight,
                        ]
                      : const [
                          Color(0xFFFFF1F2),
                          _ChristmasPalette.snowWhite,
                          Color(0xFFECFDF5),
                        ],
                ),
              ),
            ),
          ),
          // Soft golden radial aura behind card
          Positioned(
            top: -80,
            left: -60,
            right: -60,
            height: 300,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      _ChristmasPalette.goldPrimary
                          .withValues(alpha: isDark ? 0.22 : 0.26),
                      _ChristmasPalette.redPrimary
                          .withValues(alpha: isDark ? 0.14 : 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: SnowfallOverlay(
                flakeCount: 28,
                opacity: isDark ? 0.45 : 0.65,
                isDark: isDark,
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      LiquidGlassCard(
                        onTap: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/kids/home');
                          }
                        },
                        borderRadius: 16,
                        blurSigma: 16,
                        padding: const EdgeInsets.all(10),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Yangi yil mukofotlari!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: isDark
                                ? Colors.white
                                : _ChristmasPalette.redDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 492),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(32),
                          child: LiquidGlassCard(
                            borderRadius: 32,
                            blurSigma: 24,
                            padding: EdgeInsets.fromLTRB(
                              cardPad,
                              0,
                              cardPad,
                              cardPad + 4,
                            ),
                            gradientColors: isDark
                                ? const [
                                    Color(0xE81C1322),
                                    Color(0xE50E2C26),
                                    Color(0xE8101C30),
                                  ]
                                : const [
                                    Color(0xF6FFFFFF),
                                    Color(0xF2FFF9F6),
                                    Color(0xF0F0FDF7),
                                  ],
                            borderColor: _ChristmasPalette.goldPrimary
                                .withValues(alpha: 0.65),
                            boxShadow: [
                              BoxShadow(
                                color: _ChristmasPalette.redDark
                                    .withValues(alpha: isDark ? 0.34 : 0.14),
                                blurRadius: 34,
                                offset: const Offset(0, 14),
                              ),
                              BoxShadow(
                                color: _ChristmasPalette.goldPrimary
                                    .withValues(alpha: 0.16),
                                blurRadius: 20,
                              ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: DailyRewardsPanelContent(
                                onClose: () {
                                  if (context.canPop()) {
                                    context.pop();
                                  } else {
                                    context.go('/kids/home');
                                  }
                                },
                                showCloseButton: false,
                                showGarland: true,
                              ),
                            ),
                          ),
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
    );
  }
}

class DailyRewardsPanelContent extends ConsumerStatefulWidget {
  final VoidCallback onClose;
  final bool showCloseButton;
  final bool showGarland;

  const DailyRewardsPanelContent({
    super.key,
    required this.onClose,
    this.showCloseButton = true,
    this.showGarland = true,
  });

  @override
  ConsumerState<DailyRewardsPanelContent> createState() =>
      _DailyRewardsPanelContentState();
}

class _DailyRewardsPanelContentState
    extends ConsumerState<DailyRewardsPanelContent>
    with TickerProviderStateMixin {
  late final AnimationController _celebrateCtrl;
  late final AnimationController _confettiCtrl;
  late final AnimationController _ambientCtrl;
  String? _successMessage;
  int? _claimedXpBanner;
  Timer? _countdownTimer;
  bool _refetchedOnZero = false;

  @override
  void initState() {
    super.initState();
    _celebrateCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final st = ref.read(dailyRewardsProvider).status;
      if (st == null || st.canClaimToday) {
        _refetchedOnZero = false;
        return;
      }
      final left = st.liveRemainingSeconds;
      if (left <= 0 && !_refetchedOnZero && st.serverSupported) {
        _refetchedOnZero = true;
        unawaited(
          ref.read(dailyRewardsProvider.notifier).loadStatus(force: true),
        );
      } else {
        setState(() {});
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LiquidGlassMotion.shouldPauseAnimations(context, ref: ref)) {
      _ambientCtrl.stop();
    } else if (!_ambientCtrl.isAnimating) {
      _ambientCtrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _celebrateCtrl.dispose();
    _confettiCtrl.dispose();
    _ambientCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleClaim() async {
    final notifier = ref.read(dailyRewardsProvider.notifier);
    final state = ref.read(dailyRewardsProvider);
    if (state.isClaiming || state.status?.canClaimToday != true) return;

    HapticFeedback.mediumImpact();
    final result = await notifier.claimToday();
    if (!mounted) return;

    if (result.success && !result.alreadyClaimed) {
      HapticFeedback.heavyImpact();
      final pause = LiquidGlassMotion.shouldPauseAnimations(context, ref: ref);
      setState(() {
        _claimedXpBanner = result.awardedXp;
        _successMessage =
            'Tabriklaymiz! +${result.awardedXp} XP hisobingizga qo‘shildi!';
      });
      if (!pause) {
        _celebrateCtrl.forward(from: 0);
        _confettiCtrl.forward(from: 0);
      }
    } else if (result.alreadyClaimed) {
      setState(() {
        _successMessage = 'Bugungi mukofot allaqachon olingan ✓';
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: _ChristmasPalette.redDark,
          content: Text(
            result.message.isNotEmpty
                ? result.message
                : 'Xatolik yuz berdi. Qayta urinib ko‘ring.',
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      );
    }
  }

  void _openPlans(BuildContext context, {String plan = 'PRO'}) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (widget.showCloseButton && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      router.push('/kids/pro?plan=$plan');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(dailyRewardsProvider);
    final student = ref.watch(studentProvider).student;
    final pauseAnim = LiquidGlassMotion.shouldPauseAnimations(context, ref: ref);

    final status = state.status ??
        DailyRewardsStatus.fallback(
          student: student,
          serverSupported: true,
        );
    final effectiveTier =
        (student?.effectivePlan ?? status.tier).toUpperCase();
    final isMaxActive = effectiveTier == 'MAX';
    final isProActive = effectiveTier == 'PRO';

    final headingColor = isDark ? Colors.white : _ChristmasPalette.redDark;
    final bodyMutedColor =
        isDark ? const Color(0xFFD6E4E0) : _ChristmasPalette.inkMuted;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Christmas garland with pine swags, baubles & twinkling bulbs
            if (widget.showGarland)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  height: 30,
                  width: double.infinity,
                  child: pauseAnim
                      ? CustomPaint(
                          painter: _ChristmasGarlandPainter(phase: 0.35),
                        )
                      : AnimatedBuilder(
                          animation: _ambientCtrl,
                          builder: (_, __) => CustomPaint(
                            painter: _ChristmasGarlandPainter(
                              phase: _ambientCtrl.value,
                            ),
                          ),
                        ),
                ),
              ),

            // Top row: streak fire badge + close button anchored right
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: _StreakFireBadge(
                    streakCount: status.streakCount,
                    ambientCtrl: _ambientCtrl,
                    pauseAnim: pauseAnim,
                  ),
                ),
                if (widget.showCloseButton) ...[
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: 'Yopish',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: widget.onClose,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.black.withValues(alpha: 0.06),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.22)
                                : Colors.black.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 19,
                          color: isDark ? Colors.white : _ChristmasPalette.inkDark,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 6),

            // Hero 3D Santa holding glowing gift box with mini gifts & stars
            _SantaChristmasHero(
              ambientCtrl: _ambientCtrl,
              pauseAnim: pauseAnim,
              isDark: isDark,
            ),

            const SizedBox(height: 4),

            // Title & Tagline
            ShaderMask(
              shaderCallback: (bounds) => LinearGradient(
                colors: isDark
                    ? const [
                        Color(0xFFFFFFFF),
                        _ChristmasPalette.goldBright,
                        Color(0xFFFFD6D6),
                      ]
                    : const [
                        _ChristmasPalette.redDark,
                        _ChristmasPalette.redPrimary,
                        _ChristmasPalette.goldDeep,
                      ],
              ).createShader(bounds),
              child: Text(
                'Yangi yil mukofotlari!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                  color: headingColor,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Har kuni qayting va sovg‘alaringizni qo‘lga kiriting!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: bodyMutedColor,
                height: 1.32,
              ),
            ),

            const SizedBox(height: 14),

            // MathCity PRO / MAX Christmas Banner (hidden in free Families build)
            if (!FamiliesPolicy.hidePurchases) ...[
              _ChristmasTierBanner(
                isMaxActive: isMaxActive,
                isProActive: isProActive,
                onTap: isMaxActive
                    ? null
                    : () => _openPlans(
                          context,
                          plan: isProActive ? 'MAX' : 'PRO',
                        ),
              ),
              const SizedBox(height: 14),
            ],

            // Celebration success toast + XP count-up
            if (_successMessage != null) ...[
              _CelebrationXpBanner(
                message: _successMessage!,
                awardedXp: _claimedXpBanner,
                celebrateCtrl: _celebrateCtrl,
                pauseAnim: pauseAnim,
              ),
              const SizedBox(height: 12),
            ],

            if (state.isLoading && state.status == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: CircularProgressIndicator(
                    color: _ChristmasPalette.redPrimary,
                  ),
                ),
              )
            else ...[
              // 7-day uniform Christmas reward cards (3x2 grid + Day 7 Golden card)
              _buildSevenDayGrid(
                context: context,
                status: status,
                isDark: isDark,
                pauseAnim: pauseAnim,
              ),
            ],

            const SizedBox(height: 16),

            // Primary bottom CTA button
            _ChristmasClaimButton(
              canClaim: status.canClaimToday,
              isClaiming: state.isClaiming,
              onTap: status.canClaimToday ? _handleClaim : null,
              ambientCtrl: _ambientCtrl,
              pauseAnim: pauseAnim,
            ),

            if (!status.canClaimToday) ...[
              const SizedBox(height: 8),
              if (status.liveRemainingSeconds > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: (isDark ? Colors.white : _ChristmasPalette.redPrimary)
                        .withValues(alpha: 0.10),
                  ),
                  child: Text(
                    'Keyingi mukofotgacha: ${status.formattedRemainingTime}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : _ChristmasPalette.redDark,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                )
              else
                Text(
                  'Keyingi mukofot 24 soatdan keyin ochiladi!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: bodyMutedColor,
                  ),
                ),
            ],
          ],
        ),

        // Confetti burst overlay on claim
        if (!pauseAnim)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _confettiCtrl,
                builder: (context, _) {
                  if (_confettiCtrl.value <= 0 || _confettiCtrl.value >= 1) {
                    return const SizedBox.shrink();
                  }
                  return CustomPaint(
                    painter: _ChristmasConfettiPainter(
                      progress: _confettiCtrl.value,
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSevenDayGrid({
    required BuildContext context,
    required DailyRewardsStatus status,
    required bool isDark,
    required bool pauseAnim,
  }) {
    final days = status.days;
    final firstSix = days.take(6).toList();
    final daySeven = days.length >= 7 ? days[6] : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isTiny = w < 290;
        const crossCount = 3;
        final spacing = isTiny ? 6.0 : 9.0;
        final cardWidth = (w - spacing * (crossCount - 1)) / crossCount;
        final cardHeight = isTiny ? 118.0 : 126.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: firstSix.map((day) {
                return SizedBox(
                  width: cardWidth,
                  height: cardHeight,
                  child: _ChristmasDayCard(
                    day: day,
                    isDark: isDark,
                    isCompact: isTiny,
                    ambientCtrl: _ambientCtrl,
                    pauseAnim: pauseAnim,
                  ),
                );
              }).toList(),
            ),
            if (daySeven != null) ...[
              const SizedBox(height: 11),
              _ChristmasDaySevenCard(
                day: daySeven,
                isDark: isDark,
                ambientCtrl: _ambientCtrl,
                pauseAnim: pauseAnim,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _StreakFireBadge extends StatelessWidget {
  final int streakCount;
  final AnimationController ambientCtrl;
  final bool pauseAnim;

  const _StreakFireBadge({
    required this.streakCount,
    required this.ambientCtrl,
    required this.pauseAnim,
  });

  @override
  Widget build(BuildContext context) {
    final flameIcon = const Icon(
      Icons.local_fire_department_rounded,
      color: _ChristmasPalette.goldBright,
      size: 18,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            _ChristmasPalette.redPrimary,
            _ChristmasPalette.redDark,
          ],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: _ChristmasPalette.goldBright.withValues(alpha: 0.70),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: _ChristmasPalette.redPrimary.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          pauseAnim
              ? flameIcon
              : AnimatedBuilder(
                  animation: ambientCtrl,
                  builder: (_, child) => Transform.scale(
                    scale: 0.94 + math.sin(ambientCtrl.value * math.pi) * 0.14,
                    child: child,
                  ),
                  child: flameIcon,
                ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$streakCount KUNLIK SERIYA',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SantaChristmasHero extends StatelessWidget {
  final AnimationController ambientCtrl;
  final bool pauseAnim;
  final bool isDark;

  const _SantaChristmasHero({
    required this.ambientCtrl,
    required this.pauseAnim,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final santaImage = Image.asset(
      SantaIllustration.assetPath,
      height: 138,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.card_giftcard_rounded,
        size: 76,
        color: _ChristmasPalette.redPrimary,
      ),
    );

    return SizedBox(
      height: 156,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Soft warm golden / festive emerald radial halo
          Container(
            width: 170,
            height: 150,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  _ChristmasPalette.goldPrimary
                      .withValues(alpha: isDark ? 0.34 : 0.38),
                  _ChristmasPalette.redPrimary
                      .withValues(alpha: isDark ? 0.18 : 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          // Subtle sparkling stars & snowflakes around Santa
          const Positioned(
            top: 12,
            left: 52,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 19,
              color: _ChristmasPalette.goldPrimary,
            ),
          ),
          const Positioned(
            top: 18,
            right: 48,
            child: Icon(
              Icons.star_rounded,
              size: 20,
              color: _ChristmasPalette.goldBright,
            ),
          ),
          Positioned(
            top: 52,
            left: 34,
            child: Icon(
              Icons.ac_unit_rounded,
              size: 16,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.72)
                  : const Color(0xFF7DD3FC),
            ),
          ),
          Positioned(
            top: 62,
            right: 32,
            child: Icon(
              Icons.ac_unit_rounded,
              size: 15,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.72)
                  : const Color(0xFF7DD3FC),
            ),
          ),
          // Left festive wrapped gift box
          const Positioned(
            left: 34,
            bottom: 8,
            child: _MiniGiftBox(
              size: 38,
              boxColor: _ChristmasPalette.redPrimary,
              ribbonColor: _ChristmasPalette.goldBright,
              angle: -0.14,
            ),
          ),
          // Right festive wrapped gift box
          const Positioned(
            right: 34,
            bottom: 10,
            child: _MiniGiftBox(
              size: 34,
              boxColor: _ChristmasPalette.emeraldPrimary,
              ribbonColor: _ChristmasPalette.goldBright,
              angle: 0.15,
            ),
          ),
          // Floating 3D Santa holding glowing gift box
          pauseAnim
              ? santaImage
              : AnimatedBuilder(
                  animation: ambientCtrl,
                  builder: (_, child) {
                    final wave = math.sin(ambientCtrl.value * math.pi);
                    return Transform.translate(
                      offset: Offset(0, -6.5 * wave),
                      child: Transform.rotate(
                        angle: (ambientCtrl.value - 0.5) * 0.035,
                        child: child,
                      ),
                    );
                  },
                  child: santaImage,
                ),
        ],
      ),
    );
  }
}

class _MiniGiftBox extends StatelessWidget {
  final double size;
  final Color boxColor;
  final Color ribbonColor;
  final double angle;

  const _MiniGiftBox({
    required this.size,
    required this.boxColor,
    required this.ribbonColor,
    required this.angle,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _MiniGiftPainter(
            boxColor: boxColor,
            ribbonColor: ribbonColor,
          ),
        ),
      ),
    );
  }
}

class _MiniGiftPainter extends CustomPainter {
  final Color boxColor;
  final Color ribbonColor;

  _MiniGiftPainter({required this.boxColor, required this.ribbonColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.1, h * 0.34, w * 0.8, h * 0.6),
      Radius.circular(w * 0.12),
    );
    canvas.drawRRect(bodyRect, Paint()..color = boxColor);

    final lidRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.04, h * 0.22, w * 0.92, h * 0.2),
      Radius.circular(w * 0.09),
    );
    canvas.drawRRect(
      lidRect,
      Paint()..color = Color.lerp(boxColor, Colors.white, 0.14)!,
    );

    final ribbonPaint = Paint()..color = ribbonColor;
    canvas.drawRect(
      Rect.fromLTWH(w * 0.43, h * 0.22, w * 0.14, h * 0.72),
      ribbonPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.1, h * 0.56, w * 0.8, h * 0.12),
      ribbonPaint,
    );

    // Bow loops
    final bowPaint = Paint()
      ..color = ribbonColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.09
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(
      Rect.fromLTWH(w * 0.24, h * 0.04, w * 0.24, h * 0.18),
      bowPaint,
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.52, h * 0.04, w * 0.24, h * 0.18),
      bowPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniGiftPainter oldDelegate) =>
      oldDelegate.boxColor != boxColor ||
      oldDelegate.ribbonColor != ribbonColor;
}

class _ChristmasTierBanner extends StatelessWidget {
  final bool isMaxActive;
  final bool isProActive;
  final VoidCallback? onTap;

  const _ChristmasTierBanner({
    required this.isMaxActive,
    required this.isProActive,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final title = isMaxActive
        ? '5x mukofotlar — MathCity MAX'
        : '2x mukofotlar — MathCity PRO';
    final subtitle = isMaxActive
        ? 'Faol: barcha XP va Coin mukofotlari 5 baravar beriladi ✓'
        : isProActive
            ? 'Faol: 2 barobar XP va Coin berilmoqda ✓ • MAX bilan 5x oling'
            : 'PRO bilan 2 barobar ko‘proq XP va Coin oling!';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isMaxActive
                  ? const [
                      _ChristmasPalette.emeraldDark,
                      _ChristmasPalette.emeraldPrimary,
                      _ChristmasPalette.goldDeep,
                    ]
                  : const [
                      _ChristmasPalette.redDeep,
                      _ChristmasPalette.redPrimary,
                      _ChristmasPalette.goldDeep,
                    ],
            ),
            border: Border.all(
              color: _ChristmasPalette.goldBright.withValues(alpha: 0.78),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: _ChristmasPalette.redPrimary.withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [
                      _ChristmasPalette.goldBright,
                      _ChristmasPalette.goldPrimary,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _ChristmasPalette.goldBright
                          .withValues(alpha: 0.45),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Icon(
                  isMaxActive
                      ? Icons.workspace_premium_rounded
                      : Icons.auto_awesome_rounded,
                  size: 22,
                  color: _ChristmasPalette.redDeep,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFFF3C4),
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _ChristmasPalette.goldBright,
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChristmasDayCard extends StatefulWidget {
  final DailyRewardDay day;
  final bool isDark;
  final bool isCompact;
  final AnimationController ambientCtrl;
  final bool pauseAnim;

  const _ChristmasDayCard({
    required this.day,
    required this.isDark,
    required this.isCompact,
    required this.ambientCtrl,
    required this.pauseAnim,
  });

  @override
  State<_ChristmasDayCard> createState() => _ChristmasDayCardState();
}

class _ChristmasDayCardState extends State<_ChristmasDayCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final isDark = widget.isDark;

    final List<Color> gradient;
    final Color borderColor;
    final Color labelColor;
    final Color xpColor;

    if (day.isClaimed) {
      gradient = const [
        Color(0xFF10B981),
        _ChristmasPalette.emeraldPrimary,
      ];
      borderColor = const Color(0xFF6EE7B7);
      labelColor = const Color(0xFFD1FAE5);
      xpColor = Colors.white;
    } else if (day.isToday) {
      gradient = isDark
          ? const [Color(0xFF5D131E), Color(0xFF34101C)]
          : const [Color(0xFFFFFBEB), Color(0xFFFFEDD5)];
      borderColor = _ChristmasPalette.goldPrimary;
      labelColor = isDark
          ? _ChristmasPalette.goldBright
          : _ChristmasPalette.redDark;
      xpColor = isDark ? Colors.white : _ChristmasPalette.redDeep;
    } else {
      // Unclaimed / future: crisp snow-white frosty icy blue glass
      gradient = isDark
          ? [
              Colors.white.withValues(alpha: 0.10),
              const Color(0xFF38BDF8).withValues(alpha: 0.08),
            ]
          : const [
              _ChristmasPalette.snowWhite,
              _ChristmasPalette.frostTint,
            ];
      borderColor = isDark
          ? Colors.white.withValues(alpha: 0.18)
          : _ChristmasPalette.frostBorder;
      labelColor = isDark
          ? const Color(0xFFCBD5E1)
          : _ChristmasPalette.inkMuted;
      xpColor = isDark
          ? const Color(0xFFE2E8F0)
          : _ChristmasPalette.inkDark;
    }

    final cardContent = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        duration: const Duration(milliseconds: 180),
        scale: _hovered ? 1.03 : 1.0,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: widget.isCompact ? 5 : 8,
            vertical: widget.isCompact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradient,
            ),
            border: Border.all(
              color: borderColor,
              width: day.isToday ? 2.2 : 1.25,
            ),
            boxShadow: day.isToday
                ? [
                    BoxShadow(
                      color: _ChristmasPalette.goldPrimary
                          .withValues(alpha: 0.42),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : day.isClaimed
                    ? [
                        BoxShadow(
                          color: _ChristmasPalette.emeraldBright
                              .withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.18 : 0.05),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
          ),
          child: Stack(
            children: [
              // Subtle corner snowflake shimmer
              Positioned(
                top: -2,
                right: -2,
                child: Icon(
                  Icons.ac_unit_rounded,
                  size: 13,
                  color: day.isClaimed
                      ? Colors.white.withValues(alpha: 0.35)
                      : day.isToday
                          ? _ChristmasPalette.goldPrimary
                              .withValues(alpha: 0.45)
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.18)
                              : const Color(0xFF7DD3FC)
                                  .withValues(alpha: 0.65)),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${day.day}-kun',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: widget.isCompact ? 10.5 : 11.5,
                        fontWeight: FontWeight.w800,
                        color: labelColor,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        XpCoin(
                          size: widget.isCompact ? 28 : 34,
                          showGlow: day.isToday,
                        ),
                        if (day.isClaimed)
                          Positioned(
                            right: -5,
                            bottom: -4,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_circle_rounded,
                                size: 14,
                                color: _ChristmasPalette.emeraldPrimary,
                              ),
                            ),
                          )
                        else if (day.isLocked)
                          Positioned(
                            right: -5,
                            bottom: -4,
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF334155)
                                    : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _ChristmasPalette.frostBorder,
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                Icons.lock_rounded,
                                size: 11,
                                color: isDark
                                    ? const Color(0xFFCBD5E1)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '+${day.effectiveXp} XP',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: widget.isCompact ? 11.5 : 12.5,
                          fontWeight: FontWeight.w900,
                          color: xpColor,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      day.isClaimed
                          ? 'Olingan'
                          : day.isToday
                              ? 'Bugun!'
                              : 'Qulfda',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        color: day.isClaimed
                            ? const Color(0xFFECFDF5)
                            : day.isToday
                                ? (isDark
                                    ? _ChristmasPalette.goldBright
                                    : _ChristmasPalette.redPrimary)
                                : labelColor.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (day.isToday && !widget.pauseAnim) {
      return AnimatedBuilder(
        animation: widget.ambientCtrl,
        builder: (_, child) {
          final pulse = 1.0 + math.sin(widget.ambientCtrl.value * math.pi) * 0.024;
          return Transform.scale(scale: pulse, child: child);
        },
        child: cardContent,
      );
    }
    return cardContent;
  }
}

class _ChristmasDaySevenCard extends StatefulWidget {
  final DailyRewardDay day;
  final bool isDark;
  final AnimationController ambientCtrl;
  final bool pauseAnim;

  const _ChristmasDaySevenCard({
    required this.day,
    required this.isDark,
    required this.ambientCtrl,
    required this.pauseAnim,
  });

  @override
  State<_ChristmasDaySevenCard> createState() => _ChristmasDaySevenCardState();
}

class _ChristmasDaySevenCardState extends State<_ChristmasDaySevenCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final colors = day.isClaimed
        ? const [
            Color(0xFF10B981),
            _ChristmasPalette.emeraldPrimary,
            _ChristmasPalette.emeraldDark,
          ]
        : const [
            Color(0xFFFFF3B0),
            _ChristmasPalette.goldBright,
            _ChristmasPalette.goldPrimary,
            Color(0xFFF59E0B),
          ];

    final card = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        duration: const Duration(milliseconds: 180),
        scale: _hovered ? 1.015 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            border: Border.all(
              color: day.isClaimed
                  ? const Color(0xFF6EE7B7)
                  : Colors.white.withValues(alpha: 0.85),
              width: 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color: (day.isClaimed
                        ? _ChristmasPalette.emeraldBright
                        : _ChristmasPalette.goldPrimary)
                    .withValues(alpha: 0.42),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  const XpCoin(size: 50, showGlow: true),
                  Positioned(
                    right: -4,
                    top: -6,
                    child: Icon(
                      day.isClaimed
                          ? Icons.check_circle_rounded
                          : day.isLocked
                              ? Icons.lock_rounded
                              : Icons.auto_awesome_rounded,
                      size: 18,
                      color: day.isClaimed
                          ? Colors.white
                          : _ChristmasPalette.redPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '7-kun • Katta mukofot',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: day.isClaimed
                                  ? Colors.white
                                  : _ChristmasPalette.redDeep,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      day.isClaimed
                          ? 'Haftalik katta sovg‘a olindi!'
                          : 'Yangi yil maxsus oltin sovg‘asi',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: day.isClaimed
                            ? const Color(0xFFD1FAE5)
                            : const Color(0xFF78350F),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: day.isClaimed
                      ? Colors.white.withValues(alpha: 0.22)
                      : _ChristmasPalette.redPrimary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '+${day.effectiveXp} XP',
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (day.isToday && !widget.pauseAnim) {
      return AnimatedBuilder(
        animation: widget.ambientCtrl,
        builder: (_, child) {
          final pulse = 1.0 + math.sin(widget.ambientCtrl.value * math.pi) * 0.02;
          return Transform.scale(scale: pulse, child: child);
        },
        child: card,
      );
    }
    return card;
  }
}

class _ChristmasClaimButton extends StatelessWidget {
  final bool canClaim;
  final bool isClaiming;
  final VoidCallback? onTap;
  final AnimationController ambientCtrl;
  final bool pauseAnim;

  const _ChristmasClaimButton({
    required this.canClaim,
    required this.isClaiming,
    required this.onTap,
    required this.ambientCtrl,
    required this.pauseAnim,
  });

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      height: 54,
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: isClaiming ? null : onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: canClaim
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFEF4444),
                        _ChristmasPalette.redPrimary,
                        _ChristmasPalette.redDark,
                      ],
                    )
                  : const LinearGradient(
                      colors: [
                        _ChristmasPalette.emeraldPrimary,
                        _ChristmasPalette.emeraldDark,
                      ],
                    ),
              border: Border.all(
                color: canClaim
                    ? _ChristmasPalette.goldBright.withValues(alpha: 0.85)
                    : const Color(0xFF6EE7B7).withValues(alpha: 0.65),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: (canClaim
                          ? _ChristmasPalette.redPrimary
                          : _ChristmasPalette.emeraldPrimary)
                      .withValues(alpha: 0.36),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Center(
              child: isClaiming
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.8,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      canClaim
                          ? '🎁 Mukofotni olish'
                          : '✓ Bugungi mukofot olindi',
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );

    if (canClaim && !isClaiming && !pauseAnim) {
      return AnimatedBuilder(
        animation: ambientCtrl,
        builder: (_, child) => Transform.scale(
          scale: 1.0 + math.sin(ambientCtrl.value * math.pi) * 0.015,
          child: child,
        ),
        child: button,
      );
    }
    return button;
  }
}

class _CelebrationXpBanner extends StatelessWidget {
  final String message;
  final int? awardedXp;
  final AnimationController celebrateCtrl;
  final bool pauseAnim;

  const _CelebrationXpBanner({
    required this.message,
    required this.awardedXp,
    required this.celebrateCtrl,
    required this.pauseAnim,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [
            _ChristmasPalette.emeraldPrimary,
            _ChristmasPalette.emeraldDark,
          ],
        ),
        border: Border.all(
          color: const Color(0xFF6EE7B7),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.celebration_rounded,
            color: _ChristmasPalette.goldBright,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: awardedXp != null && !pauseAnim
                ? AnimatedBuilder(
                    animation: celebrateCtrl,
                    builder: (_, __) {
                      final t = Curves.easeOutCubic.transform(
                        celebrateCtrl.value.clamp(0.0, 1.0),
                      );
                      final displayed = (awardedXp! * t).round();
                      return Text(
                        'Tabriklaymiz! +$displayed XP hisobingizga qo‘shildi!',
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      );
                    },
                  )
                : Text(
                    message,
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Top decorative Christmas garland with pine swags, baubles & twinkling bulbs.
class _ChristmasGarlandPainter extends CustomPainter {
  final double phase;

  _ChristmasGarlandPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final pinePaint = Paint()
      ..color = _ChristmasPalette.emeraldPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;

    final darkPinePaint = Paint()
      ..color = _ChristmasPalette.emeraldDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    const swags = 4;
    final swagW = w / swags;
    final path = Path()..moveTo(0, 4);
    for (var i = 0; i < swags; i++) {
      final startX = i * swagW;
      path.quadraticBezierTo(
        startX + swagW * 0.5,
        21,
        startX + swagW,
        4,
      );
    }
    canvas.drawPath(path, pinePaint);
    canvas.drawPath(path, darkPinePaint);

    // Hanging red & gold baubles + glowing lights
    const ornamentColors = [
      _ChristmasPalette.redPrimary,
      _ChristmasPalette.goldBright,
      _ChristmasPalette.emeraldBright,
      _ChristmasPalette.goldPrimary,
    ];
    for (var i = 0; i < swags; i++) {
      final cx = i * swagW + swagW * 0.5;
      final cy = 17.5;
      final twinkle = 0.65 +
          0.35 * math.sin((phase * math.pi * 2) + i * 1.4).abs();
      final bulbColor = ornamentColors[i % ornamentColors.length];

      // String
      canvas.drawLine(
        Offset(cx, 12.5),
        Offset(cx, cy),
        Paint()
          ..color = _ChristmasPalette.goldDeep
          ..strokeWidth = 1.2,
      );
      // Soft halo glow
      canvas.drawCircle(
        Offset(cx, cy + 4),
        7.5,
        Paint()..color = bulbColor.withValues(alpha: 0.25 * twinkle),
      );
      // Bauble
      canvas.drawCircle(
        Offset(cx, cy + 4),
        4.6,
        Paint()..color = bulbColor,
      );
      // Specular highlight dot
      canvas.drawCircle(
        Offset(cx - 1.5, cy + 2.5),
        1.3,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChristmasGarlandPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class _ChristmasConfettiPainter extends CustomPainter {
  final double progress;

  _ChristmasConfettiPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(2027);
    const colors = [
      _ChristmasPalette.redPrimary,
      _ChristmasPalette.goldBright,
      _ChristmasPalette.emeraldBright,
      Colors.white,
      _ChristmasPalette.goldPrimary,
    ];

    for (var i = 0; i < 36; i++) {
      final startX = size.width * (0.1 + rng.nextDouble() * 0.8);
      final vx = (rng.nextDouble() - 0.5) * 180;
      final vy = -120 - rng.nextDouble() * 140;
      final gravity = 340.0;
      final t = progress;
      final x = startX + vx * t;
      final y = size.height * 0.45 + vy * t + 0.5 * gravity * t * t;
      final opacity = (1.0 - progress).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: opacity);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * (i.isEven ? 6 : -6));
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, 4.2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4.5, -2.5, 9, 5),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ChristmasConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/storage/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/google_sign_in_button.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../shared/providers/student_provider.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  bool _isGoogleLoading = false;
  late AnimationController _floatController;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (LiquidGlassMotion.shouldPauseAnimations(context, ref: ref)) {
      _floatController.stop();
    } else if (!_floatController.isAnimating) {
      _floatController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  Future<void> _goAfterMark(VoidCallback nav) async {
    await StorageService.markWelcomeSeen();
    if (!mounted) return;
    nav();
  }

  Future<void> _handleGoogleSignIn() async {
    await StorageService.markWelcomeSeen();
    if (!mounted) return;
    setState(() => _isGoogleLoading = true);
    final result = await ref.read(studentProvider.notifier).signInWithGoogle();
    if (!mounted) return;
    setState(() => _isGoogleLoading = false);

    if (result.success) {
      if (result.isNewUser) {
        context.push('/onboarding/intro');
      } else {
        context.go('/kids/home');
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.errorMessage ?? 'Google orqali kirishda xatolik yuz berdi.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);
    final pauseAnim = LiquidGlassMotion.shouldPauseAnimations(context, ref: ref);

    ref.listen<StudentState>(studentProvider, (prev, next) {
      if (next.student != null && prev?.student?.id != next.student?.id) {
        StorageService.markWelcomeSeen();
        context.go('/kids/home');
      }
    });

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NewYearBackground(
        isDark: isDark,
        seasonalOverride: true,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 860;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: constraints.maxWidth < 360 ? 16 : 24,
                  vertical: 20,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0, constraints.maxHeight - 40),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: isWide ? 980 : 520),
                      child: isWide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: _buildHeroVisual(
                                    colors: colors,
                                    isDark: isDark,
                                    pauseAnim: pauseAnim,
                                    isWide: true,
                                  ),
                                ),
                                const SizedBox(width: 32),
                                Expanded(
                                  flex: 5,
                                  child: _buildActionGlassCard(
                                    colors: colors,
                                    isDark: isDark,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _buildHeroVisual(
                                  colors: colors,
                                  isDark: isDark,
                                  pauseAnim: pauseAnim,
                                  isWide: false,
                                ),
                                const SizedBox(height: 20),
                                _buildActionGlassCard(
                                  colors: colors,
                                  isDark: isDark,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeroVisual({
    required AppThemeColors colors,
    required bool isDark,
    required bool pauseAnim,
    required bool isWide,
  }) {
    final logoWidget = MathCityLogo(
      size: isWide ? 168 : 136,
      showText: true,
      isDark: isDark,
      seasonalOverride: true,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LiquidGlassPill(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          backgroundColor:
              const Color(0xFFFFBE23).withValues(alpha: isDark ? 0.22 : 0.16),
          borderColor:
              const Color(0xFFFFBE23).withValues(alpha: isDark ? 0.50 : 0.65),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  size: 16, color: Color(0xFFE09F00)),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Yangi yil 2027 • Bayramona nashr',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? const Color(0xFFFFE58F)
                          : const Color(0xFF5A3B00),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -18,
              bottom: 6,
              child: SizedBox(
                width: 48,
                height: 62,
                child: CustomPaint(painter: _NewYearTreeOrnamentPainter(isDark: isDark)),
              ),
            ),
            Positioned(
              right: -14,
              top: 4,
              child: Icon(
                Icons.ac_unit_rounded,
                size: 26,
                color: LiquidGlassPalette.primaryPurple.withValues(alpha: 0.35),
              ),
            ),
            pauseAnim
                ? logoWidget
                : AnimatedBuilder(
                    animation: _floatController,
                    builder: (context, child) {
                      final dy = math.sin(_floatController.value * math.pi) * 6;
                      return Transform.translate(
                        offset: Offset(0, -dy),
                        child: child,
                      );
                    },
                    child: logoWidget,
                  ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Yangi yil — yangi bilimlar!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: isWide ? 31 : 26,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
            color: colors.ink,
            height: 1.18,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '2027-yilda matematikani MathCity AI bilan oson va qiziqarli o‘rganing!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: isWide ? 16 : 15,
            fontWeight: FontWeight.w600,
            color: colors.muted,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildActionGlassCard({
    required AppThemeColors colors,
    required bool isDark,
  }) {
    return LiquidGlassCard(
      borderRadius: 26,
      blurSigma: 20,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _WelcomeFeatureChip(
                icon: Icons.school_rounded,
                label: '1–11-sinf darslari',
                color: LiquidGlassPalette.primaryPurple,
                isDark: isDark,
              ),
              _WelcomeFeatureChip(
                icon: Icons.card_giftcard_rounded,
                label: 'Kunlik XP mukofot',
                color: const Color(0xFFE09F00),
                isDark: isDark,
              ),
              _WelcomeFeatureChip(
                icon: Icons.smart_toy_rounded,
                label: 'AI Ustoz yordami',
                color: LiquidGlassPalette.emerald,
                isDark: isDark,
              ),
            ],
          ),
          const SizedBox(height: 18),
          PremiumGlassButton(
            label: 'Boshlash',
            icon: Icons.rocket_launch_rounded,
            height: 54,
            borderRadius: 18,
            onPressed: () =>
                _goAfterMark(() => context.push('/onboarding/intro')),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: colors.ink,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.white.withValues(alpha: 0.65),
                    side: BorderSide(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.22)
                          : LiquidGlassPalette.primaryPurple
                              .withValues(alpha: 0.28),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => _goAfterMark(() => context.go('/login')),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Hisobga kirish',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: LiquidGlassPalette.primaryPurple,
                    backgroundColor: LiquidGlassPalette.primaryPurple
                        .withValues(alpha: isDark ? 0.16 : 0.10),
                    side: BorderSide(
                      color: LiquidGlassPalette.primaryPurple
                          .withValues(alpha: 0.45),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => _goAfterMark(() => context.go('/register')),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Ro‘yxatdan o‘tish',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Divider(
                  color: colors.muted.withValues(alpha: 0.22),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'yoki',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.muted,
                  ),
                ),
              ),
              Expanded(
                child: Divider(
                  color: colors.muted.withValues(alpha: 0.22),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GoogleSignInButton(
            isLoading: _isGoogleLoading,
            onFallbackPressed: _handleGoogleSignIn,
            text: 'Google bilan davom etish',
          ),
        ],
      ),
    );
  }
}

class _WelcomeFeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isDark;

  const _WelcomeFeatureChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.35 : 0.24),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF19162E),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewYearTreeOrnamentPainter extends CustomPainter {
  final bool isDark;

  const _NewYearTreeOrnamentPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final trunkPaint = Paint()..color = const Color(0xFF7C4D2B);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.42, h * 0.78, w * 0.16, h * 0.18),
        const Radius.circular(3),
      ),
      trunkPaint,
    );

    final treePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF22C55E), Color(0xFF15803D)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final p1 = Path()
      ..moveTo(w * 0.5, h * 0.08)
      ..lineTo(w * 0.18, h * 0.42)
      ..lineTo(w * 0.82, h * 0.42)
      ..close();
    final p2 = Path()
      ..moveTo(w * 0.5, h * 0.26)
      ..lineTo(w * 0.10, h * 0.64)
      ..lineTo(w * 0.90, h * 0.64)
      ..close();
    final p3 = Path()
      ..moveTo(w * 0.5, h * 0.46)
      ..lineTo(w * 0.04, h * 0.82)
      ..lineTo(w * 0.96, h * 0.82)
      ..close();

    canvas.drawPath(p3, treePaint);
    canvas.drawPath(p2, treePaint);
    canvas.drawPath(p1, treePaint);

    // Top star & festive ornaments
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.07),
      4.5,
      Paint()..color = const Color(0xFFFFBE23),
    );
    canvas.drawCircle(
      Offset(w * 0.36, h * 0.54),
      3.0,
      Paint()..color = const Color(0xFFEF4444),
    );
    canvas.drawCircle(
      Offset(w * 0.64, h * 0.72),
      3.0,
      Paint()..color = const Color(0xFFFFBE23),
    );
  }

  @override
  bool shouldRepaint(covariant _NewYearTreeOrnamentPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

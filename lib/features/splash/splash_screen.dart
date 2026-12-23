import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_service.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/storage_service.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../shared/providers/student_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _floatController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );

    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeIn,
    );

    _controller.forward();
    _checkAuthAndNavigate();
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

  Future<void> _checkAuthAndNavigate() async {
    try {
      final tokenCheck = StorageService.hasAuthToken();
      final cachedCheck = StorageService.getCachedStudent();
      final minDelay = Future.delayed(const Duration(milliseconds: 1200));

      final results = await Future.wait([tokenCheck, cachedCheck, minDelay]);
      if (!mounted) return;

      final bool hasToken = results[0] as bool;
      final Map<String, dynamic>? cachedStudent =
          results[1] as Map<String, dynamic>?;

      if (hasToken) {
        ApiClient.setKidsGuestMode(false);
        AuthService.warmUpBackend();
        if (cachedStudent != null) {
          ref.read(studentProvider.notifier).setCachedStudent(cachedStudent);
        }

        try {
          await AuthService()
              .restoreSession()
              .timeout(const Duration(milliseconds: 3500));
        } catch (_) {}

        if (!mounted) return;

        final currentStudent = ref.read(studentProvider).student;
        if (currentStudent != null && !currentStudent.profileCompleted) {
          context.go('/complete-profile');
          return;
        } else if (cachedStudent != null &&
            cachedStudent['profileCompleted'] == false) {
          context.go('/complete-profile');
          return;
        }
        context.go('/kids/home');
      } else {
        final isGuest = await StorageService.isKidsGuestMode();
        if (isGuest) {
          ApiClient.setKidsGuestMode(true);
          if (cachedStudent != null) {
            ref.read(studentProvider.notifier).setCachedStudent(cachedStudent);
          } else {
            await ref
                .read(studentProvider.notifier)
                .enterKidsGuestMode(age: 10, countryCode: 'OTHER');
          }
          if (!mounted) return;
          context.go('/kids/home');
          return;
        }

        final passedAgeGate = await StorageService.hasPassedAgeGate();
        if (!mounted) return;
        if (!passedAgeGate) {
          // Neutral age & region gate MUST precede email, Google & Apple Sign-In.
          context.go('/age-gate');
          return;
        }
        AuthService.warmUpBackend();
        final seenWelcome = await StorageService.hasSeenWelcome();
        if (!mounted) return;
        context.go(seenWelcome ? '/login' : '/welcome');
      }
    } catch (_) {
      if (!mounted) return;
      try {
        final hasToken = await StorageService.hasAuthToken();
        if (hasToken) {
          context.go('/kids/home');
          return;
        }
      } catch (_) {}
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pauseAnim = LiquidGlassMotion.shouldPauseAnimations(context, ref: ref);

    final logoWidget = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFBE23),
            Colors.white,
            Color(0xFF7047F9),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7047F9).withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: const Color(0xFFFFBE23).withValues(alpha: 0.25),
            blurRadius: 18,
          ),
        ],
      ),
      child: const MathCityLogo(
        size: 94,
        showText: true,
        isDark: true,
        seasonalOverride: true,
      ),
    );

    final cardContent = FadeTransition(
      opacity: pauseAnim ? const AlwaysStoppedAnimation(1.0) : _fadeAnimation,
      child: ScaleTransition(
        scale: pauseAnim ? const AlwaysStoppedAnimation(1.0) : _scaleAnimation,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 392),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(26, 30, 26, 26),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.17),
                        LiquidGlassPalette.lavender.withValues(alpha: 0.08),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.30),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF090524).withValues(alpha: 0.52),
                        blurRadius: 46,
                        offset: const Offset(0, 20),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      pauseAnim
                          ? logoWidget
                          : AnimatedBuilder(
                              animation: _floatController,
                              builder: (context, child) {
                                final dy =
                                    math.sin(_floatController.value * math.pi) *
                                        5;
                                return Transform.translate(
                                  offset: Offset(0, -dy),
                                  child: child,
                                );
                              },
                              child: logoWidget,
                            ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFFFBE23).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(0xFFFFD66B)
                                .withValues(alpha: 0.48),
                          ),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 14,
                                color: Color(0xFFFFE58F),
                              ),
                              SizedBox(width: 6),
                              Text(
                                'YANGI YIL 2027 • MATHCITY AI',
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: Color(0xFFFFE58F),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            Colors.white,
                            Color(0xFFE0D7FF),
                            Color(0xFFFFBE23),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ).createShader(bounds),
                        child: const Text(
                          'Welcome to MathCity AI',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 28,
                            height: 1.16,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Matematika va Kelajak Shahri',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.90),
                        ),
                      ),
                      const SizedBox(height: 22),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: const LinearProgressIndicator(
                          minHeight: 6,
                          backgroundColor: Color(0x2BFFFFFF),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFFFFBE23),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Qishki darslar va reyting yuklanmoqda...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFDDD6FE).withValues(alpha: 0.88),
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NewYearBackground(
        isDark: true,
        seasonalOverride: true,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: cardContent,
            ),
          ),
        ),
      ),
    );
  }
}

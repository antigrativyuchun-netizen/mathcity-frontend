import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_service.dart';
import '../../core/session/authenticated_session_manager.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../shared/providers/student_provider.dart';

/// Clean, welcoming, all-ages animated splash screen.
///
/// Startup routing (zero onboarding friction):
/// - If an authenticated session token exists → restore session and go directly
///   to `/kids/home`.
/// - Otherwise → go directly to `/login`, where the user can choose Google
///   Sign-In, email/login registration, or account-free Guest Mode
///   ("Hisobsiz davom etish").
///
/// No forced birth-date/region gate and no duplicate welcome screen is shown.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _ambientController;
  late final Animation<double> _logoScale;
  late final Animation<double> _contentFade;
  late final Animation<Offset> _contentSlide;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );

    _logoScale = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutBack),
    );
    _contentFade = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.18, 1.0, curve: Curves.easeOut),
    );
    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.18, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _entryController.forward();
    _bootstrapAndEnterApp();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ambientController.stop();
    } else if (!_ambientController.isAnimating) {
      _ambientController.repeat(reverse: true);
    }
  }

  Future<void> _bootstrapAndEnterApp() async {
    try {
      final hasTokenFuture = AuthenticatedSessionManager.instance.hasStoredSession();
      final minSplashDelay = Future<void>.delayed(const Duration(milliseconds: 1150));

      final results = await Future.wait([hasTokenFuture, minSplashDelay]);
      if (!mounted) return;

      final hasToken = results[0] as bool;

      if (hasToken) {
        final cached =
            await AuthenticatedSessionManager.instance.loadValidCachedStudent();
        if (cached != null && mounted) {
          ref.read(studentProvider.notifier).setCachedStudent(cached.toJson());
        }
        AuthService.warmUpBackend();
        try {
          await AuthenticatedSessionManager.instance
              .restoreSession()
              .timeout(const Duration(milliseconds: 3000));
        } catch (_) {}
        if (!mounted) return;
        context.go('/kids/home');
        return;
      }

      // New or logged-out user: go straight to Login (Google, Register, or Guest Mode).
      // No forced birth-date/region gate and no duplicate welcome screen.
      if (!mounted) return;
      context.go('/login');
    } catch (_) {
      if (!mounted) return;
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _entryController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pauseAnim = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF1A1247),
              Color(0xFF312082),
              Color(0xFF4F34C9),
              Color(0xFF1D4E89),
            ],
            stops: [0.0, 0.35, 0.72, 1.0],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Soft ambient mathematical orbs
            if (!pauseAnim)
              AnimatedBuilder(
                animation: _ambientController,
                builder: (context, _) {
                  final t = _ambientController.value;
                  return CustomPaint(
                    painter: _SplashAmbientPainter(phase: t),
                  );
                },
              )
            else
              const CustomPaint(
                painter: _SplashAmbientPainter(phase: 0.35),
              ),

            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Floating halo + polished MathCity AI logo
                      ScaleTransition(
                        scale: pauseAnim
                            ? const AlwaysStoppedAnimation(1.0)
                            : _logoScale,
                        child: pauseAnim
                            ? _buildLogoBadge(0.0)
                            : AnimatedBuilder(
                                animation: _ambientController,
                                builder: (context, _) =>
                                    _buildLogoBadge(_ambientController.value),
                              ),
                      ),
                      const SizedBox(height: 28),

                      // Brand title + tagline
                      FadeTransition(
                        opacity: pauseAnim
                            ? const AlwaysStoppedAnimation(1.0)
                            : _contentFade,
                        child: SlideTransition(
                          position: pauseAnim
                              ? const AlwaysStoppedAnimation(Offset.zero)
                              : _contentSlide,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ShaderMask(
                                shaderCallback: (bounds) => const LinearGradient(
                                  colors: [
                                    Colors.white,
                                    Color(0xFFE9E4FF),
                                    Color(0xFFFFD86B),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ).createShader(bounds),
                                child: const Text(
                                  'MathCity AI',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 38,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.8,
                                    color: Colors.white,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Matematika — qiziqarli, oson va hamma uchun',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white.withValues(alpha: 0.88),
                                  letterSpacing: 0.1,
                                ),
                              ),
                              const SizedBox(height: 34),
                              // Subtle glass loading pill
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: BackdropFilter(
                                  filter:
                                      ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                  child: Container(
                                    width: 192,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color:
                                            Colors.white.withValues(alpha: 0.24),
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: const LinearProgressIndicator(
                                        minHeight: 5,
                                        backgroundColor: Color(0x22FFFFFF),
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          Color(0xFFFFCF4D),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoBadge(double phase) {
    final floatY = math.sin(phase * math.pi) * 6;
    final glowAlpha = 0.28 + 0.16 * math.sin(phase * math.pi);

    return Transform.translate(
      offset: Offset(0, -floatY),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft outer luminous ring
          Container(
            width: 154,
            height: 154,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFA78BFA).withValues(alpha: glowAlpha),
                  const Color(0xFFFFD86B).withValues(alpha: glowAlpha * 0.45),
                  Colors.transparent,
                ],
                stops: const [0.32, 0.68, 1.0],
              ),
            ),
          ),
          // Frosted glass emblem frame
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.88),
                  const Color(0xFFC4B5FD).withValues(alpha: 0.68),
                  const Color(0xFFFFD86B).withValues(alpha: 0.72),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D0630).withValues(alpha: 0.42),
                  blurRadius: 34,
                  offset: const Offset(0, 16),
                ),
                BoxShadow(
                  color: const Color(0xFF7C5CFF).withValues(alpha: 0.38),
                  blurRadius: 28,
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1F1652).withValues(alpha: 0.90),
              ),
              child: const MathCityLogo(
                size: 104,
                showText: false,
                isDark: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SplashAmbientPainter extends CustomPainter {
  final double phase;

  const _SplashAmbientPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final orbPaint1 = Paint()
      ..color = const Color(0xFF7C5CFF).withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 72);
    canvas.drawCircle(
      Offset(w * 0.16, h * (0.20 + phase * 0.04)),
      w * 0.36,
      orbPaint1,
    );

    final orbPaint2 = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 80);
    canvas.drawCircle(
      Offset(w * 0.86, h * (0.76 - phase * 0.05)),
      w * 0.40,
      orbPaint2,
    );

    final orbPaint3 = Paint()
      ..color = const Color(0xFFFFCF4D).withValues(alpha: 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 65);
    canvas.drawCircle(
      Offset(w * 0.78, h * (0.18 + phase * 0.03)),
      w * 0.22,
      orbPaint3,
    );

    // Subtle floating math glyphs
    final symbols = <String, Offset>{
      'π': Offset(w * 0.14, h * (0.18 + math.sin(phase * math.pi) * 0.015)),
      '∑': Offset(w * 0.82, h * (0.22 - math.sin(phase * math.pi) * 0.015)),
      '√': Offset(w * 0.18, h * (0.78 - math.sin(phase * math.pi) * 0.012)),
      '+': Offset(w * 0.84, h * (0.68 + math.sin(phase * math.pi) * 0.012)),
      '÷': Offset(w * 0.10, h * 0.48),
      '×': Offset(w * 0.89, h * 0.46),
    };

    symbols.forEach((glyph, pos) {
      final tp = TextPainter(
        text: TextSpan(
          text: glyph,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: Colors.white.withValues(alpha: 0.12),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    });
  }

  @override
  bool shouldRepaint(covariant _SplashAmbientPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_service.dart';
import '../../core/session/authenticated_session_manager.dart';
import '../../shared/providers/student_provider.dart';

/// Clean, Light/Dark adaptive MathCity AI splash screen matching the Android 12+
/// native splash so there is zero jarring jump or double splash screen.
///
/// Startup guarantees:
/// - Centered transparent MathCity AI "M" emblem (no square holiday banner).
/// - Strict timeout guard: never hangs indefinitely on splash.
/// - Never auto-enters Guest Mode: unauthenticated users always land on `/login`.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeController;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;
  bool _navigated = false;
  Timer? _hardTimeoutTimer;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _scaleAnim = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic),
    );
    _fadeAnim = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();

    // Hard safety net: Splash can NEVER freeze forever.
    _hardTimeoutTimer = Timer(const Duration(seconds: 5), () {
      _goSafely('/login');
    });

    _bootstrapAndEnterApp();
  }

  void _goSafely(String route) {
    if (_navigated || !mounted) return;
    _navigated = true;
    _hardTimeoutTimer?.cancel();
    context.go(route);
  }

  Future<void> _bootstrapAndEnterApp() async {
    try {
      final hasToken = await AuthenticatedSessionManager.instance
          .hasStoredSession()
          .timeout(const Duration(milliseconds: 1200), onTimeout: () => false);
      if (!mounted || _navigated) return;

      if (hasToken) {
        final cached = await AuthenticatedSessionManager.instance
            .loadValidCachedStudent()
            .timeout(const Duration(milliseconds: 1000), onTimeout: () => null);
        if (cached != null && !cached.isGuest && mounted) {
          ref.read(studentProvider.notifier).setCachedStudent(cached.toJson());
        }
        AuthService.warmUpBackend();
        try {
          final restored = await AuthenticatedSessionManager.instance
              .restoreSession()
              .timeout(const Duration(milliseconds: 2800));
          if (!mounted || _navigated) return;
          if (restored.success && restored.student != null) {
            await AuthenticatedSessionManager.instance
                .activateAuthenticatedStudent(
              restored.student!,
              token: restored.token,
            );
            if (!mounted || _navigated) return;
            _goSafely(
              restored.student!.profileCompleted
                  ? '/kids/home'
                  : '/complete-profile',
            );
            return;
          }
          if (cached != null && !cached.isGuest) {
            _goSafely(cached.profileCompleted ? '/kids/home' : '/complete-profile');
            return;
          }
        } catch (_) {
          if (cached != null && !cached.isGuest) {
            _goSafely(cached.profileCompleted ? '/kids/home' : '/complete-profile');
            return;
          }
        }
      }

      // Smooth brief handoff matching native splash (never double-stacked banners)
      await Future<void>.delayed(const Duration(milliseconds: 350));
      _goSafely('/login');
    } catch (_) {
      _goSafely('/login');
    }
  }

  @override
  void dispose() {
    _hardTimeoutTimer?.cancel();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF0F0B24) : const Color(0xFFF8F7FF);
    final titleColor =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1D1646);
    final subColor =
        isDark ? const Color(0xFFA5B4FC) : const Color(0xFF64748B);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final logoSize = (screenWidth * 0.30).clamp(96.0, 148.0);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: FadeTransition(
              opacity:
                  reduceMotion ? const AlwaysStoppedAnimation(1.0) : _fadeAnim,
              child: ScaleTransition(
                scale: reduceMotion
                    ? const AlwaysStoppedAnimation(1.0)
                    : _scaleAnim,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/branding/mathcity_m_splash.png',
                      width: logoSize,
                      height: logoSize,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.auto_awesome_rounded,
                        size: logoSize * 0.65,
                        color: const Color(0xFF6A4CFF),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'MathCity AI',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Matematika va Kelajak Shahri',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: subColor,
                      ),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isDark
                              ? const Color(0xFFA78BFA)
                              : const Color(0xFF6A4CFF),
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
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_service.dart';
import '../../core/storage/storage_service.dart';
import '../../shared/providers/student_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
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
    AuthService.warmUpBackend();
    _checkAuthAndNavigate();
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
        // Feed cached profile into Riverpod immediately to prevent 0 coin / 0 XP / blank avatar flash
        if (cachedStudent != null) {
          ref.read(studentProvider.notifier).setCachedStudent(cachedStudent);
        }

        // Wait up to 3.5 seconds for fresh server profile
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
        // First-time or signed-out user
        context.go('/login');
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final childContent = FadeTransition(
      opacity: reduceMotion ? const AlwaysStoppedAnimation(1.0) : _fadeAnimation,
      child: ScaleTransition(
        scale: reduceMotion ? const AlwaysStoppedAnimation(1.0) : _scaleAnimation,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Container(
              padding: const EdgeInsets.fromLTRB(28, 34, 28, 30),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.24),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0A0624).withValues(alpha: 0.36),
                    blurRadius: 42,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD66B).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFFFFD66B).withValues(alpha: 0.36),
                      ),
                    ),
                    child: const Text(
                      '✦ INTERACTIVE MATH PLATFORM',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: Color(0xFFFFE58F),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        Colors.white,
                        Color(0xFFDDD6FE),
                        Color(0xFFFDE68A),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ).createShader(bounds),
                    child: const Text(
                      'Welcome to MathCity AI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        height: 1.18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Matematika va Kelajak Shahri',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 26),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: const LinearProgressIndicator(
                      minHeight: 5,
                      backgroundColor: Color(0x28FFFFFF),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFFFBBF24),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF2D1F7A),
              Color(0xFF4C34C8),
              Color(0xFF1F1557),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: childContent,
            ),
          ),
        ),
      ),
    );
  }
}

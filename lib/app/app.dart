import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/billing/play_billing_service.dart';
import '../core/constants/app_strings.dart';
import '../core/network/api_client.dart';
import '../core/pricing/payment_policy.dart';
import '../core/responsive.dart';
import '../core/theme/app_theme.dart';
import '../shared/providers/student_provider.dart';
import '../shared/providers/support_provider.dart';
import 'router.dart';

class MathCityApp extends ConsumerStatefulWidget {
  const MathCityApp({super.key});

  @override
  ConsumerState<MathCityApp> createState() => _MathCityAppState();
}

class _MathCityAppState extends ConsumerState<MathCityApp> {
  StreamSubscription<Uri>? _deepLinkSub;

  @override
  void initState() {
    super.initState();
    _initPasswordRecoveryDeepLinks();
    Future.microtask(() {
      if (!mounted) return;
      final student = ref.read(studentProvider);
      _syncAccountServices(_accountId(student));
    });
  }

  /// Listens ONLY for incoming `mathcity://auth/reset-password` recovery links.
  /// Never initiates network requests or touches guest/minor data on startup.
  void _initPasswordRecoveryDeepLinks() {
    if (kIsWeb) return;
    try {
      final appLinks = AppLinks();
      _deepLinkSub = appLinks.uriLinkStream.listen(
        _handleIncomingRecoveryUri,
        onError: (_) {},
      );
      unawaited(appLinks.getInitialLink().then((uri) {
        if (uri != null) _handleIncomingRecoveryUri(uri);
      }).catchError((_) {}));
    } catch (_) {
      // Ignore on test/desktop bindings where platform channel is absent.
    }
  }

  void _handleIncomingRecoveryUri(Uri uri) {
    if (!mounted) return;
    if (uri.scheme != 'mathcity' ||
        uri.host != 'auth' ||
        uri.path != '/reset-password') {
      return;
    }
    final fragParams = uri.fragment.isNotEmpty
        ? Uri.splitQueryString(uri.fragment)
        : const <String, String>{};
    final accessToken = (fragParams['access_token'] ??
            uri.queryParameters['access_token'] ??
            '')
        .trim();
    final token =
        (fragParams['token'] ?? uri.queryParameters['token'] ?? '').trim();
    final email =
        (fragParams['email'] ?? uri.queryParameters['email'] ?? '').trim();
    if (accessToken.isEmpty && token.isEmpty) return;
    appRouter.go(
      '/auth/forgot-password',
      extra: <String, String>{
        if (accessToken.isNotEmpty) 'recoveryAccessToken': accessToken,
        if (token.isNotEmpty) 'token': token,
        if (email.isNotEmpty) 'email': email,
      },
    );
  }

  @override
  void dispose() {
    _deepLinkSub?.cancel();
    super.dispose();
  }

  String? _accountId(StudentState value) =>
      value.isAuthenticated && value.student!.profileCompleted
          ? value.student!.id
          : null;

  void _syncAccountServices(String? uid) {
    ref.read(studentProvider.notifier).bindAccountSignals(uid);
    ref.read(supportUnreadProvider.notifier).syncUser(uid);
    if (uid != null &&
        PaymentPolicy.isPlayBillingEnabled() &&
        PaymentPolicy.isGooglePlayDistribution()) {
      unawaited(ref.read(playBillingProvider.notifier).initialize());
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    ref.listen<String?>(
      studentProvider.select(_accountId),
      (_, nextId) => _syncAccountServices(nextId),
    );

    return MaterialApp.router(
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      title: AppStrings.appTitle,
      debugShowCheckedModeBanner: false,
      scrollBehavior: const MathCityScrollBehavior(),
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: appRouter,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final insets = mediaQuery.viewInsets;
        // Fix for Flutter Web bug: Assertion failed: _viewInsets.isNonNegative
        final safeInsets = EdgeInsets.fromLTRB(
          insets.left < 0 ? 0 : insets.left,
          insets.top < 0 ? 0 : insets.top,
          insets.right < 0 ? 0 : insets.right,
          insets.bottom < 0 ? 0 : insets.bottom,
        );

        final content = child ?? const SizedBox.shrink();

        return MediaQuery(
          data: mediaQuery.copyWith(viewInsets: safeInsets),
          child: AnimatedTheme(
            data: Theme.of(context),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: Stack(
              children: [
                content,
                ValueListenableBuilder<bool>(
                  valueListenable: ApiClient().isServerWakingUp,
                  builder: (context, wakingUp, _) {
                    if (!wakingUp) return const SizedBox.shrink();
                    return Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: EdgeInsets.only(
                              top: mediaQuery.padding.top + 12,
                              left: 16,
                              right: 16),
                          child: Material(
                            elevation: 8,
                            borderRadius: BorderRadius.circular(20),
                            color: const Color(0xFF6C47FF),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                          Color(0xFFFFD66B)),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ValueListenableBuilder<String?>(
                                      valueListenable:
                                          ApiClient().serverStatusMessage,
                                      builder: (context, msg, _) => Text(
                                        msg ??
                                            'Server uyg‘onmoqda, biroz kuting...',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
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
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/responsive/responsive_layout.dart';
import '../core/widgets/neutral_age_check_dialog.dart';
import '../core/network/api_client.dart';
import '../core/widgets/kids_shell_layout.dart';
import '../features/splash/splash_screen.dart';
import '../features/auth/account_entry_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/complete_profile_screen.dart';
import '../features/home/kids_home_screen.dart';
import '../features/home/kids_tablet_screen.dart';
import '../features/home/kids_desktop_screen.dart';
import '../features/home/teen_home_screen.dart';
import '../features/home/teen_desktop_screen.dart';
import '../features/lessons/lessons_screen.dart';
import '../features/lessons/module_lessons_screen.dart';
import '../features/lessons/lesson_reader_screen.dart';
import '../features/lessons/lesson_complete_screen.dart';
import '../features/lessons/teen_course_map_screen.dart';
import '../features/practice/exercise_screen.dart';
import '../features/ustoz_ai/ustoz_ai_screen.dart';
import '../features/games/games_hub_screen.dart';
import '../features/games/house_building_screen.dart';
import '../features/games/fraction_battle_game_screen.dart';
import '../features/games/drift_car_game_screen.dart';
import '../features/games/game_result_screen.dart';
import '../features/games/screens/tug_of_war_screen.dart';
import '../features/games/speed_math/speed_math_screen.dart';
import '../features/games/memory_cards/memory_cards_screen.dart';
import '../features/games/number_maze/number_maze_screen.dart';
import '../features/games/math_duel/math_duel_screen.dart';
import '../features/games/equation_scale/equation_scale_screen.dart';
import '../features/games/fraction_pizza/fraction_pizza_screen.dart';
import '../features/games/pattern_detective/pattern_detective_screen.dart';
import '../features/pro_lessons/pro_lessons_screen.dart';
import '../features/games/models/game_config.dart';
import '../features/ai_teacher/ziyo_tutor_screen.dart';
import '../features/ai_teacher/teen_ziyo_tutor_screen.dart';
import '../features/city/teen_city_screen.dart';
import '../features/daily_tasks/daily_tasks_screen.dart';
import '../features/daily_rewards/daily_rewards_sheet.dart';
import '../features/achievements/achievements_screen.dart';
import '../features/analytics/analytics_screen.dart';
import '../features/analytics/teen_analytics_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/support/support_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/certificate_screen.dart';
import '../core/pricing/payment_policy.dart';
import '../features/settings/mathcity_pro_screen.dart';
import '../features/leaderboard/leaderboard_screen.dart';
import '../features/legal/privacy_policy_screen.dart';
import '../features/legal/terms_of_service_screen.dart';

Page<void> _buildSmoothEntryPage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration:
        reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
    reverseTransitionDuration:
        reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, inner) {
      if (reduceMotion) return inner;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(curved),
          child: inner,
        ),
      );
    },
  );
}

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  refreshListenable: ApiClient().sessionExpired,
  redirect: (context, state) {
    final path = state.uri.path;
    if (!FamiliesPolicy.previewTutor && path.endsWith('/ai-tutor')) {
      return '/kids/home';
    }
    const local = {'/', '/login', '/privacy-policy', '/privacy', '/terms'};
    const forms = {'/register', '/forgot-password', '/auth/forgot-password'};
    if (AccountAccess.profilePending && !path.contains('complete-profile') &&
        !const {'/privacy','/privacy-policy','/terms'}.contains(path)) {
      return '/complete-profile';
    }
    if (path == '/login' && AccountAccess.signedIn) return '/kids/home';
    if (!local.contains(path) && !AccountAccess.signedIn) {
      if (forms.contains(path)) {
        final hasRecoveryDeepLink = path == '/auth/forgot-password' &&
            state.extra is Map &&
            ((state.extra as Map)['recoveryAccessToken']?.toString().isNotEmpty ==
                    true ||
                (state.extra as Map)['token']?.toString().isNotEmpty == true);
        if (!hasRecoveryDeepLink &&
            (!AccountAccess.eligible || ApiClient.isGuestModeActive)) {
          return '/login';
        }
      } else if (!ApiClient.isGuestModeActive) {
        return '/login';
      } else if (path == '/support' || path.contains('complete-profile') ||
          path == '/settings/certificate' || path.startsWith('/teen/')) {
        return '/kids/home';
      }
    }
    final fullUri = state.uri.toString();
    final sanitized = PaymentPolicy.sanitizeRoute(fullUri);
    if (sanitized != fullUri) {
      return sanitized;
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) =>
          _buildSmoothEntryPage(context, state, const AccountEntryScreen()),
    ),
    GoRoute(
      path: '/register',
      // The age check stays in memory and is never encoded in a URL.
      redirect: (context, state) {
        final ageCheck = state.extra;
        return ageCheck is AgeCheckResult && identical(ageCheck, AccountAccess.selection) && ageCheck.allowsAccount
            ? null
            : '/login';
      },
      pageBuilder: (context, state) => _buildSmoothEntryPage(
        context,
        state,
        RegisterScreen(ageCheck: state.extra as AgeCheckResult),
      ),
    ),
    GoRoute(
      path: '/forgot-password',
      redirect: (_, __) => '/auth/forgot-password',
    ),
    GoRoute(
      path: '/auth/forgot-password',
      pageBuilder: (context, state) {
        final extra = state.extra is Map ? state.extra as Map : null;
        return _buildSmoothEntryPage(
          context,
          state,
          ForgotPasswordScreen(
            recoveryAccessToken: extra?['recoveryAccessToken']?.toString(),
            initialEmail: extra?['email']?.toString(),
            initialToken: extra?['token']?.toString(),
          ),
        );
      },
    ),
    GoRoute(
      path: '/complete-profile',
      pageBuilder: (context, state) =>
          _buildSmoothEntryPage(context, state, const CompleteProfileScreen()),
    ),
    GoRoute(
      path: '/onboarding/complete-profile',
      pageBuilder: (context, state) =>
          _buildSmoothEntryPage(context, state, const CompleteProfileScreen()),
    ),
    // Kids Primary 5-Tab Persistent Navigation Shell (Stateful IndexedStack + Liquid Glass nav)
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) => _buildSmoothEntryPage(
        context,
        state,
        KidsShellLayout(navigationShell: navigationShell),
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/kids/home',
              builder: (context, state) => const ResponsiveLayout(
                key: PageStorageKey('tab_kids_home'),
                mobile: KidsHomeScreen(),
                tablet: KidsTabletScreen(),
                desktop: KidsDesktopScreen(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/kids/lessons',
              builder: (context, state) => const LessonsScreen(
                key: PageStorageKey('tab_kids_lessons'),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: FamiliesPolicy.tab,
              builder: (context, state) => FamiliesPolicy.previewTutor
                  ? const ZiyoTutorScreen(key: PageStorageKey('tab_kids_ai_tutor'))
                  : const UstozAiScreen(key: PageStorageKey('tab_kids_ustoz_ai')),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/kids/leaderboard',
              builder: (context, state) => const LeaderboardScreen(
                key: PageStorageKey('tab_kids_leaderboard'),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/kids/profile',
              builder: (context, state) => const ProfileScreen(
                key: PageStorageKey('tab_kids_profile'),
              ),
            ),
          ],
        ),
      ],
    ),
    // Kids Mode Sub-Routes
    GoRoute(
      path: '/kids/lessons/module/:id',
      builder: (context, state) => ModuleLessonsScreen(
        moduleId: state.pathParameters['id'] ?? 'module-g1-p1',
      ),
    ),
    GoRoute(
      path: '/kids/lesson/:id',
      builder: (context, state) => LessonReaderScreen(
        lessonId: state.pathParameters['id'] ?? 'lesson-k4-01',
      ),
    ),
    GoRoute(
      path: '/kids/exercise/:id',
      builder: (context, state) => ExerciseScreen(
        questionId: state.pathParameters['id'],
        lessonId: state.uri.queryParameters['lessonId'],
        sectionId: state.uri.queryParameters['sectionId'],
        initialLevel: int.tryParse(state.uri.queryParameters['level'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/kids/exercise',
      builder: (context, state) => ExerciseScreen(
        lessonId: state.uri.queryParameters['lessonId'],
        sectionId: state.uri.queryParameters['sectionId'],
        initialLevel: int.tryParse(state.uri.queryParameters['level'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/kids/lesson-complete',
      builder: (context, state) => const LessonCompleteScreen(),
    ),
    GoRoute(
      path: '/kids/games',
      builder: (context, state) => const GamesHubScreen(),
    ),
    GoRoute(
      path: '/kids/house-building',
      builder: (context, state) => const HouseBuildingScreen(),
    ),
    GoRoute(
      path: '/kids/games/house-building',
      builder: (context, state) => const HouseBuildingScreen(),
    ),
    GoRoute(
      path: '/kids/games/fraction-battle',
      builder: (context, state) => const FractionBattleGameScreen(),
    ),
    GoRoute(
      path: '/kids/games/drift-car',
      builder: (context, state) => const DriftCarGameScreen(),
    ),
    GoRoute(
      path: '/games/tug-of-war',
      builder: (context, state) => TugOfWarScreen(
        config: state.extra is GameConfig
            ? state.extra as GameConfig
            : const GameConfig(),
      ),
    ),
    GoRoute(
      path: '/kids/games/tug-of-war',
      builder: (context, state) => TugOfWarScreen(
        config: state.extra is GameConfig
            ? state.extra as GameConfig
            : const GameConfig(),
      ),
    ),
    GoRoute(
      path: '/kids/games/speed-math',
      builder: (context, state) => const SpeedMathScreen(),
    ),
    GoRoute(
      path: '/kids/games/memory-cards',
      builder: (context, state) => const MemoryCardsScreen(),
    ),
    GoRoute(
      path: '/kids/games/number-maze',
      builder: (context, state) => const NumberMazeScreen(),
    ),
    GoRoute(
      path: '/kids/games/math-duel',
      builder: (context, state) => const MathDuelScreen(),
    ),
    GoRoute(
      path: '/kids/games/equation-scale',
      builder: (context, state) => const EquationScaleScreen(),
    ),
    GoRoute(
      path: '/kids/games/fraction-pizza',
      builder: (context, state) => const FractionPizzaScreen(),
    ),
    GoRoute(
      path: '/kids/games/pattern-detective',
      builder: (context, state) => const PatternDetectiveScreen(),
    ),
    GoRoute(
      path: '/kids/pro-lessons',
      builder: (context, state) => const ProLessonsScreen(),
    ),
    GoRoute(
      path: '/kids/games/result',
      builder: (context, state) => GameResultScreen(
        resultData: state.extra as Map<String, dynamic>?,
      ),
    ),
    GoRoute(
      path: '/kids/city',
      redirect: (context, state) => '/kids/home',
    ),
    GoRoute(
      path: '/kids/daily-tasks',
      builder: (context, state) => const DailyTasksScreen(),
    ),
    GoRoute(
      path: '/kids/achievements',
      builder: (context, state) => const AchievementsScreen(),
    ),
    GoRoute(
      path: '/kids/analytics',
      builder: (context, state) => const AnalyticsScreen(),
    ),
    // Teen Mode Routes
    GoRoute(
      path: '/teen/home',
      builder: (context, state) => const ResponsiveLayout(
        mobile: TeenHomeScreen(),
        desktop: TeenDesktopScreen(),
      ),
    ),
    GoRoute(
      path: '/teen/courses',
      builder: (context, state) => const TeenCourseMapScreen(),
    ),
    if (FamiliesPolicy.previewTutor) GoRoute(
      path: '/teen/ai-tutor',
      builder: (context, state) => const TeenZiyoTutorScreen(),
    ),
    GoRoute(
      path: '/teen/city',
      builder: (context, state) => const TeenCityScreen(),
    ),
    GoRoute(
      path: '/teen/analytics',
      builder: (context, state) => const TeenAnalyticsScreen(),
    ),
    // Settings & Tariflar (Shared)
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/support',
      pageBuilder: (context, state) {
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        return CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 360),
          reverseTransitionDuration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
          child: const SupportScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (reduceMotion) return child;
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1.0, 0.0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/settings/certificate',
      builder: (context, state) => const CertificateScreen(),
    ),
    GoRoute(
      path: '/kids/pro',
      pageBuilder: (context, state) {
        final plan = state.uri.queryParameters['plan'] ??
            (state.extra is Map
                ? (state.extra as Map)['selectedPlan']?.toString()
                : null);
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        return CustomTransitionPage<bool?>(
          key: state.pageKey,
          transitionDuration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
          reverseTransitionDuration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
          child: MathCityProScreen(initialPlan: plan),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (reduceMotion) return child;
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.06),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
      },
    ),
    GoRoute(
      path: '/kids/daily-rewards',
      pageBuilder: (context, state) =>
          _buildSmoothEntryPage(context, state, const DailyRewardsScreen()),
    ),
    GoRoute(
      path: '/tariflar',
      builder: (context, state) {
        final plan = state.uri.queryParameters['plan'] ??
            (state.extra is Map
                ? (state.extra as Map)['selectedPlan']?.toString()
                : null);
        return MathCityProScreen(initialPlan: plan);
      },
    ),
    GoRoute(
      path: '/pro',
      builder: (context, state) {
        final plan = state.uri.queryParameters['plan'] ??
            (state.extra is Map
                ? (state.extra as Map)['selectedPlan']?.toString()
                : null);
        return MathCityProScreen(initialPlan: plan);
      },
    ),
    GoRoute(
      path: '/payment/add',
      builder: (context, state) {
        return MathCityProScreen(
          initialPlan: state.uri.queryParameters['plan'],
        );
      },
    ),
    // Public Legal & Compliance Routes (Unauthenticated access)
    GoRoute(
      path: '/privacy-policy',
      builder: (context, state) => const PrivacyPolicyScreen(),
    ),
    GoRoute(
      path: '/privacy',
      builder: (context, state) => const PrivacyPolicyScreen(),
    ),
    GoRoute(
      path: '/terms',
      builder: (context, state) => const TermsOfServiceScreen(),
    ),
  ],
);

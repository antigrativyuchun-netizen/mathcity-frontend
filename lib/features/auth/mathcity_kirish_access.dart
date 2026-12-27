import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mathcity_kirish/mathcity_kirish.dart';
import '../../core/auth/auth_service.dart';
import '../../core/network/api_client.dart';
import '../../core/session/authenticated_session_manager.dart';
import '../../core/widgets/neutral_age_check_dialog.dart';
import '../../shared/providers/student_provider.dart';
import '../legal/privacy_policy_screen.dart';
import '../legal/terms_of_service_screen.dart';
import '../profile/hudud_session_provider.dart';
import 'account_recovery_screen.dart';
import 'complete_profile_screen.dart';
import 'forgot_password_screen.dart';

typedef AgeGateRunner = Future<AgeCheckResult> Function(BuildContext context);
typedef ProfileCompleter = Future<bool> Function(BuildContext context);
typedef RouteNavigator = void Function(BuildContext context, String location);
typedef RecoverySubmitRunner = Future<String> Function(
    String proof, DateTime dob, String country);
typedef RecoveryStatusRunner = Future<String> Function(String proof);
typedef ResendConfirmationRunner = Future<Map<String, dynamic>> Function(
    String identifier);

enum KirishSpecialFlowKind {
  /// Server returned REVERIFICATION_REQUIRED with NO confirmed open PENDING case
  /// (including legacy servers returning plain 403 without `recoveryStatus`).
  reverificationRequired,

  /// Server explicitly confirmed a genuine open PENDING case for THIS account,
  /// OR the user just explicitly submitted a duplicate-free request via `POST /auth/recovery`.
  pendingReview,

  /// Server returned `email_not_confirmed` — owner can resend confirmation email.
  emailVerification,
}

@immutable
class KirishSpecialFlow {
  const KirishSpecialFlow({
    required this.kind,
    this.recoveryProof,
    this.identifier,
    this.statusNote,
  });

  final KirishSpecialFlowKind kind;

  /// Transient 64-hex challenge proof kept ONLY in memory; never persisted or displayed.
  final String? recoveryProof;

  /// Transient login identifier for resending confirmation email; cleared on revoke.
  final String? identifier;

  /// Optional live Uzbek status message after user taps "Holatni yangilash" or resend.
  final String? statusNote;

  KirishSpecialFlow copyWith({String? statusNote}) => KirishSpecialFlow(
        kind: kind,
        recoveryProof: recoveryProof,
        identifier: identifier,
        statusNote: statusNote,
      );
}

/// Production implementation of [MathCityAccess] backed by [StudentNotifier],
/// [NeutralAgeCheckDialog], and [EntrySessionGuard].
///
/// Guarantees:
/// - Unified Google and password auth interpretation (single path).
/// - Single authoritative session ownership via [EntrySessionGuard].
/// - Stale async responses are discarded on retry, logout, guest switch, or dispose.
/// - Active verified accounts open Home once with progress preserved.
/// - `REVERIFICATION_REQUIRED` without a confirmed open `PENDING` case NEVER shows
///   "So‘rov ko‘rib chiqilmoqda"; it shows "Hisobingizni qayta tasdiqlash kerak"
///   with an explicit "Tasdiqlashni boshlash" action (never auto-creating a ticket).
/// - Genuine server-confirmed `PENDING` shows "So‘rov ko‘rib chiqilmoqda" with
///   read-only "Holatni yangilash" and ZERO raw technical UUIDs.
class MathCityKirishAccess implements MathCityAccess {
  MathCityKirishAccess({
    required this.ref,
    AgeGateRunner? ageGateRunner,
    ProfileCompleter? profileCompleter,
    RouteNavigator? goHome,
    RouteNavigator? pushRoute,
    Future<void> Function(BuildContext context)? onSupport,
    RecoverySubmitRunner? recoverySubmit,
    RecoveryStatusRunner? recoveryStatusCheck,
    ResendConfirmationRunner? resendConfirmation,
  })  : _ageGateRunner = ageGateRunner ?? _defaultAgeGate,
        _profileCompleter = profileCompleter ?? _defaultProfileCompleter,
        _goHome = goHome ?? _defaultGo,
        _pushRoute = pushRoute ?? _defaultPush,
        _onSupport = onSupport ?? _defaultSupport,
        _recoverySubmit = recoverySubmit ?? requestAccountReview,
        _recoveryStatusCheck =
            recoveryStatusCheck ?? AuthService().checkRecoveryStatus,
        _resendConfirmation =
            resendConfirmation ?? AuthService().resendConfirmationEmail {
    _guard = EntrySessionGuard(() => _activeSession);
    ApiClient().sessionExpired.addListener(revoke);
  }

  static const String supportEmail = 'antigrativyuchun@gmail.com';

  final WidgetRef ref;
  final AgeGateRunner _ageGateRunner;
  final ProfileCompleter _profileCompleter;
  final RouteNavigator _goHome;
  final RouteNavigator _pushRoute;
  final Future<void> Function(BuildContext context) _onSupport;
  final RecoverySubmitRunner _recoverySubmit;
  final RecoveryStatusRunner _recoveryStatusCheck;
  final ResendConfirmationRunner _resendConfirmation;

  final ValueNotifier<KirishSpecialFlow?> specialFlow =
      ValueNotifier<KirishSpecialFlow?>(null);

  EntrySession? _activeSession;
  String? _activeUserId;
  int _activeRevision = -1;
  late final EntrySessionGuard _guard;
  int _attempt = 0;
  bool _disposed = false;

  static Future<AgeCheckResult> _defaultAgeGate(BuildContext context) =>
      NeutralAgeCheckDialog.showWithResult(
        context,
        actionLabel: 'Sana va hudud',
        allowGuestAction: false,
      );

  static Future<bool> _defaultProfileCompleter(BuildContext context) async {
    final res = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const CompleteProfileScreen(returnResult: true),
      ),
    );
    return res == true;
  }

  static void _defaultGo(BuildContext context, String location) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(location);
    }
  }

  static void _defaultPush(BuildContext context, String location) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(location);
      return;
    }
    Widget? fallback;
    switch (location) {
      case '/privacy-policy':
        fallback = const PrivacyPolicyScreen();
        break;
      case '/terms':
        fallback = const TermsOfServiceScreen();
        break;
      case '/auth/forgot-password':
        fallback = const ForgotPasswordScreen();
        break;
    }
    if (fallback != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => fallback!));
    }
  }

  static Future<void> _defaultSupport(BuildContext context) async {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Yordam xizmati',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hisobga kirishda muammo bo‘lsa, quyidagi rasmiy email orqali bog‘laning:',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F1FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const SelectableText(
                supportEmail,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF5638C4),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Xavfsizlik uchun parol, tug‘ilgan sana yoki shaxsiy hujjatlarni yozmang.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF666181)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: supportEmail));
              if (dialogCtx.mounted) {
                Navigator.of(dialogCtx).pop();
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(
                    content: Text('Yordam emaili nusxalandi.'),
                  ),
                );
              }
            },
            child: const Text('Nusxalash'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Yopish'),
          ),
        ],
      ),
    );
  }

  /// Revokes any in-flight or previously authorized login attempt and transient proof.
  void revoke() {
    _attempt++;
    _activeSession = null;
    _activeUserId = null;
    _activeRevision = -1;
    _guard.invalidate();
    if (!_disposed && specialFlow.value != null) {
      specialFlow.value = null;
    }
  }

  void clearSpecialFlow() {
    if (!_disposed && specialFlow.value != null) {
      specialFlow.value = null;
    }
  }

  void dispose() {
    _disposed = true;
    ApiClient().sessionExpired.removeListener(revoke);
    _attempt++;
    _activeSession = null;
    _activeUserId = null;
    _activeRevision = -1;
    _guard.invalidate();
    specialFlow.dispose();
  }

  bool _isStillCurrent(int attempt, BuildContext context) =>
      !_disposed && attempt == _attempt && context.mounted;

  /// Explicit user-initiated re-verification ("Tasdiqlashni boshlash").
  /// Never called automatically on login.
  Future<void> startReverification(BuildContext context) async {
    final current = specialFlow.value;
    if (current == null || !context.mounted) return;
    final proof = current.recoveryProof;
    if (proof == null || proof.isEmpty) {
      specialFlow.value = current.copyWith(
        statusNote:
            'Qayta tasdiqlash sessiyasi topilmadi. Orqaga qaytib hisobingizga qayta kirib ko‘ring yoki yordam xizmatiga murojaat qiling.',
      );
      return;
    }

    final outcome = await Navigator.of(context).push<Object?>(
      MaterialPageRoute(
        builder: (_) => AccountRecoveryScreen(
          hideTechnicalReceipt: true,
          allowGuestAction: false,
          submit: (dob, country) => _recoverySubmit(proof, dob, country),
        ),
      ),
    );
    if (_disposed || !context.mounted) return;

    if (outcome == true) {
      await guest(context);
      return;
    }
    if (outcome == 'submitted_pending') {
      specialFlow.value = KirishSpecialFlow(
        kind: KirishSpecialFlowKind.pendingReview,
        recoveryProof: proof,
        statusNote:
            'So‘rovingiz qabul qilindi va ko‘rib chiqilmoqda. Tekshiruv yakunlangach «Holatni yangilash» ni bosing yoki qayta kiring.',
      );
    }
  }

  /// Read-only status refresh ("Holatni yangilash") for genuine PENDING cases.
  /// NEVER creates a new recovery request.
  Future<void> refreshPendingStatus(BuildContext context) async {
    final current = specialFlow.value;
    if (current == null ||
        current.kind != KirishSpecialFlowKind.pendingReview ||
        !context.mounted) {
      return;
    }
    final proof = current.recoveryProof;
    if (proof == null || proof.isEmpty) {
      specialFlow.value = current.copyWith(
        statusNote:
            'Holatni yangilash uchun «Kirishga qaytish» tugmasini bosib hisobingizga qayta kiring.',
      );
      return;
    }

    final status = await _recoveryStatusCheck(proof);
    if (_disposed || !context.mounted) return;

    switch (status) {
      case 'ELIGIBLE':
        // Approval confirmed by server -> clear pending view so user re-authenticates
        // cleanly and passes fresh session + profile checks via EntrySessionGuard.
        specialFlow.value = null;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text(
              'Hisobingiz tasdiqlandi! Endi hisobingizga qayta kiring.',
            ),
          ),
        );
        break;
      case 'PENDING':
        specialFlow.value = current.copyWith(
          statusNote:
              'So‘rovingiz hali ko‘rib chiqilmoqda. Birozdan keyin yana tekshiring.',
        );
        break;
      case 'DENIED':
      case 'REVOKED':
        revoke();
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text(
              'Hisobingizga kirish cheklangan. Qo‘shimcha ma’lumot uchun yordam xizmatiga murojaat qiling.',
            ),
          ),
        );
        break;
      case 'REQUIRED':
        specialFlow.value = KirishSpecialFlow(
          kind: KirishSpecialFlowKind.reverificationRequired,
          recoveryProof: proof,
        );
        break;
      case 'EXPIRED':
      case 'UNSUPPORTED':
        specialFlow.value = current.copyWith(
          statusNote:
              'Holatni qayta tekshirish uchun «Kirishga qaytish» orqali qayta kiring.',
        );
        break;
      default:
        specialFlow.value = current.copyWith(
          statusNote:
              'Serverga ulanib bo‘lmadi. Internetni tekshirib qayta urinib ko‘ring.',
        );
        break;
    }
  }

  /// Owner-triggered non-enumerating resend for `email_not_confirmed`.
  Future<void> resendConfirmation(BuildContext context) async {
    final current = specialFlow.value;
    if (current == null ||
        current.kind != KirishSpecialFlowKind.emailVerification ||
        !context.mounted) {
      return;
    }
    final id = current.identifier?.trim() ?? '';
    if (id.isEmpty) return;
    final res = await _resendConfirmation(id);
    if (_disposed || !context.mounted) return;
    specialFlow.value = current.copyWith(
      statusNote: res['message']?.toString() ??
          'Agar tasdiqlash kerak bo‘lsa, email manzilingizga yangi tasdiqlash xati yuborildi.',
    );
  }

  @override
  Future<GateResult> checkAge(BuildContext context) async {
    revoke();
    final attempt = _attempt;
    try {
      await AccountAccess.restoreCooldown();
      if (!_isStillCurrent(attempt, context)) return GateResult.cancelled;

      final result = await _ageGateRunner(context);
      if (!_isStillCurrent(attempt, context)) return GateResult.cancelled;

      if (result.outcome == AgeCheckOutcome.useGuestMode) {
        await guest(context);
        return GateResult.cancelled;
      }

      if (result.outcome == AgeCheckOutcome.allowedForAccount &&
          result.allowsAccount &&
          !AccountAccess.blocked) {
        // Leaving Guest Mode clears the guest guard before cloud auth starts.
        if (ref.read(studentProvider).isGuest || ApiClient.isGuestModeActive) {
          await ref.read(studentProvider.notifier).logout();
          if (!_isStillCurrent(attempt, context)) return GateResult.cancelled;
        }
        AccountAccess.accept(result);
        if (!AccountAccess.eligible) return GateResult.restricted;

        // Offer one-tap restore only if an existing valid token is already stored.
        final hasStored =
            await AuthenticatedSessionManager.instance.hasStoredSession();
        if (!_isStillCurrent(attempt, context)) return GateResult.cancelled;
        if (hasStored) {
          final restore = await showDialog<bool>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: const Text('Saqlangan hisobga kirish'),
              content: const Text(
                'Bu sizning shaxsiy qurilmangiz bo‘lsa, avvalgi hisobingizga qaytishingiz mumkin.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  child: const Text('Boshqa hisob'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialog, true),
                  child: const Text('Hisobga qaytish'),
                ),
              ],
            ),
          );
          if (!_isStillCurrent(attempt, context)) return GateResult.cancelled;
          if (restore == true && AccountAccess.eligible) {
            final restored =
                await ref.read(studentProvider.notifier).initializeSession();
            if (!_isStillCurrent(attempt, context)) return GateResult.cancelled;
            if (restored.success &&
                restored.student != null &&
                AccountAccess.signedIn) {
              if (!restored.student!.profileCompleted) {
                final done = await _profileCompleter(context);
                if (!_isStillCurrent(attempt, context) || !done) {
                  return GateResult.allowed;
                }
              }
              final ready = await _finalizeAuthorizedSession(attempt);
              if (ready == LoginResult.ready && context.mounted) {
                await enterHome(context);
                return GateResult.cancelled;
              }
            } else {
              ApiClient().clearAuthToken();
            }
          }
        }
        return GateResult.allowed;
      }

      if (AccountAccess.blocked) return GateResult.restricted;
      return GateResult.cancelled;
    } catch (_) {
      return GateResult.unavailable;
    }
  }

  /// Unified one-tap Google entry: verifies DOB/region first if needed (required
  /// by staging/production `/auth/google`), then runs Google OAuth and opens Home ONCE.
  Future<LoginResult> startGoogleSignIn(BuildContext context) async {
    if (!context.mounted) return LoginResult.cancelled;
    final needsAgeCheck =
        AccountAccess.selection?.allowsAccount != true || AccountAccess.blocked;
    if (needsAgeCheck) {
      final gate = await checkAge(context);
      if (!context.mounted) return LoginResult.cancelled;
      if (AccountAccess.signedIn) return LoginResult.ready;
      switch (gate) {
        case GateResult.allowed:
          break;
        case GateResult.cancelled:
          return LoginResult.cancelled;
        case GateResult.restricted:
          return LoginResult.restricted;
        case GateResult.unavailable:
          return LoginResult.unavailable;
      }
    }
    final result = await google(context);
    if (!context.mounted) return LoginResult.cancelled;
    if (result == LoginResult.ready) {
      final entered = await enterHome(context);
      return entered ? LoginResult.ready : LoginResult.unavailable;
    }
    return result;
  }

  @override
  Future<LoginResult> google(BuildContext context) async {
    revoke();
    final attempt = _attempt;
    final selection = AccountAccess.selection;
    if (selection == null || !selection.allowsAccount || AccountAccess.blocked) {
      return LoginResult.restricted;
    }

    final result = await ref.read(studentProvider.notifier).signInWithGoogle(
          dateOfBirth: selection.dateOfBirth,
          countryCode: selection.countryCode,
        );
    if (!_isStillCurrent(attempt, context)) return LoginResult.cancelled;

    return _handleAuthResult(
      context: context,
      attempt: attempt,
      result: result,
      isGoogle: true,
    );
  }

  @override
  Future<LoginResult> password(
    BuildContext context,
    String login,
    String password,
  ) async {
    revoke();
    final attempt = _attempt;
    if (!AccountAccess.eligible || AccountAccess.blocked) {
      return LoginResult.restricted;
    }

    // Trim ONLY leading/trailing whitespace on login/email; keep password verbatim.
    final cleanLogin = login.trim();
    final result = await ref.read(studentProvider.notifier).loginWithCredentials(
          identifier: cleanLogin,
          password: password,
        );
    if (!_isStillCurrent(attempt, context)) return LoginResult.cancelled;

    return _handleAuthResult(
      context: context,
      attempt: attempt,
      result: result,
      isGoogle: false,
      identifier: cleanLogin,
    );
  }

  /// Single unified outcome interpreter shared by BOTH Google and password login.
  Future<LoginResult> _handleAuthResult({
    required BuildContext context,
    required int attempt,
    required AuthResult result,
    required bool isGoogle,
    String? identifier,
  }) async {
    if (!_isStillCurrent(attempt, context)) return LoginResult.cancelled;
    if (result.success && result.student != null) {
      return _completeAndAuthorize(context, attempt, result);
    }

    // 1) Genuine server-confirmed PENDING case -> show PendingReviewView with refresh
    if (result.isPendingReview) {
      specialFlow.value = KirishSpecialFlow(
        kind: KirishSpecialFlowKind.pendingReview,
        recoveryProof: result.recoveryProof,
      );
      return LoginResult.cancelled;
    }

    // 2) REVERIFICATION_REQUIRED without an open PENDING case (or legacy 403)
    //    -> show ReverificationRequiredView ("Hisobingizni qayta tasdiqlash kerak")
    if (result.needsReverification) {
      specialFlow.value = KirishSpecialFlow(
        kind: KirishSpecialFlowKind.reverificationRequired,
        recoveryProof: result.recoveryProof,
      );
      return LoginResult.cancelled;
    }

    // 3) Unconfirmed email -> show EmailVerificationNeededView with resend button
    if (result.needsEmailVerification &&
        identifier != null &&
        identifier.isNotEmpty) {
      specialFlow.value = KirishSpecialFlow(
        kind: KirishSpecialFlowKind.emailVerification,
        identifier: identifier,
      );
      return LoginResult.cancelled;
    }

    return _mapFailure(result, isGoogle: isGoogle);
  }

  Future<LoginResult> _completeAndAuthorize(
    BuildContext context,
    int attempt,
    AuthResult result,
  ) async {
    final student = result.student!;
    final needsCompletion =
        !result.profileCompleted || !student.profileCompleted;
    if (needsCompletion) {
      final completed = await _profileCompleter(context);
      if (!_isStillCurrent(attempt, context)) return LoginResult.cancelled;
      if (!completed) {
        await ref.read(studentProvider.notifier).logout();
        return LoginResult.profileIncomplete;
      }
    }
    return _finalizeAuthorizedSession(attempt);
  }

  Future<LoginResult> _finalizeAuthorizedSession(int attempt) async {
    if (_disposed || attempt != _attempt) return LoginResult.cancelled;
    final currentState = ref.read(studentProvider);
    final student = currentState.student;
    if (student == null ||
        student.isGuest ||
        student.id.isEmpty ||
        !AccountAccess.signedIn ||
        ApiClient.isGuestModeActive) {
      return LoginResult.unavailable;
    }
    final session = EntrySession();
    _activeSession = session;
    _activeUserId = student.id;
    _activeRevision = ApiClient().sessionRevision;
    return _guard.resolve(session, (owner) async {
      if (_disposed || attempt != _attempt || !identical(_activeSession, owner)) {
        return ProfileDecision.unknown;
      }
      final latest = ref.read(studentProvider).student;
      if (latest == null ||
          latest.isGuest ||
          latest.id.isEmpty ||
          latest.id != _activeUserId ||
          ApiClient().sessionRevision != _activeRevision ||
          !AccountAccess.signedIn ||
          ApiClient.isGuestModeActive) {
        return ProfileDecision.unknown;
      }
      if (!latest.profileCompleted || AccountAccess.profilePending) {
        return ProfileDecision.incomplete;
      }
      return ProfileDecision.allowed;
    });
  }

  LoginResult _mapFailure(AuthResult result, {required bool isGoogle}) {
    if (result.isCancelled) return LoginResult.cancelled;
    if (result.isPendingReview) return LoginResult.pendingReview;
    if (result.isGoogleSetupError) return LoginResult.googleSetup;
    if (result.isRateLimited) return LoginResult.throttled;
    if (result.needsEmailVerification) return LoginResult.needsVerification;
    if (result.isAgeDenied ||
        result.requiresParentalConsent ||
        result.needsAgeCheck) {
      return LoginResult.restricted;
    }
    if (result.isNetworkError) return LoginResult.noNetwork;
    if (result.isServerUnavailable) return LoginResult.unavailable;
    if (result.isCredentialError) return LoginResult.invalidCredentials;
    if (isGoogle && result.errorMessage == null) return LoginResult.cancelled;
    return LoginResult.unavailable;
  }

  @override
  Future<bool> enterHome(BuildContext context) async {
    if (_disposed || !context.mounted) return false;
    final state = ref.read(studentProvider);
    final student = state.student;
    final eligible = student != null &&
        !student.isGuest &&
        student.id.isNotEmpty &&
        student.profileCompleted &&
        AccountAccess.signedIn &&
        !AccountAccess.profilePending &&
        !ApiClient.isGuestModeActive &&
        _activeUserId == student.id &&
        _activeRevision == ApiClient().sessionRevision;
    final opened = _guard.takeHome(stillEligible: eligible);
    if (!opened) return false;
    ref.read(hududSessionProvider.notifier).syncWithStudent(state);
    _goHome(context, '/kids/home');
    return true;
  }

  @override
  Future<void> guest(BuildContext context) async {
    revoke();
    ref.read(hududSessionProvider.notifier).revokeAndClose();
    if (!ref.read(studentProvider).isGuest) {
      ref.read(studentProvider.notifier).enterGuestMode();
    }
    if (context.mounted) {
      _goHome(context, '/kids/home');
    }
  }

  @override
  Future<void> forgotPassword(BuildContext context) async {
    if (!context.mounted) return;
    _pushRoute(context, '/auth/forgot-password');
  }

  @override
  Future<void> support(BuildContext context) async {
    if (!context.mounted) return;
    if (AccountAccess.signedIn && !ApiClient.isGuestModeActive) {
      _pushRoute(context, '/support');
      return;
    }
    await _onSupport(context);
  }

  @override
  Future<void> privacy(BuildContext context) async {
    if (!context.mounted) return;
    _pushRoute(context, '/privacy-policy');
  }

  @override
  Future<void> terms(BuildContext context) async {
    if (!context.mounted) return;
    _pushRoute(context, '/terms');
  }
}

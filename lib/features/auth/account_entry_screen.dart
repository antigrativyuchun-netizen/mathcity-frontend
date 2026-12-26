import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/session/authenticated_session_manager.dart';
import '../../core/session/guest_progress_store.dart';
import '../../core/theme/auth_design_tokens.dart';
import '../../core/widgets/neutral_age_check_dialog.dart';
import '../../core/widgets/responsive_auth_shell.dart';
import '../../shared/providers/student_provider.dart';
import '../lessons/guest_local_lessons.dart';
import 'login_screen.dart';

/// This is the only entry to account forms. No identifiers, autofill,
/// restored credentials or identity SDKs are needed to use local activities.
class AccountEntryScreen extends ConsumerStatefulWidget {
  const AccountEntryScreen({super.key});

  @override
  ConsumerState<AccountEntryScreen> createState() => _AccountEntryScreenState();
}

class _AccountEntryScreenState extends ConsumerState<AccountEntryScreen> {
  bool _busy = false;
  bool _dialogOpen = false;
  bool _saveScores = false;

  Future<void> _guest() async {
    if (ref.read(studentProvider).isGuest) {
      context.go('/kids/home');
      return;
    }
    GuestProgressStore? progress;
    if (_saveScores) {
      setState(() => _busy = true);
      try {
        await GuestLocalLessons.ensureLoaded();
        if (!GuestLocalLessons.isFullBundleLoaded) throw StateError('catalog');
        progress = GuestProgressStore(
          await SharedPreferences.getInstance(),
          GuestLocalLessons.lessonIds,
        );
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
              'Natijalar ochilmadi. Saqlash belgisini o‘chirib davom etishingiz mumkin.',
            ),
          ));
        }
        return;
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    }
    ref.read(studentProvider.notifier).enterGuestMode(progress: progress);
    context.go('/kids/home');
  }

  Future<void> _clearScores() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mehmon natijalari o‘chirilsinmi?'),
        content: const Text(
          'Shu qurilmadagi mehmonning barcha mini-test ballari va urinishlari o‘chadi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('O‘chirish'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _busy = true);
    bool cleared = false;
    try {
      cleared = await GuestProgressStore.clear();
    } catch (_) {
      cleared = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        cleared
            ? 'Mehmon natijalari o‘chirildi.'
            : 'Natijalarni o‘chirib bo‘lmadi.',
      ),
    ));
  }

  Future<void> _openAccount() async {
    if (_busy || _dialogOpen) return;
    // Guard against double-tap WITHOUT showing a spinner while the modal is open.
    setState(() => _dialogOpen = true);
    try {
      final result = await NeutralAgeCheckDialog.showWithResult(
        context,
        actionLabel: 'Sana va hudud',
      );
      if (!mounted) return;
      if (result.outcome == AgeCheckOutcome.useGuestMode) {
        setState(() => _dialogOpen = false);
        await _guest();
        return;
      }
      if (!result.allowsAccount || AccountAccess.blocked) return;

      // Only show spinner AFTER dialog closes with an eligible age check.
      setState(() => _busy = true);
      if (ref.read(studentProvider).isGuest) {
        await ref.read(studentProvider.notifier).logout();
        if (!mounted) return;
      }
      AccountAccess.accept(result);
      if (!AccountAccess.eligible) return;
      final saved =
          await AuthenticatedSessionManager.instance.hasStoredSession();
      if (!mounted || !saved || !AccountAccess.eligible) return;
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
      if (!mounted || restore != true || !AccountAccess.eligible) return;
      final session =
          await ref.read(studentProvider.notifier).initializeSession();
      if (!mounted) return;
      if (session.success &&
          session.student != null &&
          AccountAccess.signedIn) {
        context.go(session.student!.profileCompleted
            ? '/kids/home'
            : '/complete-profile');
      } else {
        ApiClient().clearAuthToken();
      }
    } catch (_) {
      // A broken vault or offline session must not strand the local path.
      ApiClient().clearAuthToken();
    } finally {
      if (mounted) {
        setState(() {
          _dialogOpen = false;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_busy &&
        !_dialogOpen &&
        AccountAccess.selection?.allowsAccount == true &&
        !ApiClient.isGuestModeActive) {
      return const LoginScreen();
    }
    final brand = AuthTokens.brand(context);
    final isDark = AuthTokens.isDark(context);
    final mute = AuthTokens.mute(context);
    final showSaveCard = !kIsWeb &&
        AppConfig.storageScope.isNotEmpty &&
        !ref.watch(studentProvider.select((state) => state.isGuest));

    return ResponsiveAuthShell(
      title: 'MathCity AI',
      subtitle: 'Matematikani oson va qiziqarli o‘rganing',
      cardChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            key: const Key('login_guest_mode_button'),
            style: FilledButton.styleFrom(
              backgroundColor: brand,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: (_busy || _dialogOpen) ? null : _guest,
            icon: const Icon(Icons.explore_rounded, size: 20),
            label: const Text(
              'Mehmon sifatida boshlash',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '411 dars, mini-test, o‘yinlar va oflayn Ustoz AI — internetsiz ham ochiq.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: mute,
              height: 1.35,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (showSaveCard) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : const Color(0xFFF6F4FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _saveScores
                      ? brand.withValues(alpha: 0.45)
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : const Color(0xFFE7E2FA)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    type: MaterialType.transparency,
                    child: CheckboxListTile(
                      key: const Key('guest_save_scores'),
                      value: _saveScores,
                      onChanged: (_busy || _dialogOpen)
                          ? null
                          : (value) =>
                              setState(() => _saveScores = value == true),
                      dense: true,
                      activeColor: brand,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        'Natijalarni qurilmada saqlash',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AuthTokens.ink(context),
                        ),
                      ),
                      subtitle: Text(
                        'Mini-test ballari faqat shu qurilmada saqlanadi (qayta kirganda ham belgilang).',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 11.5,
                          height: 1.3,
                          color: mute,
                        ),
                      ),
                    ),
                  ),
                  if (_saveScores)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: const Color(0xFFDC2626),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                          ),
                          onPressed: (_busy || _dialogOpen) ? null : _clearScores,
                          icon: const Icon(Icons.delete_outline_rounded, size: 16),
                          label: const Text(
                            'Saqlangan mehmon natijalarini o‘chirish',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Divider(
                  color: isDark ? AuthTokens.lineDark : AuthTokens.lineLight,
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
                    color: mute,
                  ),
                ),
              ),
              Expanded(
                child: Divider(
                  color: isDark ? AuthTokens.lineDark : AuthTokens.lineLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('account_entry'),
            style: OutlinedButton.styleFrom(
              foregroundColor: brand,
              minimumSize: const Size.fromHeight(50),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              side: BorderSide(color: brand.withValues(alpha: 0.45), width: 1.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: (_busy || _dialogOpen) ? null : _openAccount,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.person_outline_rounded, size: 20),
            label: const Text(
              'Hisobga kirish',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Bulutli hisob 16+ (O‘zbekistonda 18+) foydalanuvchilar uchun. Kirishdan oldin yosh tekshiriladi.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              color: mute,
              height: 1.35,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      bottomChild: Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: () => context.push('/privacy-policy'),
            child: const Text('Maxfiylik siyosati'),
          ),
          TextButton(
            onPressed: () => context.push('/terms'),
            child: const Text('Foydalanish shartlari'),
          ),
        ],
      ),
    );
  }
}

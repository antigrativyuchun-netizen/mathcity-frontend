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
            content: Text('Natijalar ochilmadi. Saqlash belgisini olib tashlab, vaqtinchalik rejimda davom etishingiz mumkin.'),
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
        content: const Text('Shu qurilmadagi mehmonning barcha mini-test ballari va urinishlari o‘chadi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('O‘chirish')),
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
      content: Text(cleared ? 'Mehmon natijalari o‘chirildi.' : 'Natijalarni o‘chirib bo‘lmadi.'),
    ));
  }

  Future<void> _openAccount() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await NeutralAgeCheckDialog.showWithResult(context,
          actionLabel: 'Sana va hudud');
      if (!mounted) return;
      if (result.outcome == AgeCheckOutcome.useGuestMode) {
        await _guest();
        return;
      }
      if (!result.allowsAccount || AccountAccess.blocked) return;
      if (ref.read(studentProvider).isGuest) {
        await ref.read(studentProvider.notifier).logout();
        if (!mounted) return;
      }
      AccountAccess.accept(result);
      if (!AccountAccess.eligible) return;
      final saved = await AuthenticatedSessionManager.instance.hasStoredSession();
      if (!mounted || !saved || !AccountAccess.eligible) return;
      final restore = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Saqlangan hisobga kirish'),
          content: const Text('Bu sizning shaxsiy qurilmangiz bo‘lsa, avvalgi hisobingizga qaytishingiz mumkin.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Boshqa hisob')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Hisobga qaytish')),
          ],
        ),
      );
      if (!mounted || restore != true || !AccountAccess.eligible) return;
      final session = await ref.read(studentProvider.notifier).initializeSession();
      if (!mounted) return;
      if (session.success && session.student != null && AccountAccess.signedIn) {
        context.go(session.student!.profileCompleted ? '/kids/home' : '/complete-profile');
      } else {
        ApiClient().clearAuthToken();
      }
    } catch (_) {
      // A broken vault or offline session must not strand the local path.
      ApiClient().clearAuthToken();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_busy && AccountAccess.selection?.allowsAccount == true &&
        !ApiClient.isGuestModeActive) {
      return const LoginScreen();
    }
    final brand = AuthTokens.brand(context);
    return ResponsiveAuthShell(
      title: 'MathCity AI',
      subtitle: 'Matematikani o‘rganing va o‘ynang.',
      cardChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            key: const Key('login_guest_mode_button'),
            style: FilledButton.styleFrom(
              backgroundColor: brand,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _busy ? null : _guest,
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Mehmon sifatida davom etish', textAlign: TextAlign.center),
          ),
          const SizedBox(height: 10),
          Text('Darslar, mini-testlar va o‘yinlar internetsiz ishlaydi.'
              '${_saveScores ? '' : ' Natijalar shu seansda qoladi.'}',
            textAlign: TextAlign.center,
            style: TextStyle(color: AuthTokens.mute(context), height: 1.4, fontSize: 13)),
          if (!kIsWeb && AppConfig.storageScope.isNotEmpty &&
              !ref.watch(studentProvider.select((state) => state.isGuest))) ...[
            Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
              key: const Key('guest_save_scores'),
              value: _saveScores,
              onChanged: _busy ? null : (value) => setState(() => _saveScores = value == true),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Mini-test natijalarini shu qurilmada saqlash'),
              subtitle: const Text('Qayta kirganda ham belgilang. Shu qurilmada bu belgini tanlaganlar avvalgi ballar va urinishlarni ko‘radi.'),
              ),
            ),
            if (_saveScores)
              TextButton(
                onPressed: _busy ? null : _clearScores,
                child: const Text('Saqlangan mehmon natijalarini o‘chirish'),
              ),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            key: const Key('account_entry'),
            style: OutlinedButton.styleFrom(
              foregroundColor: brand,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _busy ? null : _openAccount,
            icon: _busy
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.person_outline_rounded),
            label: const Text('Kirish yoki hisob yaratish', textAlign: TextAlign.center),
          ),
        ],
      ),
      bottomChild: Wrap(alignment: WrapAlignment.center, children: [
        TextButton(onPressed: () => context.push('/privacy-policy'),
            child: const Text('Maxfiylik siyosati')),
        TextButton(onPressed: () => context.push('/terms'),
            child: const Text('Foydalanish shartlari')),
      ]),
    );
  }
}

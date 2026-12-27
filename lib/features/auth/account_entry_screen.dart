import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mathcity_kirish/mathcity_kirish.dart';
import 'mathcity_kirish_access.dart';

/// Entry point to MathCity AI: Welcome, Login (Google + username/email + password),
/// Guest Mode, Re-verification Start, Genuine Pending Review (with read-only status refresh),
/// and Email Confirmation Resend.
///
/// No identifiers, autofill, restored credentials, or identity SDKs run before
/// the user passes the neutral age gate.
class AccountEntryScreen extends ConsumerStatefulWidget {
  const AccountEntryScreen({
    super.key,
    this.accessOverride,
  });

  /// Optional test seam for injecting a custom [MathCityAccess] in tests.
  /// Production always uses [MathCityKirishAccess].
  @visibleForTesting
  final MathCityAccess? accessOverride;

  @override
  ConsumerState<AccountEntryScreen> createState() => _AccountEntryScreenState();
}

class _AccountEntryScreenState extends ConsumerState<AccountEntryScreen> {
  MathCityKirishAccess? _ownedAccess;
  bool _actionBusy = false;

  MathCityAccess get _access => widget.accessOverride ?? _ownedAccess!;
  MathCityKirishAccess? get _kirishAccess =>
      _access is MathCityKirishAccess ? _access as MathCityKirishAccess : null;

  @override
  void initState() {
    super.initState();
    if (widget.accessOverride == null) {
      _ownedAccess = MathCityKirishAccess(ref: ref);
    }
  }

  @override
  void didUpdateWidget(covariant AccountEntryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accessOverride != widget.accessOverride) {
      _ownedAccess?.dispose();
      _ownedAccess = widget.accessOverride == null
          ? MathCityKirishAccess(ref: ref)
          : null;
    }
  }

  @override
  void dispose() {
    _ownedAccess?.dispose();
    super.dispose();
  }

  Future<void> _runBusy(Future<void> Function() task) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await task();
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Widget _buildSpecialShell({
    required IconData icon,
    required String title,
    required String body,
    required String? statusNote,
    required List<Widget> actions,
    required VoidCallback onBack,
  }) {
    const violet = Color(0xff6244ed);
    const ink = Color(0xff201c40);
    const muted = Color(0xff666181);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_actionBusy) onBack();
      },
      child: Scaffold(
        backgroundColor: const Color(0xfff7f6ff),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xffeaeaff),
                Color(0xfff9f7ff),
                Color(0xfff3f1ff),
              ],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            key: const ValueKey('special_back'),
                            onPressed: _actionBusy ? null : onBack,
                            tooltip: 'Orqaga',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: ink,
                              minimumSize: const Size.square(46),
                            ),
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          const Expanded(
                            child: Center(
                              child: Text(
                                'MathCity AI',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 46),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: const Color(0xffedebf9)),
                          boxShadow: const [
                            BoxShadow(
                              blurRadius: 24,
                              offset: Offset(0, 9),
                              color: Color(0x105342ad),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CircleAvatar(
                              radius: 36,
                              backgroundColor: const Color(0xffeee8ff),
                              child: Icon(icon, size: 36, color: violet),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: ink,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              body,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14.5,
                                color: muted,
                                height: 1.45,
                              ),
                            ),
                            if (statusNote != null &&
                                statusNote.trim().isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Semantics(
                                liveRegion: true,
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xfff4f1ff),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: const Color(0xffdcd4ff)),
                                  ),
                                  child: Text(
                                    statusNote,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xff4a2eb8),
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 22),
                            ...actions,
                          ],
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
  }

  Widget _primaryButton({
    required Key key,
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 52,
      child: FilledButton.icon(
        key: key,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xff6244ed),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: onPressed,
        icon: _actionBusy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : Icon(icon, size: 20),
        label: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _secondaryButton({
    required Key key,
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        key: key,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xff5638c4),
          side: const BorderSide(color: Color(0xffbdb2fc), width: 1.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kirish = _kirishAccess;
    if (kirish == null) {
      return MathCityEntry(access: _access);
    }

    return ValueListenableBuilder<KirishSpecialFlow?>(
      valueListenable: kirish.specialFlow,
      builder: (context, flow, _) {
        final entry = MathCityEntry(access: _access);
        Widget? overlay;
        if (flow != null) {
          switch (flow.kind) {
            case KirishSpecialFlowKind.reverificationRequired:
              overlay = _buildSpecialShell(
                icon: Icons.verified_user_outlined,
                title: 'Hisobingizni qayta tasdiqlash kerak',
                body:
                    'Hisobingizdagi yosh ma’lumotini xavfsiz tartibda qayta tasdiqlash zarur. Hech qanday so‘rov avtomatik yuborilmadi — coin, XP va dars natijalaringiz saqlanadi.',
                statusNote: flow.statusNote,
                onBack: kirish.revoke,
                actions: [
                  _primaryButton(
                    key: const ValueKey('start_reverification'),
                    label: 'Tasdiqlashni boshlash',
                    icon: Icons.fact_check_outlined,
                    onPressed: _actionBusy
                        ? null
                        : () => _runBusy(
                            () => kirish.startReverification(context)),
                  ),
                  const SizedBox(height: 10),
                  _secondaryButton(
                    key: const ValueKey('reverify_guest'),
                    label: 'Mehmon sifatida davom etish',
                    icon: Icons.explore_outlined,
                    onPressed: _actionBusy
                        ? null
                        : () => _runBusy(() => kirish.guest(context)),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    key: const ValueKey('reverify_back'),
                    onPressed: _actionBusy ? null : kirish.revoke,
                    child: const Text(
                      'Orqaga qaytish',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xff5638c4),
                      ),
                    ),
                  ),
                ],
              );
              break;

            case KirishSpecialFlowKind.pendingReview:
              overlay = _buildSpecialShell(
                icon: Icons.mark_email_read_rounded,
                title: 'So‘rov ko‘rib chiqilmoqda',
                body:
                    'Hisobingiz bo‘yicha qayta tasdiqlash so‘rovi ko‘rib chiqilmoqda. Tekshiruv yakunlangach «Holatni yangilash» tugmasini bosing yoki qayta kiring.',
                statusNote: flow.statusNote,
                onBack: kirish.revoke,
                actions: [
                  _primaryButton(
                    key: const ValueKey('refresh_pending_status'),
                    label: 'Holatni yangilash',
                    icon: Icons.refresh_rounded,
                    onPressed: _actionBusy
                        ? null
                        : () => _runBusy(
                            () => kirish.refreshPendingStatus(context)),
                  ),
                  const SizedBox(height: 10),
                  _secondaryButton(
                    key: const ValueKey('pending_support'),
                    label: 'Yordam bilan bog‘lanish',
                    icon: Icons.support_agent_rounded,
                    onPressed: _actionBusy
                        ? null
                        : () => _runBusy(() => kirish.support(context)),
                  ),
                  const SizedBox(height: 10),
                  _secondaryButton(
                    key: const ValueKey('pending_guest'),
                    label: 'Mehmon sifatida davom etish',
                    icon: Icons.explore_outlined,
                    onPressed: _actionBusy
                        ? null
                        : () => _runBusy(() => kirish.guest(context)),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    key: const ValueKey('pending_back'),
                    onPressed: _actionBusy ? null : kirish.revoke,
                    child: const Text(
                      'Kirishga qaytish',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xff5638c4),
                      ),
                    ),
                  ),
                ],
              );
              break;

            case KirishSpecialFlowKind.emailVerification:
              overlay = _buildSpecialShell(
                icon: Icons.mark_email_unread_outlined,
                title: 'Email manzilini tasdiqlang',
                body:
                    'Kirishdan oldin pochtangizga yuborilgan tasdiqlash havolasini oching. Xat kelmagan bo‘lsa, yangisini yuborishingiz mumkin.',
                statusNote: flow.statusNote,
                onBack: kirish.clearSpecialFlow,
                actions: [
                  _primaryButton(
                    key: const ValueKey('resend_confirmation'),
                    label: 'Tasdiqlash xatini qayta yuborish',
                    icon: Icons.send_rounded,
                    onPressed: _actionBusy
                        ? null
                        : () => _runBusy(
                            () => kirish.resendConfirmation(context)),
                  ),
                  const SizedBox(height: 10),
                  _secondaryButton(
                    key: const ValueKey('email_verify_back'),
                    label: 'Kirishga qaytish',
                    icon: Icons.login_rounded,
                    onPressed: _actionBusy ? null : kirish.clearSpecialFlow,
                  ),
                ],
              );
              break;
          }
        }

        // Keep Stack shape constant so MathCityEntry stays mounted cleanly.
        return Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: overlay != null,
              child: IgnorePointer(ignoring: overlay != null, child: entry),
            ),
            if (overlay != null) overlay,
          ],
        );
      },
    );
  }
}

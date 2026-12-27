import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mathcity_kirish/mathcity_kirish.dart';
import 'mathcity_kirish_access.dart';

/// Direct social sign-in entry point for MathCity AI (18+ / adult account flow).
///
/// Layout:
/// - Clean MathCity AI brand header & Samarkand book illustration
/// - Bold Uzbek headline
/// - Full-width Telegram pill, full-width Phone pill, and side-by-side Google G & Apple pills
/// - Active real Google Sign-In (with neutral age gate -> OAuth -> Home once)
/// - Honest "Tez orada" notices for Telegram, Phone, and Apple until provider credentials are linked
/// - Zero Guest Mode buttons and zero Login/Password inputs on the entry flow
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
  bool _googleBusy = false;
  String? _statusMessage;
  bool _statusIsError = false;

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

  void _showComingSoon(String providerName) {
    if (!mounted) return;
    setState(() {
      _statusIsError = false;
      _statusMessage =
          '$providerName orqali kirish tez orada ishga tushadi. Hozir Google tugmasi orqali kirishingiz mumkin.';
    });
  }

  Future<void> _handleGoogleTap() async {
    if (_googleBusy || _actionBusy) return;
    setState(() {
      _googleBusy = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      final LoginResult result;
      final kirish = _kirishAccess;
      if (kirish != null) {
        result = await kirish.startGoogleSignIn(context);
      } else {
        final gate = await _access.checkAge(context);
        if (!mounted) return;
        if (gate == GateResult.cancelled) {
          result = LoginResult.cancelled;
        } else if (gate == GateResult.restricted) {
          result = LoginResult.restricted;
        } else if (gate == GateResult.unavailable) {
          result = LoginResult.unavailable;
        } else {
          final auth = await _access.google(context);
          if (!mounted) return;
          if (auth == LoginResult.ready) {
            final opened = await _access.enterHome(context);
            result = opened ? LoginResult.ready : LoginResult.unavailable;
          } else {
            result = auth;
          }
        }
      }
      if (!mounted) return;
      _applyGoogleOutcome(result);
    } finally {
      if (mounted) {
        setState(() => _googleBusy = false);
      }
    }
  }

  void _applyGoogleOutcome(LoginResult result) {
    switch (result) {
      case LoginResult.ready:
      case LoginResult.cancelled:
      case LoginResult.pendingReview:
        return;
      case LoginResult.restricted:
        setState(() {
          _statusIsError = true;
          _statusMessage =
              'Hisobga kirish yosh cheklovi sababli ruxsat etilmadi. MathCity AI hisobi 16+ (O‘zbekistonda 18+) foydalanuvchilar uchun.';
        });
        return;
      case LoginResult.noNetwork:
        setState(() {
          _statusIsError = true;
          _statusMessage =
              'Internet aloqasi topilmadi. Tarmoqni tekshirib qayta urinib ko‘ring.';
        });
        return;
      case LoginResult.throttled:
        setState(() {
          _statusIsError = true;
          _statusMessage =
              'Urinishlar soni ko‘paydi. Biroz kutib, qayta urinib ko‘ring.';
        });
        return;
      case LoginResult.googleSetup:
        setState(() {
          _statusIsError = true;
          _statusMessage =
              'Google orqali kirish sozlamasi vaqtincha mavjud emas. Keyinroq qayta urinib ko‘ring.';
        });
        return;
      case LoginResult.profileIncomplete:
        setState(() {
          _statusIsError = true;
          _statusMessage =
              'Kirishni yakunlash uchun profil ma’lumotlarini to‘ldiring.';
        });
        return;
      case LoginResult.invalidCredentials:
      case LoginResult.needsVerification:
      case LoginResult.unavailable:
        setState(() {
          _statusIsError = true;
          _statusMessage =
              'Xizmatga ulanib bo‘lmadi. Internetni tekshirib, qayta urinib ko‘ring.';
        });
        return;
    }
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

  Widget _buildSocialEntry(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF110E22) : const Color(0xFFF6F7FB);
    final titleColor =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF151624);
    final mutedColor =
        isDark ? const Color(0xFFA7B0C5) : const Color(0xFF63687C);
    final greyPillBg =
        isDark ? const Color(0xFF23203A) : const Color(0xFFEAEDF2);
    final greyPillLip =
        isDark ? const Color(0xFF19172B) : const Color(0xFFD5DAE3);
    final greyPillInk =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF141620);
    final linkColor =
        isDark ? const Color(0xFFB4A5FF) : const Color(0xFF5638C4);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 640;
            final heroWidth =
                math.min(constraints.maxWidth - 48, compact ? 235.0 : 300.0);

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, constraints.maxHeight - 28),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          children: [
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const MathCityBrandMark(size: 36),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text.rich(
                                    overflow: TextOverflow.ellipsis,
                                    TextSpan(
                                      text: 'MathCity ',
                                      style: TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.4,
                                        color: titleColor,
                                      ),
                                      children: const [
                                        TextSpan(
                                          text: 'AI',
                                          style: TextStyle(
                                            color: Color(0xFF6244ED),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: compact ? 12 : 20),
                            ExcludeSemantics(
                              child: MathCityCityBookHero(
                                maxWidth: heroWidth.clamp(170.0, 300.0),
                              ),
                            ),
                            SizedBox(height: compact ? 14 : 22),
                            Text(
                              'O‘zbekistonda zamonaviy matematika platformasi',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: compact ? 21 : 24,
                                fontWeight: FontWeight.w900,
                                height: 1.24,
                                letterSpacing: -0.4,
                                color: titleColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Hisobingizga kiring va darslarni davom ettiring',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                                color: mutedColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_statusMessage != null) ...[
                              Semantics(
                                liveRegion: true,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 14),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _statusIsError
                                        ? (isDark
                                            ? const Color(0xFF3A1D25)
                                            : const Color(0xFFFEF2F2))
                                        : (isDark
                                            ? const Color(0xFF211B40)
                                            : const Color(0xFFF1EEFF)),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: _statusIsError
                                          ? (isDark
                                              ? const Color(0xFF991B1B)
                                              : const Color(0xFFFCA5A5))
                                          : (isDark
                                              ? const Color(0xFF473A8A)
                                              : const Color(0xFFD6CCFF)),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        _statusIsError
                                            ? Icons.error_outline_rounded
                                            : Icons.info_outline_rounded,
                                        size: 19,
                                        color: _statusIsError
                                            ? const Color(0xFFDC2626)
                                            : const Color(0xFF6244ED),
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Text(
                                          _statusMessage!,
                                          style: TextStyle(
                                            fontFamily: 'Nunito',
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            height: 1.38,
                                            color: _statusIsError
                                                ? (isDark
                                                    ? const Color(0xFFFECACA)
                                                    : const Color(0xFFB91C1C))
                                                : (isDark
                                                    ? const Color(0xFFE0D7FF)
                                                    : const Color(0xFF4328A8)),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            _SocialPillButton(
                              key: const Key('social_telegram_button'),
                              backgroundColor: const Color(0xFF29A9EB),
                              lipColor: const Color(0xFF1C8BC6),
                              onTap: _googleBusy
                                  ? null
                                  : () => _showComingSoon('Telegram'),
                              semanticLabel: 'Telegram orqali kirish',
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Transform.rotate(
                                      angle: -0.35,
                                      child: const Icon(
                                        Icons.send_rounded,
                                        size: 16,
                                        color: Color(0xFF29A9EB),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  const Flexible(
                                    child: Text(
                                      'TELEGRAM',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.7,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 13),
                            _SocialPillButton(
                              key: const Key('social_phone_button'),
                              backgroundColor: greyPillBg,
                              lipColor: greyPillLip,
                              onTap: _googleBusy
                                  ? null
                                  : () => _showComingSoon('Telefon raqam'),
                              semanticLabel: 'Telefon raqam orqali kirish',
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.phone_rounded,
                                    size: 22,
                                    color: greyPillInk,
                                  ),
                                  const SizedBox(width: 11),
                                  Flexible(
                                    child: Text(
                                      'TELEFON RAQAM',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.6,
                                        color: greyPillInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 13),
                            Row(
                              children: [
                                Expanded(
                                  child: _SocialPillButton(
                                    key: const Key('social_google_button'),
                                    backgroundColor: greyPillBg,
                                    lipColor: greyPillLip,
                                    onTap:
                                        _googleBusy ? null : _handleGoogleTap,
                                    semanticLabel: 'Google orqali kirish',
                                    child: _googleBusy
                                        ? const SizedBox.square(
                                            dimension: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: Color(0xFF6244ED),
                                            ),
                                          )
                                        : Image.asset(
                                            'assets/google_G.png',
                                            package: 'mathcity_kirish',
                                            width: 24,
                                            height: 24,
                                            fit: BoxFit.contain,
                                            excludeFromSemantics: true,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: _SocialPillButton(
                                    key: const Key('social_apple_button'),
                                    backgroundColor: greyPillBg,
                                    lipColor: greyPillLip,
                                    onTap: _googleBusy
                                        ? null
                                        : () => _showComingSoon('Apple'),
                                    semanticLabel: 'Apple orqali kirish',
                                    child: Icon(
                                      Icons.apple,
                                      size: 28,
                                      color: greyPillInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 14,
                              runSpacing: 4,
                              children: [
                                TextButton(
                                  key: const ValueKey('privacy'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: linkColor,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    minimumSize: const Size(44, 38),
                                  ),
                                  onPressed: () => _access.privacy(context),
                                  child: const Text(
                                    'Maxfiylik siyosati',
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  key: const ValueKey('terms'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: linkColor,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    minimumSize: const Size(44, 38),
                                  ),
                                  onPressed: () => _access.terms(context),
                                  child: const Text(
                                    'Foydalanish shartlari',
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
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
      return _buildSocialEntry(context);
    }

    return ValueListenableBuilder<KirishSpecialFlow?>(
      valueListenable: kirish.specialFlow,
      builder: (context, flow, _) {
        final entry = _buildSocialEntry(context);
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
                  const SizedBox(height: 8),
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
                  const SizedBox(height: 8),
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

        // Keep Stack shape constant so entry state stays mounted cleanly.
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

class _SocialPillButton extends StatelessWidget {
  const _SocialPillButton({
    super.key,
    required this.backgroundColor,
    required this.lipColor,
    required this.onTap,
    required this.semanticLabel,
    required this.child,
  });

  final Color backgroundColor;
  final Color lipColor;
  final VoidCallback? onTap;
  final String semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(28);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      child: Opacity(
        opacity: onTap == null ? 0.65 : 1.0,
        child: Container(
          decoration: BoxDecoration(
            color: lipColor,
            borderRadius: radius,
          ),
          padding: const EdgeInsets.only(bottom: 3.5),
          child: Material(
            color: backgroundColor,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

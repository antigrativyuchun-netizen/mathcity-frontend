import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_service.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../core/widgets/responsive_layout.dart';

/// Password recovery screen supporting BOTH:
/// 1) Requesting a password reset link via `POST /auth/forgot-password`
///    (non-enumerating for email or username).
/// 2) Completing password reset via `POST /auth/reset-password` either from an
///    incoming `mathcity://auth/reset-password` recovery deep link
///    ([recoveryAccessToken]) OR an email + recovery token ([initialEmail]/[initialToken]).
/// Passwords are NEVER trimmed or logged.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.recoveryAccessToken,
    this.initialEmail,
    this.initialToken,
  });

  final String? recoveryAccessToken;
  final String? initialEmail;
  final String? initialToken;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _linkSent = false;
  bool _inResetStep = false;
  bool _isLoading = false;
  bool _showPassword = false;
  bool _showConfirm = false;
  String? _errorMessage;
  String? _successMessage;

  bool get _hasRecoveryAccessToken =>
      widget.recoveryAccessToken != null &&
      widget.recoveryAccessToken!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.trim().isNotEmpty) {
      _emailController.text = widget.initialEmail!.trim();
    }
    if (widget.initialToken != null && widget.initialToken!.trim().isNotEmpty) {
      _tokenController.text = widget.initialToken!.trim();
    }
    if (_hasRecoveryAccessToken || _tokenController.text.isNotEmpty) {
      _inResetStep = true;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRequestReset() async {
    final raw = _emailController.text.trim();
    if (raw.isEmpty) {
      setState(() => _errorMessage = 'Email manzilingizni kiriting.');
      return;
    }
    if (raw.contains('@') &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(raw)) {
      setState(() => _errorMessage =
          'Parolni tiklash uchun hisobga ulangan to‘g‘ri email manzilini kiriting.');
      return;
    }
    if (!raw.contains('@') && !RegExp(r'^[a-zA-Z0-9_.]{3,20}$').hasMatch(raw)) {
      setState(() => _errorMessage =
          'Parolni tiklash uchun hisobga ulangan to‘g‘ri email manzilini kiriting.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final res = await AuthService().requestPasswordReset(
      raw,
      onWarmUpStatus: (statusMsg) {
        if (mounted) setState(() => _errorMessage = statusMsg);
      },
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res['success'] == true) {
      setState(() {
        _linkSent = true;
        _successMessage = res['message']?.toString() ??
            'Agar ushbu email ro‘yxatdan o‘tgan bo‘lsa, parolni tiklash havolasi yuborildi.';
      });
    } else {
      setState(() {
        _errorMessage =
            res['message']?.toString() ?? 'So‘rovni yuborib bo‘lmadi.';
      });
    }
  }

  Future<void> _handleSetNewPassword() async {
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (!_hasRecoveryAccessToken) {
      final email = _emailController.text.trim();
      final token = _tokenController.text.trim();
      if (!email.contains('@')) {
        setState(() => _errorMessage = 'Email manzilingizni kiriting.');
        return;
      }
      if (token.isEmpty) {
        setState(() => _errorMessage = 'Tiklash kodi yoki tokenni kiriting.');
        return;
      }
    }
    if (newPassword.length < 8) {
      setState(
          () => _errorMessage = 'Parol kamida 8 ta belgidan iborat bo‘lsin.');
      return;
    }
    if (newPassword != confirmPassword) {
      setState(() => _errorMessage = 'Parollar bir xil emas.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final res = await AuthService().resetPassword(
      recoveryAccessToken:
          _hasRecoveryAccessToken ? widget.recoveryAccessToken : null,
      emailOrUsername:
          _hasRecoveryAccessToken ? null : _emailController.text.trim(),
      resetToken: _hasRecoveryAccessToken ? null : _tokenController.text.trim(),
      newPassword: newPassword,
      onWarmUpStatus: (statusMsg) {
        if (mounted) setState(() => _errorMessage = statusMsg);
      },
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res['success'] == true) {
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                'Parol muvaffaqiyatli yangilandi. Endi yangi parol bilan kiring.',
          ),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
      _goBackToLogin();
    } else {
      setState(() {
        _errorMessage = res['message']?.toString() ??
            'Parolni yangilab bo‘lmadi. Qayta urinib ko‘ring.';
      });
    }
  }

  void _goBackToLogin() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/login');
      }
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F6FC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Color(0xFF1E1742)),
          onPressed: _goBackToLogin,
        ),
      ),
      body: SafeArea(
        child: ResponsiveAuthCard(
          maxCardWidth: 480,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Center(
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: const BoxDecoration(
                    color: Color(0xFFECE7FD),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: MathCityLogo(
                      size: 88,
                      showText: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                _inResetStep ? 'Yangi parol o‘rnatish' : 'Parolni unutdingizmi?',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E1742),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _inResetStep
                    ? 'Kamida 8 ta belgidan iborat yangi parol kiriting.'
                    : (_linkSent
                        ? 'Pochtangizni tekshiring va havola orqali yangi parol o‘rnating.'
                        : 'Hisobingizga ulangan email manzilini kiriting. Tiklash havolasini yuboramiz.'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF7E79A4),
                ),
              ),
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0C000000),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_errorMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_successMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF6EE7B7)),
                        ),
                        child: Text(
                          _successMessage!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF047857),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (!_inResetStep) ...[
                      const Text(
                        'Email manzili',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E1742),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const Key('forgot_password_email'),
                        controller: _emailController,
                        enabled: !_isLoading,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: const TextStyle(
                            fontSize: 15, color: Color(0xFF1E1742)),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFFAFAFE),
                          prefixIcon: const Icon(Icons.email_outlined,
                              color: Color(0xFF9E9AA8), size: 22),
                          hintText: 'email@namuna.uz',
                          hintStyle: const TextStyle(
                              color: Color(0xFF9E9AA8), fontSize: 14),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                                color: Color(0xFFEAE7F4), width: 1.2),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                                color: Color(0xFFEAE7F4), width: 1.2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          key: const Key('forgot_password_submit'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6C47FF),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18)),
                            elevation: 0,
                          ),
                          onPressed: _isLoading ? null : _handleRequestReset,
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2))
                              : Text(
                                  _linkSent
                                      ? 'Qayta yuborish'
                                      : 'Tiklash havolasini yuborish',
                                  style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                        ),
                      ),
                      if (_linkSent) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: TextButton(
                            key: const Key('forgot_password_open_reset_step'),
                            onPressed: _isLoading
                                ? null
                                : () => setState(() {
                                      _inResetStep = true;
                                      _errorMessage = null;
                                    }),
                            child: const Text(
                              'Tiklash kodini kiritish',
                              style: TextStyle(
                                color: Color(0xFF6C47FF),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ] else ...[
                      if (!_hasRecoveryAccessToken) ...[
                        const Text(
                          'Email manzili',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E1742)),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const Key('reset_password_email'),
                          controller: _emailController,
                          enabled: !_isLoading,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFFFAFAFE),
                            hintText: 'email@namuna.uz',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Tiklash kodi',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E1742)),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const Key('reset_password_token'),
                          controller: _tokenController,
                          enabled: !_isLoading,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFFFAFAFE),
                            hintText: 'Emaildagi tiklash kodi',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      const Text(
                        'Yangi parol',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E1742)),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const Key('reset_password_new'),
                        controller: _newPasswordController,
                        enabled: !_isLoading,
                        obscureText: !_showPassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFFAFAFE),
                          hintText: 'Kamida 8 ta belgi',
                          suffixIcon: IconButton(
                            icon: Icon(_showPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined),
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Yangi parolni tasdiqlang',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E1742)),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const Key('reset_password_confirm'),
                        controller: _confirmPasswordController,
                        enabled: !_isLoading,
                        obscureText: !_showConfirm,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFFAFAFE),
                          hintText: 'Parolni qayta kiriting',
                          suffixIcon: IconButton(
                            icon: Icon(_showConfirm
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined),
                            onPressed: () =>
                                setState(() => _showConfirm = !_showConfirm),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          key: const Key('reset_password_submit'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6C47FF),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18)),
                            elevation: 0,
                          ),
                          onPressed: _isLoading ? null : _handleSetNewPassword,
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2))
                              : const Text(
                                  'Parolni yangilash',
                                  style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GestureDetector(
                onTap: _goBackToLogin,
                child: const Text(
                  'Kirish oynasiga qaytish',
                  style: TextStyle(
                    color: Color(0xFF6C47FF),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

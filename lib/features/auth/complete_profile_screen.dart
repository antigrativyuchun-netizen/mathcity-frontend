import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/custom_button.dart';
import '../../core/widgets/neutral_age_check_dialog.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../core/auth/auth_service.dart';
import '../../shared/providers/student_provider.dart';

class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _usernameController = TextEditingController();
  Timer? _debounceTimer;

  bool _isCheckingUsername = false;
  bool _isUsernameAvailable = false;
  String? _usernameStatusMessage;
  bool _hasCheckedUsername = false;

  // Birth date & region selectors (neutral — no pre-filled age)
  int? _selectedDay;
  int? _selectedMonth;
  int? _selectedYear;
  String _selectedRegion = 'UZ';

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedYear = null;
    _selectedMonth = null;
    _selectedDay = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final student = ref.read(studentProvider).student;
      if (student != null) {
        final parts = student.displayName.trim().split(RegExp(r'\s+'));
        if (parts.isNotEmpty &&
            parts.first.isNotEmpty &&
            parts.first != 'O‘quvchi') {
          _firstNameController.text = parts.first;
          if (parts.length > 1) {
            _lastNameController.text = parts.sublist(1).join(' ');
          }
        }
        final existingUsername = student.username?.trim() ?? '';
        if (existingUsername.isNotEmpty) {
          _usernameController.text = existingUsername;
          _onUsernameChanged(_usernameController.text);
        }
      }
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    _debounceTimer?.cancel();
    final clean = value.trim();

    if (clean.isEmpty) {
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _hasCheckedUsername = false;
        _usernameStatusMessage = null;
      });
      return;
    }

    if (clean.length < 3 || clean.length > 20) {
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _hasCheckedUsername = true;
        _usernameStatusMessage =
            'Foydalanuvchi nomi 3 dan 20 tagacha belgidan iborat bo‘lishi kerak.';
      });
      return;
    }

    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(clean)) {
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _hasCheckedUsername = true;
        _usernameStatusMessage =
            'Faqat lotin harflari, raqamlar va pastki chiziq ruxsat etiladi.';
      });
      return;
    }

    if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _hasCheckedUsername = true;
        _usernameStatusMessage = 'Kamida bitta harf bo‘lishi kerak.';
      });
      return;
    }

    if (clean.contains('@')) {
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = false;
        _hasCheckedUsername = true;
        _usernameStatusMessage =
            'Email manzilini foydalanuvchi nomi sifatida kiritmang.';
      });
      return;
    }

    setState(() {
      _isCheckingUsername = true;
      _hasCheckedUsername = false;
      _usernameStatusMessage = 'Tekshirilmoqda...';
    });

    _debounceTimer = Timer(const Duration(milliseconds: 400), () async {
      final res = await AuthService().checkUsername(clean);
      if (!mounted) return;

      setState(() {
        _isCheckingUsername = false;
        _hasCheckedUsername = true;
        _isUsernameAvailable = res['available'] == true;
        _usernameStatusMessage = res['message'] as String? ??
            (_isUsernameAvailable ? 'Foydalanuvchi nomi bo‘sh!' : 'Band nom.');
      });
    });
  }

  int _maxDaysInMonth(int? year, int? month) {
    if (month == null) return 31;
    if (year == null) {
      return [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1];
    }
    final isLeapYear = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
    final days = [
      31,
      isLeapYear ? 29 : 28,
      31,
      30,
      31,
      30,
      31,
      31,
      30,
      31,
      30,
      31
    ];
    return days[month - 1];
  }

  int? get _calculatedAge {
    if (_selectedYear == null ||
        _selectedMonth == null ||
        _selectedDay == null) {
      return null;
    }
    final now = DateTime.now();
    int age = now.year - _selectedYear!;
    final monthDiff = now.month - _selectedMonth!;
    if (monthDiff < 0 || (monthDiff == 0 && now.day < _selectedDay!)) {
      age--;
    }
    return age;
  }

  bool get _isDateValid {
    if (_selectedYear == null ||
        _selectedMonth == null ||
        _selectedDay == null) {
      return false;
    }
    final maxDays = _maxDaysInMonth(_selectedYear, _selectedMonth);
    if (_selectedDay! > maxDays || _selectedDay! < 1) return false;

    final age = _calculatedAge;
    if (age == null) return false;
    if (age < RegionalConsentPolicy.minAccountAge || age > 120) return false;
    return true;
  }

  bool get _isFormValid {
    if (!_isUsernameAvailable) return false;
    if (!_isDateValid) return false;
    return true;
  }

  Future<void> _handleSubmit() async {
    if (!_isFormValid || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final username = _usernameController.text.trim();
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final result = await ref.read(studentProvider.notifier).completeProfile(
          username: username,
          firstName: firstName.isNotEmpty ? firstName : null,
          lastName: lastName.isNotEmpty ? lastName : null,
          day: _selectedDay!,
          month: _selectedMonth!,
          year: _selectedYear!,
          countryCode: _selectedRegion,
          parentalConsent: false,
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success && result.student != null) {
      context.go('/kids/home');
    } else {
      setState(() {
        _errorMessage = result.errorMessage ??
            'Profilni saqlashda xatolik yuz berdi. Qayta urinib ko‘ring.';
      });
    }
  }

  static const List<String> _uzbekMonths = [
    'Yanvar',
    'Fevral',
    'Mart',
    'Aprel',
    'May',
    'Iyun',
    'Iyul',
    'Avgust',
    'Sentyabr',
    'Oktyabr',
    'Noyabr',
    'Dekabr',
  ];

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    final student = ref.watch(studentProvider).student;
    final age = _calculatedAge;

    return Theme(
      data: AppTheme.lightTheme,
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F4FF),
        body: SafeArea(
          child: ResponsiveAuthCard(
            maxCardWidth: 500,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Hero(
                    tag: 'mathcity_logo',
                    child: Image.asset(
                      'assets/branding/mathcity_m_splash.png',
                      width: 72,
                      height: 72,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Profilni to‘ldiring',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1D1646),
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  student?.email.isNotEmpty == true
                      ? 'Ulangan hisob: ${student!.email}\nIlovaga to‘liq kirish uchun foydalanuvchi nomi va tug‘ilgan sanangizni kiriting.'
                      : 'Ilovaga to‘liq kirish uchun foydalanuvchi nomi va tug‘ilgan sanangizni kiriting.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    color: Color(0xFF7A74A3),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),

                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: const Color(0xFFFCA5A5), width: 1),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            color: Color(0xFFDC2626), size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: Color(0xFFB91C1C),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // 1a. First Name & Last Name Fields
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ism',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1D1646),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            key: const Key('complete_profile_first_name'),
                            controller: _firstNameController,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D1646),
                            ),
                            decoration: _dropdownDecoration('Ismingiz'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Familiya',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1D1646),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            key: const Key('complete_profile_last_name'),
                            controller: _lastNameController,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D1646),
                            ),
                            decoration: _dropdownDecoration('Familiyangiz'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 1b. Username Field
                const Text(
                  'Foydalanuvchi nomi (Username)',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1D1646),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _usernameController,
                  onChanged: _onUsernameChanged,
                  textInputAction: TextInputAction.next,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D1646),
                  ),
                  decoration: InputDecoration(
                    hintText: 'masalan: sarvar_2026',
                    hintStyle: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF94A3B8),
                    ),
                    prefixIcon: const Icon(Icons.alternate_email,
                        color: Color(0xFF6A4CFF), size: 20),
                    suffixIcon: _isCheckingUsername
                        ? const Padding(
                            padding: EdgeInsets.all(12.0),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Color(0xFF6A4CFF)),
                            ),
                          )
                        : _hasCheckedUsername
                            ? Icon(
                                _isUsernameAvailable
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                color: _isUsernameAvailable
                                    ? const Color(0xFF16A34A)
                                    : const Color(0xFFDC2626),
                                size: 20,
                              )
                            : null,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                          color: Color(0xFFCBD5E1), width: 1.5),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: _hasCheckedUsername
                            ? (_isUsernameAvailable
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFDC2626))
                            : const Color(0xFFCBD5E1),
                        width: 1.5,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: Color(0xFF6A4CFF), width: 2),
                    ),
                  ),
                ),
                if (_usernameStatusMessage != null) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      _usernameStatusMessage!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _isCheckingUsername
                            ? const Color(0xFF64748B)
                            : _isUsernameAvailable
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                // 2. Birth Date Selectors (Day, Month, Year)
                const Text(
                  'Tug‘ilgan sana',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1D1646),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    // Day Selector
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<int>(
                        value: _selectedDay,
                        isExpanded: true,
                        dropdownColor: Colors.white,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded,
                            color: Color(0xFF64748B), size: 20),
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1D1646),
                        ),
                        decoration: _dropdownDecoration('Kun'),
                        selectedItemBuilder: (BuildContext context) {
                          return List.generate(
                                  _maxDaysInMonth(
                                      _selectedYear, _selectedMonth),
                                  (i) => i + 1)
                              .map((day) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '$day',
                                      style: const TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1D1646),
                                      ),
                                    ),
                                  ))
                              .toList();
                        },
                        items: List.generate(
                                _maxDaysInMonth(_selectedYear, _selectedMonth),
                                (i) => i + 1)
                            .map((day) => DropdownMenuItem(
                                  value: day,
                                  child: Text(
                                    '$day',
                                    style: const TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1D1646),
                                    ),
                                  ),
                                ))
                            .toList(),
                        onChanged: (val) {
                          setState(() => _selectedDay = val);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Month Selector
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<int>(
                        value: _selectedMonth,
                        isExpanded: true,
                        dropdownColor: Colors.white,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded,
                            color: Color(0xFF64748B), size: 20),
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1D1646),
                        ),
                        decoration: _dropdownDecoration('Oy'),
                        selectedItemBuilder: (BuildContext context) {
                          return List.generate(12, (i) => i + 1)
                              .map((m) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _uzbekMonths[m - 1],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1D1646),
                                      ),
                                    ),
                                  ))
                              .toList();
                        },
                        items: List.generate(12, (i) => i + 1)
                            .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(
                                    _uzbekMonths[m - 1],
                                    style: const TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1D1646),
                                    ),
                                  ),
                                ))
                            .toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedMonth = val;
                            final max = _maxDaysInMonth(_selectedYear, val);
                            if (_selectedDay != null && _selectedDay! > max) {
                              _selectedDay = max;
                            }
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Year Selector
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<int>(
                        value: _selectedYear,
                        isExpanded: true,
                        dropdownColor: Colors.white,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded,
                            color: Color(0xFF64748B), size: 20),
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1D1646),
                        ),
                        decoration: _dropdownDecoration('Yil'),
                        selectedItemBuilder: (BuildContext context) {
                          return List.generate(
                                  currentYear - 6 - (currentYear - 120) + 1,
                                  (i) => currentYear - 6 - i)
                              .map((y) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '$y',
                                      style: const TextStyle(
                                        fontFamily: 'Nunito',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1D1646),
                                      ),
                                    ),
                                  ))
                              .toList();
                        },
                        items: List.generate(
                                currentYear - 6 - (currentYear - 120) + 1,
                                (i) => currentYear - 6 - i)
                            .map((y) => DropdownMenuItem(
                                  value: y,
                                  child: Text(
                                    '$y',
                                    style: const TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1D1646),
                                    ),
                                  ),
                                ))
                            .toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedYear = val;
                            final max = _maxDaysInMonth(val, _selectedMonth);
                            if (_selectedDay != null && _selectedDay! > max) {
                              _selectedDay = max;
                            }
                          });
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('complete_profile_region'),
                  value: _selectedRegion,
                  isExpanded: true,
                  dropdownColor: Colors.white,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D1646),
                  ),
                  decoration: _dropdownDecoration('Hudud / Mamlakat'),
                  items: RegionalConsentPolicy.regions
                      .map((r) => DropdownMenuItem(
                            value: r.code,
                            child: Text(r.label),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedRegion = val);
                  },
                ),

                // Age Indicator Badge
                if (age != null) ...[
                  const SizedBox(height: 10),
                  Builder(builder: (_) {
                    final minConsent =
                        RegionalConsentPolicy.consentAgeFor(_selectedRegion);
                    final needsConsent = age >= 6 && age < minConsent;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: age < 6 || age > 120
                            ? const Color(0xFFFEF2F2)
                            : needsConsent
                                ? const Color(0xFFFFFBEB)
                                : const Color(0xFFEDE9FE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            age < 6 || age > 120
                                ? Icons.warning_amber_rounded
                                : needsConsent
                                    ? Icons.shield_outlined
                                    : Icons.cake_outlined,
                            size: 20,
                            color: age < 6 || age > 120
                                ? const Color(0xFFDC2626)
                                : needsConsent
                                    ? const Color(0xFFD97706)
                                    : const Color(0xFF6A4CFF),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              age < 6 || age > 120
                                  ? 'Yoshingiz 6 dan kichik yoki 120 dan katta bo‘lmasligi kerak.'
                                  : needsConsent
                                      ? 'Yoshingiz: $age yosh • Hududingiz ($minConsent+) bo‘yicha AI Ustoz va media uchun ota-ona roziligi tasdiqlanishi talab etiladi. Hozircha Mehmon rejimidan foydalanishingiz mumkin.'
                                      : 'Yoshingiz: $age yosh • ${age <= 12 ? 'Bolalar rejimi (Kids)' : (age <= 17 ? 'O‘smirlar rejimi (Teen)' : 'Kattalar / Umumiy rejim')}',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: age < 6 || age > 120
                                    ? const Color(0xFFDC2626)
                                    : needsConsent
                                        ? const Color(0xFF92400E)
                                        : const Color(0xFF5B21B6),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],

                const SizedBox(height: 28),

                // Continue Button
                CustomButton(
                  text: 'Davom etish',
                  isLoading: _isSubmitting,
                  onPressed: () {
                    if (!_isFormValid) {
                      final u = _usernameController.text.trim();
                      if (u.isEmpty) {
                        setState(() => _errorMessage =
                            'Iltimos, foydalanuvchi nomini kiriting.');
                      } else if (_isCheckingUsername) {
                        setState(() => _errorMessage =
                            'Foydalanuvchi nomi tekshirilmoqda, iltimos kuting.');
                      } else if (!_isUsernameAvailable) {
                        setState(() => _errorMessage = _usernameStatusMessage ??
                            'Foydalanuvchi nomi yaroqsiz yoki band.');
                      } else if (!_isDateValid) {
                        setState(() => _errorMessage =
                            'Tug‘ilgan sanangizni to‘g‘ri tanlang.');
                      }
                      return;
                    }
                    _handleSubmit();
                  },
                  backgroundColor: const Color(0xFF6A4CFF),
                  textColor: Colors.white,
                  height: 52,
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _dropdownDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        fontFamily: 'Nunito',
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Color(0xFF334155),
      ),
      floatingLabelStyle: const TextStyle(
        fontFamily: 'Nunito',
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: Color(0xFF6A4CFF),
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF6A4CFF), width: 2),
      ),
    );
  }
}

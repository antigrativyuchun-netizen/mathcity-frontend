import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/privacy/consent_policy.dart';
import '../../core/storage/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../shared/providers/student_provider.dart';

/// Neutral pre-auth age & region gate shown BEFORE collecting email,
/// Google Sign-In, Apple Sign-In, or any other personal data.
///
/// Users aged 6–12 (and minors below their region's digital consent age) enter
/// offline/local-only Kids Guest Mode with zero PII transmission.
class AgeGateScreen extends ConsumerStatefulWidget {
  const AgeGateScreen({super.key});

  @override
  ConsumerState<AgeGateScreen> createState() => _AgeGateScreenState();
}

class _AgeGateScreenState extends ConsumerState<AgeGateScreen> {
  int? _day;
  int? _month;
  int? _year;
  String _regionCode = 'OTHER';
  String? _error;
  bool _isSubmitting = false;

  static const List<String> _months = [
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

  Future<void> _continue() async {
    if (_isSubmitting) return;
    if (_day == null || _month == null || _year == null) {
      setState(() => _error = 'Iltimos, tug‘ilgan sanangizni tanlang.');
      return;
    }

    final dob = DateTime(_year!, _month!, _day!);
    if (dob.year != _year || dob.month != _month || dob.day != _day) {
      setState(() => _error = 'Iltimos, haqiqiy sanani tanlang.');
      return;
    }

    final age = ConsentPolicy.calculateAge(dob);
    if (age < ConsentPolicy.minAppAge || age > ConsentPolicy.maxAppAge) {
      setState(() => _error = null);
      context.go('/access-denied');
      return;
    }

    setState(() {
      _error = null;
      _isSubmitting = true;
    });

    final useGuestMode = ConsentPolicy.requiresGuestModeWithoutVpc(
      age: age,
      countryCode: _regionCode,
    );

    if (useGuestMode) {
      // Strictly local Kids Guest Mode: zero server requests, zero PII collected.
      ApiClient.setKidsGuestMode(true);
      await ref.read(studentProvider.notifier).enterKidsGuestMode(
            age: age,
            countryCode: _regionCode,
          );
      if (!mounted) return;
      context.go('/kids/home');
      return;
    }

    // Above regional digital age of consent: proceed to standard auth screen.
    ApiClient.setKidsGuestMode(false);
    await StorageService.saveAgeGateOutcome(
      isGuest: false,
      countryCode: _regionCode,
      consentAge: ConsentPolicy.consentAgeForRegion(_regionCode),
    );
    if (!mounted) return;
    context.go('/welcome');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);
    final currentYear = DateTime.now().year;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NewYearBackground(
        isDark: isDark,
        seasonalOverride: true,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xE615192B)
                        : const Color(0xF5FFFFFF),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : const Color(0xFFE2E8F0),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: MathCityLogo(
                          size: 68,
                          showText: false,
                          seasonalOverride: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Xush kelibsiz!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Qulay va xavfsiz o‘quv rejimini tanlash uchun tug‘ilgan sanangiz hamda hududingizni kiriting. Ushbu ma’lumot serverga yuborilmaydi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 13.5,
                          height: 1.45,
                          color: colors.muted,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'Tug‘ilgan sana',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<int>(
                              key: const Key('age_gate_day'),
                              value: _day,
                              isExpanded: true,
                              hint: const Text('Kun'),
                              decoration: _fieldDecoration(),
                              items: List.generate(31, (i) => i + 1)
                                  .map((d) => DropdownMenuItem(
                                      value: d, child: Text('$d')))
                                  .toList(),
                              onChanged: (v) => setState(() => _day = v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<int>(
                              key: const Key('age_gate_month'),
                              value: _month,
                              isExpanded: true,
                              hint: const Text('Oy'),
                              decoration: _fieldDecoration(),
                              items: _months
                                  .asMap()
                                  .entries
                                  .map((e) => DropdownMenuItem(
                                      value: e.key + 1, child: Text(e.value)))
                                  .toList(),
                              onChanged: (v) => setState(() => _month = v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<int>(
                              key: const Key('age_gate_year'),
                              value: _year,
                              isExpanded: true,
                              hint: const Text('Yil'),
                              decoration: _fieldDecoration(),
                              items: List.generate(
                                ConsentPolicy.maxAppAge -
                                    ConsentPolicy.minAppAge +
                                    1,
                                (i) =>
                                    currentYear - ConsentPolicy.minAppAge - i,
                              )
                                  .map((y) => DropdownMenuItem(
                                      value: y, child: Text('$y')))
                                  .toList(),
                              onChanged: (v) => setState(() => _year = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Mamlakat / Hudud',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        key: const Key('age_gate_region'),
                        value: _regionCode,
                        isExpanded: true,
                        decoration: _fieldDecoration(),
                        items: ConsentPolicy.supportedRegions
                            .map((r) => DropdownMenuItem(
                                  value: r.code,
                                  child: Text(r.label),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _regionCode = v);
                        },
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB91C1C),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          key: const Key('age_gate_continue'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6A4CFF),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: _isSubmitting ? null : _continue,
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Davom etish',
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '6 yoshdan boshlab barcha foydalanuvchilar uchun. Shaxsiy ma’lumotlar roziliksiz yig‘ilmaydi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 11.5,
                          color: colors.muted,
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

  InputDecoration _fieldDecoration() {
    return InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }
}

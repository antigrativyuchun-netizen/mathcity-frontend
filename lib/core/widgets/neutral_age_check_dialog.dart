import 'package:flutter/material.dart';

/// Regional digital age of consent table (conservative defaults).
///
/// NOTE: Technical helper only — does not substitute for legal advice or
/// an FTC/GDPR-approved external Verifiable Parental Consent (VPC) provider.
class RegionalConsentPolicy {
  RegionalConsentPolicy._();

  static const int minAppAge = 6;
  static const int maxAppAge = 120;

  static const List<({String code, String label, int consentAge})> regions = [
    (code: 'UZ', label: 'O‘zbekiston (UZ)', consentAge: 16),
    (code: 'KZ', label: 'Qozog‘iston (KZ)', consentAge: 16),
    (code: 'US', label: 'AQSh (US)', consentAge: 13),
    (code: 'GB', label: 'Buyuk Britaniya (GB)', consentAge: 13),
    (code: 'ES', label: 'Ispaniya (ES)', consentAge: 14),
    (code: 'IT', label: 'Italiya (IT)', consentAge: 14),
    (code: 'AT', label: 'Avstriya (AT)', consentAge: 14),
    (code: 'FR', label: 'Fransiya (FR)', consentAge: 15),
    (code: 'CZ', label: 'Chexiya (CZ)', consentAge: 15),
    (code: 'DE', label: 'Germaniya (DE)', consentAge: 16),
    (code: 'NL', label: 'Niderlandiya (NL)', consentAge: 16),
    (code: 'PL', label: 'Polsha (PL)', consentAge: 16),
    (code: 'OTHER', label: 'Boshqa mamlakat / Hudud', consentAge: 16),
  ];

  static int consentAgeFor(String code) {
    final upper = code.trim().toUpperCase();
    for (final r in regions) {
      if (r.code == upper) return r.consentAge;
    }
    return 16;
  }

  static int calculateAge(DateTime dob, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    int age = ref.year - dob.year;
    if (ref.month < dob.month || (ref.month == dob.month && ref.day < dob.day)) {
      age--;
    }
    return age;
  }

  static bool requiresParentalConsent({
    required int age,
    required String countryCode,
  }) {
    return age < consentAgeFor(countryCode);
  }
}

enum AgeCheckOutcome {
  /// User is at or above regional digital age of consent; may continue to auth.
  allowedForAccount,

  /// User is below regional consent age; route to local-only Guest Mode.
  useGuestMode,

  /// Cancelled / dismissed without collecting any data.
  cancelled,
}

class AgeCheckResult {
  final AgeCheckOutcome outcome;
  final DateTime? dateOfBirth;
  final String? countryCode;

  const AgeCheckResult({
    required this.outcome,
    this.dateOfBirth,
    this.countryCode,
  });
}

/// Compact, neutral pre-account age & region verification dialog shown
/// immediately BEFORE Google Sign-In or account registration.
///
/// Design principles:
/// - No pre-filled birth date.
/// - Does NOT store or transmit birth date / region to any server.
/// - Does NOT coach minors to enter an inaccurate age.
/// - Fails closed when age < regional digital age of consent (no external
///   VPC provider is integrated yet) and offers zero-PII Guest Mode.
class NeutralAgeCheckDialog extends StatefulWidget {
  final String actionLabel;

  const NeutralAgeCheckDialog({
    super.key,
    required this.actionLabel,
  });

  static Future<AgeCheckOutcome> show(
    BuildContext context, {
    String actionLabel = 'Hisob yaratish',
  }) async {
    final res = await showWithResult(context, actionLabel: actionLabel);
    return res.outcome;
  }

  static Future<AgeCheckResult> showWithResult(
    BuildContext context, {
    String actionLabel = 'Hisob yaratish',
  }) async {
    final res = await showDialog<AgeCheckResult>(
      context: context,
      barrierDismissible: true,
      builder: (_) => NeutralAgeCheckDialog(actionLabel: actionLabel),
    );
    return res ?? const AgeCheckResult(outcome: AgeCheckOutcome.cancelled);
  }

  @override
  State<NeutralAgeCheckDialog> createState() => _NeutralAgeCheckDialogState();
}

class _NeutralAgeCheckDialogState extends State<NeutralAgeCheckDialog> {
  int? _day;
  int? _month;
  int? _year;
  String _regionCode = 'OTHER';
  String? _message;
  bool _needsGuestFallback = false;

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

  void _verify() {
    if (_day == null || _month == null || _year == null) {
      setState(() {
        _needsGuestFallback = false;
        _message = 'Iltimos, tug‘ilgan sanangizni to‘liq tanlang.';
      });
      return;
    }

    final dob = DateTime(_year!, _month!, _day!);
    if (dob.year != _year || dob.month != _month || dob.day != _day) {
      setState(() {
        _needsGuestFallback = false;
        _message = 'Iltimos, haqiqiy sanani tanlang.';
      });
      return;
    }

    final age = RegionalConsentPolicy.calculateAge(dob);
    if (age < RegionalConsentPolicy.minAppAge ||
        age > RegionalConsentPolicy.maxAppAge) {
      setState(() {
        _needsGuestFallback = false;
        _message =
            'MathCity AI ${RegionalConsentPolicy.minAppAge}–${RegionalConsentPolicy.maxAppAge} yoshdagi foydalanuvchilar uchun mo‘ljallangan.';
      });
      return;
    }

    if (RegionalConsentPolicy.requiresParentalConsent(
      age: age,
      countryCode: _regionCode,
    )) {
      final minConsent = RegionalConsentPolicy.consentAgeFor(_regionCode);
      setState(() {
        _needsGuestFallback = true;
        _message =
            'Sizning hududingizda ($minConsent+ yosh) hisob yaratish uchun tasdiqlangan ota-ona roziligi talab qilinadi. Hozircha shaxsiy ma’lumot yig‘maydigan Mehmon rejimida barcha xavfsiz darslar, testlar va o‘yinlardan bepul foydalanishingiz mumkin.';
      });
      return;
    }

    Navigator.of(context).pop(
      AgeCheckResult(
        outcome: AgeCheckOutcome.allowedForAccount,
        dateOfBirth: dob,
        countryCode: _regionCode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 14, 0),
      contentPadding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      title: Row(
        children: [
          const Icon(Icons.verified_user_outlined,
              color: Color(0xFF6A4CFF), size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.actionLabel,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: () =>
                Navigator.of(context).pop(
                  const AgeCheckResult(outcome: AgeCheckOutcome.cancelled),
                ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Davom etishdan oldin tug‘ilgan sanangiz va hududingizni tanlang. Bu ma’lumot serverga yuborilmaydi.',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13,
                height: 1.38,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    key: const Key('age_check_day'),
                    value: _day,
                    isExpanded: true,
                    hint: const Text('Kun'),
                    decoration: _dec(),
                    items: List.generate(31, (i) => i + 1)
                        .map((d) =>
                            DropdownMenuItem(value: d, child: Text('$d')))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _day = v;
                      _message = null;
                      _needsGuestFallback = false;
                    }),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<int>(
                    key: const Key('age_check_month'),
                    value: _month,
                    isExpanded: true,
                    hint: const Text('Oy'),
                    decoration: _dec(),
                    items: _months
                        .asMap()
                        .entries
                        .map((e) => DropdownMenuItem(
                            value: e.key + 1, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _month = v;
                      _message = null;
                      _needsGuestFallback = false;
                    }),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<int>(
                    key: const Key('age_check_year'),
                    value: _year,
                    isExpanded: true,
                    hint: const Text('Yil'),
                    decoration: _dec(),
                    items: List.generate(
                      RegionalConsentPolicy.maxAppAge -
                          RegionalConsentPolicy.minAppAge +
                          1,
                      (i) => currentYear - RegionalConsentPolicy.minAppAge - i,
                    )
                        .map((y) =>
                            DropdownMenuItem(value: y, child: Text('$y')))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _year = v;
                      _message = null;
                      _needsGuestFallback = false;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              key: const Key('age_check_region'),
              value: _regionCode,
              isExpanded: true,
              decoration: _dec(),
              items: RegionalConsentPolicy.regions
                  .map((r) =>
                      DropdownMenuItem(value: r.code, child: Text(r.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    _regionCode = v;
                    _message = null;
                    _needsGuestFallback = false;
                  });
                }
              },
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _needsGuestFallback
                      ? const Color(0xFFFFFBEB)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _needsGuestFallback
                        ? const Color(0xFFFCD34D)
                        : const Color(0xFFFCA5A5),
                  ),
                ),
                child: Text(
                  _message!,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12.5,
                    height: 1.38,
                    fontWeight: FontWeight.w700,
                    color: _needsGuestFallback
                        ? const Color(0xFF92400E)
                        : const Color(0xFFB91C1C),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (_needsGuestFallback)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('age_check_guest_button'),
              icon: const Icon(Icons.explore_outlined, size: 18),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () =>
                  Navigator.of(context).pop(
                    const AgeCheckResult(outcome: AgeCheckOutcome.useGuestMode),
                  ),
              label: const Text(
                'Hisobsiz davom etish',
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          )
        else
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              key: const Key('age_check_continue'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6A4CFF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _verify,
              child: const Text(
                'Davom etish',
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }

  InputDecoration _dec() => InputDecoration(
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );
}

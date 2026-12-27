import 'dart:async';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';

/// Minimum cloud account creation age & regional digital consent policy.
///
/// Product & compliance rule:
/// - Cloud accounts (Google & Email) require minimum age **16** across all regions.
/// - Use a higher product floor where guardian consent is not implemented.
/// - Under-16 users are NEVER auto-redirected into Guest Mode; they see an
///   honest Uzbek notice and may voluntarily tap the optional Guest Mode button.
class RegionalConsentPolicy {
  RegionalConsentPolicy._();

  static const int minAppAge = 6;
  static const int minAccountAge = 16;
  static const int maxAppAge = 120;

  static const String underAgeMessage =
      'Bulutli hisob 16+ (O‘zbekistonda 18+) foydalanuvchilar uchun ochiq. Barcha 411 dars, mashq, o‘yin va oflayn Ustoz AI mehmon rejimida bepul ishlaydi!';

  static const String underAgeAccountOnlyMessage =
      'Kechirasiz, yoshingiz hisob yaratish uchun yetarli emas. MathCity AI hisobi 16+ (O‘zbekistonda 18+) foydalanuvchilar uchun mo‘ljallangan.';

  static const List<({String code, String label, int consentAge})> regions = [
    (code: 'UZ', label: 'O‘zbekiston (UZ)', consentAge: 18),
    (code: 'KZ', label: 'Qozog‘iston (KZ)', consentAge: 18),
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
    (code: 'OTHER', label: 'Boshqa mamlakat / Hudud', consentAge: 18),
  ];

  /// Regional product threshold. Unreviewed regions default to the higher floor.
  static int statutoryConsentAgeFor(String code) {
    final upper = code.trim().toUpperCase();
    for (final r in regions) {
      if (r.code == upper) return r.consentAge;
    }
    return 18;
  }

  /// Effective minimum age required to create a MathCity AI cloud account (always >= 16).
  static int consentAgeFor(String code) {
    return math.max(minAccountAge, statutoryConsentAgeFor(code));
  }

  static int daysInMonth(int? year, int? month) {
    if (month == null) return 31;
    if (month == 2) {
      if (year == null) return 29;
      final isLeap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
      return isLeap ? 29 : 28;
    }
    const table = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return table[(month - 1).clamp(0, 11)];
  }

  static int calculateAge(DateTime dob, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    int age = ref.year - dob.year;
    if (ref.month < dob.month || (ref.month == dob.month && ref.day < dob.day)) {
      age--;
    }
    return age;
  }

  /// A DOB is a civil date. UTC conversion can move local midnight to yesterday.
  static String calendarDate(DateTime dob) =>
      DateTime.utc(dob.year, dob.month, dob.day).toIso8601String().split('T').first;

  static bool allowsAccount(DateTime? dob, String? countryCode, {DateTime? now}) {
    if (dob == null || countryCode == null || countryCode.trim().isEmpty) {
      return false;
    }
    final age = calculateAge(dob, now: now);
    return age >= consentAgeFor(countryCode) && age <= maxAppAge;
  }

  static bool requiresParentalConsent({
    required int age,
    required String countryCode,
  }) {
    return age < consentAgeFor(countryCode);
  }
}

enum AgeCheckOutcome {
  /// User is 16+ (and meets regional age threshold); may continue to auth.
  allowedForAccount,

  /// User explicitly tapped the optional "Mehmon sifatida davom etish" button.
  useGuestMode,

  /// Cancelled / dismissed without collecting any data or entering Guest Mode.
  cancelled,
}

class AgeCheckResult {
  bool get allowsAccount =>
      outcome == AgeCheckOutcome.allowedForAccount &&
      RegionalConsentPolicy.allowsAccount(dateOfBirth, countryCode);

  final AgeCheckOutcome outcome;
  final DateTime? dateOfBirth;
  final String? countryCode;

  const AgeCheckResult({
    required this.outcome,
    this.dateOfBirth,
    this.countryCode,
  });
}

/// Modern, neutral, responsive Day/Month/Year picker row reusable across
/// pre-account age verification, registration, and profile completion.
class ModernBirthDatePicker extends StatelessWidget {
  final int? day;
  final int? month;
  final int? year;
  final ValueChanged<int?> onDayChanged;
  final ValueChanged<int?> onMonthChanged;
  final ValueChanged<int?> onYearChanged;
  final Key? dayKey;
  final Key? monthKey;
  final Key? yearKey;

  const ModernBirthDatePicker({
    super.key,
    required this.day,
    required this.month,
    required this.year,
    required this.onDayChanged,
    required this.onMonthChanged,
    required this.onYearChanged,
    this.dayKey,
    this.monthKey,
    this.yearKey,
  });

  static const List<String> months = [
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final maxDays = RegionalConsentPolicy.daysInMonth(year, month);
    final safeDay = (day != null && day! <= maxDays) ? day : null;

    // Never allow future dates: if selected year == current year, cap months & days.
    final maxMonth = (year == now.year) ? now.month : 12;
    final effectiveMaxDays =
        (year == now.year && month == now.month) ? now.day : maxDays;
    final safeMonth = (month != null && month! <= maxMonth) ? month : null;
    final finalSafeDay =
        (safeDay != null && safeDay <= effectiveMaxDays) ? safeDay : null;

    final years = List.generate(
      RegionalConsentPolicy.maxAppAge + 1,
      (i) => now.year - i,
    );

    final fieldFill = isDark ? const Color(0xFF1F1B3A) : const Color(0xFFF6F5FF);
    final borderColor =
        isDark ? const Color(0xFF393262) : const Color(0xFFE0DCFA);
    final textColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1D1646);
    final hintColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF7C779A);
    final dropdownBg = isDark ? const Color(0xFF1B1733) : Colors.white;

    InputDecoration dec(String label) => InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: hintColor,
          ),
          floatingLabelStyle: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF6A4CFF),
          ),
          filled: true,
          fillColor: fieldFill,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: borderColor, width: 1.4),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: borderColor, width: 1.4),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF6A4CFF), width: 2),
          ),
        );

    final textStyle = TextStyle(
      fontFamily: 'Nunito',
      fontSize: 14,
      fontWeight: FontWeight.w800,
      color: textColor,
    );

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: DropdownButtonFormField<int>(
            key: dayKey,
            value: finalSafeDay,
            isExpanded: true,
            menuMaxHeight: 280,
            dropdownColor: dropdownBg,
            style: textStyle,
            icon: Icon(Icons.keyboard_arrow_down_rounded,
                size: 18, color: hintColor),
            hint: null,
            decoration: dec('Kun'),
            items: List.generate(effectiveMaxDays, (i) => i + 1)
                .map((d) => DropdownMenuItem(value: d, child: Text('$d')))
                .toList(),
            onChanged: onDayChanged,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<int>(
            key: monthKey,
            value: safeMonth,
            isExpanded: true,
            menuMaxHeight: 280,
            dropdownColor: dropdownBg,
            style: textStyle,
            icon: Icon(Icons.keyboard_arrow_down_rounded,
                size: 18, color: hintColor),
            hint: null,
            decoration: dec('Oy'),
            items: List.generate(maxMonth, (i) => i + 1)
                .map(
                  (m) => DropdownMenuItem(
                    value: m,
                    child: Text(
                      months[m - 1],
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              onMonthChanged(v);
              final newMax = (year == now.year && v == now.month)
                  ? now.day
                  : RegionalConsentPolicy.daysInMonth(year, v);
              if (day != null && day! > newMax) {
                onDayChanged(null);
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<int>(
            key: yearKey,
            value: year,
            isExpanded: true,
            menuMaxHeight: 280,
            dropdownColor: dropdownBg,
            style: textStyle,
            icon: Icon(Icons.keyboard_arrow_down_rounded,
                size: 18, color: hintColor),
            hint: null,
            decoration: dec('Yil'),
            items: years
                .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                .toList(),
            onChanged: (v) {
              onYearChanged(v);
              if (v == now.year && month != null && month! > now.month) {
                onMonthChanged(null);
              }
              final effMonth = (v == now.year && month != null && month! > now.month)
                  ? now.month
                  : month;
              final newMax = (v == now.year && effMonth == now.month)
                  ? now.day
                  : RegionalConsentPolicy.daysInMonth(v, effMonth);
              if (day != null && day! > newMax) {
                onDayChanged(null);
              }
            },
          ),
        ),
      ],
    );
  }
}

/// An eligible date lives only during the sign-in flow. A refusal keeps only
/// a local, expiring cooldown. It never stores a child's age, DOB or country.
class AccountAccess {
  AccountAccess._();

  static const _retryAfterKey = 'account_retry_after_v1';
  static int _retryAfter = 0;
  static AgeCheckResult? _selection;
  static bool _signedIn = false;
  static AgeCheckResult? get selection => _selection;
  static bool get signedIn => _signedIn;
  static bool get eligible => _signedIn || (_selection?.allowsAccount ?? false);
  static bool get blocked => _retryAfter > DateTime.now().millisecondsSinceEpoch;

  static Future<void> restoreCooldown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _retryAfter = math.max(_retryAfter, prefs.getInt(_retryAfterKey) ?? 0);
      if (!blocked && prefs.containsKey(_retryAfterKey)) {
        await prefs.remove(_retryAfterKey);
      }
    } catch (_) {
      // Fail closed if the local age decision cannot be checked.
      _retryAfter = DateTime.now().add(const Duration(hours: 24)).millisecondsSinceEpoch;
    }
  }

  static void accept(AgeCheckResult selection) {
    if (!blocked && selection.allowsAccount) _selection = selection;
  }

  static bool get profilePending => _signedIn && _selection != null;

  static void authenticated({bool profileCompleted = true}) {
    if (!eligible || blocked) return;
    _signedIn = true;
    if (profileCompleted) _selection = null;
  }

  /// Clears any previously stored local age-check cooldown so direct Google
  /// Sign-In is never blocked by an old cached timestamp.
  static Future<void> clearCooldown() async {
    _retryAfter = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_retryAfterKey)) {
        await prefs.remove(_retryAfterKey);
      }
    } catch (_) {
      // Ignore storage errors when clearing cooldown.
    }
  }

  /// Marks the session authenticated directly via verified OAuth or a valid
  /// server-verified stored session without requiring a client DOB dialog.
  static void markDirectAuthenticated({bool profileCompleted = true}) {
    _retryAfter = 0;
    _signedIn = true;
    if (profileCompleted) _selection = null;
  }

  static void close() {
    _selection = null;
    _signedIn = false;
  }

  static Future<void> decline() async {
    close();
    _retryAfter = DateTime.now().add(const Duration(hours: 24)).millisecondsSinceEpoch;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_retryAfterKey, _retryAfter);
    } catch (_) {
      // A storage failure must never reopen the form in this process.
    }
  }
}

class NeutralAgeCheckDialog extends StatefulWidget {
  final String actionLabel;
  final bool allowGuestAction;

  const NeutralAgeCheckDialog({
    super.key,
    required this.actionLabel,
    this.allowGuestAction = true,
  });

  static Future<AgeCheckOutcome> show(
    BuildContext context, {
    String actionLabel = 'Hisob yaratish',
    bool allowGuestAction = true,
  }) async {
    final res = await showWithResult(
      context,
      actionLabel: actionLabel,
      allowGuestAction: allowGuestAction,
    );
    return res.outcome;
  }

  static Future<AgeCheckResult> showWithResult(
    BuildContext context, {
    String actionLabel = 'Hisob yaratish',
    bool allowGuestAction = true,
  }) async {
    final res = await showDialog<AgeCheckResult>(
      context: context,
      barrierDismissible: true,
      builder: (_) => NeutralAgeCheckDialog(
        actionLabel: actionLabel,
        allowGuestAction: allowGuestAction,
      ),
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
  String _regionCode = 'UZ';
  String? _message;
  bool _isUnderAgeBlocked = AccountAccess.blocked;

  String get _underAgeCopy => widget.allowGuestAction
      ? RegionalConsentPolicy.underAgeMessage
      : RegionalConsentPolicy.underAgeAccountOnlyMessage;

  @override
  void initState() {
    super.initState();
    if (_isUnderAgeBlocked) _message = _underAgeCopy;
  }

  void _verify() {
    if (_day == null || _month == null || _year == null) {
      setState(() {
        _isUnderAgeBlocked = false;
        _message = 'Iltimos, tug‘ilgan sanangizni to‘liq tanlang.';
      });
      return;
    }

    final dob = DateTime(_year!, _month!, _day!);
    final now = DateTime.now();
    if (dob.year != _year ||
        dob.month != _month ||
        dob.day != _day ||
        dob.isAfter(DateTime(now.year, now.month, now.day))) {
      setState(() {
        _isUnderAgeBlocked = false;
        _message = 'Iltimos, haqiqiy tug‘ilgan sanani tanlang.';
      });
      return;
    }

    final age = RegionalConsentPolicy.calculateAge(dob, now: now);
    if (age > RegionalConsentPolicy.maxAppAge) {
      setState(() {
        _isUnderAgeBlocked = false;
        _message = 'Iltimos, haqiqiy tug‘ilgan yilni tanlang.';
      });
      return;
    }

    if (RegionalConsentPolicy.requiresParentalConsent(
      age: age,
      countryCode: _regionCode,
    )) {
      unawaited(AccountAccess.decline());
      setState(() {
        _day = _month = _year = null;
        _isUnderAgeBlocked = true;
        _message = _underAgeCopy;
      });
      return;
    }

    final result = AgeCheckResult(
      outcome: AgeCheckOutcome.allowedForAccount,
      dateOfBirth: dob,
      countryCode: _regionCode,
    );
    AccountAccess.accept(result);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF17132E) : Colors.white;
    final titleColor = isDark ? Colors.white : const Color(0xFF1D1646);
    final mutedColor =
        isDark ? const Color(0xFFA5B4FC) : const Color(0xFF64748B);
    final fieldFill = isDark ? const Color(0xFF1F1B3A) : const Color(0xFFF6F5FF);
    final borderColor =
        isDark ? const Color(0xFF393262) : const Color(0xFFE0DCFA);

    return Dialog(
      backgroundColor: bg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF6A4CFF).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.cake_outlined,
                      color: Color(0xFF6A4CFF),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.actionLabel,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: titleColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: mutedColor),
                    onPressed: () => Navigator.of(context).pop(
                      const AgeCheckResult(outcome: AgeCheckOutcome.cancelled),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!_isUnderAgeBlocked) ...[
              Text(
                'Tug‘ilgan sanangiz va yashash hududingizni tanlang. Tekshiruv qurilmangizda bajariladi.',
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 13,
                  height: 1.4,
                  color: mutedColor,
                ),
              ),
              const SizedBox(height: 16),
              ModernBirthDatePicker(
                dayKey: const Key('age_check_day'),
                monthKey: const Key('age_check_month'),
                yearKey: const Key('age_check_year'),
                day: _day,
                month: _month,
                year: _year,
                onDayChanged: (v) => setState(() {
                  _day = v;
                  _message = null;
                  _isUnderAgeBlocked = false;
                }),
                onMonthChanged: (v) => setState(() {
                  _month = v;
                  _message = null;
                  _isUnderAgeBlocked = false;
                }),
                onYearChanged: (v) => setState(() {
                  _year = v;
                  _message = null;
                  _isUnderAgeBlocked = false;
                }),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('age_check_region'),
                value: _regionCode,
                isExpanded: true,
                dropdownColor: bg,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
                decoration: InputDecoration(
                  labelText: 'Hudud / Mamlakat',
                  labelStyle: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: mutedColor,
                  ),
                  filled: true,
                  fillColor: fieldFill,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderColor, width: 1.4),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderColor, width: 1.4),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: Color(0xFF6A4CFF), width: 2),
                  ),
                ),
                items: RegionalConsentPolicy.regions
                    .map((r) => DropdownMenuItem(
                          value: r.code,
                          child: Text(r.label),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _regionCode = v;
                      _message = null;
                      _isUnderAgeBlocked = false;
                    });
                  }
                },
              ),
              ],
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: _message == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF3B1D24)
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF991B1B)
                                  : const Color(0xFFFCA5A5),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                color: Color(0xFFDC2626),
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _message!,
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 12.8,
                                    height: 1.4,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? const Color(0xFFFECACA)
                                        : const Color(0xFFB91C1C),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  key: const Key('age_check_continue'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6A4CFF),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isUnderAgeBlocked
                      ? () => Navigator.of(context).pop(
                            const AgeCheckResult(
                                outcome: AgeCheckOutcome.cancelled),
                          )
                      : _verify,
                  child: Text(
                    _isUnderAgeBlocked ? 'Yopish' : 'Davom etish',
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (_isUnderAgeBlocked && widget.allowGuestAction) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    key: const Key('age_check_guest_button'),
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark
                          ? const Color(0xFFC4B5FD)
                          : const Color(0xFF6A4CFF),
                      side: BorderSide(
                        color: const Color(0xFF6A4CFF).withValues(alpha: 0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(
                      const AgeCheckResult(
                          outcome: AgeCheckOutcome.useGuestMode),
                    ),
                    label: const Text(
                      'Mehmon sifatida boshlash',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

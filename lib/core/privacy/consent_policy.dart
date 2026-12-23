/// Regional digital age-of-consent policy for COPPA, GDPR Art. 8, UK GDPR,
/// and conservative global defaults.
///
/// NOTE: These thresholds reflect a technical policy configuration and are NOT
/// a substitute for formal legal advice in each target jurisdiction.
class ConsentPolicy {
  ConsentPolicy._();

  static const int minAppAge = 6;
  static const int maxAppAge = 120;

  /// Conservative fail-closed default when country is unknown or unlisted.
  static const int defaultDigitalConsentAge = 16;

  static const Map<String, int> regionalConsentAges = {
    // COPPA (United States)
    'US': 13,
    // UK GDPR
    'GB': 13,
    // EU / EEA GDPR Art. 8 member states
    'BE': 13,
    'DK': 13,
    'EE': 13,
    'FI': 13,
    'LV': 13,
    'MT': 13,
    'PT': 13,
    'SE': 13,
    'AT': 14,
    'BG': 14,
    'CY': 14,
    'ES': 14,
    'IT': 14,
    'LT': 14,
    'CZ': 15,
    'FR': 15,
    'GR': 15,
    'SI': 16,
    'DE': 16,
    'HR': 16,
    'HU': 16,
    'IE': 16,
    'LU': 16,
    'NL': 16,
    'PL': 16,
    'RO': 16,
    'SK': 16,
    // Uzbekistan & CIS (conservative default until local counsel confirms lower age)
    'UZ': 16,
    'KZ': 16,
    'OTHER': 16,
  };

  static const List<({String code, String label})> supportedRegions = [
    (code: 'OTHER', label: 'Boshqa / Ko‘rsatmaslik'),
    (code: 'UZ', label: 'O‘zbekiston'),
    (code: 'US', label: 'AQSh (USA)'),
    (code: 'GB', label: 'Buyuk Britaniya (UK)'),
    (code: 'DE', label: 'Germaniya'),
    (code: 'FR', label: 'Fransiya'),
    (code: 'IT', label: 'Italiya'),
    (code: 'ES', label: 'Ispaniya'),
    (code: 'NL', label: 'Niderlandiya'),
    (code: 'PL', label: 'Polsha'),
    (code: 'SE', label: 'Shvetsiya'),
    (code: 'KZ', label: 'Qozog‘iston'),
  ];

  static int consentAgeForRegion(String? countryCode) {
    final code = (countryCode ?? 'OTHER').trim().toUpperCase();
    return regionalConsentAges[code] ?? defaultDigitalConsentAge;
  }

  /// True for any child under 13 (always COPPA-protected) OR any minor below
  /// the selected country's digital age of consent (e.g. 14-16 in GDPR states).
  static bool requiresParentalConsent({
    required int age,
    String? countryCode,
  }) {
    if (age < 13) return true;
    return age < consentAgeForRegion(countryCode);
  }

  /// Kids Guest Mode is mandatory whenever the user is 6–12 years old, OR
  /// below their region's digital age of consent without verified VPC.
  static bool requiresGuestModeWithoutVpc({
    required int age,
    String? countryCode,
  }) {
    if (age < minAppAge || age > maxAppAge) return false;
    return requiresParentalConsent(age: age, countryCode: countryCode);
  }

  static int calculateAge(DateTime birthDate, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    int age = ref.year - birthDate.year;
    if (ref.month < birthDate.month ||
        (ref.month == birthDate.month && ref.day < birthDate.day)) {
      age--;
    }
    return age;
  }
}

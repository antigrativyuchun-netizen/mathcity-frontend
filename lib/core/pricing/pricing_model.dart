class PricingPlan {
  final String id;
  final String name;
  final int basePrice;
  final int finalPrice;
  final int discountPercent;
  final bool isDiscounted;
  final int savings;
  final String billingCycle;

  const PricingPlan({
    required this.id,
    required this.name,
    required this.basePrice,
    required this.finalPrice,
    required this.discountPercent,
    required this.isDiscounted,
    required this.savings,
    required this.billingCycle,
  });

  factory PricingPlan.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? json['planId'] ?? '').toString();
    final isMax = id.toLowerCase().startsWith('max');
    final cycle =
        (json['billingCycle'] ?? json['period'] ?? 'month').toString();
    final isYear = cycle.toLowerCase().startsWith('y');
    final fallbackBase =
        isMax ? (isYear ? 960000 : 80000) : (isYear ? 624000 : 52000);
    final basePrice =
        ((json['basePrice'] ?? json['basePriceUzs']) as num?)?.toInt() ??
            fallbackBase;
    final finalPrice =
        ((json['finalPrice'] ?? json['discountedPriceUzs']) as num?)?.toInt() ??
            basePrice;
    final discountPercent = (json['discountPercent'] as num?)?.toInt() ?? 0;
    final isDiscounted = json['isDiscounted'] == true ||
        (discountPercent > 0 && finalPrice < basePrice);
    final savings =
        (json['savings'] as num?)?.toInt() ?? (basePrice - finalPrice);
    return PricingPlan(
      id: id,
      name: (json['name'] ?? '').toString(),
      basePrice: basePrice,
      finalPrice: finalPrice,
      discountPercent: discountPercent,
      isDiscounted: isDiscounted,
      savings: savings > 0 ? savings : 0,
      billingCycle: cycle,
    );
  }

  /// Calculates sequential campaign + promo code pricing (e.g. 20% then 5% = 24% total).
  static ({
    int originalPrice,
    int promoAmount,
    int afterPromoPrice,
    int codeAmount,
    int finalPrice,
    int totalSavings,
    int effectivePercent,
  }) calculateSequential({
    required int originalPrice,
    required int promotionPercent,
    int promoCodePercent = 0,
    int promoCodeFixedUzs = 0,
    bool stackable = true,
  }) {
    final effPromoPct =
        (stackable || (promoCodePercent <= 0 && promoCodeFixedUzs <= 0))
            ? promotionPercent.clamp(0, 90)
            : 0;
    final afterPromo = effPromoPct > 0
        ? (originalPrice * (100 - effPromoPct) / 100).round()
        : originalPrice;
    final promoAmt = originalPrice - afterPromo;

    int finalP = afterPromo;
    if (promoCodeFixedUzs > 0) {
      finalP = (afterPromo - promoCodeFixedUzs).clamp(0, afterPromo);
    } else if (promoCodePercent > 0) {
      finalP = (afterPromo * (100 - promoCodePercent.clamp(0, 90)) / 100).round();
    }
    final codeAmt = afterPromo - finalP;
    final totalSav = originalPrice - finalP;
    final effPct = originalPrice > 0
        ? ((totalSav / originalPrice) * 100).round()
        : 0;
    return (
      originalPrice: originalPrice,
      promoAmount: promoAmt,
      afterPromoPrice: afterPromo,
      codeAmount: codeAmt,
      finalPrice: finalP,
      totalSavings: totalSav,
      effectivePercent: effPct,
    );
  }

  static const monthlyDefault = PricingPlan(
    id: 'pro_monthly',
    name: '1 oylik',
    basePrice: 52000,
    finalPrice: 52000,
    discountPercent: 0,
    isDiscounted: false,
    savings: 0,
    billingCycle: 'month',
  );

  static const yearlyDefault = PricingPlan(
    id: 'pro_yearly',
    name: '1 yillik',
    basePrice: 624000,
    finalPrice: 624000,
    discountPercent: 0,
    isDiscounted: false,
    savings: 0,
    billingCycle: 'year',
  );

  static const maxMonthlyDefault = PricingPlan(
    id: 'max_monthly',
    name: 'Max 1 oylik',
    basePrice: 80000,
    finalPrice: 80000,
    discountPercent: 0,
    isDiscounted: false,
    savings: 0,
    billingCycle: 'month',
  );

  static const maxYearlyDefault = PricingPlan(
    id: 'max_yearly',
    name: 'Max 1 yillik',
    basePrice: 960000,
    finalPrice: 960000,
    discountPercent: 0,
    isDiscounted: false,
    savings: 0,
    billingCycle: 'year',
  );
}

class PricingData {
  final DateTime serverNow;
  final Duration serverOffset; // serverNow - deviceNow
  final DateTime? startsAt;
  final DateTime? discountEndsAt;
  final bool isEligible;
  final String eligibilityReason;
  final PricingPlan monthlyPlan;
  final PricingPlan yearlyPlan;
  final PricingPlan maxMonthlyPlan;
  final PricingPlan maxYearlyPlan;
  final String? campaignName;
  final String? description;
  final String? bannerText;
  final int discountPercent;
  final int discountDays;
  final bool countdownEnabled;
  final bool festiveThemeEnabled;
  final String applicableTier;
  final String billingCycle;
  final bool stackableWithPromo;

  const PricingData({
    required this.serverNow,
    required this.serverOffset,
    this.startsAt,
    required this.discountEndsAt,
    required this.isEligible,
    required this.eligibilityReason,
    required this.monthlyPlan,
    required this.yearlyPlan,
    this.maxMonthlyPlan = PricingPlan.maxMonthlyDefault,
    this.maxYearlyPlan = PricingPlan.maxYearlyDefault,
    this.campaignName,
    this.description,
    this.bannerText,
    this.discountPercent = 0,
    this.discountDays = 0,
    this.countdownEnabled = true,
    this.festiveThemeEnabled = true,
    this.applicableTier = 'ALL',
    this.billingCycle = 'ALL',
    this.stackableWithPromo = true,
  });

  /// Authoritative server-synced time on this device, immune to phone clock tampering.
  DateTime get authoritativeNow => DateTime.now().add(serverOffset);

  /// Remaining duration until the discount expires (never negative).
  Duration get remainingDiscountDuration {
    if (!isEligible || discountEndsAt == null) return Duration.zero;
    final diff = discountEndsAt!.difference(authoritativeNow);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool get hasActiveDiscount {
    if (!isEligible) return false;
    if (discountEndsAt != null && remainingDiscountDuration.inSeconds <= 0) {
      return false;
    }
    return monthlyPlan.isDiscounted ||
        yearlyPlan.isDiscounted ||
        maxMonthlyPlan.isDiscounted ||
        maxYearlyPlan.isDiscounted;
  }

  PricingPlan effectivePlanFor(String planId) {
    final base = switch (planId) {
      'pro_monthly' || 'monthly' => monthlyPlan,
      'pro_yearly' || 'yearly' => yearlyPlan,
      'max_monthly' => maxMonthlyPlan,
      _ => maxYearlyPlan,
    };
    if (!hasActiveDiscount) {
      return PricingPlan(
        id: base.id,
        name: base.name,
        basePrice: base.basePrice,
        finalPrice: base.basePrice,
        discountPercent: 0,
        isDiscounted: false,
        savings: 0,
        billingCycle: base.billingCycle,
      );
    }
    return base;
  }

  factory PricingData.initial() {
    final now = DateTime.now();
    return PricingData(
      serverNow: now,
      serverOffset: Duration.zero,
      discountEndsAt: null,
      isEligible: false,
      eligibilityReason: 'INITIAL',
      monthlyPlan: PricingPlan.monthlyDefault,
      yearlyPlan: PricingPlan.yearlyDefault,
      maxMonthlyPlan: PricingPlan.maxMonthlyDefault,
      maxYearlyPlan: PricingPlan.maxYearlyDefault,
    );
  }

  factory PricingData.fromJson(
      Map<String, dynamic> json, DateTime localReceivedAt) {
    final dataMap = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;

    final serverNowStr =
        (dataMap['serverNow'] ?? json['serverNow']) as String?;
    final serverNow = serverNowStr != null
        ? DateTime.tryParse(serverNowStr) ?? localReceivedAt
        : localReceivedAt;
    final serverOffset = serverNow.difference(localReceivedAt);

    final startsAtStr =
        (dataMap['startsAt'] ?? json['startsAt']) as String?;
    final startsAt = startsAtStr != null ? DateTime.tryParse(startsAtStr) : null;

    final endsAtStr = (dataMap['expiresAt'] ??
        dataMap['discountEndsAt'] ??
        json['expiresAt'] ??
        json['discountEndsAt']) as String?;
    final discountEndsAt =
        endsAtStr != null ? DateTime.tryParse(endsAtStr) : null;

    final elig =
        (dataMap['eligibility'] ?? json['eligibility']) as Map<String, dynamic>? ??
            {};
    final isEligible = dataMap['eligible'] == true ||
        json['eligible'] == true ||
        elig['eligible'] == true ||
        dataMap['hasDiscount'] == true ||
        json['hasDiscount'] == true;
    final reason = (elig['reason'] ??
            dataMap['reason'] ??
            json['reason'] ??
            '')
        .toString();

    final campaignPct =
        ((dataMap['discountPercent'] ?? json['discountPercent']) as num?)
                ?.toInt() ??
            0;

    final plansSource = dataMap['plans'] ?? json['plans'];

    PricingPlan monthly = PricingPlan.monthlyDefault;
    PricingPlan yearly = PricingPlan.yearlyDefault;
    PricingPlan maxMonthly = PricingPlan.maxMonthlyDefault;
    PricingPlan maxYearly = PricingPlan.maxYearlyDefault;

    if (plansSource is List) {
      for (final p in plansSource) {
        if (p is Map) {
          final map = Map<String, dynamic>.from(p);
          final id = (map['planId'] ?? map['id'] ?? '').toString().toLowerCase();
          if (id == 'monthly' || id == 'pro_monthly') {
            monthly = PricingPlan.fromJson(map);
          } else if (id == 'yearly' || id == 'pro_yearly') {
            yearly = PricingPlan.fromJson(map);
          } else if (id == 'max_monthly') {
            maxMonthly = PricingPlan.fromJson(map);
          } else if (id == 'max_yearly') {
            maxYearly = PricingPlan.fromJson(map);
          }
        }
      }
    } else if (plansSource is Map) {
      final plans = Map<String, dynamic>.from(plansSource);
      if (plans['monthly'] != null || plans['pro_monthly'] != null) {
        monthly = PricingPlan.fromJson(Map<String, dynamic>.from(
            (plans['monthly'] ?? plans['pro_monthly']) as Map));
      }
      if (plans['yearly'] != null || plans['pro_yearly'] != null) {
        yearly = PricingPlan.fromJson(Map<String, dynamic>.from(
            (plans['yearly'] ?? plans['pro_yearly']) as Map));
      }
      if (plans['max_monthly'] != null) {
        maxMonthly = PricingPlan.fromJson(
            Map<String, dynamic>.from(plans['max_monthly'] as Map));
      }
      if (plans['max_yearly'] != null) {
        maxYearly = PricingPlan.fromJson(
            Map<String, dynamic>.from(plans['max_yearly'] as Map));
      }
    }

    if (dataMap['max'] is Map) {
      final maxMap = Map<String, dynamic>.from(dataMap['max'] as Map);
      if (maxMap['monthly'] is Map) {
        maxMonthly = PricingPlan.fromJson(
            Map<String, dynamic>.from(maxMap['monthly'] as Map));
      }
      if (maxMap['yearly'] is Map) {
        maxYearly = PricingPlan.fromJson(
            Map<String, dynamic>.from(maxMap['yearly'] as Map));
      }
    }

    // Force non-discounted if not eligible
    if (!isEligible) {
      PricingPlan strip(PricingPlan p) => PricingPlan(
            id: p.id,
            name: p.name,
            basePrice: p.basePrice,
            finalPrice: p.basePrice,
            discountPercent: 0,
            isDiscounted: false,
            savings: 0,
            billingCycle: p.billingCycle,
          );
      monthly = strip(monthly);
      yearly = strip(yearly);
      maxMonthly = strip(maxMonthly);
      maxYearly = strip(maxYearly);
    }

    return PricingData(
      serverNow: serverNow,
      serverOffset: serverOffset,
      startsAt: startsAt,
      discountEndsAt: isEligible ? discountEndsAt : null,
      isEligible: isEligible,
      eligibilityReason: reason,
      monthlyPlan: monthly,
      yearlyPlan: yearly,
      maxMonthlyPlan: maxMonthly,
      maxYearlyPlan: maxYearly,
      campaignName: (dataMap['campaignName'] ?? json['campaignName'])?.toString(),
      description: (dataMap['description'] ?? json['description'])?.toString(),
      bannerText: (dataMap['bannerText'] ?? json['bannerText'])?.toString(),
      discountPercent: isEligible ? campaignPct : 0,
      discountDays: ((dataMap['discountDays'] ?? json['discountDays']) as num?)
              ?.toInt() ??
          0,
      countdownEnabled: (dataMap['countdownEnabled'] ?? json['countdownEnabled']) != false,
      festiveThemeEnabled:
          (dataMap['festiveThemeEnabled'] ?? json['festiveThemeEnabled']) != false,
      applicableTier: (dataMap['applicableTier'] ?? json['applicableTier'] ?? 'ALL')
          .toString()
          .toUpperCase(),
      billingCycle: (dataMap['billingCycle'] ?? json['billingCycle'] ?? 'ALL')
          .toString()
          .toLowerCase(),
      stackableWithPromo:
          (dataMap['stackableWithPromo'] ?? json['stackableWithPromo']) != false,
    );
  }
}

class SubscriptionModel {
  final String
      status; // 'FREE_TRIAL_ACTIVE', 'FREE_TRIAL_EXPIRED', 'PRO_ACTIVE', 'PRO_EXPIRED'
  final int trialDaysRemaining;
  final bool isProActive;
  final bool isMaxActive;
  final String plan; // 'FREE', 'PRO', 'MAX'
  final String planName;
  final int priceMonthlyUzs;
  final String? proExpiresAt;
  final String? startedAt;
  final String? trialExpiresAt;

  final bool hasNewUserDiscount;
  final int discountPercent;
  final int discountPriceUzs;
  final int coinMultiplier;
  final int xpMultiplier;
  final int proDaysRemaining;
  final String? planPeriod;
  final int totalDays;
  final int rewardBaseCoins;
  final int rewardBaseXp;
  final int? expiryWarningDays;
  final String? expiryWarningMessage;
  final bool hasPremiumLessonsAccess;
  final bool isGrandfatheredPro;
  final String? premiumLessonsGrandfatheredUntil;
  final String? subscriptionState;
  final bool autoRenewing;

  SubscriptionModel({
    required this.status,
    required this.trialDaysRemaining,
    required this.isProActive,
    this.isMaxActive = false,
    this.plan = 'FREE',
    required this.planName,
    required this.priceMonthlyUzs,
    this.proExpiresAt,
    this.startedAt,
    this.trialExpiresAt,
    this.hasNewUserDiscount = false,
    this.discountPercent = 30,
    this.discountPriceUzs = 41600,
    this.coinMultiplier = 1,
    this.xpMultiplier = 1,
    this.proDaysRemaining = 0,
    this.planPeriod,
    this.totalDays = 30,
    this.rewardBaseCoins = 1,
    this.rewardBaseXp = 10,
    this.expiryWarningDays,
    this.expiryWarningMessage,
    this.hasPremiumLessonsAccess = false,
    this.isGrandfatheredPro = false,
    this.premiumLessonsGrandfatheredUntil,
    this.subscriptionState,
    this.autoRenewing = true,
  });

  bool get isGracePeriod =>
      (subscriptionState ?? '').toUpperCase() ==
      'SUBSCRIPTION_STATE_IN_GRACE_PERIOD';

  bool get isOnHoldOrPaused {
    final s = (subscriptionState ?? '').toUpperCase();
    return s == 'SUBSCRIPTION_STATE_ON_HOLD' ||
        s == 'SUBSCRIPTION_STATE_PAUSED' ||
        s == 'SUBSCRIPTION_STATE_REVOKED';
  }

  bool get isCanceledUntilExpiry {
    final s = (subscriptionState ?? '').toUpperCase();
    return (isProActive || isMaxActive) &&
        (s == 'SUBSCRIPTION_STATE_CANCELED' ||
            status.toUpperCase().contains('CANCELED') ||
            (!autoRenewing && s.isNotEmpty && !isGracePeriod && !isOnHoldOrPaused));
  }

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    final rawPlan = (json['plan'] ?? '').toString().toUpperCase();
    final expiresRaw = (json['proExpiresAt'] ?? json['planExpiresAt'])?.toString();
    final parsedExpiry = expiresRaw != null ? DateTime.tryParse(expiresRaw) : null;
    final subStateRaw = (json['subscriptionState'] ??
            json['googlePlaySubscriptionState'])
        ?.toString()
        .toUpperCase();
    final isInGrace = subStateRaw == 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD';
    final isSuspended = subStateRaw == 'SUBSCRIPTION_STATE_ON_HOLD' ||
        subStateRaw == 'SUBSCRIPTION_STATE_PAUSED' ||
        subStateRaw == 'SUBSCRIPTION_STATE_REVOKED';
    final isExpired = isSuspended ||
        subStateRaw == 'SUBSCRIPTION_STATE_EXPIRED' ||
        (!isInGrace && parsedExpiry != null && !parsedExpiry.isAfter(DateTime.now()));

    final isMax = !isExpired && (rawPlan == 'MAX' || json['isMaxActive'] == true);
    final isPro = !isExpired && (json['isProActive'] == true || rawPlan == 'PRO' || isMax);
    final normalizedPlan = isMax ? 'MAX' : (isPro ? 'PRO' : 'FREE');
    final multiplier = isExpired
        ? 1
        : ((json['coinMultiplier'] as num?)?.toInt() ??
            (isMax ? 5 : (isPro ? 2 : 1)));
    final xpMult = isExpired
        ? 1
        : ((json['xpMultiplier'] as num?)?.toInt() ?? multiplier);
    final rewardPreview = json['rewardPreview'] is Map
        ? Map<String, dynamic>.from(json['rewardPreview'] as Map)
        : null;
    final baseCoins = (rewardPreview?['baseCoins'] as num?)?.toInt() ??
        (json['rewardBaseCoins'] as num?)?.toInt() ??
        (isMax ? 5 : (isPro ? 2 : 1));
    final baseXp = (rewardPreview?['baseXp'] as num?)?.toInt() ??
        (json['rewardBaseXp'] as num?)?.toInt() ??
        (isMax ? 50 : (isPro ? 20 : 10));

    int daysRem = 0;
    if (!isExpired && (isPro || isMax)) {
      if (parsedExpiry != null) {
        final diffSec = parsedExpiry.toUtc().difference(DateTime.now().toUtc()).inSeconds;
        daysRem = diffSec <= 0 ? 0 : diffSec ~/ 86400;
      } else {
        daysRem = (json['proDaysRemaining'] as num?)?.toInt() ?? 0;
      }
    }

    final resolvedPlanName = (json['planName'] ??
            (isMax
                ? 'MathCity Max'
                : (isPro ? 'MathCity Pro' : 'MathCity Free')))
        .toString();
    final rawPeriod = (json['planPeriod'] ?? '').toString().toUpperCase();
    final isYearly = rawPeriod == 'YEARLY' ||
        resolvedPlanName.toUpperCase().contains('YILLIK') ||
        daysRem > 35;
    final resolvedTotalDays =
        (json['totalDays'] as num?)?.toInt() ?? (isYearly ? 365 : 30);

    int? warnDays = (json['expiryWarningDays'] as num?)?.toInt();
    String? warnMsg = json['expiryWarningMessage']?.toString();
    if (warnMsg == null && (isPro || isMax) && daysRem > 0 && daysRem <= 3) {
      warnDays = daysRem;
      warnMsg = daysRem == 1
          ? 'Obuna muddati 1 kunda tugaydi. Uzaytirishni unutmang!'
          : 'Obuna muddati $daysRem kunda tugaydi.';
    }

    final gfUntilRaw = json['premiumLessonsGrandfatheredUntil']?.toString();
    final gfParsed = gfUntilRaw != null ? DateTime.tryParse(gfUntilRaw) : null;
    final computedGrandfathered = isPro &&
        !isMax &&
        (json['isGrandfatheredPro'] == true ||
            (gfParsed != null && gfParsed.isAfter(DateTime.now())));
    final hasPremiumAccess = !isExpired &&
        (json['hasPremiumLessonsAccess'] == true ||
            isMax ||
            computedGrandfathered);
    final rawAutoRenew = json['autoRenewing'];
    final resolvedAutoRenew = rawAutoRenew is bool
        ? rawAutoRenew
        : (subStateRaw != 'SUBSCRIPTION_STATE_CANCELED' &&
            !(json['status']?.toString().toUpperCase().contains('CANCELED') ?? false));

    return SubscriptionModel(
      status: isExpired
          ? (isSuspended ? 'ON_HOLD' : 'PRO_EXPIRED')
          : (json['status'] ??
              (isPro || isMax ? 'PRO_ACTIVE' : 'FREE_TRIAL_ACTIVE')),
      trialDaysRemaining: (json['trialDaysRemaining'] as num?)?.toInt() ?? 0,
      isProActive: isPro,
      isMaxActive: isMax,
      plan: normalizedPlan,
      planName: resolvedPlanName,
      priceMonthlyUzs: (json['priceMonthlyUzs'] as num?)?.toInt() ??
          (isMax ? 80000 : 52000),
      proExpiresAt: isExpired ? null : expiresRaw,
      startedAt: (json['startedAt'] ?? json['started_at'])?.toString(),
      trialExpiresAt: json['trialExpiresAt']?.toString(),
      hasNewUserDiscount: json['hasNewUserDiscount'] == true,
      discountPercent: (json['discountPercent'] as num?)?.toInt() ?? 30,
      discountPriceUzs: (json['discountPriceUzs'] as num?)?.toInt() ?? 41600,
      coinMultiplier: multiplier,
      xpMultiplier: xpMult,
      proDaysRemaining: daysRem,
      planPeriod: isYearly ? 'YEARLY' : 'MONTHLY',
      totalDays: resolvedTotalDays,
      rewardBaseCoins: baseCoins,
      rewardBaseXp: baseXp,
      expiryWarningDays: warnDays,
      expiryWarningMessage: warnMsg,
      hasPremiumLessonsAccess: hasPremiumAccess,
      isGrandfatheredPro: computedGrandfathered,
      premiumLessonsGrandfatheredUntil: gfUntilRaw,
      subscriptionState: subStateRaw,
      autoRenewing: resolvedAutoRenew,
    );
  }

  SubscriptionModel copyWith({
    String? status,
    int? trialDaysRemaining,
    bool? isProActive,
    bool? isMaxActive,
    String? plan,
    String? planName,
    int? priceMonthlyUzs,
    String? proExpiresAt,
    bool clearProExpiresAt = false,
    bool? hasNewUserDiscount,
    int? discountPercent,
    int? discountPriceUzs,
    int? coinMultiplier,
    int? xpMultiplier,
    int? proDaysRemaining,
    String? planPeriod,
    int? totalDays,
    int? rewardBaseCoins,
    int? rewardBaseXp,
    int? expiryWarningDays,
    String? expiryWarningMessage,
    bool clearExpiryWarning = false,
    bool? hasPremiumLessonsAccess,
    bool? isGrandfatheredPro,
    String? premiumLessonsGrandfatheredUntil,
    String? subscriptionState,
    bool? autoRenewing,
  }) {
    return SubscriptionModel(
      status: status ?? this.status,
      trialDaysRemaining: trialDaysRemaining ?? this.trialDaysRemaining,
      isProActive: isProActive ?? this.isProActive,
      isMaxActive: isMaxActive ?? this.isMaxActive,
      plan: plan ?? this.plan,
      planName: planName ?? this.planName,
      priceMonthlyUzs: priceMonthlyUzs ?? this.priceMonthlyUzs,
      proExpiresAt: clearProExpiresAt ? null : (proExpiresAt ?? this.proExpiresAt),
      startedAt: startedAt,
      trialExpiresAt: trialExpiresAt,
      hasNewUserDiscount: hasNewUserDiscount ?? this.hasNewUserDiscount,
      discountPercent: discountPercent ?? this.discountPercent,
      discountPriceUzs: discountPriceUzs ?? this.discountPriceUzs,
      coinMultiplier: coinMultiplier ?? this.coinMultiplier,
      xpMultiplier: xpMultiplier ?? this.xpMultiplier,
      proDaysRemaining: proDaysRemaining ?? this.proDaysRemaining,
      planPeriod: planPeriod ?? this.planPeriod,
      totalDays: totalDays ?? this.totalDays,
      rewardBaseCoins: rewardBaseCoins ?? this.rewardBaseCoins,
      rewardBaseXp: rewardBaseXp ?? this.rewardBaseXp,
      expiryWarningDays:
          clearExpiryWarning ? null : (expiryWarningDays ?? this.expiryWarningDays),
      expiryWarningMessage: clearExpiryWarning
          ? null
          : (expiryWarningMessage ?? this.expiryWarningMessage),
      hasPremiumLessonsAccess:
          hasPremiumLessonsAccess ?? this.hasPremiumLessonsAccess,
      isGrandfatheredPro: isGrandfatheredPro ?? this.isGrandfatheredPro,
      premiumLessonsGrandfatheredUntil: premiumLessonsGrandfatheredUntil ??
          this.premiumLessonsGrandfatheredUntil,
      subscriptionState: subscriptionState ?? this.subscriptionState,
      autoRenewing: autoRenewing ?? this.autoRenewing,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'trialDaysRemaining': trialDaysRemaining,
      'isProActive': isProActive,
      'isMaxActive': isMaxActive,
      'plan': plan,
      'planName': planName,
      'priceMonthlyUzs': priceMonthlyUzs,
      'proExpiresAt': proExpiresAt,
      'startedAt': startedAt,
      'trialExpiresAt': trialExpiresAt,
      'coinMultiplier': coinMultiplier,
      'xpMultiplier': xpMultiplier,
      'proDaysRemaining': proDaysRemaining,
      'planPeriod': planPeriod,
      'totalDays': totalDays,
      'rewardBaseCoins': rewardBaseCoins,
      'rewardBaseXp': rewardBaseXp,
      'expiryWarningDays': expiryWarningDays,
      'expiryWarningMessage': expiryWarningMessage,
      'hasPremiumLessonsAccess': hasPremiumLessonsAccess,
      'isGrandfatheredPro': isGrandfatheredPro,
      'premiumLessonsGrandfatheredUntil': premiumLessonsGrandfatheredUntil,
      'subscriptionState': subscriptionState,
      'autoRenewing': autoRenewing,
    };
  }
}

class StudentModel {
  final String id;
  final String email;
  final String displayName;
  final String? username;
  final String? dateOfBirth;
  final String? countryCode;
  final bool needsAgeReverification;
  final bool profileCompleted;
  final bool parentalConsentRequired;
  final String parentalConsentStatus;
  final bool isGuest;
  final int age;
  final String mode; // 'KIDS' or 'TEEN'
  final int grade;
  final int coinBalance;
  final int totalXP;
  final int level;
  final int cityLevel;
  final int attemptedQuestionCount;
  final int correctQuestionCount;
  final SubscriptionModel subscription;
  final String? avatarUrl;
  final String? createdAt;
  final int studyMinutes;
  final int currentStreak;
  final int longestStreak;
  final int completedLessonsCount;
  final List<String> completedLessons;
  final int completedTopicsCount;
  final int achievementsCount;
  final int friendsCount;
  final int rank;
  final String plan; // 'FREE', 'PRO', 'MAX'
  final String? planExpiresAt;
  final String? phone;
  final bool reminderSmsEnabled;
  final String? reminderSmsTime;

  StudentModel({
    required this.id,
    required this.email,
    required this.displayName,
    this.username,
    this.dateOfBirth,
    this.countryCode,
    this.needsAgeReverification = false,
    this.profileCompleted = true,
    this.parentalConsentRequired = false,
    this.parentalConsentStatus = 'NOT_REQUIRED',
    this.isGuest = false,
    required this.age,
    required this.mode,
    required this.grade,
    required this.coinBalance,
    required this.totalXP,
    required this.level,
    required this.cityLevel,
    this.attemptedQuestionCount = 0,
    this.correctQuestionCount = 0,
    required this.subscription,
    this.avatarUrl,
    this.createdAt,
    this.studyMinutes = 0,
    this.currentStreak = 1,
    this.longestStreak = 1,
    this.completedLessonsCount = 0,
    this.completedLessons = const [],
    this.completedTopicsCount = 0,
    this.achievementsCount = 0,
    this.friendsCount = 0,
    this.rank = 1,
    this.plan = 'FREE',
    this.planExpiresAt,
    this.phone,
    this.reminderSmsEnabled = false,
    this.reminderSmsTime,
  });

  bool get isMax =>
      !subscription.isOnHoldOrPaused &&
      (!isPlanExpired || subscription.isGracePeriod) &&
      (plan.toUpperCase() == 'MAX' ||
          subscription.isMaxActive ||
          subscription.plan.toUpperCase() == 'MAX');

  bool get isPlanExpired {
    if (subscription.isGracePeriod) return false;
    final expStr = planExpiresAt ?? subscription.proExpiresAt;
    if (expStr == null || expStr.isEmpty) return false;
    final parsed = DateTime.tryParse(expStr);
    if (parsed == null) return false;
    return !parsed.isAfter(DateTime.now());
  }

  bool get isPro =>
      !isPlanExpired &&
      !subscription.isOnHoldOrPaused &&
      (subscription.isProActive ||
          plan.toUpperCase() == 'PRO' ||
          subscription.plan.toUpperCase() == 'PRO') &&
      !isMax;

  bool get isProOrMax =>
      !subscription.isOnHoldOrPaused &&
      (isMax || isPro || (!isPlanExpired && subscription.isProActive));

  bool get hasPremiumLessonsAccess {
    if (subscription.isOnHoldOrPaused) return false;
    if (isPlanExpired && !subscription.isGracePeriod) return false;
    return isMax || subscription.hasPremiumLessonsAccess;
  }

  String get effectivePlan => isMax ? 'MAX' : (isPro ? 'PRO' : 'FREE');

  String get badgeText => isMax ? 'MAX' : (isProOrMax ? 'PRO' : '');

  int get coinMultiplier =>
      subscription.coinMultiplier > 0 ? subscription.coinMultiplier : (isMax ? 5 : (isPro ? 2 : 1));

  int get xpMultiplier =>
      subscription.xpMultiplier > 0 ? subscription.xpMultiplier : (isMax ? 5 : (isPro ? 2 : 1));

  int get baseCoinsPerCorrect =>
      subscription.rewardBaseCoins > 0 ? subscription.rewardBaseCoins : (isMax ? 5 : (isPro ? 2 : 1));

  int get baseXpPerCorrect =>
      subscription.rewardBaseXp > 0 ? subscription.rewardBaseXp : (isMax ? 50 : (isPro ? 20 : 10));

  String get exerciseRewardShortText => '+$baseXpPerCorrect XP, +$baseCoinsPerCorrect coin';

  int get proDaysRemaining {
    if (!isPro && !isMax) return 0;
    final expStr = planExpiresAt ?? subscription.proExpiresAt;
    if (expStr != null && expStr.isNotEmpty) {
      final parsed = DateTime.tryParse(expStr);
      if (parsed != null) {
        final diffSec = parsed.toUtc().difference(DateTime.now().toUtc()).inSeconds;
        return diffSec <= 0 ? 0 : diffSec ~/ 86400;
      }
    }
    return subscription.proDaysRemaining;
  }

  int get planTotalDays {
    if (subscription.totalDays > 0) return subscription.totalDays;
    return (subscription.planName.toUpperCase().contains('YILLIK') ||
            proDaysRemaining > 35)
        ? 365
        : 30;
  }

  /// Kept for backward compatibility with existing model snapshots.
  /// Forced parental-consent blocking UI has been removed from the app flow.
  bool get isBlockedByParentalConsent => false;

  int get accuracyPercentage {
    if (attemptedQuestionCount == 0) return 100;
    return ((correctQuestionCount / attemptedQuestionCount) * 100).round();
  }

  factory StudentModel.fromJson(Map<String, dynamic> json) {
    final rawUsername = json['username'] as String?;
    final rawDob = json['dateOfBirth'] as String?;
    final rawCountry =
        (json['countryCode'] ?? json['regionCode'])?.toString().trim();
    final normalizedCountry =
        (rawCountry != null && rawCountry.isNotEmpty)
            ? rawCountry.toUpperCase()
            : null;
    final isComplete = json['profileCompleted'] == true ||
        (rawUsername != null &&
            rawUsername.trim().isNotEmpty &&
            rawDob != null &&
            rawDob.trim().isNotEmpty);

    final rawPlan = (json['plan'] ?? '').toString().toUpperCase();
    final planExpires = (json['planExpiresAt'] ??
        json['proExpiresAt'] ??
        (json['subscription'] is Map
            ? (json['subscription']['proExpiresAt'] ??
                json['subscription']['planExpiresAt'])
            : null)) as String?;

    final mergedSubJson = json['subscription'] is Map
        ? <String, dynamic>{
            ...Map<String, dynamic>.from(json['subscription'] as Map),
            if (json['rewardPreview'] != null) 'rewardPreview': json['rewardPreview'],
            if (rawPlan.isNotEmpty) 'plan': rawPlan,
            if (planExpires != null) 'proExpiresAt': planExpires,
            if (json['hasPremiumLessonsAccess'] != null)
              'hasPremiumLessonsAccess': json['hasPremiumLessonsAccess'],
            if (json['isGrandfatheredPro'] != null)
              'isGrandfatheredPro': json['isGrandfatheredPro'],
            if (json['premiumLessonsGrandfatheredUntil'] != null)
              'premiumLessonsGrandfatheredUntil':
                  json['premiumLessonsGrandfatheredUntil'],
            if (json['subscriptionState'] != null)
              'subscriptionState': json['subscriptionState'],
            if (json['googlePlaySubscriptionState'] != null)
              'googlePlaySubscriptionState': json['googlePlaySubscriptionState'],
            if (json['autoRenewing'] != null) 'autoRenewing': json['autoRenewing'],
          }
        : <String, dynamic>{
            'status': rawPlan == 'MAX'
                ? 'PRO_ACTIVE'
                : (rawPlan == 'PRO' ? 'PRO_ACTIVE' : 'FREE_TRIAL_ACTIVE'),
            'trialDaysRemaining': 30,
            'isProActive': rawPlan == 'PRO' || rawPlan == 'MAX',
            'isMaxActive': rawPlan == 'MAX',
            'plan': rawPlan.isNotEmpty ? rawPlan : 'FREE',
            'planName': rawPlan == 'MAX'
                ? 'MathCity Max'
                : (rawPlan == 'PRO' ? 'MathCity Pro' : 'MathCity Free'),
            'priceMonthlyUzs': rawPlan == 'MAX' ? 80000 : 52000,
            'proExpiresAt': planExpires,
            if (json['rewardPreview'] != null) 'rewardPreview': json['rewardPreview'],
            if (json['coinMultiplier'] != null) 'coinMultiplier': json['coinMultiplier'],
            if (json['xpMultiplier'] != null) 'xpMultiplier': json['xpMultiplier'],
            if (json['hasPremiumLessonsAccess'] != null)
              'hasPremiumLessonsAccess': json['hasPremiumLessonsAccess'],
            if (json['isGrandfatheredPro'] != null)
              'isGrandfatheredPro': json['isGrandfatheredPro'],
            if (json['premiumLessonsGrandfatheredUntil'] != null)
              'premiumLessonsGrandfatheredUntil':
                  json['premiumLessonsGrandfatheredUntil'],
            if (json['subscriptionState'] != null)
              'subscriptionState': json['subscriptionState'],
            if (json['googlePlaySubscriptionState'] != null)
              'googlePlaySubscriptionState': json['googlePlaySubscriptionState'],
            if (json['autoRenewing'] != null) 'autoRenewing': json['autoRenewing'],
          };
    final sub = SubscriptionModel.fromJson(mergedSubJson);

    final effectivePlan =
        rawPlan.isNotEmpty ? rawPlan : (sub.isMaxActive ? 'MAX' : (sub.isProActive ? 'PRO' : 'FREE'));

    return StudentModel(
      id: json['id'] ?? '',
      email: json['email'] ?? '',
      displayName: json['displayName'] ?? (rawUsername ?? 'O‘quvchi'),
      username: rawUsername,
      dateOfBirth: rawDob,
      countryCode: normalizedCountry,
      needsAgeReverification: json['needsAgeReverification'] == true,
      profileCompleted: json['profileCompleted'] != null
          ? json['profileCompleted'] == true
          : isComplete,
      parentalConsentRequired:
          json['parentalConsentRequired'] ?? ((json['age'] ?? 10) < 13),
      parentalConsentStatus:
          (json['parentalConsentStatus'] ?? 'NOT_REQUIRED').toString(),
      isGuest: json['isGuest'] == true,
      age: json['age'] ?? 10,
      mode: json['mode'] ?? 'KIDS',
      grade: json['grade'] ?? 4,
      coinBalance: json['coinBalance'] ?? 0,
      totalXP: json['totalXP'] ?? 10,
      level: json['level'] ?? 1,
      cityLevel: json['cityLevel'] ?? 1,
      attemptedQuestionCount: json['attemptedQuestionCount'] ?? 0,
      correctQuestionCount: json['correctQuestionCount'] ?? 0,
      avatarUrl: json['avatarUrl'] as String?,
      createdAt: json['createdAt'] as String?,
      studyMinutes: json['studyMinutes'] ?? json['studyMinutesToday'] ?? 0,
      currentStreak: json['currentStreak'] ?? 1,
      longestStreak: json['longestStreak'] ?? 1,
      completedLessonsCount: json['completedLessonsCount'] ??
          (json['completedLessons'] is List
              ? (json['completedLessons'] as List).length
              : 0),
      completedLessons: (json['completedLessons'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      completedTopicsCount: json['completedTopicsCount'] ?? 0,
      achievementsCount:
          json['achievementsCount'] ?? (json['unlockedAchievementsCount'] ?? 0),
      friendsCount: json['friendsCount'] ?? 0,
      rank: json['rank'] ?? 1,
      plan: effectivePlan,
      planExpiresAt: planExpires,
      phone: json['phone'] as String?,
      reminderSmsEnabled: json['reminderSmsEnabled'] == true,
      reminderSmsTime: json['reminderSmsTime'] as String?,
      subscription: sub,
    );
  }

  StudentModel copyWith({
    String? displayName,
    String? username,
    String? dateOfBirth,
    String? countryCode,
    bool? needsAgeReverification,
    bool? profileCompleted,
    bool? parentalConsentRequired,
    String? parentalConsentStatus,
    bool? isGuest,
    int? coinBalance,
    int? totalXP,
    int? level,
    int? cityLevel,
    String? mode,
    int? grade,
    int? attemptedQuestionCount,
    int? correctQuestionCount,
    SubscriptionModel? subscription,
    String? avatarUrl,
    String? createdAt,
    int? studyMinutes,
    int? currentStreak,
    int? longestStreak,
    int? completedLessonsCount,
    List<String>? completedLessons,
    int? completedTopicsCount,
    int? achievementsCount,
    int? friendsCount,
    int? rank,
    String? plan,
    String? planExpiresAt,
    bool clearPlanExpiresAt = false,
    String? phone,
    bool? reminderSmsEnabled,
    String? reminderSmsTime,
  }) {
    return StudentModel(
      id: id,
      email: email,
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      countryCode: countryCode ?? this.countryCode,
      needsAgeReverification:
          needsAgeReverification ?? this.needsAgeReverification,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      parentalConsentRequired:
          parentalConsentRequired ?? this.parentalConsentRequired,
      parentalConsentStatus:
          parentalConsentStatus ?? this.parentalConsentStatus,
      isGuest: isGuest ?? this.isGuest,
      age: age,
      mode: mode ?? this.mode,
      grade: grade ?? this.grade,
      coinBalance: coinBalance ?? this.coinBalance,
      totalXP: totalXP ?? this.totalXP,
      level: level ?? this.level,
      cityLevel: cityLevel ?? this.cityLevel,
      attemptedQuestionCount:
          attemptedQuestionCount ?? this.attemptedQuestionCount,
      correctQuestionCount: correctQuestionCount ?? this.correctQuestionCount,
      subscription: subscription ?? this.subscription,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      createdAt: createdAt ?? this.createdAt,
      studyMinutes: studyMinutes ?? this.studyMinutes,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      completedLessonsCount:
          completedLessonsCount ?? this.completedLessonsCount,
      completedLessons: completedLessons ?? this.completedLessons,
      completedTopicsCount: completedTopicsCount ?? this.completedTopicsCount,
      achievementsCount: achievementsCount ?? this.achievementsCount,
      friendsCount: friendsCount ?? this.friendsCount,
      rank: rank ?? this.rank,
      plan: plan ?? this.plan,
      planExpiresAt:
          clearPlanExpiresAt ? null : (planExpiresAt ?? this.planExpiresAt),
      phone: phone ?? this.phone,
      reminderSmsEnabled: reminderSmsEnabled ?? this.reminderSmsEnabled,
      reminderSmsTime: reminderSmsTime ?? this.reminderSmsTime,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'displayName': displayName,
      'username': username,
      'dateOfBirth': dateOfBirth,
      if (countryCode != null) 'countryCode': countryCode,
      'needsAgeReverification': needsAgeReverification,
      'profileCompleted': profileCompleted,
      'parentalConsentRequired': parentalConsentRequired,
      'parentalConsentStatus': parentalConsentStatus,
      'isGuest': isGuest,
      'age': age,
      'mode': mode,
      'grade': grade,
      'coinBalance': coinBalance,
      'totalXP': totalXP,
      'level': level,
      'cityLevel': cityLevel,
      'attemptedQuestionCount': attemptedQuestionCount,
      'correctQuestionCount': correctQuestionCount,
      'subscription': subscription.toJson(),
      'avatarUrl': avatarUrl,
      'createdAt': createdAt,
      'studyMinutes': studyMinutes,
      'currentStreak': currentStreak,
      'longestStreak': longestStreak,
      'completedLessonsCount': completedLessonsCount,
      'completedLessons': completedLessons,
      'completedTopicsCount': completedTopicsCount,
      'achievementsCount': achievementsCount,
      'friendsCount': friendsCount,
      'rank': rank,
      'plan': plan,
      'planExpiresAt': planExpiresAt,
      'phone': phone,
      'reminderSmsEnabled': reminderSmsEnabled,
      'reminderSmsTime': reminderSmsTime,
    };
  }
}

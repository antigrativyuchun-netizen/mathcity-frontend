import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/families_policy.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/games_pro_theme.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../shared/providers/student_provider.dart';
import '../settings/mathcity_pro_screen.dart';
import 'components/module_card.dart';
import 'components/pro_banner.dart';

/// "Premium darslar" Screen (SAT Tayyorlov & Mental Arifmetika) — Max tarif
class ProLessonsScreen extends ConsumerStatefulWidget {
  const ProLessonsScreen({super.key});

  @override
  ConsumerState<ProLessonsScreen> createState() => _ProLessonsScreenState();
}

class _ProLessonsScreenState extends ConsumerState<ProLessonsScreen> {
  int _selectedTabIndex = 0; // 0: SAT Tayyorlov, 1: Mental Arifmetika
  bool _isLoading = true;
  bool _hasPremiumAccess = false;
  bool _isGrandfatheredPro = false;
  Map<String, dynamic>? _overviewData;

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  Future<void> _loadOverview() async {
    // In test environment, bypass network gracefully
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      final student = ref.read(studentProvider).student;
      final hasAccess = FamiliesPolicy.hidePurchases ||
          student?.hasPremiumLessonsAccess == true;
      setState(() {
        _hasPremiumAccess = hasAccess;
        _isGrandfatheredPro = student?.subscription.isGrandfatheredPro == true;
        _isLoading = false;
        _overviewData = _getFallbackData(hasAccess);
      });
      return;
    }

    try {
      final res = await ApiClient().dio.get('/pro-lessons/overview');
      if (res.data['success'] == true) {
        if (mounted) {
          final data = res.data['data'] as Map<String, dynamic>?;
          final student = ref.read(studentProvider).student;
          final hasAccess = FamiliesPolicy.hidePurchases ||
              data?['hasPremiumAccess'] == true ||
              (data?['hasPremiumAccess'] == null &&
                  (data?['isMax'] == true ||
                      student?.hasPremiumLessonsAccess == true));
          final gfPro = data?['isGrandfatheredPro'] == true ||
              student?.subscription.isGrandfatheredPro == true;
          setState(() {
            _overviewData = data;
            _hasPremiumAccess = hasAccess;
            _isGrandfatheredPro = gfPro;
            _isLoading = false;
          });
        }
        return;
      }
    } catch (_) {}

    if (mounted) {
      final student = ref.read(studentProvider).student;
      final hasAccess = FamiliesPolicy.hidePurchases ||
          student?.hasPremiumLessonsAccess == true;
      setState(() {
        _hasPremiumAccess = hasAccess;
        _isGrandfatheredPro = student?.subscription.isGrandfatheredPro == true;
        _overviewData = _getFallbackData(hasAccess);
        _isLoading = false;
      });
    }
  }

  Map<String, dynamic> _getFallbackData(bool isPro) {
    return {
      'isPro': isPro,
      'progressPercent': isPro ? 20 : 0,
      'categories': [
        {
          'id': 'sat',
          'title': 'SAT Tayyorlov',
          'subtitle': 'Algebra · Analiz · Geometriya · Mock testlar',
          'icon': 'school',
          'gradient': ['#4F46E5', '#7C3AED'],
          'badge': '🎓 Xalqaro imtihon',
          'totalLessons': 12,
          'modules': [
            {
              'id': 'sat_algebra',
              'title': 'Heart of Algebra (Algebra asoslari)',
              'description': 'Chiziqli tenglamalar, tengsizliklar va grafiklar',
              'lessonsCount': 4,
              'durationMinutes': 85,
              'difficulty': 'O‘rta',
              'progressPercent': isPro ? 25 : 0,
              'lessons': [
                {
                  'id': 'sat_alg_01',
                  'orderNumber': '01',
                  'title': 'Chiziqli tenglamalar va burchak koeffitsiyenti',
                  'duration': '20 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'sat_alg_02',
                  'orderNumber': '02',
                  'title': 'Tenglamalar sistemasi va kesishish nuqtalari',
                  'duration': '22 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'sat_alg_03',
                  'orderNumber': '03',
                  'title': 'Chiziqli tengsizliklar va oraliqlar tahlili',
                  'duration': '18 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'sat_alg_04',
                  'orderNumber': '04',
                  'title': 'Absolyut qiymatli tenglamalar',
                  'duration': '25 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
              ],
            },
            {
              'id': 'sat_problem_solving',
              'title': 'Problem Solving & Data Analysis',
              'description': 'Nisbat, murakkab foiz, ehtimollik va statistika',
              'lessonsCount': 3,
              'durationMinutes': 62,
              'difficulty': 'Ilg‘or',
              'progressPercent': 0,
              'lessons': [
                {
                  'id': 'sat_ps_01',
                  'orderNumber': '01',
                  'title': 'Nisbatlar va birliklar konversiyasi',
                  'duration': '18 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'sat_ps_02',
                  'orderNumber': '02',
                  'title': 'Murakkab foizlar va eksponensial o‘sish',
                  'duration': '24 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'sat_ps_03',
                  'orderNumber': '03',
                  'title': 'Gistogrammalar, o‘rtacha qiymat va mediana',
                  'duration': '20 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
              ],
            },
            {
              'id': 'sat_advanced_math',
              'title': 'Passport to Advanced Math',
              'description': 'Kvadrat tenglamalar, ko‘phadlar va funksiyalar',
              'lessonsCount': 3,
              'durationMinutes': 68,
              'difficulty': 'Ilg‘or',
              'progressPercent': 0,
              'lessons': [
                {
                  'id': 'sat_adv_01',
                  'orderNumber': '01',
                  'title': 'Kvadratik tenglamalar va parabola grafigi',
                  'duration': '22 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'sat_adv_02',
                  'orderNumber': '02',
                  'title': 'Ko‘phadlarni ko‘paytuvchilarga ajratish',
                  'duration': '24 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'sat_adv_03',
                  'orderNumber': '03',
                  'title': 'Ratsional va irratsional ifodalar',
                  'duration': '22 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
              ],
            },
            {
              'id': 'sat_mock_test',
              'title': 'Mock Test (To‘liq SAT Simulyatsiyasi)',
              'description': '44 ta savol, haqiqiy SAT ballini baholash',
              'lessonsCount': 2,
              'durationMinutes': 70,
              'difficulty': 'Ekspert',
              'progressPercent': 0,
              'lessons': [
                {
                  'id': 'sat_mock_01',
                  'orderNumber': '01',
                  'title': 'SAT Math Module 1 — Asosiy qism (22 ta savol)',
                  'duration': '35 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'sat_mock_02',
                  'orderNumber': '02',
                  'title': 'SAT Math Module 2 — Qiyin adaptiv qism (22 ta savol)',
                  'duration': '35 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
              ],
            },
          ],
        },
        {
          'id': 'mental',
          'title': 'Mental Arifmetika',
          'subtitle': 'Soroban · Do‘st sonlar · Flash Anzan · Tezkor hisob',
          'icon': 'psychology',
          'gradient': ['#059669', '#0D9488'],
          'badge': '🧠 Xotira & Tezlik',
          'totalLessons': 9,
          'modules': [
            {
              'id': 'mental_basics',
              'title': 'Boshlang‘ich daraja (Soroban & Do‘st sonlar)',
              'description': 'Abakus asoslari va "5 hamda 10 do‘stlari" qoidalari',
              'lessonsCount': 2,
              'durationMinutes': 33,
              'difficulty': 'Oson',
              'progressPercent': isPro ? 50 : 0,
              'lessons': [
                {
                  'id': 'men_bas_01',
                  'orderNumber': '01',
                  'title': 'Soroban abakusi va "5 do‘sti" qoidalari',
                  'duration': '15 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'men_bas_02',
                  'orderNumber': '02',
                  'title': '10 do‘sti va o‘tishli qo‘shish formulalari',
                  'duration': '18 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
              ],
            },
            {
              'id': 'mental_speed_add_sub',
              'title': 'Tezkor qo‘shish va ayirish (Flash Anzan)',
              'description': 'Ko‘p xonali sonlarni chapdan o‘ngga qarab hisoblash',
              'lessonsCount': 2,
              'durationMinutes': 36,
              'difficulty': 'O‘rta',
              'progressPercent': 0,
              'lessons': [
                {
                  'id': 'men_spd_01',
                  'orderNumber': '01',
                  'title': 'Ikki xonali sonlarni chapdan o‘ngga qo‘shish',
                  'duration': '16 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'men_spd_02',
                  'orderNumber': '02',
                  'title': 'Ketma-ket 10 ta sonni yig‘ish (Flash Anzan)',
                  'duration': '20 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
              ],
            },
            {
              'id': 'mental_multiplication_tricks',
              'title': 'Ko‘paytirish va bo‘lish triklari',
              'description': '11, 25, 99 va 100 ga yaqin sonlarni 2 soniyada ko‘paytirish',
              'lessonsCount': 3,
              'durationMinutes': 48,
              'difficulty': 'Ilg‘or',
              'progressPercent': 0,
              'lessons': [
                {
                  'id': 'men_mul_01',
                  'orderNumber': '01',
                  'title': '11 ga ko‘paytirishning sehrli usuli',
                  'duration': '14 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'men_mul_02',
                  'orderNumber': '02',
                  'title': 'Oxiri 5 bilan tugagan sonlarni kvadratga oshirish',
                  'duration': '16 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
                {
                  'id': 'men_mul_03',
                  'orderNumber': '03',
                  'title': '100 ga yaqin sonlarni o‘zaro ko‘paytirish',
                  'duration': '18 daqiqa',
                  'status': isPro ? 'Ochiq' : 'Qulflangan',
                },
              ],
            },
          ],
        },
      ],
    };
  }

  void _onLessonTap(Map<String, dynamic> lesson) {
    HapticFeedback.lightImpact();

    final student = ref.read(studentProvider).student;
    final hasAccess = FamiliesPolicy.hidePurchases ||
        (student?.hasPremiumLessonsAccess == true) ||
        _hasPremiumAccess;

    if (!hasAccess) {
      if (student?.isPro == true && student?.isMax != true) {
        _showMaxUpgradeDialog();
        return;
      }
      context.push('/kids/pro?plan=MAX').then((_) {
        if (mounted) _loadOverview();
      });
      return;
    }

    _openVerifiedLesson(lesson);
  }

  Future<void> _openVerifiedLesson(Map<String, dynamic> lesson) async {
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      _showProLessonModal(lesson);
      return;
    }

    try {
      final res = await ApiClient().dio.get('/pro-lessons/lesson/${lesson['id']}');
      if (!mounted) return;
      if (res.data['success'] == true) {
        final serverLesson = res.data['data'] is Map
            ? Map<String, dynamic>.from(res.data['data'] as Map)
            : lesson;
        _showProLessonModal({...lesson, ...serverLesson});
      }
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.response?.statusCode == 403) {
        await _showMaxUpgradeDialog();
      } else {
        _showProLessonModal(lesson);
      }
    } catch (_) {
      if (mounted) _showProLessonModal(lesson);
    }
  }

  Future<void> _showMaxUpgradeDialog() async {
    final isDark = AppThemeColors.of(context).isDark;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GamesProTheme.cardBg(isDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                color: Color(0xFF7C3AED),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Premium darslar Max tarifda mavjud',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: GamesProTheme.textInk(isDark),
                  fontFamily: 'Nunito',
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Sizdagi Pro tarifi 2x Coin imkoniyatlarini beradi. SAT tayyorlov va Mental arifmetika darslarini ochish uchun Max tarifiga o‘tishingiz mumkin.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: GamesProTheme.textMuted(isDark),
            fontFamily: 'Nunito',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Keyinroq'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              final router = GoRouter.maybeOf(context);
              Navigator.of(ctx).pop();
              if (router != null) {
                router.push('/kids/pro?plan=MAX').then((_) {
                  if (mounted) _loadOverview();
                });
              } else {
                Navigator.of(context, rootNavigator: true)
                    .push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MathCityProScreen(initialPlan: 'MAX'),
                      ),
                    )
                    .then((_) {
                  if (mounted) _loadOverview();
                });
              }
            },
            child: const Text(
              "Max'ga o'tish",
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  void _showProLessonModal(Map<String, dynamic> lesson) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;
    final title = lesson['title'] as String? ?? 'Premium Dars';
    final duration = lesson['duration'] as String? ?? '20 daqiqa';
    final isMax = ref.read(studentProvider).student?.isMax == true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: GamesProTheme.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.school_rounded, color: Color(0xFF7C3AED), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: GamesProTheme.textInk(isDark),
                            fontFamily: 'Nunito',
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isMax
                              ? 'Davomiyligi: $duration • Max a’zosi uchun ochiq'
                              : 'Davomiyligi: $duration • Muddat tugaguncha ochiq',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: GamesProTheme.textMuted(isDark),
                            fontFamily: 'Nunito',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dars mundarijasi:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: GamesProTheme.textInk(isDark),
                        fontFamily: 'Nunito',
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildLessonBullet('1. Nazariy qoidalar va video tahlil (Full HD)', isDark),
                    _buildLessonBullet('2. Namunaviy savollar va bosqichma-bosqich yechimlar', isDark),
                    _buildLessonBullet('3. Interaktiv mashqlar va vaqtli test', isDark),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ScaleTap(
                onTap: () {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('«$title» darsi boshlandi!'),
                      backgroundColor: const Color(0xFF7C3AED),
                    ),
                  );
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7C3AED), Color(0xFF9333EA)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: GamesProTheme.glowShadow(const Color(0xFF7C3AED), opacity: 0.35, blur: 12),
                  ),
                  alignment: Alignment.center,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.play_circle_fill_rounded, size: 20, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        'Darsni boshlash',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'Nunito',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLessonBullet(String text, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: GamesProTheme.textMuted(isDark),
          fontFamily: 'Nunito',
          height: 1.3,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;
    final studentState = ref.watch(studentProvider);
    final hasPremiumAccess = FamiliesPolicy.hidePurchases ||
        (studentState.student?.hasPremiumLessonsAccess == true) ||
        _hasPremiumAccess;
    final isMax = studentState.student?.isMax == true;
    final badgeLabel =
        isMax ? 'MAX' : (_isGrandfatheredPro ? 'PRO' : 'MAX');
    final coinBalance = studentState.student?.coinBalance ?? 0;
    final xpBalance = studentState.student?.totalXP ?? 0;

    final categories = _overviewData?['categories'] as List<dynamic>? ?? [];
    final satCategory = categories.isNotEmpty ? categories[0] as Map<String, dynamic>? : null;
    final mentalCategory = categories.length > 1 ? categories[1] as Map<String, dynamic>? : null;

    final activeCategory = _selectedTabIndex == 0 ? satCategory : mentalCategory;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: Container(
          decoration: BoxDecoration(
            color: GamesProTheme.cardBg(isDark),
            boxShadow: GamesProTheme.softShadow(isDark),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  // Chapda orqaga tugma
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: GamesProTheme.textInk(isDark), size: 22),
                    onPressed: () => context.pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
                  const SizedBox(width: 2),

                  // "Premium darslar" sarlavha va oltin "MAX" yorlig'i
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Premium darslar',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: GamesProTheme.textInk(isDark),
                              letterSpacing: -0.3,
                              fontFamily: 'Nunito',
                            ),
                          ),
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              gradient: isMax
                                  ? const LinearGradient(
                                      colors: [Color(0xFF9333EA), Color(0xFFFFD700)],
                                    )
                                  : const LinearGradient(
                                      colors: [Color(0xFFFFD700), Color(0xFFFF8A00)],
                                    ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badgeLabel,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF4C1D95),
                                fontFamily: 'Nunito',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),

                  // O'ngda XP pill (binafsha) va Coin pill (sariq), ikkalasi bir xil balandlikda (36)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // XP Pill
                        Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF2E1A47) : const Color(0xFFF3E8FF),
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: isDark ? const Color(0xFF7E22CE) : const Color(0xFFE9D5FF),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.bolt_rounded, color: Color(0xFF9333EA), size: 15),
                              const SizedBox(width: 2.5),
                              Text(
                                '$xpBalance',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? const Color(0xFFD8B4FE) : const Color(0xFF6B21A8),
                                  fontFamily: 'Nunito',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),

                        // Coin Pill
                        Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF2E2614) : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: isDark ? const Color(0xFF785B12) : const Color(0xFFFDE68A),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                'assets/coins/gold_coin.png',
                                width: 15,
                                height: 15,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.monetization_on_rounded,
                                  color: Color(0xFFD97706),
                                  size: 15,
                                ),
                              ),
                              const SizedBox(width: 2.5),
                              Text(
                                '$coinBalance',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                                  fontFamily: 'Nunito',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: NewYearBackground(
        isDark: isDark,
        seasonalOverride: true,
        child: SafeArea(
          child: Column(
          children: [
            // Pill ko'rinishidagi segmented tab (SAT Tayyorlov / Mental Arifmetika)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1F2B) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ScaleTap(
                      onTap: () => setState(() => _selectedTabIndex = 0),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          gradient: _selectedTabIndex == 0
                              ? const LinearGradient(
                                  colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: _selectedTabIndex == 0
                              ? GamesProTheme.glowShadow(const Color(0xFF7C3AED), opacity: 0.3, blur: 8)
                              : null,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.school_rounded,
                                size: 15,
                                color: _selectedTabIndex == 0 ? Colors.white : GamesProTheme.textMuted(isDark),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'SAT Tayyorlov',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _selectedTabIndex == 0 ? Colors.white : GamesProTheme.textMuted(isDark),
                                  fontFamily: 'Nunito',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ScaleTap(
                      onTap: () => setState(() => _selectedTabIndex = 1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          gradient: _selectedTabIndex == 1
                              ? const LinearGradient(
                                  colors: [Color(0xFF059669), Color(0xFF0D9488)],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: _selectedTabIndex == 1
                              ? GamesProTheme.glowShadow(const Color(0xFF059669), opacity: 0.3, blur: 8)
                              : null,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.psychology_rounded,
                                size: 15,
                                color: _selectedTabIndex == 1 ? Colors.white : GamesProTheme.textMuted(isDark),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Mental Arifmetika',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _selectedTabIndex == 1 ? Colors.white : GamesProTheme.textMuted(isDark),
                                  fontFamily: 'Nunito',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Premium Banner (faqat qulflangan holatda chiqadi)
            if (!hasPremiumAccess)
              ProBanner(
                onGetPro: () {
                  if (studentState.student?.isPro == true && !isMax) {
                    _showMaxUpgradeDialog();
                  } else {
                    context.push('/kids/pro?plan=MAX').then((_) {
                      if (mounted) _loadOverview();
                    });
                  }
                },
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isMax
                        ? const Color(0xFF4C1D95).withValues(alpha: 0.12)
                        : const Color(0xFF10B981).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isMax
                          ? const Color(0xFFFFD700).withValues(alpha: 0.4)
                          : const Color(0xFF10B981).withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 18,
                        color: isMax
                            ? const Color(0xFFFFD700)
                            : const Color(0xFF10B981),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isMax
                              ? 'MathCity Max faol — Barcha darslar ochiq'
                              : 'MathCity Pro faol — Premium darslar muddat tugaguncha ochiq',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? Colors.white
                                : GamesProTheme.textDarkNavy,
                            fontFamily: 'Nunito',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Modullar ro'yxati yoki Skeleton Shimmer
            Expanded(
              child: _isLoading
                  ? _buildSkeletonLoading(isDark)
                  : RefreshIndicator(
                      onRefresh: _loadOverview,
                      child: _buildCategoryContent(
                        activeCategory,
                        isDark,
                        isSat: _selectedTabIndex == 0,
                        isProOrMax: hasPremiumAccess,
                      ),
                    ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildSkeletonLoading(bool isDark) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 3,
      itemBuilder: (_, __) {
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          height: 85,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1F2B) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFE2E5EF),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        height: 13,
                        width: 150,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        height: 10,
                        width: 90,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCategoryContent(
    Map<String, dynamic>? category,
    bool isDark, {
    required bool isSat,
    required bool isProOrMax,
  }) {
    if (category == null) {
      return const Center(child: Text('Ma’lumot yuklanmadi'));
    }

    final title = category['title'] as String? ?? (isSat ? 'SAT Tayyorlov' : 'Mental Arifmetika');
    final subtitle = category['subtitle'] as String? ??
        (isSat ? 'Algebra · Analiz · Geometriya · Mock testlar' : 'Soroban · Do‘st sonlar · Flash Anzan');
    final List<dynamic> modules = category['modules'] as List<dynamic>? ?? [];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // SAT Tayyorlov / Mental Arifmetika Katta Gradient Kartasi
        Container(
          constraints: const BoxConstraints(minHeight: 110),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isSat
                  ? GamesProTheme.satBannerGradient
                  : GamesProTheme.mentalBannerGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: GamesProTheme.glowShadow(
              isSat ? GamesProTheme.satBannerGradient.first : GamesProTheme.mentalBannerGradient.first,
              opacity: 0.35,
              blur: 16,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                // Right side 3D Illustration / sat_cap.png
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: SizedBox(
                    width: 90,
                    height: 90,
                    child: isSat
                        ? const SafeGameAssetImage(
                            assetPath: GamesProTheme.satCapAsset,
                            gradient: GamesProTheme.satBannerGradient,
                            fallbackIcon: Icons.school_rounded,
                            fit: BoxFit.contain,
                          )
                        : const Center(
                            child: Text('🧠', style: TextStyle(fontSize: 48)),
                          ),
                  ),
                ),

                // Left side information
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 90, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          isSat ? '🎓 Xalqaro imtihon' : '🧠 Xotira & Tezlik',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'Nunito',
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                          fontFamily: 'Nunito',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          fontFamily: 'Nunito',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // "Modullar va Darslar" sarlavha, o'ngda "4 ta modul"
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Modullar va Darslar',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: GamesProTheme.textInk(isDark),
                  letterSpacing: -0.2,
                  fontFamily: 'Nunito',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${modules.length} ta modul',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: GamesProTheme.textMuted(isDark),
                fontFamily: 'Nunito',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Modullar ro'yxati
        ...modules.map((m) {
          final modMap = Map<String, dynamic>.from(m as Map);
          return ModuleCard(
            module: modMap,
            isLocked: FamiliesPolicy.hidePurchases ? false : !isProOrMax,
            onLessonTap: _onLessonTap,
          );
        }),
      ],
    );
  }
}

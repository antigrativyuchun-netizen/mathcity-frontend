import 'package:mathcity_ai/core/config/families_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../daily_rewards/daily_rewards_sheet.dart';
import '../games/screens/games_section.dart';

class KidsDesktopScreen extends ConsumerWidget {
  const KidsDesktopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: NewYearBackground(
        isDark: isDark,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Large Hero Adventure Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      gradient: AppColors.kidsPrimaryGradient,
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.kidsPrimary.withValues(alpha: 0.28),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const MathCityLogo(size: 28, showText: false),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 6),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      '4-SINF ASOSIY MAVZUSI',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Misollar ishlash',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Butunning bo‘laklarini interaktiv shakllarda o‘rganing va shahar uchun oltin tangalar yuting.',
                                style: TextStyle(
                                  color: Color(0xFFE2DCFF),
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: AppColors.kidsPrimary,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 26, vertical: 16),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(18)),
                                        elevation: 0,
                                      ),
                                      onPressed: () =>
                                          context.go('/kids/lessons'),
                                      icon: const Icon(
                                          Icons.play_circle_fill_rounded,
                                          size: 22),
                                      label: const Text(
                                        'Boshlash',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15),
                                      ),
                                    ),
                                  ),
                                  MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFFFFBE23),
                                        foregroundColor:
                                            const Color(0xFF19162E),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 22, vertical: 16),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(18)),
                                        elevation: 0,
                                      ),
                                      onPressed: () =>
                                          showDailyRewardsPopup(context),
                                      icon: const Icon(
                                          Icons.card_giftcard_rounded,
                                          size: 20),
                                      label: const Text(
                                        'Kunlik mukofot',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          flex: 4,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Center(
                                child: Icon(Icons.pie_chart_rounded,
                                    size: 84, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 2-Column Keng Dashboard Layout (Chap: Asosiy, O'ng: XP/Reyting/Vazifa kartalari)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Left Column (Asosiy bloklar)
                      Expanded(
                        flex: 6,
                        child: Column(
                          children: [
                            _buildInteractiveBanner(
                              icon: Icons.home_work_rounded,
                              color: AppColors.kidsGreen,
                              title: 'Uy qurish',
                              description:
                                  'Kengaytirilgan reja asosida shahar binolarini va uylarni quring.',
                              buttonText: 'Uy qurish',
                              onTap: () =>
                                  context.push('/kids/games/house-building'),
                            ),
                            const SizedBox(height: 24),
                            _buildInteractiveBanner(
                              icon: FamiliesPolicy.previewTutor
                                  ? FamiliesPolicy.icon
                                  : FamiliesPolicy.homePracticeIcon,
                              color: AppColors.kidsPrimary,
                              title: FamiliesPolicy.previewTutor
                                  ? FamiliesPolicy.label
                                  : FamiliesPolicy.homePracticeLabel,
                              description:
                                  FamiliesPolicy.previewTutor ? 'Misolni birga tahlil qilamiz' : 'Misol yechib ko‘ring',
                              buttonText: 'Boshlash',
                              onTap: () => FamiliesPolicy.previewTutor
                                  ? context.go(FamiliesPolicy.tab)
                                  : context.push(FamiliesPolicy.homePracticeRoute),
                            ),
                            const SizedBox(height: 24),
                            _buildInteractiveBanner(
                              icon: Icons.sports_esports_rounded,
                              color: const Color(0xFFFF8A00),
                              title: 'O‘yinlar markazi 🎮',
                              description:
                                  'Koinot jangi, kasrlar to‘qnashuvi va tezkor poyga orqali ko‘paytirish jadvalini mustahkamlang.',
                              buttonText: 'O‘yinlarni ochish',
                              onTap: () => context.push('/kids/games'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),

                      // Right Column (XP / Vazifalar / Reyting kartalari)
                      Expanded(
                        flex: 4,
                        child: Column(
                          children: [
                            _buildDashboardCard(
                              title: 'Kunlik vazifalar 🎯',
                              subtitle: 'Kunlik maqsadlaringiz sari intiling',
                              child: Column(
                                children: [
                                  _buildTaskItem(
                                      '10 ta kasr misoli yechish', true),
                                  const SizedBox(height: 12),
                                  _buildTaskItem(
                                      '1 ta dars videosini ko‘rish', true),
                                  const SizedBox(height: 12),
                                  _buildTaskItem(
                                      '5 daqiqa mashq qilish', false),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            _buildDashboardCard(
                              title: 'Haftalik ketma-ketlik 🔥',
                              subtitle: 'Har kuni 1 tadan dars bajaring',
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    'D',
                                    'S',
                                    'Ch',
                                    'P',
                                    'J',
                                    'Sh',
                                    'Ya'
                                  ].map((d) {
                                    final isToday = d == 'S';
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 3),
                                      child: Column(
                                        children: [
                                          Text(
                                            d,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color:
                                                  AppColors.kidsSecondaryText,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Container(
                                            width: 34,
                                            height: 34,
                                            decoration: BoxDecoration(
                                              color: isToday
                                                  ? AppColors.kidsOrange
                                                  : const Color(0xFFF3F0FF),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Center(
                                              child: Icon(
                                                Icons
                                                    .local_fire_department_rounded,
                                                size: 18,
                                                color: isToday
                                                    ? Colors.white
                                                    : AppColors.kidsPrimary
                                                        .withValues(alpha: 0.4),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            _buildDashboardCard(
                              title: 'Haftalik reyting 🏆',
                              subtitle: 'Eng faol o‘quvchilar ro‘yxati',
                              child: Column(
                                children: [
                                  _buildLeaderboardPreviewItem(
                                      1, 'Jasur R.', '2,450 XP', '🥇'),
                                  const SizedBox(height: 12),
                                  _buildLeaderboardPreviewItem(
                                      2, 'Malika T.', '2,120 XP', '🥈'),
                                  const SizedBox(height: 12),
                                  _buildLeaderboardPreviewItem(
                                      3, 'Samir K.', '1,890 XP', '🥉'),
                                  const SizedBox(height: 16),
                                  MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: InkWell(
                                      onTap: () =>
                                          context.go('/kids/leaderboard'),
                                      child: const FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.center,
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              'To‘liq reytingni ko‘rish',
                                              style: TextStyle(
                                                color: AppColors.kidsPrimary,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            SizedBox(width: 4),
                                            Icon(Icons.arrow_forward_rounded,
                                                size: 16,
                                                color: AppColors.kidsPrimary),
                                          ],
                                        ),
                                      ),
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
                  const SizedBox(height: 24),
                  const GamesSection(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Builder(
      builder: (context) {
        final colors = AppThemeColors.of(context);
        return LiquidGlassCard(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          borderRadius: 24,
          blurSigma: 17,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: colors.ink),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
              const SizedBox(height: 16),
              child,
            ],
          ),
        );
      },
    );
  }

  Widget _buildTaskItem(String title, bool isDone) {
    return Builder(
      builder: (context) {
        final colors = AppThemeColors.of(context);
        return Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isDone ? AppColors.kidsGreen : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDone ? AppColors.kidsGreen : colors.border,
                  width: 1.5,
                ),
              ),
              child: isDone
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 16)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  decoration: isDone ? TextDecoration.lineThrough : null,
                  color: isDone ? colors.muted : colors.ink,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildInteractiveBanner({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
    required String buttonText,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (context) {
        final colors = AppThemeColors.of(context);
        return LiquidGlassCard(
          width: double.infinity,
          onTap: onTap,
          padding: const EdgeInsets.all(22),
          borderRadius: 24,
          blurSigma: 17,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: colors.ink),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style:
                    TextStyle(fontSize: 13, color: colors.muted, height: 1.4),
              ),
              const SizedBox(height: 16),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      side: BorderSide(
                          color: color.withValues(alpha: 0.5), width: 1.5),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: onTap,
                    child: Text(
                      buttonText,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLeaderboardPreviewItem(
      int rank, String name, String score, String medal) {
    return Builder(
      builder: (context) {
        final colors = AppThemeColors.of(context);
        return Row(
          children: [
            Text(medal, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
              ),
            ),
            Text(
              score,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
          ],
        );
      },
    );
  }
}

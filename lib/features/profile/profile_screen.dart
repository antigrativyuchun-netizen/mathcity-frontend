import '../../core/widgets/media_disclosure.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/config/families_policy.dart';
import '../../core/responsive/app_responsive_scaffold.dart';
import '../../core/responsive/responsive.dart';
import '../../core/responsive/screen_size.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/pricing/pricing_provider.dart';
import '../../core/widgets/kids_shell_layout.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../core/widgets/mathcity_bottom_nav.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../shared/widgets/glass_bottom_nav.dart';
import '../../core/widgets/xp_coin.dart';
import '../../shared/models/student_model.dart';
import '../../shared/models/weekly_activity_model.dart';
import '../../shared/providers/student_provider.dart';
import '../../shared/providers/support_provider.dart';
import '../daily_rewards/daily_rewards_sheet.dart';
import '../daily_tasks/daily_tasks_screen.dart';
import 'hudud_session_provider.dart';
import 'widgets/profile_subscription_card.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.today});

  final DateTime? today;
  
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // Animation Controllers
  late AnimationController _entranceController;
  late AnimationController _flameController;
  late AnimationController _xpController;
  late AnimationController _columnGrowthController;

  final ImagePicker _picker = ImagePicker();
  bool _isUploadingAvatar = false;
  List<Map<String, dynamic>> _weeklyActivity = [];
  bool _isLoadingWeekly = true;
  StudentNotifier? _studentNotifier;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _studentNotifier = ref.read(studentProvider.notifier);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Reserve all seven columns before first paint, even without a session.
    _setActivityDays(null);
    _isLoadingWeekly = ref.read(studentProvider).isAuthenticated;
    if (_isLoadingWeekly) unawaited(_loadWeeklyActivity());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !ref.read(studentProvider).isAuthenticated) return;
      ref.read(studentProvider.notifier).startHeartbeat();
      ref.read(supportUnreadProvider.notifier).refreshUnreadCount();
    });

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();

    _flameController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _xpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _xpController.forward();
    });

    _columnGrowthController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) _columnGrowthController.forward();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_flameController.isAnimating) _flameController.repeat(reverse: true);
      final notifier = _studentNotifier;
      if (notifier != null) unawaited(notifier.refreshProfile());
      unawaited(ref.read(pricingProvider.notifier).refreshPricing());
    } else {
      if (_flameController.isAnimating) _flameController.stop();
    }

  }

  void _copyUsername(String username) {
    if (username.isEmpty) return;
    Clipboard.setData(ClipboardData(text: username));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Username nusxalandi'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _studentNotifier?.stopHeartbeat();
    _entranceController.dispose();
    _flameController.dispose();
    _xpController.dispose();
    _columnGrowthController.dispose();
    super.dispose();
  }

  Future<void> _loadWeeklyActivity() async {
    final data = await ref.read(studentProvider.notifier).fetchWeeklyActivity();
    if (!mounted) return;
    setState(() {
      _setActivityDays(data);
      _isLoadingWeekly = false;
    });
  }

  void _setActivityDays(Map<String, dynamic>? data) {
    final week = data?['week'];
    final days = data?['days'];
    if (week is List && week.isNotEmpty) {
      _weeklyActivity = week.whereType<Map<String, dynamic>>().toList();
    } else if (days is List && days.isNotEmpty || _weeklyActivity.isEmpty) {
      final hasScores = days is List && days.isNotEmpty;
      final activity = hasScores
          ? WeeklyActivityData.fromJson(data!)
          : WeeklyActivityData.empty(today: widget.today);
      _weeklyActivity = [
        for (final day in activity.days)
          {
            'dayKey': day.weekday,
            'dayName': day.weekdayName,
            // Supabase reports points. Legacy responses report minutes.
            if (hasScores) 'score': day.score else 'minutes': 0,
            'lessonsDone': day.lessonsCompleted,
            'problemsSolved': day.correctAnswers,
            'isToday': day.isToday,
          },
      ];
    }
  }

  String _activityLabel(Map<String, dynamic> day) => day['score'] is num
      ? "${day['score']} ball"
      : "${day['minutes'] ?? 0} min";

  void _showStudyHistorySheet() async {
    HapticFeedback.lightImpact();
    final colors = AppThemeColors.of(context);
    final history =
        await ref.read(studentProvider.notifier).fetchStudyHistory();
    if (!mounted) return;

    final days = history != null && history['history'] != null
        ? List<Map<String, dynamic>>.from(history['history'])
        : <Map<String, dynamic>>[];
    final totalMin = history != null
        ? (history['totalMinutes'] ?? 0)
        : (ref.read(studentProvider).student?.studyMinutes ?? 0);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.muted.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'O‘qish vaqti tarixi',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Jami: $totalMin min',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (days.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'So‘nggi 7 kunda o‘rganish qayd etilmagan.',
                      style: TextStyle(color: colors.muted, fontSize: 13),
                    ),
                  ),
                )
              else
                ...days.map((d) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: colors.field,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${d['dayName']} (${d['date']})',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                        Text(
                          '${d['minutes']} daqiqa',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  void _showDayActivityDetail(Map<String, dynamic> day) {
    HapticFeedback.selectionClick();
    final dayName = day['dayName'] ?? day['dayKey'] ?? 'Kun';
    final activity = _activityLabel(day);
    final lessons = day['lessonsDone'] ?? 0;
    final problems = day['problemsSolved'] ?? 0;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1C1450),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        duration: const Duration(seconds: 3),
        content: Text(
          '$dayName · $activity · $lessons dars · $problems ta misol',
          style: const TextStyle(
              fontWeight: FontWeight.w700, color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }

  Future<void> _handleRefresh() async {
    HapticFeedback.lightImpact();
    await Future.wait([
      ref.read(studentProvider.notifier).refreshProfile(),
      _loadWeeklyActivity(),
    ]);
    _xpController.reset();
    _xpController.forward();
    _columnGrowthController.reset();
    _columnGrowthController.forward();
  }

  void _showAvatarOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final colors = AppThemeColors.of(context);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.muted.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Profil rasmini o‘zgartirish',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.primary.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.photo_library_rounded,
                          color: colors.primary),
                    ),
                    title: Text(
                      'Galereyadan tanlash',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: colors.ink),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _pickImage(ImageSource.gallery);
                    },
                  ),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.primary.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child:
                          Icon(Icons.camera_alt_rounded, color: colors.primary),
                    ),
                    title: Text(
                      'Kameradan olish',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: colors.ink),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _pickImage(ImageSource.camera);
                    },
                  ),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.delete_outline_rounded,
                          color: Color(0xFFEF4444)),
                    ),
                    title: const Text(
                      'Rasmni o‘chirish',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFEF4444)),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _removeAvatar();
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final st = ref.read(studentProvider).student;
    if (st == null || st.isGuest || !MediaDisclosure.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Profil suratini saqlash uchun avval hisobingizga kiring.'),
          backgroundColor: Color(0xFF6A4CFF),
        ),
      );
      return;
    }
    if (!await MediaDisclosure.confirm(context, MediaUse.avatar) || !mounted) return;
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
        requestFullMetadata: false,
      );

      if (pickedFile == null) return;

      final bytes = await MediaDisclosure.imagePixels(await pickedFile.readAsBytes());
      if (!mounted || !MediaDisclosure.available) return;
      if (bytes.lengthInBytes > 2 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rasm hajmi 2 MB dan oshmasligi kerak.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
        return;
      }

      setState(() => _isUploadingAvatar = true);

      final base64String = 'data:image/png;base64,${base64Encode(bytes)}';
      final success =
          await ref.read(studentProvider.notifier).updateAvatar(base64String);

      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profil rasmi muvaffaqiyatli yangilandi!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rasmni yuklashda xatolik yuz berdi.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rasmni tanlashda xatolik yuz berdi.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _removeAvatar() async {
    setState(() => _isUploadingAvatar = true);
    await ref.read(studentProvider.notifier).updateAvatar('');
    if (mounted) {
      setState(() => _isUploadingAvatar = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil rasmi o‘chirildi.'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  }

  void _showEditProfileDialog(StudentModel student) {
    final nameController = TextEditingController(text: student.displayName);
    int selectedGrade = student.grade;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final colors = AppThemeColors.of(context);
          return AlertDialog(
            backgroundColor: colors.card,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Text(
              'Profilni tahrirlash',
              style: TextStyle(fontWeight: FontWeight.w800, color: colors.ink),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ism va familiya',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: colors.muted)),
                const SizedBox(height: 6),
                TextField(
                  controller: nameController,
                  style:
                      TextStyle(color: colors.ink, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: colors.bg,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: colors.border)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Sinf',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: colors.muted)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: colors.bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: selectedGrade,
                      isExpanded: true,
                      dropdownColor: colors.card,
                      items: List.generate(11, (i) => i + 1).map((g) {
                        return DropdownMenuItem<int>(
                          value: g,
                          child: Text('$g-sinf',
                              style: TextStyle(
                                  color: colors.ink,
                                  fontWeight: FontWeight.w600)),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedGrade = val);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Bekor qilish',
                    style: TextStyle(
                        color: colors.muted, fontWeight: FontWeight.w700)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  final newName = nameController.text.trim();
                  if (newName.isNotEmpty) {
                    await ref
                        .read(studentProvider.notifier)
                        .updateProfileDetails(
                          displayName: newName,
                          grade: selectedGrade,
                        );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Saqlash',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final studentState = ref.watch(studentProvider);
    final student = studentState.student;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnim = MediaQuery.of(context).disableAnimations;

    final name = student?.displayName ?? 'Mirzobek Nematov';
    final username = student?.username ?? '';
    final grade = student?.grade ?? 4;
    final coins = student?.coinBalance ?? 0;
    final xp = student?.totalXP ?? 10;
    final level = student?.level ?? 1;
    final nextLevelXP = 100;
    final isPro = student?.subscription.isProActive == true;

    final joinedText = _formatJoinDate(student?.createdAt);

    if (!context.isCompact) {
      return _buildWideProfile(
        colors: colors,
        isDark: isDark,
        disableAnim: disableAnim,
        student: student,
        name: name,
        username: username,
        grade: grade,
        joinedText: joinedText,
        level: level,
        xp: xp,
        nextLevelXP: nextLevelXP,
        isPro: isPro,
        coins: coins,
      );
    }

    final xpInLevel = xp % 100;
    final xpRemaining = (100 - xpInLevel).clamp(0, 100);
    final totalWeeklyValue = _weeklyActivity.fold<int>(
      0,
      (sum, d) => sum + (((d['score'] ?? d['minutes'] ?? 0) as num).toInt()),
    );
    final todayData = _weeklyActivity.isNotEmpty
        ? _weeklyActivity.firstWhere(
            (d) => d['isToday'] == true,
            orElse: () => _weeklyActivity.first,
          )
        : null;
    final todayMins = student?.studyMinutes ??
        ((todayData?['minutes'] ?? todayData?['score'] ?? 0) as num).toInt();

    return Scaffold(
      backgroundColor: AtelierColors.bg(isDark),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: RefreshIndicator(
                onRefresh: _handleRefresh,
                color: AtelierColors.teal,
                backgroundColor: AtelierColors.card(isDark),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics()),
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom: GlassBottomNav.scrollBottomPadding(
                      context,
                      extra: 14,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // a) Warm Atelier Profil Header (Logo + Title/Sub + Bell & Dark Mode)
                      _buildEntranceWidget(
                        index: 0,
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AtelierColors.card(isDark),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isDark
                                      ? AtelierColors.borderDark
                                      : Colors.white,
                                  width: 2,
                                ),
                                boxShadow: LiquidGlassMotion.limitedDevice
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: AtelierColors.teal.withValues(
                                              alpha: isDark ? 0.28 : 0.20),
                                          blurRadius: 14,
                                          offset: const Offset(0, 5),
                                        ),
                                      ],
                              ),
                              child: const ClipRRect(
                                borderRadius:
                                    BorderRadius.all(Radius.circular(14)),
                                child: MathCityLogo(size: 40, showText: false),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Profil',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: AtelierColors.ink(isDark),
                                      height: 1.15,
                                    ),
                                  ),
                                  Text(
                                    'Shaxsiy kabinet va natijalar',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AtelierColors.muted(isDark),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                _buildCircleIconButton(
                                  icon: Icons.notifications_none_rounded,
                                  onTap: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            'Yangi bildirishnomalar yo‘q.'),
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                ),
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: AtelierColors.copperFor(isDark),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AtelierColors.card(isDark),
                                        width: 1.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 8),
                            _buildCircleIconButton(
                              icon: isDark
                                  ? Icons.wb_sunny_outlined
                                  : Icons.dark_mode_outlined,
                              onTap: () {
                                ref
                                    .read(themeModeProvider.notifier)
                                    .toggleTheme();
                                HapticFeedback.selectionClick();
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // b) Showpiece Student Profile Hero Card
                      _buildEntranceWidget(
                        index: 1,
                        child: Container(
                          width: double.infinity,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: AtelierColors.card(isDark),
                            borderRadius: BorderRadius.circular(24),
                            border:
                                Border.all(color: AtelierColors.border(isDark)),
                            boxShadow: LiquidGlassMotion.limitedDevice
                                ? null
                                : AtelierColors.cardShadow(isDark),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Deep Emerald Top Banner
                              Container(
                                width: double.infinity,
                                padding:
                                    const EdgeInsets.fromLTRB(14, 13, 14, 42),
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AtelierColors.tealDeep,
                                      AtelierColors.teal,
                                      AtelierColors.tealMid,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4.5),
                                          decoration: BoxDecoration(
                                            color: AtelierColors.tealDeep
                                                .withValues(alpha: 0.78),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.20),
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              CircleAvatar(
                                                radius: 3,
                                                backgroundColor:
                                                    AtelierColors.copperSoft,
                                              ),
                                              SizedBox(width: 6),
                                              Text(
                                                'MATHCITY O‘QUVCHISI',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 0.5,
                                                  color: AtelierColors.tealSoft,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      flex: 1,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerRight,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AtelierColors.tealDeep
                                                    .withValues(alpha: 0.85),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.20),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.military_tech_rounded,
                                                    size: 12,
                                                    color: AtelierColors
                                                        .copperSoft,
                                                  ),
                                                  const SizedBox(width: 3),
                                                  Text(
                                                    '#${student?.rank ?? 1}',
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 9,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AtelierColors.copperSoft,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '$level-daraja',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AtelierColors.copper,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Overlapping Rounded-Square Avatar + Name + Tahrirlash + Chips + XP Box
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 0, 14, 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Transform.translate(
                                      offset: const Offset(0, -28),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              Container(
                                                width: 78,
                                                height: 78,
                                                decoration: BoxDecoration(
                                                  color: AtelierColors.tint(
                                                      isDark),
                                                  borderRadius:
                                                      BorderRadius.circular(22),
                                                  border: Border.all(
                                                    color: isDark
                                                        ? AtelierColors.cardDark
                                                        : Colors.white,
                                                    width: 3.5,
                                                  ),
                                                  boxShadow: const [
                                                    BoxShadow(
                                                      color: Color(0x38047857),
                                                      blurRadius: 16,
                                                      offset: Offset(0, 6),
                                                    ),
                                                  ],
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  child: _buildAvatarImage(
                                                      student?.avatarUrl,
                                                      colors),
                                                ),
                                              ),
                                              if (_isUploadingAvatar)
                                                Positioned.fill(
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              22),
                                                      color: Colors.black
                                                          .withValues(
                                                              alpha: 0.45),
                                                    ),
                                                    child: const Center(
                                                      child: SizedBox(
                                                        width: 24,
                                                        height: 24,
                                                        child:
                                                            CircularProgressIndicator(
                                                          color: Colors.white,
                                                          strokeWidth: 2.5,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              Positioned(
                                                right: -4,
                                                bottom: -4,
                                                child: Semantics(
                                                  button: true,
                                                  label: 'Rasmni o‘zgartirish',
                                                  child: InkWell(
                                                    onTap: _showAvatarOptions,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                    child: Container(
                                                      width: 30,
                                                      height: 30,
                                                      decoration: BoxDecoration(
                                                        color:
                                                            AtelierColors.teal,
                                                        shape: BoxShape.circle,
                                                        border: Border.all(
                                                          color: isDark
                                                              ? AtelierColors
                                                                  .cardDark
                                                              : Colors.white,
                                                          width: 2,
                                                        ),
                                                      ),
                                                      child: const Icon(
                                                        Icons
                                                            .camera_alt_rounded,
                                                        color: Colors.white,
                                                        size: 14,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            flex: 2,
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                  bottom: 2),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: AtelierColors.ink(
                                                          isDark),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  GestureDetector(
                                                    onTap: username.isNotEmpty
                                                        ? () => _copyUsername(
                                                            username)
                                                        : null,
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Flexible(
                                                          child: Text(
                                                            username.isEmpty
                                                                ? 'Username yo‘q'
                                                                : '@$username',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 12.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: AtelierColors
                                                                  .muted(
                                                                      isDark),
                                                            ),
                                                          ),
                                                        ),
                                                        if (username
                                                            .isNotEmpty) ...[
                                                          const SizedBox(
                                                              width: 4),
                                                          Icon(
                                                            Icons.copy_rounded,
                                                            size: 13,
                                                            color: AtelierColors
                                                                .tealAccent(
                                                                    isDark),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            flex: 1,
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerRight,
                                              child: GestureDetector(
                                                onTap: student != null
                                                    ? () =>
                                                        _showEditProfileDialog(
                                                            student)
                                                    : null,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 10,
                                                      vertical: 7),
                                                  decoration: BoxDecoration(
                                                    color: AtelierColors.tint(
                                                        isDark),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                    border: Border.all(
                                                      color:
                                                          AtelierColors.border(
                                                              isDark),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.edit_rounded,
                                                        size: 14,
                                                        color: AtelierColors
                                                            .tealAccent(isDark),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        'Tahrirlash',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: AtelierColors
                                                              .tealAccent(
                                                                  isDark),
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

                                    // Info Chips: Grade + Joined Date + Streak
                                    Transform.translate(
                                      offset: const Offset(0, -14),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: AtelierColors.tealSoftFor(
                                                  isDark),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.school_rounded,
                                                  size: 13,
                                                  color:
                                                      AtelierColors.tealAccent(
                                                          isDark),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '$grade-sinf o‘quvchisi',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: AtelierColors
                                                        .tealAccent(isDark),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: AtelierColors.tint(isDark),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: AtelierColors.border(
                                                    isDark),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.calendar_today_rounded,
                                                  size: 12,
                                                  color: AtelierColors.muted(
                                                      isDark),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  joinedText,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: AtelierColors.muted(
                                                        isDark),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color:
                                                  AtelierColors.copperSoftFor(
                                                      isDark),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons
                                                      .local_fire_department_rounded,
                                                  size: 13,
                                                  color:
                                                      AtelierColors.copperFor(
                                                          isDark),
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  '${student?.currentStreak ?? 0} kun seriya',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        AtelierColors.copperFor(
                                                            isDark),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // Embedded XP Progress Box
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AtelierColors.tint(isDark)
                                            .withValues(alpha: 0.75),
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: AtelierColors.border(isDark),
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 22,
                                                    height: 22,
                                                    decoration:
                                                        const BoxDecoration(
                                                      color: AtelierColors.teal,
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: const Icon(
                                                      Icons.bolt_rounded,
                                                      size: 14,
                                                      color: AtelierColors
                                                          .copperSoft,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 7),
                                                  Text(
                                                    '$xpInLevel / 100 XP',
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: AtelierColors.ink(
                                                          isDark),
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures()
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Flexible(
                                                child: Text(
                                                  '${level + 1}-darajagacha $xpRemaining XP',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AtelierColors.muted(
                                                        isDark),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Container(
                                            width: double.infinity,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: AtelierColors.card(isDark),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: AnimatedBuilder(
                                              animation: _xpController,
                                              builder: (context, child) {
                                                final progress =
                                                    (xpInLevel / nextLevelXP)
                                                        .clamp(0.08, 1.0);
                                                final w = progress *
                                                    (disableAnim
                                                        ? 1.0
                                                        : _xpController.value);
                                                return FractionallySizedBox(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  widthFactor: w,
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      gradient: AtelierColors
                                                          .emeraldProgressGradient,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              999),
                                                    ),
                                                  ),
                                                );
                                              },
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

                      // b.1) Optional RAM-only "Hududim" section (UZ 18+ signed-in only)
                      _buildEntranceWidget(
                        index: 2,
                        child: const HududProfileSection(),
                      ),

                      const SizedBox(height: 14),

                      // c) 3-Column Combined Stats Card (Tangalar | XP bal | Do‘stlar)
                      _buildEntranceWidget(
                        index: 3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 8),
                          decoration: BoxDecoration(
                            color: AtelierColors.card(isDark),
                            borderRadius: BorderRadius.circular(24),
                            border:
                                Border.all(color: AtelierColors.border(isDark)),
                            boxShadow: LiquidGlassMotion.limitedDevice
                                ? null
                                : AtelierColors.cardShadow(isDark),
                          ),
                          child: IntrinsicHeight(
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildAtelierTripleStat(
                                    isDark: isDark,
                                    icon: Icons.monetization_on_rounded,
                                    iconBg: AtelierColors.copperSoftFor(isDark),
                                    iconColor: AtelierColors.copperFor(isDark),
                                    value: '$coins',
                                    label: 'Tangalar',
                                  ),
                                ),
                                VerticalDivider(
                                  width: 1,
                                  thickness: 1,
                                  color: AtelierColors.border(isDark)
                                      .withValues(alpha: 0.7),
                                ),
                                Expanded(
                                  child: _buildAtelierTripleStat(
                                    isDark: isDark,
                                    icon: Icons.bolt_rounded,
                                    iconBg: AtelierColors.teal,
                                    iconColor: AtelierColors.copperSoft,
                                    value: '$xp',
                                    label: 'XP bal',
                                  ),
                                ),
                                VerticalDivider(
                                  width: 1,
                                  thickness: 1,
                                  color: AtelierColors.border(isDark)
                                      .withValues(alpha: 0.7),
                                ),
                                Expanded(
                                  child: _buildAtelierTripleStat(
                                    isDark: isDark,
                                    icon: Icons.people_alt_rounded,
                                    iconBg: AtelierColors.tealSoftFor(isDark),
                                    iconColor: AtelierColors.tealAccent(isDark),
                                    value: '${student?.friendsCount ?? 0}',
                                    label: 'Do‘stlar',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // d) Deep Emerald Subscription Card
                      _buildEntranceWidget(
                        index: 4,
                        child: _buildProCard(colors, isPro, disableAnim),
                      ),

                      const SizedBox(height: 14),

                      // e) 2-Column Activity Mini Cards (Bugun · Tarix & Darslar)
                      _buildEntranceWidget(
                        index: 4,
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _showStudyHistorySheet,
                                child: _buildDetailStatTile(
                                  icon: Icons.access_time_rounded,
                                  iconBg: AtelierColors.tint(isDark),
                                  iconColor: AtelierColors.tealAccent(isDark),
                                  value: _formatStudyMinutes(
                                      student?.studyMinutes ?? 0),
                                  label: 'Bugun • Tarix',
                                  colors: colors,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildDetailStatTile(
                                icon: Icons.menu_book_rounded,
                                iconBg: AtelierColors.copperSoftFor(isDark),
                                iconColor: AtelierColors.copperFor(isDark),
                                value:
                                    '${student?.completedLessonsCount ?? 0} dars • ${student?.completedTopicsCount ?? 0} mavzu',
                                label: 'Darslar',
                                colors: colors,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // f) Warm Atelier Haftalik faollik Card
                      _buildEntranceWidget(
                        index: 5,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: AtelierColors.card(isDark),
                            borderRadius: BorderRadius.circular(24),
                            border:
                                Border.all(color: AtelierColors.border(isDark)),
                            boxShadow: LiquidGlassMotion.limitedDevice
                                ? null
                                : AtelierColors.cardShadow(isDark),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Haftalik faollik',
                                          style: TextStyle(
                                            fontSize: 16.5,
                                            fontWeight: FontWeight.w800,
                                            color: AtelierColors.ink(isDark),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Bugun: $todayMins daqiqa faollik',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AtelierColors.muted(isDark),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color:
                                          AtelierColors.copperSoftFor(isDark),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AtelierColors.copperFor(isDark)
                                            .withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.local_fire_department_rounded,
                                          color:
                                              AtelierColors.copperFor(isDark),
                                          size: 14,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${student?.currentStreak ?? 0} kunlik seriya',
                                          style: TextStyle(
                                            color:
                                                AtelierColors.copperFor(isDark),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 116),
                                child: _isLoadingWeekly
                                    ? Center(
                                        child: CircularProgressIndicator(
                                          color:
                                              AtelierColors.tealAccent(isDark),
                                        ),
                                      )
                                    : Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: List.generate(
                                            _weeklyActivity.length, (i) {
                                          final dayData = _weeklyActivity[i];
                                          final value = ((dayData['score'] ??
                                                  dayData['minutes'] ??
                                                  0) as num)
                                              .toInt();
                                          final isToday =
                                              dayData['isToday'] == true;
                                          final dayLabel = (dayData['dayKey'] ??
                                              dayData['day'] ??
                                              '') as String;
                                          final isHighlighted =
                                              isToday || value > 0;
                                          const maxBarH = 62.0;
                                          final fillH = value == 0
                                              ? (isToday ? 42.0 : 0.0)
                                              : (value / 15.0 * maxBarH)
                                                  .clamp(18.0, maxBarH);

                                          return Expanded(
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                _showDayActivityDetail(dayData);
                                              },
                                              child: Container(
                                                margin: EdgeInsets.only(
                                                  right: i ==
                                                          _weeklyActivity
                                                                  .length -
                                                              1
                                                      ? 0
                                                      : 6,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 8,
                                                        horizontal: 4),
                                                decoration: BoxDecoration(
                                                  color: isHighlighted
                                                      ? AtelierColors
                                                          .tealSoftFor(isDark)
                                                      : AtelierColors.tint(
                                                              isDark)
                                                          .withValues(
                                                              alpha: 0.65),
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color: isHighlighted
                                                        ? AtelierColors.teal
                                                            .withValues(
                                                                alpha: 0.25)
                                                        : AtelierColors.border(
                                                                isDark)
                                                            .withValues(
                                                                alpha: 0.5),
                                                  ),
                                                ),
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.end,
                                                  children: [
                                                    SizedBox(
                                                      height: 14,
                                                      child: isHighlighted
                                                          ? Text(
                                                              value > 0
                                                                  ? '${value}d'
                                                                  : '1d',
                                                              style: TextStyle(
                                                                fontSize: 10,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                color: AtelierColors
                                                                    .tealAccent(
                                                                        isDark),
                                                              ),
                                                            )
                                                          : null,
                                                    ),
                                                    const SizedBox(height: 4),
                                                    SizedBox(
                                                      height: maxBarH,
                                                      child: Align(
                                                        alignment: Alignment
                                                            .bottomCenter,
                                                        child: AnimatedBuilder(
                                                          animation:
                                                              _columnGrowthController,
                                                          builder: (_, __) {
                                                            final animVal =
                                                                disableAnim
                                                                    ? 1.0
                                                                    : _columnGrowthController
                                                                        .value;
                                                            return Container(
                                                              width: 22,
                                                              height: fillH *
                                                                  animVal,
                                                              decoration:
                                                                  BoxDecoration(
                                                                gradient: isHighlighted
                                                                    ? const LinearGradient(
                                                                        colors: [
                                                                          AtelierColors
                                                                              .tealLight,
                                                                          AtelierColors
                                                                              .teal,
                                                                        ],
                                                                        begin: Alignment
                                                                            .topCenter,
                                                                        end: Alignment
                                                                            .bottomCenter,
                                                                      )
                                                                    : null,
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            8),
                                                              ),
                                                            );
                                                          },
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      dayLabel,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            isHighlighted
                                                                ? FontWeight
                                                                    .w800
                                                                : FontWeight
                                                                    .w600,
                                                        color: isHighlighted
                                                            ? AtelierColors
                                                                .tealAccent(
                                                                    isDark)
                                                            : AtelierColors
                                                                .muted(isDark),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                        }),
                                      ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Kunlik maqsad: 15 daqiqa',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AtelierColors.muted(isDark),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Jami: ${totalWeeklyValue > 0 ? totalWeeklyValue : todayMins}d',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: AtelierColors.tealAccent(isDark),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // g.1) Group 1: MUKOFOTLAR VA STATISTIKA
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          'MUKOFOTLAR VA STATISTIKA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AtelierColors.muted(isDark),
                          ),
                        ),
                      ),
                      _buildEntranceWidget(
                        index: 6,
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: AtelierColors.card(isDark),
                            borderRadius: BorderRadius.circular(24),
                            border:
                                Border.all(color: AtelierColors.border(isDark)),
                          ),
                          child: Column(
                            children: [
                              _buildMenuItem(
                                icon: Icons.emoji_events_rounded,
                                tileColor: AtelierColors.copperSoftFor(isDark),
                                iconColor: AtelierColors.copperFor(isDark),
                                title: 'Yutuqlarim',
                                subtitle: (isPro ||
                                        FamiliesPolicy.hidePurchases)
                                    ? '${student?.achievementsCount ?? 0} ta yutuq ochilgan'
                                    : 'Pro tarifda ochiladi',
                                isLocked: FamiliesPolicy.hidePurchases
                                    ? false
                                    : !isPro,
                                trailingBadge: (isPro ||
                                        FamiliesPolicy.hidePurchases)
                                    ? '${student?.achievementsCount ?? 0}/12'
                                    : 'PRO',
                                colors: colors,
                                onTap: () => context.push('/kids/achievements'),
                              ),
                              _buildDivider(colors),
                              _buildMenuItem(
                                icon: Icons.card_giftcard_rounded,
                                tileColor: AtelierColors.copperSoftFor(isDark),
                                iconColor: AtelierColors.copperFor(isDark),
                                title: 'Kunlik mukofot',
                                subtitle:
                                    'Har kuni kiring va XP mukofot yig‘ing',
                                trailingBadge: 'Tayyor',
                                colors: colors,
                                onTap: () => showDailyRewardsPopup(context),
                              ),
                              _buildDivider(colors),
                              _buildMenuItem(
                                icon: Icons.checklist_rounded,
                                tileColor: AtelierColors.tealSoftFor(isDark),
                                iconColor: AtelierColors.tealAccent(isDark),
                                title: 'Kunlik vazifalar',
                                subtitle:
                                    '${dailyTaskQuotaForPlan(student?.effectivePlan)} ta vazifa • Tangalar yuting',
                                trailingBadge:
                                    '0/${dailyTaskQuotaForPlan(student?.effectivePlan)}',
                                colors: colors,
                                onTap: () => context.push('/kids/daily-tasks'),
                              ),
                              _buildDivider(colors),
                              _buildMenuItem(
                                icon: Icons.bar_chart_rounded,
                                tileColor: AtelierColors.tint(isDark),
                                iconColor: AtelierColors.tealAccent(isDark),
                                title: 'O‘quv statistikasi',
                                subtitle: 'O‘zlashtirish va aniqlik',
                                colors: colors,
                                onTap: () => context.push('/kids/analytics'),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // g.2) Group 2: ILOVA VA YORDAM
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          'ILOVA VA YORDAM',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AtelierColors.muted(isDark),
                          ),
                        ),
                      ),
                      _buildEntranceWidget(
                        index: 6,
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: AtelierColors.card(isDark),
                            borderRadius: BorderRadius.circular(24),
                            border:
                                Border.all(color: AtelierColors.border(isDark)),
                          ),
                          child: Column(
                            children: [
                              _buildMenuItem(
                                icon: isDark
                                    ? Icons.dark_mode_rounded
                                    : Icons.wb_sunny_rounded,
                                tileColor: AtelierColors.tealSoftFor(isDark),
                                iconColor: AtelierColors.tealAccent(isDark),
                                title: 'Tungi rejim',
                                subtitle: () {
                                  final mode = ref.watch(themeModeProvider);
                                  if (mode == ThemeMode.dark) {
                                    return 'Tungi rejim (Faol)';
                                  }
                                  if (mode == ThemeMode.light) {
                                    return 'Kunduzgi rejim';
                                  }
                                  return 'Tizim bo‘yicha';
                                }(),
                                colors: colors,
                                onTap: () =>
                                    _showThemeModeDialog(context, colors),
                              ),
                              _buildDivider(colors),
                              _buildMenuItem(
                                icon: Icons.settings_rounded,
                                tileColor: AtelierColors.tint(isDark),
                                iconColor: AtelierColors.muted(isDark),
                                title: 'Sozlamalar',
                                subtitle: 'Mavzu, tovush va xavfsizlik',
                                colors: colors,
                                onTap: () => context.push('/settings'),
                              ),
                              _buildDivider(colors),
                              _buildMenuItem(
                                icon: Icons.headset_mic_rounded,
                                tileColor: AtelierColors.tealSoftFor(isDark),
                                iconColor: AtelierColors.tealAccent(isDark),
                                title: 'MathCity Support',
                                subtitle: 'Savolingiz bormi? Yozing',
                                colors: colors,
                                unreadCount: ref.watch(
                                  supportUnreadProvider
                                      .select((s) => s.unreadCount),
                                ),
                                onTap: () => context.push('/support'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // h) Floating Bottom Navigation Bar (Fallback for standalone render)
            if (!KidsNavShellScope.of(context))
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: MathCityBottomNav(currentIndex: 4),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAtelierTripleStat({
    required bool isDark,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconBg,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: AtelierColors.ink(isDark),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AtelierColors.muted(isDark),
          ),
        ),
      ],
    );
  }

  Widget _buildWideProfile({
    required AppThemeColors colors,
    required bool isDark,
    required bool disableAnim,
    required dynamic student,
    required String name,
    required String username,
    required int grade,
    required String joinedText,
    required int level,
    required int xp,
    required int nextLevelXP,
    required bool isPro,
    required int coins,
  }) {
    return ResponsiveBuilder(
      builder: (context, screenType, constraints) {
        final isDesktop = screenType == ScreenType.desktop;

        final profileCard = _buildProfileCardContent(
          colors: colors,
          isDark: isDark,
          disableAnim: disableAnim,
          student: student,
          name: name,
          username: username,
          grade: grade,
          joinedText: joinedText,
          level: level,
          xp: xp,
          nextLevelXP: nextLevelXP,
        );

        final proCard = _buildProCard(colors, isPro, disableAnim);

        final statsCard = _buildStatsSectionContent(
          colors: colors,
          student: student,
          coins: coins,
          xp: xp,
        );

        final weeklyCard = _buildWeeklyActivityContent(
          colors: colors,
          isDark: isDark,
          disableAnim: disableAnim,
          student: student,
        );

        final menuCard = _buildMenuCardContent(
          colors: colors,
          isDark: isDark,
          isPro: isPro,
          student: student,
        );

        final Widget bodyWidget;
        if (isDesktop) {
          bodyWidget = SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        children: [
                          profileCard,
                          const HududProfileSection(),
                          const SizedBox(height: 16),
                          statsCard,
                          const SizedBox(height: 16),
                          proCard,
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 5,
                      child: Column(
                        children: [
                          weeklyCard,
                          const SizedBox(height: 16),
                          menuCard,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        } else {
          bodyWidget = SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 108),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  children: [
                    profileCard,
                    const HududProfileSection(),
                    const SizedBox(height: 16),
                    proCard,
                    const SizedBox(height: 16),
                    statsCard,
                    const SizedBox(height: 16),
                    weeklyCard,
                    const SizedBox(height: 16),
                    menuCard,
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          );
        }

        return AppResponsiveScaffold(
          currentNavIndex: 4,
          title: 'Mening profilim',
          phoneBody: const SizedBox.shrink(),
          tabletBody: NewYearBackground(
            isDark: isDark,
            seasonalOverride: true,
            child: bodyWidget,
          ),
          desktopBody: NewYearBackground(
            isDark: isDark,
            seasonalOverride: true,
            child: bodyWidget,
          ),
        );
      },
    );
  }

  Widget _buildProfileCardContent({
    required AppThemeColors colors,
    required bool isDark,
    required bool disableAnim,
    required dynamic student,
    required String name,
    required String username,
    required int grade,
    required String joinedText,
    required int level,
    required int xp,
    required int nextLevelXP,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.primary, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: colors.primary.withOpacity(0.25),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: _buildAvatarImage(student?.avatarUrl, colors),
                  ),
                ),
                if (_isUploadingAvatar)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withOpacity(0.45),
                      ),
                      child: const Center(
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.5),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Semantics(
                      button: true,
                      label: 'Rasmni o‘zgartirish',
                      child: InkWell(
                        onTap: _showAvatarOptions,
                        borderRadius: BorderRadius.circular(22),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.card, width: 2.5),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x336C47FF),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.camera_alt_rounded,
                              size: 20, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            name,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, color: colors.ink),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  username.isEmpty
                      ? 'Username kiritilmagan'
                      : '@$username · $grade-sinf o‘quvchisi',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.muted),
                ),
              ),
              if (username.isNotEmpty)
                IconButton(
                  tooltip: 'Username nusxalash',
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  onPressed: () => _copyUsername(username),
                  icon: Icon(Icons.copy_rounded, color: colors.muted),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF281F5E)
                      : const Color(0xFFEDE8FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$level-daraja',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFFC7B3FF)
                        : const Color(0xFF6C47FF),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF231E48)
                      : const Color(0xFFF3F2F8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Qo‘shilgan: $joinedText',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 380,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AnimatedBuilder(
                    animation: _xpController,
                    builder: (context, child) {
                      return Text(
                        '$xp XP',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: colors.primary,
                        ),
                      );
                    },
                  ),
                  Text(
                    'Keyingi daraja: $nextLevelXP XP',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            height: 8,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2B2456) : const Color(0xFFEBE7F7),
              borderRadius: BorderRadius.circular(4),
            ),
            child: AnimatedBuilder(
              animation: _xpController,
              builder: (context, child) {
                final progress = (xp / nextLevelXP).clamp(0.05, 1.0);
                final animatedWidth =
                    progress * (disableAnim ? 1.0 : _xpController.value);
                return FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: animatedWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF6C47FF), Color(0xFF8B6BFF)],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colors.primary, width: 1.5),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22)),
                ),
                onPressed: student != null
                    ? () => _showEditProfileDialog(student)
                    : null,
                child: Text(
                  'Profilni tahrirlash',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: colors.primary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSectionContent({
    required AppThemeColors colors,
    required dynamic student,
    required int coins,
    required int xp,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                icon: Icons.monetization_on_rounded,
                iconBg: const Color(0xFFFFF1D6),
                iconColor: const Color(0xFFF5A623),
                value: '$coins',
                label: 'Tangalar',
                colors: colors,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                customIcon: const XpCoin(size: 22, showGlow: false),
                iconBg: const Color(0xFFEDE8FF),
                iconColor: const Color(0xFF6C47FF),
                value: '$xp',
                label: 'XP',
                colors: colors,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildStatCard(
                icon: Icons.people_alt_rounded,
                iconBg: const Color(0xFFE1F6EC),
                iconColor: const Color(0xFF10B981),
                value: '${student?.friendsCount ?? 0}',
                label: 'Do‘stlar',
                colors: colors,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _showStudyHistorySheet,
                    child: _buildDetailStatTile(
                      icon: Icons.access_time_rounded,
                      iconBg: const Color(0xFFE5EEFF),
                      iconColor: const Color(0xFF3B82F6),
                      value: _formatStudyMinutes(student?.studyMinutes ?? 0),
                      label: 'Bugun · Tarix >',
                      colors: colors,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDetailStatTile(
                    icon: Icons.menu_book_rounded,
                    iconBg: const Color(0xFFFFF1D6),
                    iconColor: const Color(0xFFF59E0B),
                    value:
                        '${student?.completedLessonsCount ?? 0} dars · ${student?.completedTopicsCount ?? 0} mavzu',
                    label: 'Darslar',
                    colors: colors,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildDetailStatTile(
                    icon: Icons.local_fire_department_rounded,
                    iconBg: const Color(0xFFFFE9DB),
                    iconColor: const Color(0xFFE5611B),
                    value: '${student?.currentStreak ?? 0} kun',
                    label: 'Joriy seriya',
                    colors: colors,
                    isPulsing: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDetailStatTile(
                    icon: Icons.emoji_events_rounded,
                    iconBg: const Color(0xFFEDE8FF),
                    iconColor: const Color(0xFF6C47FF),
                    value: '${student?.longestStreak ?? 0} kun',
                    label: 'Eng uzun seriya',
                    colors: colors,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWeeklyActivityContent({
    required AppThemeColors colors,
    required bool isDark,
    required bool disableAnim,
    required dynamic student,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 540,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Haftalik faollik',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE9DB),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _flameController,
                            builder: (context, child) {
                              final scale = disableAnim
                                  ? 1.0
                                  : 1.0 + _flameController.value * 0.14;
                              return Transform.scale(
                                scale: scale,
                                child: const Icon(
                                    Icons.local_fire_department_rounded,
                                    color: Color(0xFFE5611B),
                                    size: 16),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${student?.currentStreak ?? 0} kunlik seriya',
                          style: const TextStyle(
                            color: Color(0xFFC2500F),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(_weeklyActivity.length, (index) {
              final dayData = _weeklyActivity[index];
              final value = ((dayData['score'] ?? dayData['minutes'] ?? 0) as num).toInt();
              final hasActivity = value > 0;
              final isToday = dayData['isToday'] == true;
              final dayLabel =
                  (dayData['dayKey'] ?? dayData['day'] ?? '') as String;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (isToday)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: colors.primaryDark,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _activityLabel(dayData),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 23),
                      AnimatedBuilder(
                        animation: _columnGrowthController,
                        builder: (context, child) {
                          final animVal =
                              disableAnim ? 1.0 : _columnGrowthController.value;
                          const chartScale = 15;
                          final calculatedHeight = value == 0
                              ? 10.0
                              : (value / chartScale * 84.0).clamp(10.0, 84.0);
                          final barHeight = calculatedHeight * animVal;

                          return Container(
                            width: 24,
                            height: barHeight,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              gradient: isToday
                                  ? const LinearGradient(
                                      colors: [
                                        AtelierColors.tealLight,
                                        AtelierColors.teal,
                                      ],
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                    )
                                  : null,
                              color: isToday
                                  ? null
                                  : (hasActivity
                                      ? AtelierColors.tealSoftFor(isDark)
                                      : AtelierColors.tint(isDark)),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        dayLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isToday ? FontWeight.w800 : FontWeight.w600,
                          color: isToday ? colors.primaryDark : colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCardContent({
    required AppThemeColors colors,
    required bool isDark,
    required bool isPro,
    required dynamic student,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border, width: 1.2),
      ),
      child: Column(
        children: [
          _buildMenuItem(
            icon: Icons.emoji_events_rounded,
            tileColor: const Color(0xFFFFF1D6),
            iconColor: const Color(0xFFF59E0B),
            title: 'Yutuqlarim',
            subtitle: (isPro || FamiliesPolicy.hidePurchases)
                ? '${student?.achievementsCount ?? 0} ta yutuq ochilgan'
                : 'Pro tarifda ochiladi',
            isLocked: FamiliesPolicy.hidePurchases ? false : !isPro,
            trailingBadge: (isPro || FamiliesPolicy.hidePurchases) ? null : 'PRO',
            colors: colors,
            onTap: () => context.push('/kids/achievements'),
          ),
          _buildDivider(colors),
          _buildMenuItem(
            icon: Icons.card_giftcard_rounded,
            tileColor: const Color(0xFFFFF3CC),
            iconColor: const Color(0xFFE09F00),
            title: 'Kunlik mukofot',
            subtitle: 'Har kuni kiring va XP mukofot yig‘ing',
            colors: colors,
            onTap: () => showDailyRewardsPopup(context),
          ),
          _buildDivider(colors),
          _buildMenuItem(
            icon: Icons.checklist_rounded,
            tileColor: const Color(0xFFE1F6EC),
            iconColor: const Color(0xFF10B981),
            title: 'Kunlik vazifalar',
            subtitle:
                '${dailyTaskQuotaForPlan(student?.effectivePlan)} ta vazifa · Tangalar yuting',
            colors: colors,
            onTap: () => context.push('/kids/daily-tasks'),
          ),
          _buildDivider(colors),
          _buildMenuItem(
            icon: Icons.bar_chart_rounded,
            tileColor: const Color(0xFFE5EEFF),
            iconColor: const Color(0xFF3B82F6),
            title: 'O‘quv statistikasi',
            subtitle: 'O‘zlashtirish va aniqlik',
            colors: colors,
            onTap: () => context.push('/kids/analytics'),
          ),
          _buildDivider(colors),
          _buildMenuItem(
            icon: isDark ? Icons.dark_mode_rounded : Icons.wb_sunny_rounded,
            tileColor:
                isDark ? const Color(0xFF2E2660) : const Color(0xFFEDE9FE),
            iconColor: colors.primary,
            title: 'Tungi rejim',
            subtitle: () {
              final mode = ref.watch(themeModeProvider);
              if (mode == ThemeMode.dark) return 'Tungi rejim (Faol)';
              if (mode == ThemeMode.light) return 'Kunduzgi rejim (Faol)';
              return 'Tizim bo‘yicha (Avtomatik)';
            }(),
            colors: colors,
            onTap: () => _showThemeModeDialog(context, colors),
          ),
          _buildDivider(colors),
          _buildMenuItem(
            icon: Icons.settings_rounded,
            tileColor:
                isDark ? const Color(0xFF2A2452) : const Color(0xFFECEBF3),
            iconColor:
                isDark ? const Color(0xFFA9A4CF) : const Color(0xFF6B6785),
            title: 'Sozlamalar',
            subtitle: 'Mavzu, tovush va xavfsizlik',
            colors: colors,
            onTap: () => context.push('/settings'),
          ),
          _buildDivider(colors),
          _buildMenuItem(
            icon: Icons.headset_mic_rounded,
            tileColor:
                isDark ? const Color(0xFF2A2452) : const Color(0xFFEDE9FE),
            iconColor: const Color(0xFF4C2FD1),
            title: 'MathCity Support',
            subtitle: 'Savolingiz bormi? Yozing',
            colors: colors,
            unreadCount: ref.watch(
              supportUnreadProvider.select((s) => s.unreadCount),
            ),
            onTap: () => context.push('/support'),
          ),
        ],
      ),
    );
  }

  Widget _buildEntranceWidget({required int index, required Widget child}) {
    final disableAnim = MediaQuery.of(context).disableAnimations;
    if (disableAnim) return child;

    return AnimatedBuilder(
      animation: _entranceController,
      builder: (context, _) {
        final delay = index * 0.07;
        final animVal =
            (_entranceController.value - delay).clamp(0.0, 1.0) / (1.0 - delay);
        final curved = Curves.easeOutCubic.transform(animVal);
        final opacity = curved.clamp(0.0, 1.0);
        final translateY = 16.0 * (1.0 - curved);

        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, translateY),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildCircleIconButton(
      {required IconData icon, required VoidCallback onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AtelierColors.card(isDark),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AtelierColors.border(isDark)),
          ),
          child: Icon(icon, color: AtelierColors.ink(isDark), size: 20),
        ),
      ),
    );
  }

  Widget _buildAvatarImage(String? url, AppThemeColors colors) {
    if (url != null && url.isNotEmpty) {
      if (url.startsWith('data:image')) {
        try {
          final base64Part = url.split(',').last;
          return Image.memory(base64Decode(base64Part), fit: BoxFit.cover);
        } catch (_) {}
      } else if (MediaDisclosure.trustedRemote(url)) {
        return Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Icon(
            Icons.person_outline_rounded,
            color: colors.primary,
            size: 56,
          ),
        );
      }
    }
    return Icon(
      Icons.person_outline_rounded,
      color: colors.primary,
      size: 56,
    );
  }

  Widget _buildProCard(AppThemeColors colors, bool isPro, bool disableAnim) {
    return const ProfileSubscriptionCard();
  }

  Widget _buildStatCard({
    IconData? icon,
    Widget? customIcon,
    required Color iconBg,
    required Color iconColor,
    required String value,
    required String label,
    required AppThemeColors colors,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border, width: 1.2),
      ),
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: customIcon != null
                ? Center(child: customIcon)
                : Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailStatTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String value,
    required String label,
    required AppThemeColors colors,
    bool isPulsing = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border, width: 1.2),
      ),
      child: Row(
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _flameController,
              builder: (context, child) {
                final scale =
                    (isPulsing && !MediaQuery.of(context).disableAnimations)
                        ? 1.0 + _flameController.value * 0.14
                        : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: iconColor, size: 22),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required Color tileColor,
    required Color iconColor,
    required String title,
    required String subtitle,
    required AppThemeColors colors,
    required VoidCallback onTap,
    bool isLocked = false,
    String? trailingBadge,
    int unreadCount = 0,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 72,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tileColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                if (isLocked)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFF1C1450),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.lock_rounded,
                          color: Colors.white, size: 10),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      if (trailingBadge != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD66B),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            trailingBadge,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF2A1B7A),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: isLocked ? colors.primary : colors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (unreadCount > 0) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  unreadCount > 99 ? '99+' : '$unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
            Icon(Icons.chevron_right_rounded, color: colors.inactive, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider(AppThemeColors colors) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 74,
      endIndent: 16,
      color: colors.border.withOpacity(0.8),
    );
  }

  void _showThemeModeDialog(BuildContext context, AppThemeColors colors) {
    final currentMode = ref.read(themeModeProvider);
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Mavzu rejimini tanlang',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: colors.muted),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildThemeOptionTile(
                  title: 'Kunduzgi rejim',
                  subtitle: 'Yorqin va toza fon',
                  icon: Icons.wb_sunny_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  selected: currentMode == ThemeMode.light,
                  colors: colors,
                  onTap: () {
                    ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(ThemeMode.light);
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(height: 10),
                _buildThemeOptionTile(
                  title: 'Tungi rejim',
                  subtitle: 'Ko‘zga qulay qorong‘i fon',
                  icon: Icons.dark_mode_rounded,
                  iconColor: const Color(0xFF8B6BFF),
                  selected: currentMode == ThemeMode.dark,
                  colors: colors,
                  onTap: () {
                    ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(ThemeMode.dark);
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(height: 10),
                _buildThemeOptionTile(
                  title: 'Tizim bo‘yicha',
                  subtitle: 'Qurilma sozlamasiga avtomatik moslashadi',
                  icon: Icons.settings_brightness_rounded,
                  iconColor: const Color(0xFF3B82F6),
                  selected: currentMode == ThemeMode.system,
                  colors: colors,
                  onTap: () {
                    ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(ThemeMode.system);
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildThemeOptionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required bool selected,
    required AppThemeColors colors,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? colors.primary.withOpacity(0.12) : colors.field,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? colors.primary : colors.border,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: colors.primary, size: 22)
            else
              Icon(Icons.circle_outlined, color: colors.inactive, size: 22),
          ],
        ),
      ),
    );
  }

  String _formatJoinDate(String? raw) {
    if (raw == null) return 'Noyabr 2026';
    try {
      final dt = DateTime.parse(raw);
      final months = [
        'Yanvar',
        'Fevral',
        'Mart',
        'Aprel',
        'May',
        'Iyun',
        'Iyul',
        'Avgust',
        'Sentabr',
        'Oktabr',
        'Noyabr',
        'Dekabr'
      ];
      return '${months[dt.month - 1]} ${dt.year}';
    } catch (_) {
      return 'Noyabr 2026';
    }
  }

  String _formatStudyMinutes(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    if (remaining == 0) return '$hours soat';
    return '$hours soat $remaining min';
  }
}

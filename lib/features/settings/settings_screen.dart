import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/config/families_policy.dart';
import '../../core/constants/app_colors.dart';
import '../../core/session/guest_session_manager.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/user_avatar.dart';
import '../../shared/models/student_model.dart';
import '../../shared/providers/student_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _soundEnabled = true;
  bool _animationsEnabled = true;
  bool _dailyReminderEnabled = false;
  bool _smsDeliveryAvailable = false;
  String _reminderTime = '19:00';

  @override
  void initState() {
    super.initState();
    _loadRemoteSettings();
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
  }

  Future<void> _loadRemoteSettings() async {
    if (!ref.read(studentProvider).isAuthenticated) return;
    final settings = await ref.read(studentProvider.notifier).fetchSettings();
    if (mounted && settings != null) {
      setState(() {
        _soundEnabled = settings['soundEnabled'] ?? true;
        _animationsEnabled = settings['animationsEnabled'] ?? true;
        _smsDeliveryAvailable = settings['smsDeliveryAvailable'] == true;
        _dailyReminderEnabled = settings['dailyReminderEnabled'] ??
            settings['reminderSmsEnabled'] ??
            false;
        _reminderTime = settings['reminderTime'] ??
            settings['reminderSmsTime'] ??
            '19:00';
      });
    }
  }

  Future<void> _syncSettings({
    bool? sound,
    bool? anim,
    bool? reminder,
    String? time,
    String? phone,
  }) async {
    HapticFeedback.lightImpact();
    final newSound = sound ?? _soundEnabled;
    final newAnim = anim ?? _animationsEnabled;
    final newReminder = reminder ?? _dailyReminderEnabled;
    final newTime = time ?? _reminderTime;

    setState(() {
      _soundEnabled = newSound;
      _animationsEnabled = newAnim;
      _dailyReminderEnabled = newReminder;
      _reminderTime = newTime;
    });

    if (anim != null) {
      ref
          .read(animationsEnabledProvider.notifier)
          .setAnimationsEnabled(newAnim);
    }

    if (!ref.read(studentProvider).isAuthenticated) return;
    final patch = <String, dynamic>{
      if (sound != null) 'soundEnabled': newSound,
      if (anim != null) 'animationsEnabled': newAnim,
      if (_smsDeliveryAvailable && reminder != null)
        'reminderSmsEnabled': newReminder,
      if (_smsDeliveryAvailable && time != null) 'reminderSmsTime': newTime,
      if (_smsDeliveryAvailable && phone != null) 'phone': phone,
    };
    if (patch.isEmpty) return;
    final saved = await ref.read(studentProvider.notifier).updateSettings(patch);
    if (mounted && !saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sozlamalar serverda saqlanmadi.')),
      );
      await _loadRemoteSettings();
    }
  }

  Future<void> _pickReminderTime() async {
    HapticFeedback.lightImpact();
    final parts = _reminderTime.split(':');
    final initialTime = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 19,
      minute: int.tryParse(parts[1]) ?? 0,
    );

    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox(),
        );
      },
    );

    if (picked != null) {
      final formatted =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      await _syncSettings(time: formatted);
    }
  }

  Future<String?> _showPhonePromptDialog(
      BuildContext context, AppThemeColors colors) async {
    final currentPhone = ref.read(studentProvider).student?.phone ?? '';
    final phoneController = TextEditingController(text: currentPhone);
    String? errorText;

    return showDialog<String>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: colors.card,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colors.primary.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.sms_rounded,
                        color: colors.primary, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'SMS Eslatmalar',
                    style: TextStyle(
                      color: colors.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Darslarni o‘tkazib yubormaslik uchun telefon raqamingizni kiriting:',
                    style: TextStyle(color: colors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Telefon raqam',
                      hintText: '+998 90 123 45 67',
                      errorText: errorText,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      prefixIcon: const Icon(Icons.phone_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Har 5 soatlik nofaollikda bepul SMS yuboriladi. 23:00 dan 08:00 gacha bezovta qilinmaydi.',
                    style: TextStyle(
                      color: colors.muted.withValues(alpha: 0.7),
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(null),
                  child: Text('Bekor qilish',
                      style: TextStyle(color: colors.muted)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    final raw = phoneController.text.trim();
                    final cleaned = raw.replaceAll(RegExp(r'\D'), '');
                    if (cleaned.length < 9) {
                      setDialogState(() {
                        errorText = 'To‘g‘ri telefon raqam kiriting';
                      });
                      return;
                    }
                    Navigator.of(dialogCtx).pop(raw);
                  },
                  child: const Text('Saqlash'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEditProfileDialog(StudentModel student) {
    HapticFeedback.lightImpact();
    final nameCtrl = TextEditingController(text: student.displayName);
    int selectedGrade = student.grade;

    showDialog(
      context: context,
      builder: (ctx) {
        final colors = AppThemeColors.of(context);
        return StatefulBuilder(
          builder: (context, setDlgState) {
            return AlertDialog(
              backgroundColor: colors.card,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24)),
              title: Text(
                'Profilni tahrirlash',
                style:
                    TextStyle(fontWeight: FontWeight.w800, color: colors.ink),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Ismingiz',
                        filled: true,
                        fillColor: colors.field,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      value: selectedGrade,
                      decoration: InputDecoration(
                        labelText: 'Sinf',
                        filled: true,
                        fillColor: colors.field,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      items: List.generate(11, (i) => i + 1)
                          .map((g) => DropdownMenuItem(
                              value: g, child: Text('$g-sinf')))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDlgState(() => selectedGrade = val);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Bekor qilish',
                      style: TextStyle(color: colors.muted)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    HapticFeedback.lightImpact();
                    Navigator.pop(ctx);
                    await ref
                        .read(studentProvider.notifier)
                        .updateProfileDetails(
                          displayName: nameCtrl.text.trim(),
                          grade: selectedGrade,
                        );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Profil muvaffaqiyatli saqlandi!')),
                      );
                    }
                  },
                  child: const Text('Saqlash',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showProCertificateLockedSheet() {
    HapticFeedback.lightImpact();
    final colors = AppThemeColors.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.muted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFA000), Color(0xFFFF6F00)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFA000).withValues(alpha: 0.4),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.workspace_premium_rounded,
                    color: Colors.white, size: 36),
              ),
              const SizedBox(height: 16),
              Text(
                'MathCity Pro Sertifikati',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: colors.ink),
              ),
              const SizedBox(height: 10),
              Text(
                'Sertifikat faqat MathCity Pro obunachilari uchun mavjud. Kursni muvaffaqiyatli tugatib, rasmiy sertifikat oling!',
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 14, color: colors.muted, height: 1.4),
              ),
              const SizedBox(height: 22),
              if (!FamiliesPolicy.hidePurchases)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6C47FF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.bolt_rounded),
                    label: const Text('Pro\'ga o‘tish',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.push('/kids/pro');
                    },
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showExportDataSheet() async {
    HapticFeedback.lightImpact();
    final colors = AppThemeColors.of(context);
    final data = await ref.read(studentProvider.notifier).exportUserData();
    if (!mounted) return;

    final jsonStr = const JsonEncoder.withIndent('  ').convert(data ?? {});

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.7,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.muted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'O‘quv ma’lumotlari (JSON)',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colors.ink),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Clipboard.setData(ClipboardData(text: jsonStr));
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Ma’lumotlar nusxalandi!')),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.field,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      jsonStr,
                      style: TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: colors.ink),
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

  void _showDeleteAccountSheet(StudentModel student) {
    HapticFeedback.lightImpact();
    final colors = AppThemeColors.of(context);
    final confirmCtrl = TextEditingController();
    String? errorText;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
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
                          color: colors.muted.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: AppColors.kidsError, size: 28),
                        SizedBox(width: 10),
                        Text(
                          'Hisobni butunlay o‘chirish',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.kidsError,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Barcha o‘quv natijalari, tangalar, XP va yutuqlaringiz serverdan butunlay o‘chirib tashlanadi va qayta tiklab bo‘lmaydi.\nEslatma: Hisob o‘chirilganda Google Play Store’dagi faol obuna avtomatik bekor bo‘lmaydi — uni Google Play ilovasidan bekor qiling.',
                      style: TextStyle(
                          fontSize: 13, color: colors.muted, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Tasdiqlash uchun foydalanuvchi nomingizni yozing: "${student.username ?? student.displayName}"',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.ink),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: confirmCtrl,
                      decoration: InputDecoration(
                        hintText: student.username ?? student.displayName,
                        errorText: errorText,
                        filled: true,
                        fillColor: colors.field,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Bekor qilish'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.kidsError,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () async {
                              HapticFeedback.lightImpact();
                              final expected =
                                  student.username ?? student.displayName;
                              if (confirmCtrl.text.trim() != expected.trim()) {
                                setSheetState(() => errorText =
                                    'Foydalanuvchi nomi mos kelmadi');
                                return;
                              }
                              Navigator.pop(ctx);
                              final success = await ref
                                  .read(studentProvider.notifier)
                                  .deleteAccountConfirm(
                                    username: confirmCtrl.text.trim(),
                                  );
                              if (context.mounted) {
                                if (success) {
                                  context.go('/login');
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text(
                                            'Hisobni o‘chirishda xatolik yuz berdi.')),
                                  );
                                }
                              }
                            },
                            child: const Text('O‘chirish',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final studentState = ref.watch(studentProvider);
    final student = studentState.student;
    final isMax = student?.isMax == true;
    final isPro = student?.isPro == true;
    final isProOrMax = student?.isProOrMax == true;

    final bg = AtelierColors.bg(isDark);
    final surface = AtelierColors.card(isDark);
    final border = AtelierColors.border(isDark);
    final ink = AtelierColors.ink(isDark);
    final muted = AtelierColors.muted(isDark);
    final emeraldSoft = AtelierColors.tealSoftFor(isDark);
    final emeraldAccent = AtelierColors.tealAccent(isDark);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // TOP BAR
                  Row(
                    children: [
                      Material(
                        color: surface,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => context.canPop()
                              ? context.pop()
                              : context.go('/kids/home'),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: border),
                            ),
                            child: Icon(
                              Icons.chevron_left_rounded,
                              color: ink,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Sozlamalar',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          color: ink,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 1. DEEP EMERALD PROFILE HERO CARD
                  _buildProfileCard(student, colors, isDark, isPro, isMax),

                  const SizedBox(height: 14),

                  // 2. COMPACT 2-COLUMN TOGGLE CARDS (TOVUSHLAR & ANIMATSIYA)
                  Row(
                    children: [
                      Expanded(
                        child: _buildCompactToggleCard(
                          isDark: isDark,
                          icon: Icons.volume_up_outlined,
                          iconColor: emeraldAccent,
                          iconBg: emeraldSoft,
                          title: 'Tovush effektlari',
                          value: _soundEnabled,
                          onChanged: (val) => _syncSettings(sound: val),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildCompactToggleCard(
                          isDark: isDark,
                          icon: Icons.animation_rounded,
                          iconColor: AtelierColors.copper,
                          iconBg: isDark
                              ? AtelierColors.copper.withValues(alpha: 0.18)
                              : AtelierColors.copperSoft,
                          title: 'Animatsiyalar',
                          value: _animationsEnabled,
                          onChanged: (val) => _syncSettings(anim: val),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 3. ILOVA KO'RINISHI VA REJIMI
                  _buildSectionTitle('ILOVA KO‘RINISHI VA REJIMI', colors),
                  const SizedBox(height: 10),
                  _buildCardGroup(
                    colors: colors,
                    isDark: isDark,
                    children: [
                      _buildThemeModeSelector(colors, isDark),
                      Divider(height: 22, color: border),
                      _buildSettingRow(
                        colors: colors,
                        icon: Icons.auto_awesome_outlined,
                        iconColor: emeraldAccent,
                        iconBg: emeraldSoft,
                        title: 'Ta’lim rejimi',
                        subtitle: 'Matematika kursi (barcha yoshlar)',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: emeraldSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Faol',
                            style: TextStyle(
                              color: emeraldAccent,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  if (_smsDeliveryAvailable &&
                      student != null &&
                      !student.isGuest) ...[
                    // 4. ESLATMALAR (SMS)
                    _buildSectionTitle('ESLATMALAR (SMS)', colors),
                    const SizedBox(height: 10),
                    _buildCardGroup(
                      colors: colors,
                      isDark: isDark,
                      children: [
                        _buildSwitchRow(
                          colors: colors,
                          icon: Icons.notifications_active_outlined,
                          iconColor: AtelierColors.copper,
                          iconBg: isDark
                              ? AtelierColors.copper.withValues(alpha: 0.18)
                              : AtelierColors.copperSoft,
                          title: 'Kunlik SMS eslatma',
                          subtitle:
                              'Har 5 soatlik nofaollikda SMS eslatma yuborish',
                          value: _dailyReminderEnabled,
                          onChanged: (val) async {
                            if (val) {
                              final phone = student.phone?.trim() ?? '';
                              if (phone.isEmpty) {
                                final enteredPhone =
                                    await _showPhonePromptDialog(
                                        context, colors);
                                if (enteredPhone == null ||
                                    enteredPhone.trim().isEmpty) {
                                  return;
                                }
                                await _syncSettings(
                                    reminder: true,
                                    phone: enteredPhone.trim());
                                return;
                              }
                            }
                            await _syncSettings(reminder: val);
                          },
                        ),
                        if (_dailyReminderEnabled) ...[
                          Divider(height: 16, color: border),
                          _buildSettingRow(
                            colors: colors,
                            icon: Icons.access_time_filled_rounded,
                            iconColor: emeraldAccent,
                            iconBg: emeraldSoft,
                            title: 'Eslatma vaqti',
                            subtitle: 'Asosiy eslatish soati (Toshkent vaqti)',
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: emeraldSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _reminderTime,
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: emeraldAccent),
                              ),
                            ),
                            onTap: _pickReminderTime,
                          ),
                          Divider(height: 16, color: border),
                          _buildSettingRow(
                            colors: colors,
                            icon: Icons.phone_android_rounded,
                            iconColor: emeraldAccent,
                            iconBg: emeraldSoft,
                            title: 'Telefon raqam',
                            subtitle: (student.phone != null &&
                                    student.phone!.trim().isNotEmpty)
                                ? student.phone!
                                : 'Raqam kiritilmagan',
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: emeraldSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.edit_rounded,
                                      size: 14, color: emeraldAccent),
                                  const SizedBox(width: 4),
                                  Text(
                                    'O‘zgartirish',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: emeraldAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            onTap: () async {
                              final enteredPhone = await _showPhonePromptDialog(
                                  context, colors);
                              if (enteredPhone != null &&
                                  enteredPhone.trim().isNotEmpty) {
                                await _syncSettings(phone: enteredPhone.trim());
                              }
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.nightlight_round,
                                    size: 14, color: muted),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Tungi sokinlik: 23:00 dan 08:00 gacha SMS yuborilmaydi.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],

                  // 5. MATHCITY PLAN CARD (DEEP EMERALD)
                  _buildMathCityProCard(colors, student, isPro, isMax),

                  const SizedBox(height: 20),

                  // 6. MENING SERTIFIKATIM
                  _buildSectionTitle('MENING SERTIFIKATIM', colors),
                  const SizedBox(height: 10),
                  _buildCardGroup(
                    colors: colors,
                    isDark: isDark,
                    children: [
                      _buildCertificateRow(colors, isProOrMax),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 7. XAVFSIZLIK VA MAXFIYLIK
                  _buildSectionTitle('XAVFSIZLIK VA MAXFIYLIK', colors),
                  const SizedBox(height: 10),
                  _buildCardGroup(
                    colors: colors,
                    isDark: isDark,
                    children: [
                      _buildSettingRow(
                        colors: colors,
                        icon: Icons.download_rounded,
                        iconColor: emeraldAccent,
                        iconBg: emeraldSoft,
                        title: 'O‘quv ma’lumotlarini yuklab olish',
                        subtitle:
                            'O‘qish statistikasi va yutuqlarni JSON shaklida olish',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: muted,
                        ),
                        onTap: _showExportDataSheet,
                      ),
                      Divider(height: 18, color: border),
                      _buildSettingRow(
                        colors: colors,
                        icon: Icons.delete_outline_rounded,
                        iconColor: AppColors.kidsError,
                        iconBg: AppColors.kidsError
                            .withValues(alpha: isDark ? 0.20 : 0.10),
                        title: 'Hisobni butunlay o‘chirish',
                        subtitle: 'Barcha ma’lumotlarni o‘chirish',
                        titleColor: AppColors.kidsError,
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: muted,
                        ),
                        onTap: student != null
                            ? () => _showDeleteAccountSheet(student)
                            : null,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 8. TIZIMDAN CHIQISH (LOGOUT)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark
                          ? AppColors.kidsError.withValues(alpha: 0.18)
                          : const Color(0xFFFEE2E2),
                      foregroundColor: AppColors.kidsError,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 19),
                    label: const Text(
                      'Hisobdan chiqish',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    onPressed: () async {
                      HapticFeedback.lightImpact();
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Hisobdan chiqish'),
                          content: const Text(
                              'Haqiqatan ham hisobdan chiqmoqchimisiz?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Yo‘q'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Chiqish',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await ref.read(studentProvider.notifier).logout();
                        if (context.mounted) context.go('/login');
                      }
                    },
                  ),

                  const SizedBox(height: 18),

                  if (student != null && student.isGuest) ...[
                    Container(
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: border),
                      ),
                      child: ListTile(
                        leading: Icon(Icons.person_outline_rounded,
                            color: emeraldAccent),
                        title: Text(
                          'Mehmon rejimi',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, color: ink),
                        ),
                        subtitle: Text(
                          GuestSessionManager.instance.savesScores
                              ? 'Mini-test ballari va urinishlar shu qurilmada qoladi. Ularni kirish ekranidan o‘chirishingiz mumkin. Suhbatlar saqlanmaydi.'
                              : 'Natijalar, coinlar va darslar tarixi faqat shu sessiyada saqlanadi. Bulutda saqlash uchun hisobingizga kiring.',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                        trailing: TextButton(
                          onPressed: () => context.push('/login'),
                          child: Text(
                            'Kirish',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: emeraldAccent,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 9. FOOTER
                  Center(
                    child: Column(
                      children: [
                        Text(
                          'MathCity AI • v${AppConfig.appVersion} (Toshkent vaqti UTC+5)',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 16,
                          alignment: WrapAlignment.center,
                          children: [
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                context.push('/privacy-policy');
                              },
                              child: Text(
                                'Maxfiylik siyosati',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: emeraldAccent,
                                  decoration: TextDecoration.underline,
                                  decorationColor: emeraldAccent,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                context.push('/terms');
                              },
                              child: Text(
                                'Foydalanish shartlari',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: emeraldAccent,
                                  decoration: TextDecoration.underline,
                                  decorationColor: emeraldAccent,
                                ),
                              ),
                            ),
                          ],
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
    );
  }

  Widget _buildCompactToggleCard({
    required bool isDark,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final surface = AtelierColors.card(isDark);
    final border = AtelierColors.border(isDark);
    final ink = AtelierColors.ink(isDark);
    final muted = AtelierColors.muted(isDark);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: AtelierColors.cardShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const Spacer(),
              Transform.scale(
                scale: 0.85,
                alignment: Alignment.centerRight,
                child: Switch(
                  value: value,
                  activeThumbColor: Colors.white,
                  activeTrackColor: AtelierColors.teal,
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: isDark
                      ? AtelierColors.borderDark
                      : AtelierColors.borderLight,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (val) {
                    HapticFeedback.lightImpact();
                    onChanged(val);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value ? 'Yoqilgan' : 'O‘chirilgan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(
    StudentModel? student,
    AppThemeColors colors,
    bool isDark,
    bool isPro,
    bool isMax,
  ) {
    final name = (student != null && student.displayName.trim().isNotEmpty)
        ? student.displayName.trim()
        : 'O‘quvchi';
    final username = student?.username ?? 'user';
    final level = student?.level ?? 1;
    final totalXp = student?.totalXP ?? 0;
    final levelTitle = level <= 2
        ? 'Boshlang‘ich'
        : (level <= 5 ? 'Izlanuvchi' : 'Usta');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AtelierColors.tealDeep, AtelierColors.teal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AtelierColors.heroShadow(isDark),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.75),
                    width: 2,
                  ),
                ),
                child: UserAvatar(
                  displayName: name,
                  size: 52,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AtelierColors.copperSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isMax ? 'MAX' : (isPro ? 'PRO' : 'Oddiy'),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AtelierColors.copper,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '@$username • ${student?.grade ?? 4}-sinf',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.80),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Tahrirlash',
                child: Material(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: student != null
                        ? () => _showEditProfileDialog(student)
                        : null,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Level & XP embedded dark-emerald pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.military_tech_outlined,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Lvl $level • $levelTitle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 16,
                  color: Colors.white.withValues(alpha: 0.20),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        size: 16,
                        color: AtelierColors.copperSoft,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '$totalXp XP',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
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
    );
  }

  Widget _buildSectionTitle(String title, AppThemeColors colors) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: AtelierColors.muted(isDark),
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildCardGroup({
    required AppThemeColors colors,
    required bool isDark,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AtelierColors.card(isDark),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AtelierColors.border(isDark)),
        boxShadow: AtelierColors.cardShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildThemeModeSelector(AppThemeColors colors, bool isDark) {
    final currentMode = ref.watch(themeModeProvider);
    final emeraldSoft = AtelierColors.tealSoftFor(isDark);
    final emeraldAccent = AtelierColors.tealAccent(isDark);
    final ink = AtelierColors.ink(isDark);
    final muted = AtelierColors.muted(isDark);

    Widget seg(ThemeMode mode, IconData icon, String label) {
      final selected = currentMode == mode;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            ref.read(themeModeProvider.notifier).setThemeMode(mode);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? AtelierColors.tealDeep : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? Colors.white : muted,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: emeraldSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.palette_outlined, color: emeraldAccent, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mavzu rejimi',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  Text(
                    'Yorug‘, tungi yoki tizim mavzusi',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: emeraldSoft,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: [
              seg(ThemeMode.light, Icons.wb_sunny_outlined, 'Yorug‘'),
              seg(ThemeMode.dark, Icons.dark_mode_outlined, 'Tungi'),
              seg(ThemeMode.system, Icons.settings_suggest_outlined, 'Tizim'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSettingRow({
    required AppThemeColors colors,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    Color? titleColor,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = AtelierColors.ink(isDark);
    final muted = AtelierColors.muted(isDark);

    return InkWell(
      onTap: onTap != null
          ? () {
              HapticFeedback.lightImpact();
              onTap();
            }
          : null,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: titleColor ?? ink,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing,
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchRow({
    required AppThemeColors colors,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = AtelierColors.ink(isDark);
    final muted = AtelierColors.muted(isDark);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: AtelierColors.teal,
            onChanged: (val) {
              HapticFeedback.lightImpact();
              onChanged(val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMathCityProCard(
    AppThemeColors colors,
    StudentModel? student,
    bool isPro,
    bool isMax,
  ) {
    final isDark = colors.isDark;
    if (isMax) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AtelierColors.tealDeep, AtelierColors.teal],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AtelierColors.copperSoft.withValues(alpha: 0.45),
            width: 1.2,
          ),
          boxShadow: AtelierColors.heroShadow(isDark),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: AtelierColors.copperSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    color: AtelierColors.copper,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'MathCity Max',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AtelierColors.copperSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'FAOL',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: AtelierColors.copper,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Muddat: ${_formatDate(student?.planExpiresAt)} gacha',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                if (!FamiliesPolicy.hidePurchases)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AtelierColors.tealDeep,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      context.push('/kids/pro');
                    },
                    child: const Text(
                      'Boshqarish',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                children: [
                  _ProBenefitRow(text: '5x Coin ko‘paytirgich'),
                  SizedBox(height: 8),
                  _ProBenefitRow(
                      text:
                          'Barcha Premium darslar (SAT va Mental arifmetika) ochiq'),
                  SizedBox(height: 8),
                  _ProBenefitRow(text: 'Reklamasiz va cheksiz mini-o‘yinlar'),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (isPro) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AtelierColors.tealDeep, AtelierColors.teal],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: AtelierColors.heroShadow(isDark),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.star_rounded,
                    color: AtelierColors.copperSoft,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MathCity Pro faol',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Muddat: ${_formatDate(student?.planExpiresAt)} gacha',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                if (!FamiliesPolicy.hidePurchases)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AtelierColors.copperSoft,
                      foregroundColor: AtelierColors.copper,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      context.push('/kids/pro');
                    },
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.arrow_upward_rounded, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Max ga o‘tish',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                children: [
                  _ProBenefitRow(text: '2x Coin'),
                  SizedBox(height: 8),
                  _ProBenefitRow(
                      text:
                          'Max ga o‘tsangiz: Premium darslar, 5x Coin bonus!'),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // FREE / FAMILIES PLAN (Warm Atelier Deep Emerald Hero Card)
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AtelierColors.tealDeep, AtelierColors.teal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AtelierColors.heroShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.workspace_premium_outlined,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      FamiliesPolicy.hidePurchases
                          ? 'MathCity AI Families'
                          : 'MathCity Pro',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      FamiliesPolicy.hidePurchases
                          ? 'Barcha darslar bepul ochiq'
                          : 'Oyiga 41 600 so‘mdan boshlab',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.80),
                      ),
                    ),
                  ],
                ),
              ),
              if (!FamiliesPolicy.hidePurchases)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AtelierColors.tealDeep,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    context.push('/tariflar');
                  },
                  child: const Text(
                    'Pro olish',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              children: [
                _ProBenefitRow(text: 'Mavzular bo‘yicha mini-testlar'),
                SizedBox(height: 8),
                _ProBenefitRow(
                    text: 'Rasmiy tasdiqlangan matematika sertifikati'),
                SizedBox(height: 8),
                _ProBenefitRow(
                    text:
                        'Premium darslar (Max), cheksiz o‘yinlar va 2x/5x tangalar'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCertificateRow(AppThemeColors colors, bool isPro) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _buildSettingRow(
      colors: colors,
      icon: Icons.workspace_premium_outlined,
      iconColor: AtelierColors.copper,
      iconBg: isDark
          ? AtelierColors.copper.withValues(alpha: 0.18)
          : AtelierColors.copperSoft,
      title: 'Mening sertifikatim',
      subtitle: 'Rasmiy ta’lim va malaka sertifikati',
      trailing: isPro
          ? Icon(Icons.chevron_right_rounded,
              size: 20, color: AtelierColors.muted(isDark))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: AtelierColors.copper,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'PRO',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: AtelierColors.copper,
                ),
              ],
            ),
      onTap: () {
        if (isPro) {
          context.push('/settings/certificate');
        } else {
          _showProCertificateLockedSheet();
        }
      },
    );
  }
}

class _ProBenefitRow extends StatelessWidget {
  final String text;
  const _ProBenefitRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_circle_outline_rounded,
            color: Color(0xFF6EE7B7), size: 17),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              color: Colors.white,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

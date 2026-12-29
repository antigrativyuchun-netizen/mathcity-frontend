import 'dart:io' show File;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/ai/local_math_ocr_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/kids_shell_layout.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../shared/providers/student_provider.dart';
import '../../shared/widgets/glass_bottom_nav.dart';
import 'ustoz_ai_service.dart';
import 'widgets/crystal_orb_widget.dart';

/// Single-panel Ustoz AI screen built from the approved design screenshots.
/// Runs 100% on-device (offline rule-based smart math helper + unified offline
/// knowledge base + on-device telemetry-free Tesseract photo OCR).
/// Images NEVER leave the device (zero ML Kit, zero cloud upload, zero voice).
class UstozAiScreen extends ConsumerStatefulWidget {
  /// Test-only image picker override (ignored in release builds).
  @visibleForTesting
  final Future<Uint8List?> Function(ImageSource source)? imagePickerOverride;

  const UstozAiScreen({
    super.key,
    this.imagePickerOverride,
  });

  @override
  ConsumerState<UstozAiScreen> createState() => _UstozAiScreenState();
}

class _UstozAiScreenState extends ConsumerState<UstozAiScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  bool _isReadingImage = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(ustozAiProvider.notifier).checkAccessAndLoad();
      }
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _openPhotoSourceSheet() async {
    if (_isReadingImage) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final colors = AppThemeColors.of(ctx);
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF17132B) : Colors.white,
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
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Rasmdan misol o‘qish',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: colors.muted),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                Text(
                  'Rasm faqat qurilmangizda oflayn o‘qiladi — serverga yuborilmaydi va saqlanmaydi.',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('ustoz_pick_camera'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: Color(0xFFDDD6FE)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.photo_camera_outlined,
                            color: Color(0xFF7C3AED)),
                        label: Text(
                          'Kamera',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                        onPressed: () => Navigator.pop(ctx, ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('ustoz_pick_gallery'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: Color(0xFFDDD6FE)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.photo_library_outlined,
                            color: Color(0xFF7C3AED)),
                        label: Text(
                          'Galereya',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                        onPressed: () =>
                            Navigator.pop(ctx, ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source == null || !mounted) return;
    await _pickAndRecognizePhoto(source);
  }

  Future<void> _pickAndRecognizePhoto(ImageSource source) async {
    if (_isReadingImage) return;
    setState(() => _isReadingImage = true);
    Uint8List? bytes;
    String? tempPath;
    try {
      if (!kReleaseMode && widget.imagePickerOverride != null) {
        bytes = await widget.imagePickerOverride!(source);
      } else {
        final picked = await _imagePicker.pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 85,
        );
        if (picked != null) {
          tempPath = picked.path;
          bytes = await picked.readAsBytes();
        }
      }

      if (bytes == null || bytes.isEmpty || !mounted) return;

      final result = await LocalMathOcrService.recognizeDetailed(
        bytes,
        filePath: tempPath,
      );
      if (!mounted) return;
      setState(() => _isReadingImage = false);
      await _openOcrReviewSheet(bytes, result);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Rasmni ochib bo‘lmadi. Iltimos, qayta urinib ko‘ring.',
            ),
          ),
        );
      }
    } finally {
      // Immediately clear temporary camera cache file if created locally
      if (tempPath != null && source == ImageSource.camera && !kIsWeb) {
        try {
          final f = File(tempPath);
          if (await f.exists()) {
            await f.delete();
          }
        } catch (_) {}
      }
      if (mounted && _isReadingImage) {
        setState(() => _isReadingImage = false);
      }
    }
  }

  Future<void> _openOcrReviewSheet(
    Uint8List imageBytes,
    LocalMathOcrResult ocrResult,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OcrReviewSheetBody(
        imageBytes: imageBytes,
        ocrResult: ocrResult,
      ),
    );

    if (!mounted || action == null) return;
    if (action == '__repick__') {
      await _openPhotoSourceSheet();
      return;
    }
    if (action.trim().isNotEmpty) {
      await _submit(action);
    }
  }

  Future<void> _submit([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    await ref.read(ustozAiProvider.notifier).sendMessage(text);
    if (mounted && _scrollCtrl.hasClients) {
      Future.delayed(const Duration(milliseconds: 120), () {
        if (mounted && _scrollCtrl.hasClients) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  Future<void> _openReportDialog(UstozAiMessage msg) async {
    String selectedReason = 'INCORRECT_MATH';
    final noteCtrl = TextEditingController();
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (ctx, setModalState) => Container(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF17132B) : Colors.white,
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
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Javob bo‘yicha shikoyat qilish',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx, false),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in const [
                      ('INCORRECT_MATH', 'Matematik xato'),
                      ('INAPPROPRIATE', 'Noo‘rin javob'),
                      ('HARMFUL', 'Xavfli kontent'),
                      ('PERSONAL_INFO', 'Shaxsiy ma’lumot'),
                      ('OTHER', 'Boshqa'),
                    ])
                      ChoiceChip(
                        label: Text(item.$2),
                        selected: selectedReason == item.$1,
                        onSelected: (_) =>
                            setModalState(() => selectedReason = item.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  maxLength: 300,
                  decoration: InputDecoration(
                    hintText: 'Qo‘shimcha izoh (ixtiyoriy)...',
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.flag_rounded, size: 18),
                    label: const Text(
                      'Shikoyat yuborish',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (submitted == true && mounted) {
      final ok = await ref.read(ustozAiProvider.notifier).reportMessage(
            message: msg,
            reason: selectedReason,
            details: noteCtrl.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Shikoyatingiz qabul qilindi va moderatsiyaga yuborildi.'
                  : 'Shikoyat yuborishda xatolik yuz berdi.',
            ),
            backgroundColor:
                ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
          ),
        );
      }
    }
    noteCtrl.dispose();
  }

  void _openHistorySheet(UstozAiState state) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF17132B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Suhbatlar tarixi',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (state.conversations.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Text('Hozircha saqlangan suhbatlar yo‘q'),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: state.conversations.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final conv = state.conversations[i];
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        tileColor: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : const Color(0xFFF7F5FF),
                        leading: const Icon(Icons.chat_bubble_outline_rounded,
                            color: Color(0xFF7C3AED)),
                        title: Text(
                          conv.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: Color(0xFFEF4444)),
                          onPressed: () {
                            ref
                                .read(ustozAiProvider.notifier)
                                .deleteConversation(conv.id);
                            Navigator.pop(ctx);
                          },
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          ref
                              .read(ustozAiProvider.notifier)
                              .openConversation(conv.id);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;
    final state = ref.watch(ustozAiProvider);
    final student = ref.watch(studentProvider).student;
    final firstName = (student?.displayName ?? '').trim().isNotEmpty
        ? student!.displayName.trim().split(' ').first
        : 'O‘quvchi';
    final inShell = KidsNavShellScope.of(context);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottomPad = keyboardOpen
        ? 8.0
        : inShell
            ? GlassBottomNav.resolvedBarHeight(
                  context,
                  inExtendBodyShell: true,
                ) +
                6.0
            : MediaQuery.paddingOf(context).bottom + 8.0;

    return Scaffold(
      backgroundColor: AtelierColors.bg(isDark),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context, colors, isDark, state, inShell),
            Expanded(
              child: state.isLoadingAccess &&
                      state.accessReason == UstozAiAccessReason.loading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: AtelierColors.tealAccent(isDark),
                      ),
                    )
                  : !state.isAllowed
                      ? _buildGatedView(isDark, colors, state)
                      : state.messages.isEmpty
                          ? _buildWelcomeView(isDark, colors, firstName)
                          : _buildChatList(isDark, colors, state),
            ),
            if (state.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    state.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ),
              ),
            if (state.isAllowed)
              Padding(
                padding: EdgeInsets.fromLTRB(16, 6, 16, bottomPad),
                child: _buildTextOnlyComposer(isDark, colors, state),
              )
            else
              SizedBox(height: bottomPad),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppThemeColors colors,
    bool isDark,
    UstozAiState state,
    bool inShell,
  ) {
    final statusColor = state.isAllowed
        ? AtelierColors.tealAccent(isDark)
        : AtelierColors.copperFor(isDark);
    final statusBg = state.isAllowed
        ? AtelierColors.tealSoftFor(isDark)
        : AtelierColors.copperSoftFor(isDark);
    final statusLabel = !state.isAllowed
        ? 'Tez orada'
        : state.isOfflineMode
            ? 'Oflayn · Faol'
            : 'Faol · ${state.remainingToday}/${state.dailyLimit}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          if (!inShell && Navigator.of(context).canPop()) ...[
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AtelierColors.card(isDark),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AtelierColors.border(isDark)),
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: AtelierColors.ink(isDark),
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 10),
          ] else ...[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AtelierColors.card(isDark),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AtelierColors.borderDark : Colors.white,
                  width: 2,
                ),
                boxShadow: LiquidGlassMotion.limitedDevice
                    ? null
                    : [
                        BoxShadow(
                          color: AtelierColors.teal
                              .withValues(alpha: isDark ? 0.28 : 0.20),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
              ),
              child: const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(14)),
                child: MathCityLogo(size: 40, showText: false),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 2,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Ustoz AI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                          color: AtelierColors.ink(isDark),
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      flex: 1,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: statusColor,
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Aqlli matematik yordamchi',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AtelierColors.muted(isDark),
                    height: 1.15,
                  ),
                ),
              ],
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
                  if (state.isAllowed) ...[
                    GestureDetector(
                      onTap: () => _openHistorySheet(state),
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: AtelierColors.card(isDark),
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: AtelierColors.border(isDark)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.history_rounded,
                              size: 16,
                              color: AtelierColors.muted(isDark),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Tarix',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AtelierColors.ink(isDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  GestureDetector(
                    onTap: state.isAllowed
                        ? () =>
                            ref.read(ustozAiProvider.notifier).startNewChat()
                        : null,
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: AtelierColors.teal,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: LiquidGlassMotion.limitedDevice
                            ? null
                            : [
                                BoxShadow(
                                  color: AtelierColors.teal
                                      .withValues(alpha: 0.34),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_rounded,
                              size: 16, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'Yangi',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRobotShowcase(bool isDark, {double size = 176}) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AtelierColors.tint(isDark),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isDark ? AtelierColors.borderDark : Colors.white,
                width: 4,
              ),
              boxShadow: LiquidGlassMotion.limitedDevice
                  ? null
                  : [
                      BoxShadow(
                        color: AtelierColors.teal
                            .withValues(alpha: isDark ? 0.30 : 0.20),
                        blurRadius: 28,
                        spreadRadius: -8,
                        offset: const Offset(0, 12),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/images/atelier/ustoz_robot.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Center(
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: size * 0.42,
                    color: AtelierColors.tealAccent(isDark),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -6,
            bottom: -6,
            child: UstozCrystalOrb(
              size: 40,
              showMathOrbits: false,
              paused: keyboardOpen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGatedView(
    bool isDark,
    AppThemeColors colors,
    UstozAiState state,
  ) {
    final isMinorGate =
        state.accessReason == UstozAiAccessReason.requiresParentalConsent;
    final title = isMinorGate ? 'Ota-ona roziligi kerak' : 'Tez orada';
    final subtitle = isMinorGate
        ? 'Ustoz AI bolalar uchun xavfsiz ota-ona roziligi (VPC) tizimi ulangandan so‘ng ochiladi. Ungacha darslar va mashqlardan bepul foydalaning.'
        : 'Ustoz AI hozircha yopiq sinov bosqichida va tez orada ochiladi. Ungacha matematika darslari va mashqlaridan foydalanishingiz mumkin.';

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildRobotShowcase(isDark, size: 156),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AtelierColors.tealSoftFor(isDark),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded,
                    size: 14, color: AtelierColors.tealAccent(isDark)),
                const SizedBox(width: 6),
                Text(
                  'USTOZ AI MENTOR',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: AtelierColors.tealAccent(isDark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: AtelierColors.ink(isDark),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AtelierColors.muted(isDark),
              height: 1.45,
            ),
          ),
          if (!state.isOfflineMode) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AtelierColors.tint(isDark),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AtelierColors.border(isDark)),
              ),
              child: Text(
                'Bu AI, inson emas — javoblarni doimo tekshirib boring.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AtelierColors.muted(isDark),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AtelierColors.teal,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            icon: const Icon(Icons.calculate_rounded, size: 19),
            label: const Text(
              'Mashqlarga o‘tish',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w800,
              ),
            ),
            onPressed: () => context.push('/kids/exercise'),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeView(
    bool isDark,
    AppThemeColors colors,
    String firstName,
  ) {
    const quickPrompts = [
      (label: 'Tenglama yechish', prompt: '2x + 6 = 16'),
      (label: 'Kasr qo‘shish', prompt: '1/2 + 1/3'),
      (label: 'Foiz hisoblash', prompt: '200 ning 15% i'),
      (label: 'Kvadrat ildiz', prompt: 'sqrt(144)'),
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildRobotShowcase(isDark, size: 172),
            const SizedBox(height: 18),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                decoration: BoxDecoration(
                  color: AtelierColors.tealSoftFor(isDark),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 14,
                      color: AtelierColors.tealAccent(isDark),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'AQLLI MATEMATIK YORDAMCHI',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: AtelierColors.tealAccent(isDark),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Salom, $firstName!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
                color: AtelierColors.ink(isDark),
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(
                'Misol yoki mavzuni yozing — qadamma-qadam tushuntirib beraman.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AtelierColors.muted(isDark),
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Tezkor savollar',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: AtelierColors.muted(isDark),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: quickPrompts
                  .map(
                    (item) => GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(ustozAiProvider.notifier)
                            .sendMessage(item.prompt);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AtelierColors.card(isDark),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AtelierColors.border(isDark),
                          ),
                        ),
                        child: Text(
                          item.label,
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AtelierColors.ink(isDark),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatList(
    bool isDark,
    AppThemeColors colors,
    UstozAiState state,
  ) {
    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      itemCount: state.messages.length + (state.isSending ? 1 : 0),
      itemBuilder: (_, idx) {
        if (idx >= state.messages.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                _buildSmallRobotAvatar(isDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ustoz AI yechim tayyorlamoqda...',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AtelierColors.muted(isDark),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        final msg = state.messages[idx];
        return msg.isUser
            ? _buildUserBubble(msg)
            : _buildAssistantCard(isDark, colors, msg, state);
      },
    );
  }

  Widget _buildSmallRobotAvatar(bool isDark) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: AtelierColors.tint(isDark),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AtelierColors.border(isDark)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Image.asset(
          'assets/images/atelier/ustoz_robot.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Icon(
            Icons.auto_awesome_rounded,
            size: 16,
            color: AtelierColors.tealAccent(isDark),
          ),
        ),
      ),
    );
  }

  Widget _buildUserBubble(UstozAiMessage msg) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: const BoxDecoration(
          gradient: AtelierColors.emeraldBadgeGradient,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(6),
          ),
        ),
        child: Text(
          msg.content,
          style: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildAssistantCard(
    bool isDark,
    AppThemeColors colors,
    UstozAiMessage msg,
    UstozAiState state,
  ) {
    final lines = msg.content.split('\n');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _buildSmallRobotAvatar(isDark),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AtelierColors.card(isDark),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AtelierColors.border(isDark)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final rawLine in lines)
                        if (rawLine.trim().isNotEmpty)
                          _buildMathLine(rawLine.trim(), isDark, colors),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Nusxalash',
                      icon: Icon(Icons.copy_rounded,
                          size: 17, color: AtelierColors.muted(isDark)),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: msg.content));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Javob nusxalandi'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                    if (state.isOfflineMode)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AtelierColors.tealSoftFor(isDark),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Aqlli yordamchi · Oflayn',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AtelierColors.tealAccent(isDark),
                          ),
                        ),
                      )
                    else
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: msg.reported
                              ? AtelierColors.teal
                              : const Color(0xFFDC2626),
                        ),
                        icon: Icon(
                          msg.reported
                              ? Icons.check_circle_outline_rounded
                              : Icons.flag_outlined,
                          size: 16,
                        ),
                        label: Text(
                          msg.reported
                              ? 'Shikoyat yuborildi'
                              : 'Shikoyat qilish',
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        onPressed:
                            msg.reported ? null : () => _openReportDialog(msg),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMathLine(String line, bool isDark, AppThemeColors colors) {
    final isAnswer = line.startsWith('Javob:') || line.startsWith('✓ Javob:');
    final cleanLine = line.replaceFirst(RegExp(r'^✓\s*'), '');
    final matches = RegExp(r'\$([^$]+)\$').allMatches(cleanLine).toList();

    Widget content;
    if (matches.isNotEmpty) {
      final children = <Widget>[];
      int cursor = 0;
      for (final m in matches) {
        if (m.start > cursor) {
          final seg = cleanLine.substring(cursor, m.start).trim();
          if (seg.isNotEmpty) {
            children.add(
              Text(
                seg,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 14,
                  fontWeight: isAnswer ? FontWeight.w900 : FontWeight.w700,
                  color: isAnswer ? const Color(0xFF065F46) : colors.ink,
                ),
              ),
            );
          }
        }
        final tex = m.group(1)!.trim();
        children.add(
          Math.tex(
            tex,
            textStyle: TextStyle(
              fontSize: 15,
              color: isAnswer ? const Color(0xFF065F46) : colors.ink,
            ),
            onErrorFallback: (_) => Text(tex),
          ),
        );
        cursor = m.end;
      }
      if (cursor < cleanLine.length) {
        final tail = cleanLine.substring(cursor).trim();
        if (tail.isNotEmpty) {
          children.add(
            Text(
              tail,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 14,
                fontWeight: isAnswer ? FontWeight.w900 : FontWeight.w600,
                color: isAnswer ? const Color(0xFF065F46) : colors.ink,
              ),
            ),
          );
        }
      }
      content = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 5,
        runSpacing: 4,
        children: children,
      );
    } else {
      content = Text(
        cleanLine,
        style: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 14,
          fontWeight: isAnswer ? FontWeight.w900 : FontWeight.w600,
          color: isAnswer ? const Color(0xFF065F46) : colors.ink,
          height: 1.4,
        ),
      );
    }

    if (isAnswer) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8, bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.20 : 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_rounded,
                size: 17, color: Color(0xFF059669)),
            const SizedBox(width: 6),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: content,
    );
  }

  /// Warm Atelier clean text + local-only photo OCR composer.
  Widget _buildTextOnlyComposer(
    bool isDark,
    AppThemeColors colors,
    UstozAiState state,
  ) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AtelierColors.card(isDark),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AtelierColors.border(isDark)),
        boxShadow: LiquidGlassMotion.limitedDevice
            ? null
            : AtelierColors.cardShadow(isDark),
      ),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('ustoz_photo_button'),
              borderRadius: BorderRadius.circular(16),
              onTap: (_isReadingImage || state.isSending)
                  ? null
                  : _openPhotoSourceSheet,
              child: Ink(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: AtelierColors.tint(isDark),
                ),
                child: _isReadingImage
                    ? Padding(
                        padding: const EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AtelierColors.tealAccent(isDark),
                        ),
                      )
                    : Icon(
                        Icons.add_photo_alternate_outlined,
                        color: AtelierColors.tealAccent(isDark),
                        size: 20,
                      ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _inputCtrl,
              enabled: !state.isSending,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _submit(),
              maxLines: 3,
              minLines: 1,
              style: TextStyle(
                fontFamily: 'Nunito',
                color: AtelierColors.ink(isDark),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'Savolingizni yozing...',
                hintStyle: TextStyle(
                  fontFamily: 'Nunito',
                  color: AtelierColors.muted(isDark),
                  fontSize: 14,
                ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: state.isSending ? null : () => _submit(),
              child: Ink(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: AtelierColors.teal,
                  boxShadow: LiquidGlassMotion.limitedDevice
                      ? null
                      : [
                          BoxShadow(
                            color: AtelierColors.teal.withValues(alpha: 0.36),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                ),
                child: state.isSending
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.arrow_upward_rounded,
                        color: Colors.white, size: 21),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OcrReviewSheetBody extends StatefulWidget {
  final Uint8List imageBytes;
  final LocalMathOcrResult ocrResult;

  const _OcrReviewSheetBody({
    required this.imageBytes,
    required this.ocrResult,
  });

  @override
  State<_OcrReviewSheetBody> createState() => _OcrReviewSheetBodyState();
}

class _OcrReviewSheetBodyState extends State<_OcrReviewSheetBody> {
  late final TextEditingController _editCtrl;

  @override
  void initState() {
    super.initState();
    _editCtrl = TextEditingController(
      text: widget.ocrResult.readable ? widget.ocrResult.text : '',
    );
  }

  @override
  void dispose() {
    _editCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);
    final ocrResult = widget.ocrResult;
    final canSend = _editCtrl.text.trim().isNotEmpty;
    final bannerBg = ocrResult.readable
        ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.22 : 0.12)
        : const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.22 : 0.14);
    final bannerFg = ocrResult.readable
        ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857))
        : (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E));
    final bannerMsg = ocrResult.readable
        ? 'Matn qurilmada o‘qildi. Yuborishdan oldin tekshirib tahrirlang.'
        : !ocrResult.platformSupported
            ? 'Avtomatik matn o‘qish Android ilovasida ishlaydi. Rasm serverga ketmaydi — misolni quyida yozing.'
            : 'Rasmdan matn aniq o‘qilmadi. Javob to‘qilmaydi — iltimos, misolni quyida qo‘lda yozing yoki aniqroq rasm oling.';

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF17132B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Rasmdan o‘qilgan matn',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: colors.muted),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 112,
                    width: double.infinity,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFFF3EEFF),
                    child: Image.memory(
                      widget.imageBytes,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Center(
                        child: Icon(
                          Icons.image_outlined,
                          color: colors.muted,
                          size: 36,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: bannerBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    bannerMsg,
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: bannerFg,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('ustoz_ocr_edit_field'),
                  controller: _editCtrl,
                  maxLines: 3,
                  minLines: 1,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Misolni kiriting (masalan: 2x + 6 = 16)',
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFF7F5FF),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFDDD6FE)),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Rasm serverga yuborilmaydi — faqat tasdiqlangan matn oflayn yechiladi.',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context, '__repick__'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Boshqa rasm',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        key: const Key('ustoz_ocr_send_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF7C3AED),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: canSend
                            ? () => Navigator.pop(context, _editCtrl.text.trim())
                            : null,
                        child: const Text(
                          'Yuborish',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

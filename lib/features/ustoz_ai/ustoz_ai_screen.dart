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
import '../../core/widgets/kids_shell_layout.dart';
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

  static const List<({String title, String prompt, IconData icon, Color tint})>
      _quickPrompts = [
    (
      title: 'Tenglama yechish',
      prompt: '2x + 6 = 16',
      icon: Icons.functions_rounded,
      tint: Color(0xFFEDE9FE),
    ),
    (
      title: 'Kasr qo‘shish',
      prompt: '3/4 + 2/5',
      icon: Icons.calculate_rounded,
      tint: Color(0xFFDCFCE7),
    ),
    (
      title: 'Foiz masalasi',
      prompt: '250 ning 20% i',
      icon: Icons.percent_rounded,
      tint: Color(0xFFFEF3C7),
    ),
    (
      title: 'Mavzu so‘rash',
      prompt: 'Kasr nima?',
      icon: Icons.menu_book_rounded,
      tint: Color(0xFFE0F2FE),
    ),
  ];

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
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final availableHeight = MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final compactKeyboard = keyboardOpen && availableHeight < 460;
    final compactChrome =
        compactKeyboard || (availableHeight < 620 && textScale > 1.2);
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
      backgroundColor: isDark ? const Color(0xFF0E0B1E) : const Color(0xFFFAF7FF),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF151030), Color(0xFF0B091A)]
                : const [Color(0xFFFDFBFF), Color(0xFFF4EFFF), Color(0xFFFFFFFF)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(context, colors, isDark, state, inShell),
              if (!compactKeyboard)
                _buildDisclosureStrip(isDark, state, compact: compactChrome),
              if (!compactChrome && state.isAllowed)
                _buildHistoryStrip(context, isDark, state),
              Expanded(
                child: state.isLoadingAccess &&
                        state.accessReason == UstozAiAccessReason.loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF7C3AED),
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
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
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
                  padding: EdgeInsets.fromLTRB(14, 6, 14, bottomPad),
                  child: _buildTextOnlyComposer(isDark, colors, state),
                )
              else
                SizedBox(height: bottomPad),
            ],
          ),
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
    final statusColor =
        state.isAllowed ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
    final statusLabel = state.isAllowed
        ? (state.isOfflineMode
            ? 'Oflayn · Faol'
            : 'Faol · ${state.remainingToday}/${state.dailyLimit}')
        : 'Tez orada';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    const Color(0xFF231942).withValues(alpha: 0.92),
                    const Color(0xFF171230).withValues(alpha: 0.92),
                  ]
                : [
                    Colors.white,
                    const Color(0xFFF8F5FF),
                  ],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark
                ? const Color(0xFF7C3AED).withValues(alpha: 0.28)
                : const Color(0xFFE9E2FF),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C3AED)
                  .withValues(alpha: isDark ? 0.16 : 0.08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            if (!inShell && Navigator.of(context).canPop())
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.arrow_back_rounded, color: colors.ink),
                onPressed: () => Navigator.of(context).pop(),
              )
            else
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF7C3AED), Color(0xFFA855F7)],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ustoz AI',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.2,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: isDark ? 0.20 : 0.12),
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
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? statusColor.withValues(alpha: 0.95)
                                  : const Color(0xFF047857),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (state.isAllowed) ...[
              Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.07)
                      : const Color(0xFFF3EEFF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Tarix',
                  icon: Icon(Icons.history_rounded, color: colors.ink, size: 20),
                  onPressed: () => _openHistorySheet(state),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED)
                    .withValues(alpha: isDark ? 0.24 : 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Yangi suhbat',
                icon: const Icon(
                  Icons.add_comment_outlined,
                  color: Color(0xFF7C3AED),
                  size: 19,
                ),
                onPressed: state.isAllowed
                    ? () => ref.read(ustozAiProvider.notifier).startNewChat()
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDisclosureStrip(
    bool isDark,
    UstozAiState state, {
    bool compact = false,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF7C3AED).withValues(alpha: isDark ? 0.18 : 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded,
                size: 15, color: Color(0xFF7C3AED)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                state.isOfflineMode
                    ? 'Aqlli matematik yordamchi · Internetsiz va API kalitsiz ishlaydi'
                    : 'Aqlli matematik yordamchi · Bu AI, inson emas · Faqat matematika',
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isDark ? const Color(0xFFDDD6FE) : const Color(0xFF4C1D95),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryStrip(
      BuildContext context, bool isDark, UstozAiState state) {
    final chipHeight =
        (MediaQuery.textScalerOf(context).scale(12) * 2.5 + 14).clamp(36.0, 56.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 15, color: Color(0xFF6B21A8)),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'Tarix',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF1F1638),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _openHistorySheet(state),
                child: const Text(
                  'Barchasi >',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF7C3AED),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: chipHeight,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.add_rounded,
                      size: 16, color: Color(0xFF7C3AED)),
                  label: const Text(
                    'Yangi suhbat',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: Color(0xFF5B21B6),
                    ),
                  ),
                  backgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.white,
                  side: const BorderSide(color: Color(0xFFDDD6FE)),
                  onPressed: () =>
                      ref.read(ustozAiProvider.notifier).startNewChat(),
                ),
                const SizedBox(width: 8),
                for (final conv in state.conversations.take(6)) ...[
                  ActionChip(
                    label: Text(
                      conv.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: isDark ? Colors.white : const Color(0xFF4C1D95),
                      ),
                    ),
                    backgroundColor: const Color(0xFFEDE9FE)
                        .withValues(alpha: isDark ? 0.16 : 0.85),
                    side: BorderSide.none,
                    onPressed: () => ref
                        .read(ustozAiProvider.notifier)
                        .openConversation(conv.id),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFDDD6FE)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded,
                    size: 14, color: Color(0xFF7C3AED)),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'AQLLI MATEMATIK YORDAMCHI',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                      color: Color(0xFF5B21B6),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          UstozCrystalOrb(
            size: 146,
            paused: MediaQuery.viewInsetsOf(context).bottom > 0,
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFEDE9FE)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded,
                    size: 14, color: Color(0xFF7C3AED)),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'AQLLI MATEMATIK YORDAMCHI',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                      color: Color(0xFF5B21B6),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          UstozCrystalOrb(
            size: 148,
            paused: MediaQuery.viewInsetsOf(context).bottom > 0,
          ),
          const SizedBox(height: 12),
          Text(
            'Salom, $firstName!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Bugun nimani o‘rganamiz?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  size: 16, color: Color(0xFF7C3AED)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Tezkor savollar',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final singleCol = constraints.maxWidth < 310 && textScale > 1.25;
              final tileExtent = (68.0 * textScale).clamp(68.0, 108.0);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: singleCol ? 1 : 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: tileExtent,
                ),
                itemCount: _quickPrompts.length,
                itemBuilder: (_, idx) {
                  final item = _quickPrompts[idx];
                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _submit(item.prompt),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : const Color(0xFFEDE9FE),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF7C3AED)
                                      .withValues(alpha: 0.25)
                                  : item.tint,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(item.icon,
                                size: 18, color: const Color(0xFF5B21B6)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: colors.ink,
                                  ),
                                ),
                                Text(
                                  item.prompt,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: colors.muted,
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
            },
          ),
        ],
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
                const UstozCrystalOrb(
                    size: 28, showMathOrbits: false, lowPowerFallback: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ustoz AI yechim tayyorlamoqda...',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.muted,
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

  Widget _buildUserBubble(UstozAiMessage msg) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF7C3AED), Color(0xFF9333EA)],
          ),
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
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: UstozCrystalOrb(
              size: 28,
              showMathOrbits: false,
              lowPowerFallback: true,
            ),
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
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : const Color(0xFFEDE9FE),
                    ),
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
                          size: 17, color: colors.muted),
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
                          color: const Color(0xFF7C3AED)
                              .withValues(alpha: isDark ? 0.22 : 0.10),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Aqlli yordamchi · Oflayn',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFFDDD6FE)
                                : const Color(0xFF5B21B6),
                          ),
                        ),
                      )
                    else
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: msg.reported
                              ? const Color(0xFF10B981)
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

  /// Offline text + local-only photo OCR composer (NO cloud upload, NO voice).
  Widget _buildTextOnlyComposer(
    bool isDark,
    AppThemeColors colors,
    UstozAiState state,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1530) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : const Color(0xFFE5DEFF),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('ustoz_photo_button'),
              borderRadius: BorderRadius.circular(999),
              onTap: (_isReadingImage || state.isSending)
                  ? null
                  : _openPhotoSourceSheet,
              child: Ink(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF7C3AED)
                      .withValues(alpha: isDark ? 0.22 : 0.10),
                ),
                child: _isReadingImage
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF7C3AED),
                        ),
                      )
                    : const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: Color(0xFF7C3AED),
                        size: 20,
                      ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _inputCtrl,
              enabled: !state.isSending,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _submit(),
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(
                hintText: 'Savolingizni yozing...',
                hintStyle: TextStyle(
                  fontFamily: 'Nunito',
                  color: colors.muted,
                  fontSize: 14,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: state.isSending ? null : () => _submit(),
              child: Ink(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFF9333EA)],
                  ),
                ),
                child: state.isSending
                    ? const Padding(
                        padding: EdgeInsets.all(11),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.arrow_upward_rounded,
                        color: Colors.white, size: 22),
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

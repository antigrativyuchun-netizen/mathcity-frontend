import 'package:dio/dio.dart' show Options;
import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/offline_lessons.dart';
import '../../core/responsive/app_responsive_scaffold.dart';
import '../../core/responsive/screen_size.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/seasonal_theme.dart';
import '../../core/widgets/kids_shell_layout.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../shared/models/module_model.dart';
import 'guest_local_lessons.dart';
import '../../shared/providers/student_provider.dart';
import '../../shared/widgets/glass_bottom_nav.dart';

class LessonsScreen extends ConsumerStatefulWidget {
  const LessonsScreen({super.key});

  @override
  ConsumerState<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends ConsumerState<LessonsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int _selectedGrade = 1; // Default to Grade 1 (No "Barchasi" chip)

  bool _isLoading = false;
  List<ModuleModel> _modules = [];
  List<Map<String, dynamic>> _searchResults = [];
  Timer? _autoSyncTimer;

  @override
  void initState() {
    super.initState();
    _fetchModules();
    if (ApiClient.isGuestModeActive) return;

    final notifier = ref.read(studentProvider.notifier);
    _changes = notifier.lessonChanges.listen((_) {
      if (mounted) _fetchModules(silent: true);
    });
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (notifier.signalsConnected && timer.tick % 10 != 0) return;
      if (mounted && _searchQuery.isEmpty) _fetchModules(silent: true);
    });
  }

  StreamSubscription<void>? _changes;
  int _loadVersion = 0;

  @override
  void dispose() {
    _changes?.cancel();
    _autoSyncTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchModules({bool silent = false}) async {
    final version = ++_loadVersion;
    final session = ApiClient().sessionRevision;
    bool current() => mounted && version == _loadVersion &&
        session == ApiClient().sessionRevision;
    if (ApiClient.isGuestModeActive) {
      await GuestLocalLessons.ensureLoaded();
      if (!current() || !ApiClient.isGuestModeActive) return;
      setState(() {
        _modules = GuestLocalLessons.modulesForGrade(_selectedGrade);
        _isLoading = false;
      });
      return;
    }
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTest) {
      _loadFallbackModules();
      return;
    }

    if (!silent) {
      setState(() => _isLoading = true);
    }

    try {
      final res = await ApiClient().dio.get(
        '/modules',
        options: Options(extra: ApiClient.bundledRead),
        queryParameters: {'grade': _selectedGrade},
      );
      if (res.data != null && res.data['success'] == true) {
        final list = (res.data['data'] as List<dynamic>? ?? [])
            .map((item) => ModuleModel.fromJson(item as Map<String, dynamic>))
            .toList();

        if (current()) {
          setState(() {
            _modules = list;
            _isLoading = false;
          });
          return;
        }
      }
    } catch (_) {}

    if (!current()) return;
    final owner = ref.read(studentProvider).student?.id;
    await GuestLocalLessons.ensureLoaded();
    final scores = owner == null ? <String,dynamic>{} : await OfflineLessons.scores(owner);
    if (!current() || owner != ref.read(studentProvider).student?.id) return;
    final local = GuestLocalLessons.modulesForGrade(_selectedGrade, scores: scores);
    if (local.isEmpty) {
      _loadFallbackModules();
      return;
    }
    setState(() {
      _modules = local;
      _isLoading = false;
    });
  }

  void _loadFallbackModules() {
    if (_selectedGrade == 1) {
      setState(() {
        _modules = [
          ModuleModel(
            id: 'module-g1-p1',
            grade: 1,
            subject: 'Matematika',
            part: 1,
            title: 'Matematika · 1-qism',
            orderIndex: 1,
            comingSoon: false,
            lessonCount: 41,
            questionCount: 820,
            totalMinutes: 244,
            percent: 0,
            earnedXp: 0,
            totalXp: 3440,
          ),
          ModuleModel(
            id: 'module-g1-p2',
            grade: 1,
            subject: 'Matematika',
            part: 2,
            title: 'Matematika · 2-qism',
            orderIndex: 2,
            comingSoon: false,
            lessonCount: 33,
            questionCount: 660,
            totalMinutes: 217,
            percent: 0,
            earnedXp: 0,
            totalXp: 3160,
          ),
          ModuleModel(
            id: 'module-g1-p3',
            grade: 1,
            subject: 'Matematika',
            part: 3,
            title: 'Matematika · 3-qism',
            orderIndex: 3,
            comingSoon: false,
            lessonCount: 40,
            questionCount: 800,
            totalMinutes: 341,
            percent: 0,
            earnedXp: 0,
            totalXp: 4060,
          ),
          ModuleModel(
            id: 'module-g1-p4',
            grade: 1,
            subject: 'Matematika',
            part: 4,
            title: 'Matematika · 4-qism',
            orderIndex: 4,
            comingSoon: false,
            lessonCount: 33,
            questionCount: 660,
            totalMinutes: 266,
            percent: 0,
            earnedXp: 0,
            totalXp: 3275,
          ),
        ];
        _isLoading = false;
      });
    } else if (_selectedGrade == 2) {
      setState(() {
        _modules = [
          ModuleModel(
            id: 'module-g2-p1',
            grade: 2,
            subject: 'Matematika',
            part: 1,
            title: 'Matematika · 1-qism',
            orderIndex: 1,
            comingSoon: false,
            lessonCount: 44,
            questionCount: 880,
            totalMinutes: 318,
            percent: 0,
            earnedXp: 0,
            totalXp: 4095,
          ),
          ModuleModel(
            id: 'module-g2-p2',
            grade: 2,
            subject: 'Matematika',
            part: 2,
            title: 'Matematika · 2-qism',
            orderIndex: 2,
            comingSoon: false,
            lessonCount: 35,
            questionCount: 700,
            totalMinutes: 260,
            percent: 0,
            earnedXp: 0,
            totalXp: 3150,
          ),
          ModuleModel(
            id: 'module-g2-p3',
            grade: 2,
            subject: 'Matematika',
            part: 3,
            title: 'Matematika · 3-qism',
            orderIndex: 3,
            comingSoon: true,
            lessonCount: 0,
            questionCount: 0,
            totalMinutes: 0,
            percent: 0,
            earnedXp: 0,
            totalXp: 0,
          ),
          ModuleModel(
            id: 'module-g2-p4',
            grade: 2,
            subject: 'Matematika',
            part: 4,
            title: 'Matematika · 4-qism',
            orderIndex: 4,
            comingSoon: true,
            lessonCount: 0,
            questionCount: 0,
            totalMinutes: 0,
            percent: 0,
            earnedXp: 0,
            totalXp: 0,
          ),
        ];
        _isLoading = false;
      });
    } else {
      setState(() {
        _modules = [
          ModuleModel(
            id: 'module-g$_selectedGrade-p1',
            grade: _selectedGrade,
            subject: 'Matematika',
            part: 1,
            title: 'Matematika · 1-qism',
            orderIndex: 1,
            comingSoon: true,
            lessonCount: 0,
            questionCount: 0,
            totalMinutes: 0,
            percent: 0,
            earnedXp: 0,
            totalXp: 0,
          ),
          ModuleModel(
            id: 'module-g$_selectedGrade-p2',
            grade: _selectedGrade,
            subject: 'Matematika',
            part: 2,
            title: 'Matematika · 2-qism',
            orderIndex: 2,
            comingSoon: true,
            lessonCount: 0,
            questionCount: 0,
            totalMinutes: 0,
            percent: 0,
            earnedXp: 0,
            totalXp: 0,
          ),
          ModuleModel(
            id: 'module-g$_selectedGrade-p3',
            grade: _selectedGrade,
            subject: 'Matematika',
            part: 3,
            title: 'Matematika · 3-qism',
            orderIndex: 3,
            comingSoon: true,
            lessonCount: 0,
            questionCount: 0,
            totalMinutes: 0,
            percent: 0,
            earnedXp: 0,
            totalXp: 0,
          ),
          ModuleModel(
            id: 'module-g$_selectedGrade-p4',
            grade: _selectedGrade,
            subject: 'Matematika',
            part: 4,
            title: 'Matematika · 4-qism',
            orderIndex: 4,
            comingSoon: true,
            lessonCount: 0,
            questionCount: 0,
            totalMinutes: 0,
            percent: 0,
            earnedXp: 0,
            totalXp: 0,
          ),
        ];
        _isLoading = false;
      });
    }
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchQuery = '';
        _searchResults = [];
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _searchQuery = query.trim();
      _isLoading = true;
    });

    if (ApiClient.isGuestModeActive) {
      await GuestLocalLessons.ensureLoaded();
      if (!mounted || !ApiClient.isGuestModeActive || _searchQuery != query.trim()) {
        return;
      }
      setState(() {
        _searchResults = GuestLocalLessons.search(_selectedGrade, query);
        _isLoading = false;
      });
      return;
    }

    try {
      final res = await ApiClient().dio.get(
        '/lessons',
        queryParameters: {
          'search': query.trim(),
          'grade': _selectedGrade,
          'limit': 20,
        },
      );
      if (res.data != null && res.data['success'] == true) {
        final list = List<Map<String, dynamic>>.from(res.data['data'] ?? []);
        if (mounted) {
          setState(() {
            _searchResults = list;
            _isLoading = false;
          });
          return;
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final studentState = ref.watch(studentProvider);
    final coins = studentState.student?.coinBalance ?? 0;
    final xp = studentState.student?.totalXP ?? 0;

    return AppResponsiveScaffold(
      currentNavIndex: 1,
      phoneBody: Scaffold(
        backgroundColor: AtelierColors.bg(isDark),
        body: SafeArea(
          bottom: !KidsNavShellScope.of(context),
          child: Column(
            children: [
              // Top Header Bar (Warm Atelier Logo + Darslar + Coin/XP pills)
              _buildHeader(colors, isDark, coins, xp),

              // Search Pill Bar + Grade Selector Cards (1..11 sinf)
              _buildFilterSection(colors, isDark),

              // Main Content: Modules or Search Results
              Expanded(
                child: _isLoading && _modules.isEmpty
                    ? Center(
                        child: CircularProgressIndicator(
                          color: AtelierColors.tealAccent(isDark),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _fetchModules(silent: true),
                        color: AtelierColors.teal,
                        child: _searchQuery.isNotEmpty
                            ? _buildSearchResultsList(colors, isDark)
                            : _buildModulesList(colors, isDark),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppThemeColors colors, bool isDark, int coins, int xp) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Darslar',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AtelierColors.ink(isDark),
                    letterSpacing: -0.4,
                    height: 1.15,
                  ),
                ),
                Text(
                  'Maktab darsligi asosida',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AtelierColors.muted(isDark),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AtelierColors.card(isDark),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AtelierColors.copperFor(isDark)
                            .withValues(alpha: 0.28),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.monetization_on_rounded,
                          size: 14,
                          color: AtelierColors.copperFor(isDark),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$coins coin',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AtelierColors.copperFor(isDark),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AtelierColors.teal,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.bolt_rounded,
                          size: 14,
                          color: AtelierColors.copperSoft,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '$xp XP',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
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

  Widget _buildFilterSection(AppThemeColors colors, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Pill Search Bar with Emerald Qidirish CTA
          Container(
            padding: const EdgeInsets.fromLTRB(14, 5, 5, 5),
            decoration: BoxDecoration(
              color: AtelierColors.card(isDark),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AtelierColors.border(isDark)),
              boxShadow: LiquidGlassMotion.limitedDevice
                  ? null
                  : AtelierColors.cardShadow(isDark),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  color: AtelierColors.tealAccent(isDark),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onSubmitted: _performSearch,
                    onChanged: (val) {
                      if (val.isEmpty) _performSearch('');
                    },
                    style: TextStyle(
                      color: AtelierColors.ink(isDark),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Dars yoki mavzuni qidirish...',
                      hintStyle: TextStyle(
                        color: AtelierColors.muted(isDark),
                        fontSize: 13.5,
                      ),
                      filled: false,
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.clear_rounded,
                        color: AtelierColors.muted(isDark), size: 18),
                    onPressed: () {
                      _searchController.clear();
                      _performSearch('');
                    },
                  ),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _performSearch(_searchController.text);
                  },
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      gradient: AtelierColors.emeraldBadgeGradient,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Qidirish',
                          style: TextStyle(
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
          const SizedBox(height: 12),

          // Elevated Grade Selector Cards (1..11 sinf, 2-line stacked number + sinf)
          SizedBox(
            height: (54.0 *
                    MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5))
                .clamp(54.0, 78.0),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 11,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final grade = idx + 1;
                final isSelected = _selectedGrade == grade;

                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedGrade = grade;
                    });
                    _fetchModules();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 62,
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? AtelierColors.emeraldBadgeGradient
                          : null,
                      color: isSelected ? null : AtelierColors.card(isDark),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AtelierColors.teal
                            : AtelierColors.border(isDark),
                      ),
                      boxShadow: isSelected && !LiquidGlassMotion.limitedDevice
                          ? [
                              BoxShadow(
                                color:
                                    AtelierColors.teal.withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$grade',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                            color: isSelected
                                ? Colors.white
                                : AtelierColors.ink(isDark),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'sinf',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                            color: isSelected
                                ? AtelierColors.tealSoft
                                : AtelierColors.muted(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModulesList(AppThemeColors colors, bool isDark) {
    if (context.isCompact) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          KidsNavShellScope.of(context)
              ? GlassBottomNav.scrollBottomPadding(context, extra: 20)
              : 24,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Modullar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AtelierColors.ink(isDark),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: AtelierColors.tealSoftFor(isDark),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$_selectedGrade-sinf • ${_modules.length} ta qism',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AtelierColors.tealAccent(isDark),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_modules.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Bu sinf uchun modullar tayyorlanmoqda',
                  style: TextStyle(
                      fontSize: 14, color: AtelierColors.muted(isDark)),
                ),
              ),
            )
          else
            ..._modules.asMap().entries.map((e) => _buildModuleCard(
                  context,
                  colors,
                  isDark,
                  e.value,
                  isPrimary: e.key == 0,
                )),
        ],
      );
    }

    final isExpanded = context.isExpanded;
    final int crossAxisCount = isExpanded ? 3 : 2;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        isExpanded
            ? 32
            : GlassBottomNav.scrollBottomPadding(context, extra: 24),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isExpanded ? 1100 : 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Modullar',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AtelierColors.ink(isDark),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AtelierColors.tealSoftFor(isDark),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$_selectedGrade-sinf • ${_modules.length} ta qism',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AtelierColors.tealAccent(isDark),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_modules.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'Bu sinf uchun modullar tayyorlanmoqda',
                      style: TextStyle(
                          fontSize: 15, color: AtelierColors.muted(isDark)),
                    ),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: (116.0 *
                            MediaQuery.textScalerOf(context)
                                .scale(1.0)
                                .clamp(1.0, 1.5))
                        .clamp(116.0, 174.0),
                  ),
                  itemCount: _modules.length,
                  itemBuilder: (context, index) => _buildModuleCard(
                    context,
                    colors,
                    isDark,
                    _modules[index],
                    isGrid: true,
                    isPrimary: index == 0,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _bookAssetForPart(int part) {
    final idx = ((part - 1) % 4) + 1;
    return idx <= 2
        ? 'assets/images/atelier/book_part_$idx.jpg'
        : 'assets/images/atelier/book_part_$idx.png';
  }

  Widget _buildModuleCard(
    BuildContext context,
    AppThemeColors colors,
    bool isDark,
    ModuleModel module, {
    bool isGrid = false,
    bool isPrimary = false,
  }) {
    final isComingSoon = module.comingSoon;
    final part = module.part;
    final isCopperPart = part == 4;
    final badgeBg = isPrimary
        ? AtelierColors.tealSoftFor(isDark)
        : (isCopperPart
            ? AtelierColors.copperSoftFor(isDark)
            : AtelierColors.tint(isDark));
    final badgeFg = isPrimary
        ? AtelierColors.tealAccent(isDark)
        : (isCopperPart
            ? AtelierColors.copperFor(isDark)
            : AtelierColors.muted(isDark));
    final progressFactor =
        (module.percent / 100.0).clamp(isComingSoon ? 0.0 : 0.06, 1.0);

    return Padding(
      padding: EdgeInsets.only(bottom: isGrid ? 0 : 12),
      child: GestureDetector(
        onTap: () async {
          HapticFeedback.lightImpact();
          if (isComingSoon) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Tez kunda yangi mavzular taqdim etiladi'),
                duration: Duration(seconds: 2),
              ),
            );
            return;
          }
          await context.push('/kids/lessons/module/${module.id}');
          if (mounted) {
            _fetchModules(silent: true);
          }
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? const [AtelierColors.cardDark, AtelierColors.tintDark]
                  : [
                      Colors.white,
                      Colors.white,
                      AtelierColors.tintLight.withValues(alpha: 0.65),
                    ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AtelierColors.border(isDark)),
            boxShadow: LiquidGlassMotion.limitedDevice
                ? null
                : AtelierColors.cardShadow(isDark),
          ),
          child: Row(
            children: [
              // 3D Textbook Cover Thumbnail
              Container(
                width: 56,
                height: 64,
                decoration: BoxDecoration(
                  color: AtelierColors.tint(isDark),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? AtelierColors.borderDark : Colors.white,
                    width: 2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x18047857),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    _bookAssetForPart(part),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(
                      child: Icon(
                        Icons.auto_stories_rounded,
                        color: AtelierColors.tealAccent(isDark),
                        size: 26,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Part badge + Title + Stats + Linear Progress
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isComingSoon ? 'TEZ KUNDA' : '$part-QISM',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: badgeFg,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        Text(
                          isComingSoon ? '—' : '${module.percent}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isPrimary
                                ? AtelierColors.tealAccent(isDark)
                                : AtelierColors.muted(isDark),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      module.title.replaceAll('·', '•'),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: isComingSoon
                            ? AtelierColors.muted(isDark)
                            : AtelierColors.ink(isDark),
                        height: 1.15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isComingSoon
                          ? 'Tez kunda yangi mavzular taqdim etiladi'
                          : '${module.lessonCount} mavzu • ${module.questionCount} savol • ~${module.totalMinutes} daq',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AtelierColors.muted(isDark),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 6,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AtelierColors.tint(isDark),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progressFactor,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: isCopperPart
                                  ? const LinearGradient(colors: [
                                      AtelierColors.copperBright,
                                      AtelierColors.copper,
                                    ])
                                  : AtelierColors.emeraldProgressGradient,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Right circular chevron
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isPrimary && !isComingSoon
                      ? AtelierColors.teal
                      : AtelierColors.tint(isDark),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isComingSoon
                      ? Icons.lock_clock_rounded
                      : Icons.chevron_right_rounded,
                  size: 19,
                  color: isPrimary && !isComingSoon
                      ? Colors.white
                      : AtelierColors.tealAccent(isDark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchResultsList(AppThemeColors colors, bool isDark) {
    if (_searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded,
                size: 48, color: AtelierColors.muted(isDark)),
            const SizedBox(height: 12),
            Text(
              'Mos darslar topilmadi',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AtelierColors.ink(isDark),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Boshqa so‘z bilan qidirib ko‘ring.',
              style: TextStyle(fontSize: 13, color: AtelierColors.muted(isDark)),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        KidsNavShellScope.of(context)
            ? GlassBottomNav.scrollBottomPadding(context, extra: 20)
            : 24,
      ),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final item = _searchResults[index];
        final title = item['title'] ?? '';
        final desc = item['description'] ?? item['shortDesc'] ?? '';
        final emoji = item['emoji'] ?? item['icon'] ?? '📘';
        final lessonId = item['id'] ?? '';

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GestureDetector(
            onTap: () => context.push('/kids/lesson/$lessonId'),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AtelierColors.card(isDark),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AtelierColors.border(isDark)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AtelierColors.tint(isDark),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(emoji, style: const TextStyle(fontSize: 20)),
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
                            color: AtelierColors.ink(isDark),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          desc,
                          style: TextStyle(
                            fontSize: 12,
                            color: AtelierColors.muted(isDark),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded,
                      color: AtelierColors.tealAccent(isDark)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

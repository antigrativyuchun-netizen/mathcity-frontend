import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/games_pro_theme.dart';
import '../../core/widgets/liquid_glass/liquid_glass.dart';
import '../../shared/providers/student_provider.dart';
import 'components/game_card.dart';
import 'components/game_hero.dart';
import 'components/house_building_card.dart';
import 'models/game_config.dart';
import 'screens/game_setup_sheet.dart';

class GamesHubScreen extends ConsumerStatefulWidget {
  const GamesHubScreen({super.key});

  @override
  ConsumerState<GamesHubScreen> createState() => _GamesHubScreenState();
}

class _GamesHubScreenState extends ConsumerState<GamesHubScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  bool _isPro = false;
  Map<String, dynamic> _gameLimits = {};
  Map<String, int> _highScores = {};

  String _selectedCategory = 'Hammasi';
  final List<String> _categories = [
    'Hammasi',
    'Tezkorlik',
    'Mantiq',
    'Jamoaviy',
  ];

  late final AnimationController _staggerController;

  // 8 Grid Games matching exact Figma screenshots order and assets
  final List<Map<String, dynamic>> _catalog = [
    {
      'id': 'tenglama_tarozisi',
      'title': 'Tenglama tarozisi',
      'description': 'Tarozi muvozanati • x ni top',
      'rewardBadge': '+20 coin',
      'icon': Icons.balance_rounded,
      'gradient': GamesProTheme.tenglamaTarozisiGradient,
      'imageAsset': GamesProTheme.tenglamaTarozisiAsset,
      'bannerAsset': GamesProTheme.tenglamaTarozisiBannerAsset,
      'route': '/kids/games/equation-scale',
      'categories': ['Mantiq'],
      'players': '1 o‘yinchi',
      'duration': '1 daqiqa',
      'stars': 2,
    },
    {
      'id': 'kasr_pitsa',
      'title': 'Kasr pitsa',
      'description': 'Pitsa bo‘laklari • Kasrlar',
      'rewardBadge': '+20 coin',
      'icon': Icons.local_pizza_rounded,
      'gradient': GamesProTheme.kasrPitsaGradient,
      'imageAsset': GamesProTheme.kasrPitsaAsset,
      'route': '/kids/games/fraction-pizza',
      'categories': ['Tezkorlik', 'Mantiq'],
      'players': '1 o‘yinchi',
      'duration': '1 daqiqa',
      'stars': 2,
    },
    {
      'id': 'qonuniyat_detektivi',
      'title': 'Qonuniyat detektivi',
      'description': 'Ketma-ketlikdagi maxfiy son',
      'rewardBadge': '+20 coin',
      'icon': Icons.search_rounded,
      'gradient': GamesProTheme.qonuniyatDetektiviGradient,
      'imageAsset': GamesProTheme.qonuniyatDetektiviAsset,
      'route': '/kids/games/pattern-detective',
      'categories': ['Mantiq'],
      'players': '1 o‘yinchi',
      'duration': '1 daqiqa',
      'stars': 3,
    },
    {
      'id': 'tug_of_war',
      'title': 'Arqon tortish',
      'description': '2 jamoa bitta telefonda',
      'rewardBadge': '+20 coin',
      'icon': Icons.sports_kabaddi_rounded,
      'gradient': GamesProTheme.arqonTortishGradient,
      'imageAsset': GamesProTheme.arqonTortishAsset,
      'route': '/kids/games/tug-of-war',
      'categories': ['Jamoaviy'],
      'players': '2 o‘yinchi',
      'duration': '3 daqiqa',
      'stars': 1,
    },
    {
      'id': 'tezkor_hisob',
      'title': 'Tezkor hisob',
      'description': '60s • Combo ko‘paytiruvchi',
      'rewardBadge': '+20 coin',
      'icon': Icons.timer_rounded,
      'gradient': GamesProTheme.tezkorHisobGradient,
      'imageAsset': GamesProTheme.tezkorHisobAsset,
      'route': '/kids/games/speed-math',
      'categories': ['Tezkorlik'],
      'players': '1 o‘yinchi',
      'duration': '1 daqiqa',
      'stars': 3,
    },
    {
      'id': 'xotira_kartalari',
      'title': 'Xotira kartalari',
      'description': 'Misol va javob juftligi',
      'rewardBadge': '+20 coin',
      'icon': Icons.style_rounded,
      'gradient': GamesProTheme.xotiraKartalariGradient,
      'imageAsset': GamesProTheme.xotiraKartalariAsset,
      'route': '/kids/games/memory-cards',
      'categories': ['Mantiq'],
      'players': '1 o‘yinchi',
      'duration': '2 daqiqa',
      'stars': 2,
    },
    {
      'id': 'raqamlar_labirinti',
      'title': 'Raqamlar labirinti',
      'description': '5 darvoza • 3 ta jon',
      'rewardBadge': '+20 coin',
      'icon': Icons.explore_rounded,
      'gradient': GamesProTheme.raqamlarLabirintiGradient,
      'imageAsset': GamesProTheme.raqamlarLabirintiAsset,
      'route': '/kids/games/number-maze',
      'categories': ['Mantiq'],
      'players': '1 o‘yinchi',
      'duration': '2 daqiqa',
      'stars': 2,
    },
    {
      'id': 'matematik_duel',
      'title': 'Matematik duel',
      'description': '1v1 duel yoki Botga qarshi',
      'rewardBadge': '+20 coin',
      'icon': Icons.flash_on_rounded,
      'gradient': GamesProTheme.matematikDuelGradient,
      'imageAsset': GamesProTheme.matematikDuelAsset,
      'route': '/kids/games/math-duel',
      'categories': ['Jamoaviy'],
      'players': '2 o‘yinchi',
      'duration': '2 daqiqa',
      'stars': 3,
    },
  ];

  // Full-width "Uy qurish" game definition
  final Map<String, dynamic> _houseGame = {
    'id': 'uy_qurish',
    'title': 'Uy qurish',
    'description': '6 bosqichli 3D orzu uyi',
    'rewardBadge': '+680 XP',
    'icon': Icons.home_work_rounded,
    'gradient': GamesProTheme.uyQurishGradient,
    'imageAsset': GamesProTheme.uyQurishAsset,
    'route': '/kids/house-building',
    'categories': ['Mantiq'],
    'players': '1 o‘yinchi',
    'duration': '5 daqiqa',
    'stars': 1,
    'unlimitedAlways': true,
  };

  @override
  void initState() {
    super.initState();
    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _loadStatus();
  }

  @override
  void dispose() {
    _staggerController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      setState(() {
        _isLoading = false;
        _isPro = false;
      });
      _staggerController.forward();
      return;
    }

    try {
      final res = await ApiClient().dio.get('/games');
      if (res.data['success'] == true) {
        final List<dynamic> gamesList = res.data['data'] ?? [];
        final Map<String, dynamic> limits = {};
        final Map<String, int> scores = {};

        for (final g in gamesList) {
          final key = g['key'] as String?;
          if (key != null) {
            limits[key] = g['dailyLimit'];
            scores[key] = (g['highScore'] as int?) ?? 0;
          }
        }

        if (mounted) {
          setState(() {
            _isPro = ref.read(studentProvider).student?.isPro == true;
            _gameLimits = limits;
            _highScores = scores;
            _isLoading = false;
          });
          _staggerController.forward(from: 0.0);
        }
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoading = false);
      _staggerController.forward();
    }
  }

  void _onGameTap(Map<String, dynamic> game) {
    HapticFeedback.lightImpact();

    final gameId = game['id'] as String;
    final isAlwaysUnlimited = game['unlimitedAlways'] == true;

    final limitInfo = _gameLimits[gameId] as Map<String, dynamic>?;
    final remaining = isAlwaysUnlimited || _isPro
        ? 999
        : (limitInfo?['remaining'] as int? ?? 1);

    if (remaining <= 0 && !_isPro && !isAlwaysUnlimited) {
      _showLimitExhaustedSheet(game);
      return;
    }

    if (gameId == 'tug_of_war') {
      GameSetupSheet.show(
        context,
        initialConfig: const GameConfig(),
        onStartGame: (config) {
          context.push('/kids/games/tug-of-war', extra: config).then((_) {
            _loadStatus();
          });
        },
      );
      return;
    }

    final route = game['route'] as String;
    context.push(route).then((_) {
      _loadStatus();
    });
  }

  void _showLimitExhaustedSheet(Map<String, dynamic> game) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;

    showModalBottomSheet(
      context: context,
      backgroundColor: GamesProTheme.cardBg(isDark),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: GamesProTheme.cardBorder(isDark),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: GamesProTheme.glowShadow(const Color(0xFFFFD700), opacity: 0.35, blur: 14),
                ),
                child: const Center(
                  child: Icon(Icons.lock_rounded, color: Colors.white, size: 30),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Bugungi bepul urinish tugadi',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: GamesProTheme.textInk(isDark),
                  fontFamily: 'Nunito',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '«${game['title']}» o‘yinini bugun 1 marta bepul o‘ynadingiz. '
                'MathCity Pro bilan barcha matematik o‘yinlarni cheksiz o‘ynang va ko‘proq coin yuting!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: GamesProTheme.textMuted(isDark),
                  height: 1.4,
                  fontFamily: 'Nunito',
                ),
              ),
              const SizedBox(height: 20),
              ScaleTap(
                onTap: () {
                  Navigator.of(ctx).pop();
                  context.push('/kids/pro');
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7C3AED), Color(0xFF9333EA)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: GamesProTheme.glowShadow(const Color(0xFF7C3AED), opacity: 0.3, blur: 12),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.stars_rounded, color: Color(0xFFFFD700), size: 20),
                      SizedBox(width: 8),
                      Text(
                        'MathCity Pro ga ulanish',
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
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Ertaga qaytaman',
                  style: TextStyle(
                    color: GamesProTheme.textMuted(isDark),
                    fontFamily: 'Nunito',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Map<String, dynamic>> get _filteredCatalog {
    if (_selectedCategory == 'Hammasi') return _catalog;
    return _catalog.where((g) {
      final cats = g['categories'] as List<dynamic>? ?? [];
      return cats.contains(_selectedCategory);
    }).toList();
  }

  bool get _shouldShowHouseGame {
    if (_selectedCategory == 'Hammasi') return true;
    final cats = _houseGame['categories'] as List<dynamic>? ?? [];
    return cats.contains(_selectedCategory);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = colors.isDark;
    final studentState = ref.watch(studentProvider);
    final coinBalance = studentState.student?.coinBalance ?? 0;
    final isPro = studentState.isPro;

    final displayedGames = _filteredCatalog;
    final heroGame = _catalog[0]; // Tenglama tarozisi as featured daily hero game

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 62,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Center(
            child: ScaleTap(
              onTap: () => context.pop(),
              child: LiquidGlassPill(
                padding: EdgeInsets.zero,
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: GamesProTheme.textInk(isDark),
                  ),
                ),
              ),
            ),
          ),
        ),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Math Games',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: GamesProTheme.textInk(isDark),
                  letterSpacing: -0.3,
                  fontFamily: 'Nunito',
                ),
              ),
              Text(
                'O‘yna • Coin yig‘',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: GamesProTheme.textMuted(isDark),
                  fontFamily: 'Nunito',
                ),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Center(
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2E2614) : const Color(0xFFFFF1C9),
                  borderRadius: BorderRadius.circular(20),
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
                      width: 19,
                      height: 19,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.monetization_on_rounded,
                        color: Color(0xFFD97706),
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$coinBalance',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: isDark ? const Color(0xFFFBBF24) : GamesProTheme.textDarkNavy,
                        fontFamily: 'Nunito',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: NewYearBackground(
        isDark: isDark,
        seasonalOverride: true,
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final screenWidth = constraints.maxWidth;
                    final bool isSmall = screenWidth < 340;
                    final double horizontalPadding =
                        screenWidth >= 900 ? 32.0 : (isSmall ? 16.0 : 20.0);
                    final int crossAxisCount = screenWidth >= 920
                        ? 4
                        : (screenWidth >= 620 ? 3 : 2);
                    final double cardExtent = isSmall ? 275.0 : 292.0;

                    return RefreshIndicator(
                      onRefresh: _loadStatus,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1020),
                          child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      slivers: [
                        // 1. Salomlashuv Greeting
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(horizontalPadding, 16, horizontalPadding, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'O‘ynab, bilimni oshir!',
                                  style: TextStyle(
                                    fontSize: isSmall ? 22 : 26,
                                    fontWeight: FontWeight.w900,
                                    color: GamesProTheme.textInk(isDark),
                                    letterSpacing: -0.5,
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Har bir o‘yin — yangi bilim va yangi yutuq.',
                                  style: TextStyle(
                                    fontSize: isSmall ? 12 : 13.5,
                                    fontWeight: FontWeight.w500,
                                    color: GamesProTheme.textMuted(isDark),
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // 2. Featured Daily Hero Banner
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 22),
                            child: GameHero(
                              game: heroGame,
                              onPlay: () => _onGameTap(heroGame),
                            ),
                          ),
                        ),

                        // 3. "Barcha o'yinlar" Section Header + "9 ta o'yin"
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Barcha o‘yinlar',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: isSmall ? 18 : 20,
                                      fontWeight: FontWeight.w900,
                                      color: GamesProTheme.textInk(isDark),
                                      letterSpacing: -0.3,
                                      fontFamily: 'Nunito',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '9 ta o‘yin',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: GamesProTheme.textMuted(isDark),
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // 4. Category Chips Bar (Horizontal Scroll)
                        SliverToBoxAdapter(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 16),
                            child: Row(
                              children: _categories.map((cat) {
                                final isSelected = _selectedCategory == cat;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ScaleTap(
                                    onTap: () {
                                      if (_selectedCategory != cat) {
                                        setState(() {
                                          _selectedCategory = cat;
                                        });
                                        _staggerController.forward(from: 0.0);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 9),
                                      decoration: BoxDecoration(
                                        gradient: isSelected
                                            ? const LinearGradient(
                                                colors: [
                                                  Color(0xFF7047F9),
                                                  Color(0xFF5928E5),
                                                ],
                                              )
                                            : LinearGradient(
                                                colors: isDark
                                                    ? [
                                                        Colors.white.withValues(
                                                            alpha: 0.10),
                                                        Colors.white.withValues(
                                                            alpha: 0.05),
                                                      ]
                                                    : [
                                                        Colors.white.withValues(
                                                            alpha: 0.78),
                                                        Colors.white.withValues(
                                                            alpha: 0.50),
                                                      ],
                                              ),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isSelected
                                              ? GamesProTheme.primaryPurple
                                              : (isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.16)
                                                  : Colors.white.withValues(
                                                      alpha: 0.85)),
                                          width: 1.1,
                                        ),
                                        boxShadow: isSelected
                                            ? GamesProTheme.glowShadow(
                                                GamesProTheme.primaryPurple,
                                                opacity: 0.28,
                                                blur: 8)
                                            : null,
                                      ),
                                      child: Text(
                                        cat,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: isSelected
                                              ? Colors.white
                                              : (isDark ? const Color(0xFFA09DB8) : const Color(0xFF5F5B7A)),
                                          fontFamily: 'Nunito',
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),

                        // 5. 2-Column Staggered Games Grid (8 Cards) with Fixed Extent
                        SliverPadding(
                          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                          sliver: SliverGrid(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 14,
                              mainAxisExtent: cardExtent,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final game = displayedGames[index];
                                return _buildStaggeredCard(game, index, isPro);
                              },
                              childCount: displayedGames.length,
                            ),
                          ),
                        ),

                        // 6. Full-Width "Uy qurish" Card (Below Grid)
                        if (_shouldShowHouseGame)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(horizontalPadding, 16, horizontalPadding, 0),
                              child: HouseBuildingCard(
                                game: _houseGame,
                                onTap: () => _onGameTap(_houseGame),
                              ),
                            ),
                          ),

                        // 7. Footer: "Har kuni o'yna. Har kuni o's."
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 28, 20, 44),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Har kuni o‘yna. Har kuni o‘s.',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white70 : const Color(0xFF5F5B7A),
                                    fontFamily: 'Nunito',
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Kunlik limitlar har kuni yangilanadi',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: GamesProTheme.textMuted(isDark),
                                    fontFamily: 'Nunito',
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
                  );
                },
              ),
        ),
      ),
    );
  }

  Widget _buildStaggeredCard(
    Map<String, dynamic> game,
    int index,
    bool isPro,
  ) {
    final start = (index * 0.06).clamp(0.0, 0.6);
    final end = (start + 0.4).clamp(0.0, 1.0);

    final animation = CurvedAnimation(
      parent: _staggerController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    final gameId = game['id'] as String;
    final isAlwaysUnlimited = game['unlimitedAlways'] == true;
    final limitInfo = _gameLimits[gameId] as Map<String, dynamic>?;
    final remaining = isAlwaysUnlimited || isPro
        ? 999
        : (limitInfo?['remaining'] as int? ?? 1);
    final highScore = _highScores[gameId] ?? 0;

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, (1.0 - animation.value) * 24),
          child: Opacity(
            opacity: animation.value.clamp(0.0, 1.0),
            child: child,
          ),
        );
      },
      child: GameCard(
        game: game,
        isPro: isPro,
        remainingPlays: remaining,
        highScore: highScore,
        onTap: () => _onGameTap(game),
      ),
    );
  }
}

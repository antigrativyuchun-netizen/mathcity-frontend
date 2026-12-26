import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_client.dart';
import '../../core/session/guest_session_manager.dart';
import '../../core/responsive/breakpoints.dart';
import '../../core/responsive/screen_size.dart';
import '../../core/widgets/xp_coin.dart';
import '../../shared/providers/student_provider.dart';
import 'house_game_view.dart';
import 'models/store_item.dart';
import 'screens/store_sheet.dart';
import 'widgets/house_bottom_bar.dart';
import 'widgets/house_build_colors.dart';
import 'widgets/house_build_top_bar.dart';
import 'widgets/house_progress_card.dart';
import 'widgets/house_scene_view.dart';

/// Legacy Catalog item kept for compatibility with existing tests/routes
class HouseCatalogItem {
  final String id;
  final String name;
  final String category;
  final int stage;
  final int coinPrice;
  final String? dependency;
  final bool multiPlace;
  final String? defaultColor;
  final String iconEmoji;

  const HouseCatalogItem({
    required this.id,
    required this.name,
    required this.category,
    required this.stage,
    required this.coinPrice,
    this.dependency,
    this.multiPlace = false,
    this.defaultColor,
    required this.iconEmoji,
  });

  factory HouseCatalogItem.fromJson(Map<String, dynamic> json) {
    String emoji = '📦';
    final cat = (json['category'] ?? '').toString();
    if (cat == 'foundation') {
      emoji = '🧱';
    } else if (cat == 'walls') {
      emoji = '🏠';
    } else if (cat == 'roof') {
      emoji = '🛖';
    } else if (cat == 'doors') {
      emoji = '🚪';
    } else if (cat == 'windows') {
      emoji = '🪟';
    } else if (cat == 'interior') {
      emoji = '🛋️';
    } else if (cat == 'yard') {
      emoji = '🌳';
    } else if (cat == 'vehicles') {
      emoji = '🚗';
    } else if (cat == 'extras') {
      emoji = '✨';
    }

    return HouseCatalogItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: cat,
      stage: (json['stage'] as num?)?.toInt() ?? 1,
      coinPrice: (json['coinPrice'] as num?)?.toInt() ?? 10,
      dependency: json['dependency']?.toString(),
      multiPlace: json['multiPlace'] == true,
      defaultColor: json['defaultColor']?.toString(),
      iconEmoji: emoji,
    );
  }
}

/// Category metadata
class StoreCategory {
  final String key;
  final String title;
  final IconData icon;

  const StoreCategory(this.key, this.title, this.icon);
}

const List<String> kHouseStageTitles = [
  'Poydevor',
  'Uy devorlari',
  'Uy tomi',
  'Derazalar',
  'Eshiklar',
  'Mashina va hovli',
];

const List<StoreCategory> kStoreCategories = [
  StoreCategory('foundation', 'Poydevor', Icons.foundation_rounded),
  StoreCategory('walls', 'Devorlar', Icons.apartment_rounded),
  StoreCategory('roof', 'Tomlar', Icons.roofing_rounded),
  StoreCategory('doors', 'Eshiklar', Icons.meeting_room_rounded),
  StoreCategory('windows', 'Derazalar', Icons.window_rounded),
  StoreCategory('interior', 'Jihozlar', Icons.chair_rounded),
  StoreCategory('yard', 'Hovli & Bog‘', Icons.park_rounded),
  StoreCategory('vehicles', 'Transport', Icons.directions_car_rounded),
  StoreCategory('extras', 'Qo‘shimcha', Icons.auto_awesome_rounded),
];

const List<Map<String, String>> kRoofColors = [
  {'id': 'blue', 'name': 'To‘q ko‘k', 'hex': '#1E3A8A'},
  {'id': 'red', 'name': 'Qizil koshin', 'hex': '#DC2626'},
  {'id': 'gray', 'name': 'Kulrang', 'hex': '#475569'},
  {'id': 'green', 'name': 'Zangori yashil', 'hex': '#059669'},
  {'id': 'black', 'name': 'Qora shifer', 'hex': '#18181B'},
];

const List<HouseCatalogItem> kFallbackHouseCatalog = [
  HouseCatalogItem(
      id: 'clean_lot',
      name: 'Maydonni tozalash',
      category: 'foundation',
      stage: 1,
      coinPrice: 1,
      iconEmoji: '🧹'),
  HouseCatalogItem(
      id: 'concrete_foundation',
      name: 'Beton poydevor',
      category: 'foundation',
      stage: 1,
      coinPrice: 30,
      iconEmoji: '🧱'),
  HouseCatalogItem(
      id: 'red_brick_wall',
      name: 'Pishiq g‘isht devor',
      category: 'walls',
      stage: 2,
      coinPrice: 150,
      iconEmoji: '🧱'),
  HouseCatalogItem(
      id: 'gable_roof',
      name: 'Uchburchak shiferli tom',
      category: 'roof',
      stage: 3,
      coinPrice: 100,
      iconEmoji: '🛖'),
  HouseCatalogItem(
      id: 'standard_window',
      name: 'Shisha deraza',
      category: 'windows',
      stage: 4,
      coinPrice: 50,
      iconEmoji: '🪟'),
  HouseCatalogItem(
      id: 'standard_door',
      name: 'Yog‘och eshik',
      category: 'doors',
      stage: 5,
      coinPrice: 90,
      iconEmoji: '🚪'),
  HouseCatalogItem(
      id: 'standard_car',
      name: 'Oila mashinasi',
      category: 'vehicles',
      stage: 6,
      coinPrice: 300,
      iconEmoji: '🚗'),
];

/// Redesigned House Building Screen:
/// - SafeArea + Column + Row + Expanded layout without manual Positioned overlap
/// - Cohesive unified theme (light/dark)
/// - 3D diorama canvas with ghost outlines, 90° rotate, floating mode chips
/// - Bottom bar with "Qurish • $cost coin" & "Do‘kon" button
/// - Construction store sheet & onboarding guidance
class HouseBuildingScreen extends ConsumerStatefulWidget {
  const HouseBuildingScreen({super.key});

  @override
  ConsumerState<HouseBuildingScreen> createState() =>
      _HouseBuildingScreenState();
}

class _HouseBuildingScreenState extends ConsumerState<HouseBuildingScreen>
    with TickerProviderStateMixin {
  int _currentStage = 0;
  bool _isLoading = true;
  bool _isBuilding = false;
  bool _isSceneReady = false;

  // 3D Scene Controls State
  bool _isNightMode = false;
  bool _isInteriorMode = false;
  bool _isMuted = false;

  // Inventory & Store State
  final Set<String> _ownedItemIds = {};
  final Set<String> _placedItemIds = {};
  List<StoreItem> _serverCatalog = [];
  List<Map<String, dynamic>> _placedItemsPayload = [];
  String? _coinDeltaNotice;

  // Onboarding Tooltip State
  int _tooltipStep = 0;
  String? _onboardingTooltip;
  String? _celebrationBadge;

  // Confetti Animation Controller for Stage 6 Celebration
  late AnimationController _confettiAnimController;
  final List<_ConfettiParticle> _confetti = [];
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _confettiAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..addListener(() {
        if (mounted) setState(() {});
      });

    _loadGameData();
    _checkOnboarding();
    if (!ApiClient.isGuestModeActive) {
      _changes = ref.read(studentProvider.notifier).catalogChanges.listen((_) {
        if (mounted) _loadGameData();
      });
    }
  }

  StreamSubscription<void>? _changes;
  int _loadVersion = 0;

  @override
  void dispose() {
    _changes?.cancel();
    _confettiAnimController.dispose();
    super.dispose();
  }

  Future<void> _checkOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    final completed = !ApiClient.isGuestModeActive &&
        (prefs.getBool('mc_house_onboarding_completed') ?? false);
    if (!completed && mounted) {
      setState(() {
        _tooltipStep = 0;
        _onboardingTooltip =
            '3D uyni aylantirish uchun barmog‘ingiz bilan suring';
      });
    }
  }

  void _nextOnboardingStep() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (_tooltipStep == 0) {
        _tooltipStep = 1;
        _onboardingTooltip = 'Qurish tugmasini bosib keyingi bosqichga o‘ting';
      } else if (_tooltipStep == 1) {
        _tooltipStep = 2;
        _onboardingTooltip = 'Do‘kondan yangi buyumlar va bezaklar xarid qiling';
      } else {
        _onboardingTooltip = null;
        if (!ApiClient.isGuestModeActive) {
          prefs.setBool('mc_house_onboarding_completed', true);
        }
      }
    });
  }

  void _triggerConfetti() {
    _confetti.clear();
    for (int i = 0; i < 60; i++) {
      _confetti.add(_ConfettiParticle(
        x: 0.1 + _random.nextDouble() * 0.8,
        y: -0.1 - _random.nextDouble() * 0.4,
        vx: (_random.nextDouble() - 0.5) * 0.4,
        vy: 0.3 + _random.nextDouble() * 0.7,
        size: 5 + _random.nextDouble() * 7,
        color: [
          const Color(0xFFF59E0B),
          const Color(0xFF8B5CF6),
          const Color(0xFFEC4899),
          const Color(0xFF10B981),
          const Color(0xFF3B82F6),
          const Color(0xFFEAB308),
        ][_random.nextInt(6)],
        rotation: _random.nextDouble() * math.pi * 2,
        vRot: (_random.nextDouble() - 0.5) * 6,
      ));
    }
    _confettiAnimController.forward(from: 0.0);
  }

  Future<void> _loadGameData() async {
    final version = ++_loadVersion;
    final session = ApiClient().sessionRevision;
    bool current() => mounted && version == _loadVersion &&
        session == ApiClient().sessionRevision;
    if (ApiClient.isGuestModeActive) {
      setState(() {
        _currentStage = GuestSessionManager.instance.houseStage;
        _isLoading = false;
      });
      return;
    }
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final cachedStage = prefs.getInt('mc_house_building_stage') ?? 0;
    if (current()) {
      setState(() {
        _currentStage = cachedStage;
      });
    }

    try {
      final res = await ApiClient().dio.get(
            '/games/house-building',
            options: Options(
              validateStatus: (status) => true,
              sendTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
            ),
          );
      if (res.statusCode == 200 &&
          res.data != null &&
          res.data['success'] == true) {
        final data = res.data['data'];
        final stage = (data['currentStage'] as num?)?.toInt() ?? cachedStage;
        final myState = data['myState'] as Map<String, dynamic>? ?? {};
        final placedRaw = (myState['placed'] as List?) ?? (myState['placedItems'] as List?) ?? [];
        final ownedRaw = (myState['owned'] as List?) ?? (myState['inventory'] as List?) ?? [];
        final ownedList = ownedRaw.map((e) => e.toString()).toSet();
        final placedIdSet = <String>{};
        final placedPayload = <Map<String, dynamic>>[];

        final rawCatalog = (data['catalog'] as List?) ?? [];
        final catalogById = <String, Map<String, dynamic>>{};
        for (final entry in rawCatalog) {
          if (entry is Map) {
            final map = Map<String, dynamic>.from(entry);
            final cid = (map['id'] ?? '').toString();
            if (cid.isNotEmpty) catalogById[cid] = map;
          }
        }

        for (final p in placedRaw) {
          if (p is Map && p['itemId'] != null) {
            final pMap = Map<String, dynamic>.from(p);
            final pid = pMap['itemId'].toString();
            placedIdSet.add(pid);
            final meta = catalogById[pid];
            if (meta != null) {
              pMap['modelUrl'] ??= meta['modelUrl'];
              pMap['modelLodUrl'] ??= meta['modelLodUrl'];
              pMap['scale'] ??= meta['scale'];
              pMap['posX'] ??= meta['posX'];
              pMap['posY'] ??= meta['posY'];
              pMap['posZ'] ??= meta['posZ'];
              pMap['rotX'] ??= meta['rotX'];
              pMap['rotY'] ??= meta['rotY'];
              pMap['rotZ'] ??= meta['rotZ'];
            }
            placedPayload.add(pMap);
          }
        }

        final parsedCatalog = rawCatalog
            .whereType<Map>()
            .map((e) => StoreItem.fromJson(
                  Map<String, dynamic>.from(e),
                  ownedIds: ownedList,
                  placedIds: placedIdSet,
                ))
            .toList();

        if (current()) {
          setState(() {
            _currentStage = stage;
            _ownedItemIds
              ..clear()
              ..addAll(ownedList);
            _placedItemIds
              ..clear()
              ..addAll(placedIdSet);
            _placedItemsPayload = placedPayload;
            if (parsedCatalog.isNotEmpty) {
              _serverCatalog = parsedCatalog;
            }
            _isLoading = false;
          });
          await prefs.setInt('mc_house_building_stage', stage);
          _syncStateTo3DScene();
        }
        return;
      }
    } catch (_) {
      // Fallback gracefully
    }

    if (current()) {
      setState(() {
        _isLoading = false;
      });
      _syncStateTo3DScene();
    }
  }

  void _syncStateTo3DScene() {
    if (!_isSceneReady) return;
    postMessageToHouseGame('LOAD_STATE', {
      'stage': _currentStage,
      'placedItems': _placedItemsPayload,
      'isDark': _isNightMode,
    });
  }

  void _onMessageFromGame(String type, Map<String, dynamic> data) {
    debugPrint('Message received from 3D House Game: $type, data: $data');

    switch (type) {
      case 'SCENE_READY':
        setState(() {
          _isSceneReady = true;
        });
        _syncStateTo3DScene();
        break;

      case 'STAGE_BUILT':
        HapticFeedback.heavyImpact();
        break;

      case 'CAMERA_RESET':
      case 'CAMERA_ROTATED_90':
        HapticFeedback.lightImpact();
        break;

      default:
        break;
    }
  }

  /// Build the next stage of the 3D House
  Future<void> _buildNextStage() async {
    if (_isBuilding) return;

    if (_currentStage >= 6) {
      _showCelebrationDialog();
      return;
    }

    final nextCost = kHouseStageCosts[_currentStage];
    final student = ref.read(studentProvider).student;
    final userCoins = student?.coinBalance ?? 0;

    if (userCoins < nextCost) {
      HapticFeedback.mediumImpact();
      _showSnackbar('Qurilish uchun coin yetarli emas! Misol yechib coin to‘plang.',
          isError: true);
      return;
    }

    setState(() {
      _isBuilding = true;
    });

    final nextStage = _currentStage + 1;
    final stageName = kHouseStageTargetTitles[nextStage - 1];

    if (student?.isGuest == true) {
      GuestSessionManager.instance.houseStage = nextStage;
      ref.read(studentProvider.notifier).updateCoins(-nextCost);
      ref.read(studentProvider.notifier).updateXP(30);
    } else {
      try {
        final response = await ApiClient().dio.post(
          '/games/house-building/build',
          data: {'stage': nextStage},
          options: Options(
            sendTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 6),
          ),
        );
        if (!mounted || ref.read(studentProvider).student?.id != student?.id) {
          return;
        }
        if (response.data['success'] != true ||
            response.data['data']?['currentStage'] != nextStage) {
          throw StateError('Stage was not confirmed');
        }
        await ref.read(studentProvider.notifier).refreshProfile();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('mc_house_building_stage', nextStage);
      } catch (error) {
        if (!mounted) return;
        setState(() => _isBuilding = false);
        _showSnackbar('Qurilish tasdiqlanmadi. Qayta urinib ko‘ring.', isError: true);
        return;
      }
    }

    if (mounted) {
      setState(() {
        _currentStage = nextStage;
        _isBuilding = false;
        _celebrationBadge = '$stageName qurildi! ✨';
      });

      // Notify 3D engine to trigger pop and particle burst
      postMessageToHouseGame('SET_STAGE', {
        'stage': nextStage,
        'animate': true,
      });

      HapticFeedback.heavyImpact();

      // Clear celebration badge after 3 seconds
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _celebrationBadge = null;
          });
        }
      });

      if (nextStage >= 6) {
        _triggerConfetti();
        _showCelebrationDialog();
      } else {
        _showSnackbar('$stageName muvaffaqiyatli qurildi!');
      }
    }
  }

  /// Rotate 3D camera by 90 degrees
  void _rotate90() {
    HapticFeedback.lightImpact();
    postMessageToHouseGame('ROTATE_90', {});
  }

  void _toggleNightMode() {
    HapticFeedback.lightImpact();
    setState(() {
      _isNightMode = !_isNightMode;
    });
    postMessageToHouseGame('SET_THEME', {'isDark': _isNightMode});
  }

  void _toggleInterior() {
    HapticFeedback.lightImpact();
    setState(() {
      _isInteriorMode = !_isInteriorMode;
    });
    postMessageToHouseGame(
        'SET_INTERIOR_MODE', {'isInterior': _isInteriorMode});
  }

  void _toggleMute() {
    HapticFeedback.lightImpact();
    setState(() {
      _isMuted = !_isMuted;
    });
    postMessageToHouseGame('SET_MUTE', {'muted': _isMuted});
  }

  void _resetCamera() {
    HapticFeedback.lightImpact();
    postMessageToHouseGame('RESET_CAMERA', {});
  }

  /// Open Construction Store Bottom Sheet / Dialog
  void _openStore() {
    // Refresh latest live catalog from backend in background
    _loadGameData();
    final student = ref.read(studentProvider).student;
    final userCoins = student?.coinBalance ?? 0;

    StoreSheet.show(
      context,
      userCoins: userCoins,
      currentStage: _currentStage,
      ownedItemIds: _ownedItemIds,
      placedItemIds: _placedItemIds,
      catalog: _serverCatalog,
      onPurchaseItem: (item) => _handleStorePurchase(item),
      onTogglePlacement: (item) => _handleTogglePlacement(item),
    );
  }

  void _triggerCoinSpendBadge(int spent) {
    if (!mounted || spent <= 0) return;
    setState(() => _coinDeltaNotice = '-$spent coin');
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) {
        setState(() => _coinDeltaNotice = null);
      }
    });
  }

  Future<void> _handleStorePurchase(StoreItem item) async {
    final student = ref.read(studentProvider).student;
    final prevCoins = student?.coinBalance ?? 0;

    try {
      final res = await ApiClient().dio.post(
            '/games/house-building/buy',
            data: {'itemId': item.id},
            options: Options(
              validateStatus: (status) => true,
              sendTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 6),
            ),
          );

      final body = res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
      if (res.statusCode != 200 || body['success'] != true) {
        final errMsg = (body['error'] ?? 'Sotib olish amalga oshmadi.').toString();
        final code = (body['code'] ?? '').toString();
        if (code == 'INSUFFICIENT_COINS' && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errMsg, style: const TextStyle(fontWeight: FontWeight.w700)),
              backgroundColor: const Color(0xFFDC2626),
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'Misol yechish',
                textColor: Colors.amberAccent,
                onPressed: () {
                  if (mounted) context.push('/kids/exercise');
                },
              ),
            ),
          );
        } else {
          _showSnackbar(errMsg, isError: true);
        }
        return;
      }

      final payload = body['data'] is Map ? Map<String, dynamic>.from(body['data']) : <String, dynamic>{};
      final spent = (payload['coinsSpent'] as num?)?.toInt() ?? item.finalPrice;
      final serverCoins = (payload['newCoinBalance'] as num?)?.toInt();
      final xpEarned = (payload['xpEarned'] as num?)?.toInt() ?? item.xpReward;

      if (serverCoins != null) {
        final delta = serverCoins - prevCoins;
        if (delta != 0) {
          ref.read(studentProvider.notifier).updateCoins(delta);
        }
      }
      if (xpEarned > 0) {
        ref.read(studentProvider.notifier).updateXP(xpEarned);
      }
      ref.read(studentProvider.notifier).refreshProfile();

      setState(() {
        _ownedItemIds.add(item.id);
        _placedItemIds.add(item.id);
      });

      _triggerCoinSpendBadge(spent);

      postMessageToHouseGame('ITEM_PLACED', {
        'item': {
          'instanceId': 'placed_${item.id}',
          'itemId': item.id,
          'name': item.name,
          'category': item.backendCategory ?? item.category.name,
          'stage': item.stage,
          'modelUrl': item.modelUrl,
          'modelLodUrl': item.modelLodUrl,
          'scale': item.scale,
          'posX': item.posX,
          'posY': item.posY,
          'posZ': item.posZ,
          'rotX': item.rotX,
          'rotY': item.rotY,
          'rotZ': item.rotZ,
        }
      });

      _showSnackbar('«${item.name}» xarid qilindi (-$spent coin, +$xpEarned XP)!');
      _loadGameData();
    } catch (e) {
      _showSnackbar('Server bilan aloqa xatosi: qayta urinib ko‘ring.', isError: true);
    }
  }

  void _handleTogglePlacement(StoreItem item) {
    setState(() {
      if (_placedItemIds.contains(item.id)) {
        _placedItemIds.remove(item.id);
        postMessageToHouseGame('ITEM_REMOVED', {'instanceId': item.id});
        _showSnackbar('«${item.name}» sahnadan olib tashlandi.');
      } else {
        _placedItemIds.add(item.id);
        postMessageToHouseGame('ITEM_PLACED', {
          'item': {
            'itemId': item.id,
            'name': item.name,
            'category': item.category.name,
            'stage': item.stage,
          }
        });
        _showSnackbar('«${item.name}» sahnaga o‘rnatildi!');
      }
    });
  }

  void _showSnackbar(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          text,
          style:
              const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor:
            isError ? const Color(0xFFEF4444) : const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showCelebrationDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: const Color(0xCC09061A),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF281959),
                  Color(0xFF181038),
                  Color(0xFF110B28),
                ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: const Color(0xFFFFD66B).withValues(alpha: 0.78),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFBE23).withValues(alpha: 0.28),
                  blurRadius: 32,
                  spreadRadius: 2,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 24,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Clear X close button (top-right)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Semantics(
                    button: true,
                    label: 'Yopish',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('house_celebration_close_btn'),
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => Navigator.of(ctx).pop(),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.22),
                            ),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Festive badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD66B).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color:
                              const Color(0xFFFFD66B).withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Text(
                        '✨ 6 / 6 BOSQICH YAKUNLANDI',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                          color: Color(0xFFFFE58F),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Radiant trophy emblem
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFFFE066),
                            Color(0xFFF59E0B),
                            Color(0xFFD97706),
                          ],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFFF59E0B).withValues(alpha: 0.50),
                            blurRadius: 28,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.emoji_events_rounded,
                        color: Color(0xFF1C1450),
                        size: 46,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'TABRIKLAYMIZ! 🎉',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Siz orzuingizdagi 3D zamonaviy uyni to‘liq qurib bitkazdingiz! Barcha 6 ta bosqich muvaffaqiyatli yakunlandi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.80),
                        height: 1.42,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color:
                            const Color(0xFF10B981).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color:
                              const Color(0xFF34D399).withValues(alpha: 0.55),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          XpCoin(size: 24),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '+500 XP Usta Quruvchi Mukofoti!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                color: Color(0xFF6EE7B7),
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF7C5CFF),
                              Color(0xFF5B3CE8),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF7357FF)
                                  .withValues(alpha: 0.45),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Ajoyib!',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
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

  @override
  Widget build(BuildContext context) {
    final colors = HouseBuildColors.of(context);
    final student = ref.watch(studentProvider).student;
    final coinBalance = student?.coinBalance ?? 0;
    final xpBalance = student?.totalXP ?? 0;

    final sceneView = HouseSceneView(
      game3DView: buildHouseGameView(
        context: context,
        onMessageFromGame: _onMessageFromGame,
      ),
      isNightMode: _isNightMode,
      isInteriorMode: _isInteriorMode,
      isMuted: _isMuted,
      onboardingTooltip: _onboardingTooltip,
      celebrationBadge: _celebrationBadge,
      onToggleNightMode: _toggleNightMode,
      onResetCamera: _resetCamera,
      onToggleInteriorMode: _toggleInterior,
      onToggleMute: _toggleMute,
      onRotate90: _rotate90,
      onDismissTooltip: _nextOnboardingStep,
    );

    // 0.4 & 0.5 Qoidasi: Telefonda (compact) karkas va joylashuv 100% bit-ma-bit o'zgarmaydi
    if (context.isCompact) {
      return Scaffold(
        backgroundColor: colors.background,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Stack(
              children: [
                // Main Clean Layout: SafeArea + Column + Row + Expanded
                SafeArea(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal:
                          MediaQuery.of(context).size.width < 360 ? 10 : 16,
                      vertical: 8,
                    ),
                    child: Column(
                      children: [
                        // 1. Top Bar: Back (44x44), Title, XP & Coin Capsule
                        HouseBuildTopBar(
                          onBack: () => context.pop(),
                          coins: coinBalance,
                          xp: xpBalance,
                        ),

                        const SizedBox(height: 10),

                        // 2. Progress Card: Stage 0/6, Title, Progress bar
                        HouseProgressCard(
                          currentStage: _currentStage,
                        ),

                        const SizedBox(height: 10),

                        // 3. 3D House Scene View inside Expanded
                        Expanded(child: sceneView),

                        const SizedBox(height: 12),

                        // 4. Bottom Action Bar: "Qurish • $cost coin" + "Do‘kon"
                        HouseBottomBar(
                          currentStage: _currentStage,
                          userCoins: coinBalance,
                          isBuilding: _isBuilding,
                          onBuildNextStage: _buildNextStage,
                          onOpenStore: _openStore,
                        ),
                      ],
                    ),
                  ),
                ),

                // Floating "-N coin" purchase animation badge
                if (_coinDeltaNotice != null)
                  Positioned(
                    top: 68,
                    right: 22,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 450),
                      builder: (ctx, val, child) => Opacity(
                        opacity: (1.0 - (val * 0.15)).clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, -14 * val),
                          child: child,
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Text(
                          _coinDeltaNotice!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),

                // Loading overlay
                if (_isLoading)
                  Positioned.fill(
                    child: Container(
                      color: colors.background.withValues(alpha: 0.6),
                      child: Center(
                        child: CircularProgressIndicator(color: colors.primary),
                      ),
                    ),
                  ),

                // Confetti Particle Layer for Stage 6 Complete
                if (_confettiAnimController.isAnimating)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ConfettiPainter(
                          particles: _confetti,
                          progress: _confettiAnimController.value,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    // Medium layout (Planshet): Sahna tepada katta, pastda yonma-yon boshqaruv panellari
    if (context.isMedium) {
      return Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Column(
                  children: [
                    HouseBuildTopBar(
                      onBack: () => context.pop(),
                      coins: coinBalance,
                      xp: xpBalance,
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      flex: 6,
                      child: sceneView,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          flex: 5,
                          child: HouseProgressCard(
                            currentStage: _currentStage,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 5,
                          child: HouseBottomBar(
                            currentStage: _currentStage,
                            userCoins: coinBalance,
                            isBuilding: _isBuilding,
                            onBuildNextStage: _buildNextStage,
                            onOpenStore: _openStore,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_isLoading)
              Positioned.fill(
                child: Container(
                  color: colors.background.withValues(alpha: 0.6),
                  child: Center(
                    child: CircularProgressIndicator(color: colors.primary),
                  ),
                ),
              ),
            if (_confettiAnimController.isAnimating)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ConfettiPainter(
                      particles: _confetti,
                      progress: _confettiAnimController.value,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // Expanded layout (Kompyuter / Desktop): 3D sahna chapda katta, o'ngda doimiy boshqaruv paneli
    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: Breakpoints.maxContentWidth),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  child: Column(
                    children: [
                      HouseBuildTopBar(
                        onBack: () => context.pop(),
                        coins: coinBalance,
                        xp: xpBalance,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 3D Scene View
                            Expanded(
                              flex: 7,
                              child: sceneView,
                            ),
                            const SizedBox(width: 24),
                            // Right Side Panel
                            SizedBox(
                              width: 360,
                              child: Column(
                                children: [
                                  HouseProgressCard(
                                    currentStage: _currentStage,
                                  ),
                                  const SizedBox(height: 16),
                                  HouseBottomBar(
                                    currentStage: _currentStage,
                                    userCoins: coinBalance,
                                    isBuilding: _isBuilding,
                                    onBuildNextStage: _buildNextStage,
                                    onOpenStore: _openStore,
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
          if (_isLoading)
            Positioned.fill(
              child: Container(
                color: colors.background.withValues(alpha: 0.6),
                child: Center(
                  child: CircularProgressIndicator(color: colors.primary),
                ),
              ),
            ),
          if (_confettiAnimController.isAnimating)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _ConfettiPainter(
                    particles: _confetti,
                    progress: _confettiAnimController.value,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Particle model for confetti celebration
class _ConfettiParticle {
  double x;
  double y;
  double vx;
  double vy;
  double size;
  Color color;
  double rotation;
  double vRot;

  _ConfettiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotation,
    required this.vRot,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiParticle> particles;
  final double progress;

  _ConfettiPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final p in particles) {
      final currentX = (p.x + p.vx * progress) * size.width;
      final currentY = (p.y + p.vy * progress) * size.height;
      if (currentY > size.height) continue;

      paint.color = p.color;
      canvas.save();
      canvas.translate(currentX, currentY);
      canvas.rotate(p.rotation + p.vRot * progress);
      canvas.drawRect(
        Rect.fromCenter(
            center: Offset.zero, width: p.size, height: p.size * 0.6),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => true;
}

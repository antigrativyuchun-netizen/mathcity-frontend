import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/seasonal_theme.dart';
import '../coin_icon.dart';

/// Data model describing one podium slot in [RewardPodium].
class PodiumRewardEntry {
  final int rank;
  final String rankLabel;
  final int coinReward;
  final String? badgeText;

  const PodiumRewardEntry({
    required this.rank,
    required this.rankLabel,
    required this.coinReward,
    this.badgeText,
  });

  static const List<PodiumRewardEntry> defaultNewYear2027 = [
    PodiumRewardEntry(
      rank: 1,
      rankLabel: '1-O‘RIN',
      coinReward: 500,
      badgeText: 'Chempion',
    ),
    PodiumRewardEntry(
      rank: 2,
      rankLabel: '2-O‘RIN',
      coinReward: 250,
    ),
    PodiumRewardEntry(
      rank: 3,
      rankLabel: '3-O‘RIN',
      coinReward: 150,
    ),
  ];
}

/// Festive 3D podium showcasing Top-3 contest rewards:
/// - Left: 2nd Place (Silver metallic plinth + Silver medal)
/// - Center (elevated): 1st Place (Gold metallic plinth + animated golden crown)
/// - Right: 3rd Place (Bronze metallic plinth + Bronze medal)
class RewardPodium extends StatefulWidget {
  final List<PodiumRewardEntry> entries;
  final bool animate;

  const RewardPodium({
    super.key,
    this.entries = PodiumRewardEntry.defaultNewYear2027,
    this.animate = true,
  });

  @override
  State<RewardPodium> createState() => _RewardPodiumState();
}

class _RewardPodiumState extends State<RewardPodium>
    with SingleTickerProviderStateMixin {
  late AnimationController _revealController;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pause =
        !widget.animate || LiquidGlassMotion.shouldPauseAnimations(context);
    if (pause) {
      _revealController.value = 1.0;
    } else if (_revealController.status == AnimationStatus.dismissed) {
      _revealController.forward();
    }
  }

  @override
  void dispose() {
    _revealController.dispose();
    super.dispose();
  }

  PodiumRewardEntry _byRank(int rank) {
    for (final e in widget.entries) {
      if (e.rank == rank) return e;
    }
    return PodiumRewardEntry.defaultNewYear2027[rank - 1];
  }

  @override
  Widget build(BuildContext context) {
    final first = _byRank(1);
    final second = _byRank(2);
    final third = _byRank(3);

    return AnimatedBuilder(
      animation: _revealController,
      builder: (context, _) {
        final t1 = CurvedAnimation(
          parent: _revealController,
          curve: const Interval(0.15, 0.90, curve: Curves.easeOutBack),
        ).value;
        final t2 = CurvedAnimation(
          parent: _revealController,
          curve: const Interval(0.0, 0.72, curve: Curves.easeOutBack),
        ).value;
        final t3 = CurvedAnimation(
          parent: _revealController,
          curve: const Interval(0.28, 1.0, curve: Curves.easeOutBack),
        ).value;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _PodiumColumn(
                entry: second,
                reveal: t2,
                plinthHeight: 82,
                medalColors: const [
                  Color(0xFFF8FAFC),
                  Color(0xFFCBD5E1),
                  Color(0xFF64748B),
                ],
                plinthColors: const [
                  Color(0xFF475569),
                  Color(0xFF334155),
                  Color(0xFF1E293B),
                ],
                borderColor: const Color(0xFFE2E8F0),
                isWinner: false,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 11,
              child: _PodiumColumn(
                entry: first,
                reveal: t1,
                plinthHeight: 108,
                medalColors: const [
                  Color(0xFFFFF3B0),
                  LiquidGlassPalette.gold,
                  Color(0xFFD97706),
                ],
                plinthColors: const [
                  Color(0xFFFFD84D),
                  Color(0xFFF59E0B),
                  Color(0xFFB45309),
                ],
                borderColor: const Color(0xFFFFF1A8),
                isWinner: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PodiumColumn(
                entry: third,
                reveal: t3,
                plinthHeight: 72,
                medalColors: const [
                  Color(0xFFFED7AA),
                  Color(0xFFEA580C),
                  Color(0xFF9A3412),
                ],
                plinthColors: const [
                  Color(0xFF9A3412),
                  Color(0xFF7C2D12),
                  Color(0xFF431407),
                ],
                borderColor: const Color(0xFFFDBA74),
                isWinner: false,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PodiumColumn extends StatelessWidget {
  final PodiumRewardEntry entry;
  final double reveal;
  final double plinthHeight;
  final List<Color> medalColors;
  final List<Color> plinthColors;
  final Color borderColor;
  final bool isWinner;

  const _PodiumColumn({
    required this.entry,
    required this.reveal,
    required this.plinthHeight,
    required this.medalColors,
    required this.plinthColors,
    required this.borderColor,
    required this.isWinner,
  });

  @override
  Widget build(BuildContext context) {
    final safeScale = reveal.clamp(0.4, 1.08);
    final safeOpacity = reveal.clamp(0.0, 1.0);
    return Opacity(
      opacity: safeOpacity,
      child: Transform.translate(
        offset: Offset(0, (1.0 - safeOpacity) * 18),
        child: Transform.scale(
          scale: safeScale,
          alignment: Alignment.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isWinner)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Transform.rotate(
                    angle: -0.05 * math.sin(reveal * math.pi),
                    child: const _GoldenCrownBadge(),
                  ),
                ),
              // 3D Metallic Medal Sphere
              Container(
                width: isWinner ? 44 : 36,
                height: isWinner ? 44 : 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: medalColors,
                    center: const Alignment(-0.3, -0.35),
                    radius: 0.9,
                  ),
                  border: Border.all(color: borderColor, width: 1.8),
                  boxShadow: [
                    BoxShadow(
                      color: medalColors[1].withValues(alpha: 0.45),
                      blurRadius: isWinner ? 14 : 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    '${entry.rank}',
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: isWinner ? 17 : 14,
                      fontWeight: FontWeight.w900,
                      color: isWinner ? const Color(0xFF451A03) : Colors.white,
                      shadows: isWinner
                          ? null
                          : const [
                              Shadow(color: Colors.black38, blurRadius: 3),
                            ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // 3D Plinth Card
              Container(
                width: double.infinity,
                height: plinthHeight,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18),
                    bottom: Radius.circular(14),
                  ),
                  gradient: LinearGradient(
                    colors: plinthColors,
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  border: Border.all(
                    color: borderColor.withValues(alpha: 0.65),
                    width: isWinner ? 1.6 : 1.15,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: plinthColors.last.withValues(alpha: 0.42),
                      blurRadius: isWinner ? 16 : 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        entry.rankLabel,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: isWinner ? 11.5 : 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                          color: isWinner
                              ? const Color(0xFF451A03)
                              : Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CoinIcon(size: isWinner ? 16 : 14),
                          const SizedBox(width: 4),
                          Text(
                            '${entry.coinReward}',
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: isWinner ? 16.5 : 14,
                              fontWeight: FontWeight.w900,
                              color: isWinner
                                  ? const Color(0xFF2D1202)
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(
                            alpha: isWinner ? 0.14 : 0.24,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'coin',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: isWinner
                                ? const Color(0xFF451A03)
                                : Colors.white.withValues(alpha: 0.9),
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
      ),
    );
  }
}

class _GoldenCrownBadge extends StatelessWidget {
  const _GoldenCrownBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF3B0), LiquidGlassPalette.gold],
        ),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: LiquidGlassPalette.gold.withValues(alpha: 0.55),
            blurRadius: 10,
          ),
        ],
      ),
      child: const Text(
        '👑',
        style: TextStyle(fontSize: 13, height: 1.05),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Central theme & design system tokens for Math Games & Pro Lessons matching Figma design
class GamesProTheme {
  // Figma Brand Purple & Accents
  static const Color primaryPurple = Color(0xFF6A47D8);
  static const Color primaryPurpleDark = Color(0xFF5535BE);
  static const Color textDarkNavy = Color(0xFF1B1840);
  static const Color textMutedGrey = Color(0xFF716E89);

  // Figma Backgrounds
  static const Color pageBgLight = Color(0xFFF6F5FF);
  static const Color pageBgDark = Color(0xFF14151F);

  // Figma Banner Gradient
  static const List<Color> bannerGradientLight = [
    Color(0xFFE3DDF5),
    Color(0xFFEDE9F9),
  ];
  static const List<Color> bannerGradientDark = [
    Color(0xFF221C38),
    Color(0xFF2D234A),
  ];

  // Game Gradients for fallbacks
  static const List<Color> tenglamaTarozisiGradient = [Color(0xFF2E9E7A), Color(0xFF4CAF7D)];
  static const List<Color> kasrPitsaGradient = [Color(0xFFF28C28), Color(0xFFD9444A)];
  static const List<Color> qonuniyatDetektiviGradient = [Color(0xFF7C4DFF), Color(0xFFA93FD0)];
  static const List<Color> arqonTortishGradient = [Color(0xFF4A7BF7), Color(0xFF2F4FD8)];
  static const List<Color> tezkorHisobGradient = [Color(0xFF8B5CF6), Color(0xFF6D28D9)];
  static const List<Color> xotiraKartalariGradient = [Color(0xFF10B981), Color(0xFF059669)];
  static const List<Color> raqamlarLabirintiGradient = [Color(0xFFF59E0B), Color(0xFFD97706)];
  static const List<Color> matematikDuelGradient = [Color(0xFFEF4444), Color(0xFFDC2626)];
  static const List<Color> uyQurishGradient = [Color(0xFF0D9488), Color(0xFF0F766E)];

  // Pro Section Gradients
  static const List<Color> satBannerGradient = [Color(0xFF4F46E5), Color(0xFF7C3AED)];
  static const List<Color> mentalBannerGradient = [Color(0xFF059669), Color(0xFF0D9488)];
  static const List<Color> proGoldGradient = [Color(0xFFFFD700), Color(0xFFFF8A00)];

  // Asset paths
  static const String tenglamaTarozisiBannerAsset = 'assets/games/tenglama_tarozisi_banner.png';
  static const String tenglamaTarozisiAsset = 'assets/games/tenglama_tarozisi.png';
  static const String kasrPitsaAsset = 'assets/games/kasr_pitsa.png';
  static const String qonuniyatDetektiviAsset = 'assets/games/qonuniyat_detektivi.png';
  static const String arqonTortishAsset = 'assets/games/arqon_tortish.png';
  static const String tezkorHisobAsset = 'assets/games/tezkor_hisob.png';
  static const String xotiraKartalariAsset = 'assets/games/xotira_kartalari.png';
  static const String raqamlarLabirintiAsset = 'assets/games/raqamlar_labirinti.png';
  static const String matematikDuelAsset = 'assets/games/matematik_duel.png';
  static const String uyQurishAsset = 'assets/games/uy_qurish.png';
  static const String satCapAsset = 'assets/pro/sat_cap.png';

  // Card & Surface Colors
  static Color pageBg(bool isDark) => isDark ? pageBgDark : pageBgLight;
  static Color cardBg(bool isDark) => isDark ? const Color(0xFF1E1F2B) : Colors.white;
  static Color cardBorder(bool isDark) =>
      isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFEEEEF8);
  static Color textInk(bool isDark) => isDark ? Colors.white : textDarkNavy;
  static Color textMuted(bool isDark) => isDark ? const Color(0xFFA09DB8) : textMutedGrey;

  // Soft Shadows (blur 14-16, opacity ~0.06)
  static List<BoxShadow> softShadow(bool isDark) => [
        BoxShadow(
          color: isDark
              ? Colors.black.withValues(alpha: 0.3)
              : const Color(0xFF6A47D8).withValues(alpha: 0.06),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> glowShadow(Color color, {double opacity = 0.3, double blur = 14}) => [
        BoxShadow(
          color: color.withValues(alpha: opacity),
          blurRadius: blur,
          offset: const Offset(0, 4),
        ),
      ];
}

/// Reusable Widget that provides a 0.97 scale animation and light haptic feedback on tap
class ScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;
  final Duration duration;

  const ScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.scaleDown = 0.97,
    this.duration = const Duration(milliseconds: 120),
  });

  @override
  State<ScaleTap> createState() => _ScaleTapState();
}

class _ScaleTapState extends State<ScaleTap> {
  bool _isDown = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _isDown = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              setState(() => _isDown = false);
              HapticFeedback.lightImpact();
              widget.onTap?.call();
            },
      onTapCancel: widget.onTap == null ? null : () => setState(() => _isDown = false),
      child: AnimatedScale(
        scale: _isDown ? widget.scaleDown : 1.0,
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Safe Image.asset loader with graceful fallback to a gradient + icon
class SafeGameAssetImage extends StatelessWidget {
  final String? assetPath;
  final List<Color> gradient;
  final IconData fallbackIcon;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? cacheWidth;

  const SafeGameAssetImage({
    super.key,
    this.assetPath,
    required this.gradient,
    required this.fallbackIcon,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheWidth = 500,
  });

  @override
  Widget build(BuildContext context) {
    if (assetPath == null || assetPath!.isEmpty) {
      return _buildFallback();
    }

    return Image.asset(
      assetPath!,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      errorBuilder: (context, error, stackTrace) {
        return _buildFallback();
      },
    );
  }

  Widget _buildFallback() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.22),
            shape: BoxShape.circle,
          ),
          child: Icon(fallbackIcon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

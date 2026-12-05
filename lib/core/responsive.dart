import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'responsive/breakpoints.dart';
import 'responsive/app_responsive_scaffold.dart';

export 'responsive/adaptive_scaffold.dart';
export 'responsive/app_responsive_scaffold.dart';
export 'responsive/breakpoints.dart';
export 'responsive/responsive.dart';
export 'responsive/responsive_layout.dart';
export 'responsive/screen_size.dart';

/// Unified ScrollBehavior supporting mouse/trackpad/touch drag and desktop scrollbars.
class MathCityScrollBehavior extends MaterialScrollBehavior {
  const MathCityScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

/// Soft MathCity purple gradient background filling side gutters on tablet/desktop.
BoxDecoration mathCityWideBackdropDecoration(bool isDark) {
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? const [Color(0xFF0E0922), Color(0xFF171039), Color(0xFF0B081C)]
          : const [Color(0xFFF4F0FF), Color(0xFFECE5FF), Color(0xFFF7F4FF)],
    ),
  );
}

/// Centralized responsive body wrapper:
/// - `< 600 px`: returns [child] untouched (zero phone changes).
/// - `600–1023 px`: centers [child] in ~[tabletMaxWidth] (default 720 px) with
///   soft MathCity purple gradient side backdrop.
/// - `>= 1024 px`: centers [child] in ~[desktopMaxWidth] (default 1100 px).
class ResponsiveBody extends StatelessWidget {
  final Widget child;
  final double tabletMaxWidth;
  final double desktopMaxWidth;
  final bool showWideBackdrop;

  const ResponsiveBody({
    super.key,
    required this.child,
    this.tabletMaxWidth = Breakpoints.maxCardWidth,
    this.desktopMaxWidth = Breakpoints.maxContentWidth,
    this.showWideBackdrop = true,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        if (w < Breakpoints.compact) {
          return child;
        }
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final isTablet = w < Breakpoints.medium;
        final maxW = isTablet ? tabletMaxWidth : desktopMaxWidth;

        final constrained = Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW),
            child: child,
          ),
        );

        if (!showWideBackdrop) return constrained;

        return DecoratedBox(
          decoration: mathCityWideBackdropDecoration(isDark),
          child: constrained,
        );
      },
    );
  }
}

/// Central scaffold wrapper delegating cleanly to [AppResponsiveScaffold].
class ResponsiveScaffold extends StatelessWidget {
  final Widget phoneBody;
  final Widget? tabletBody;
  final Widget? desktopBody;
  final int currentNavIndex;
  final String? title;
  final bool hideNavOnWide;
  final double? maxContentWidth;

  const ResponsiveScaffold({
    super.key,
    required this.phoneBody,
    this.tabletBody,
    this.desktopBody,
    this.currentNavIndex = -1,
    this.title,
    this.hideNavOnWide = false,
    this.maxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    return AppResponsiveScaffold(
      phoneBody: phoneBody,
      tabletBody: tabletBody,
      desktopBody: desktopBody,
      currentNavIndex: currentNavIndex,
      title: title,
      hideNavOnWide: hideNavOnWide,
      maxContentWidth: maxContentWidth,
    );
  }
}

/// Constrains dialogs and popups cleanly to <= 480 px on tablet & desktop,
/// while supporting Escape key dismissal on keyboard platforms.
class ResponsiveDialogWrapper extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final VoidCallback? onEscape;

  const ResponsiveDialogWrapper({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.maxDialogWidth,
    this.onEscape,
  });

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (onEscape != null) {
            onEscape!();
          } else {
            Navigator.of(context).maybePop();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < Breakpoints.compact) {
              return child;
            }
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}

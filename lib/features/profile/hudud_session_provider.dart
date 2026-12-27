import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mathcity_hudud/mathcity_hudud.dart';

import '../../core/network/api_client.dart';
import '../../core/session/guest_session_manager.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/neutral_age_check_dialog.dart';
import '../../shared/providers/student_provider.dart';

/// Parses an ISO civil birth date (`YYYY-MM-DD` or ISO-8601 prefix) without
/// timezone shifting so civil birthdays are never moved across day boundaries.
DateTime? parseCivilBirthDate(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(trimmed);
  if (match == null) return null;
  final year = int.tryParse(match.group(1)!);
  final month = int.tryParse(match.group(2)!);
  final day = int.tryParse(match.group(3)!);
  if (year == null || month == null || day == null) return null;
  final parsed = DateTime(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) {
    return null;
  }
  return parsed;
}

/// Strictly fail-closed eligibility gate for the optional UZ "Hududim" section.
///
/// Only a signed-in, verified Uzbekistan adult (18+) with a completed profile
/// and no pending age reverification may see or open the RAM-only hudud picker.
/// Guests, minors (6–17), unknown age/country, and non-UZ accounts are blocked.
bool isHududEligible({
  required StudentState studentState,
  bool? isGuestModeActive,
  bool? isAccountSignedIn,
  bool? isProfilePending,
  DateTime? now,
}) {
  final guestActive = isGuestModeActive ??
      (ApiClient.isGuestModeActive || GuestSessionManager.instance.isActive);
  final signedIn = isAccountSignedIn ?? AccountAccess.signedIn;
  final pending = isProfilePending ?? AccountAccess.profilePending;
  if (guestActive || !signedIn || pending) return false;

  final student = studentState.student;
  if (student == null || student.isGuest || !studentState.isAuthenticated) {
    return false;
  }
  if (student.id.trim().isEmpty || student.id == 'local_guest') return false;
  if (!student.profileCompleted ||
      student.needsAgeReverification ||
      student.parentalConsentRequired) {
    return false;
  }
  if (student.parentalConsentStatus.toUpperCase() != 'NOT_REQUIRED') {
    return false;
  }

  final country = student.countryCode?.trim().toUpperCase();
  if (country != 'UZ') return false;

  final dob = parseCivilBirthDate(student.dateOfBirth);
  if (dob == null) return false;

  final dobIso = RegionalConsentPolicy.calendarDate(dob);
  if (dobIso == '2015-05-15' || dobIso == '2016-05-15') return false;

  return RegionalConsentPolicy.allowsAccount(dob, 'UZ', now: now);
}

/// Holds the single RAM-only [HududSession] for the active verified UZ 18+
/// account session. Never persisted to disk, never shared across accounts.
@immutable
class HududSessionState {
  final String? ownerAccountId;
  final HududSession? session;

  const HududSessionState({
    this.ownerAccountId,
    this.session,
  });

  bool get isEligible => ownerAccountId != null && session != null;
}

class HududSessionController extends StateNotifier<HududSessionState> {
  HududSessionController() : super(const HududSessionState());

  NavigatorState? _pickerNavigator;
  Route<dynamic>? _anchorRoute;
  bool _pickerOpen = false;
  int _mountedHosts = 0;
  final List<HududSession> _pendingDispose = [];

  void attachHost() {
    _mountedHosts++;
  }

  void detachHost() {
    if (_mountedHosts > 0) _mountedHosts--;
    if (_mountedHosts == 0) {
      _flushPendingDispose();
    }
  }

  bool isActiveSession(HududSession session) =>
      state.isEligible && identical(state.session, session);

  /// Records the root navigator & its current top route immediately before
  /// [HududSession.edit] pushes [HududPage], so logout/account-switch/deletion
  /// can close the picker (and any nested choice sheet) above that anchor.
  void beginPicker(NavigatorState rootNavigator) {
    Route<dynamic>? currentTop;
    rootNavigator.popUntil((route) {
      currentTop = route;
      return true;
    });
    _pickerNavigator = rootNavigator;
    _anchorRoute = currentTop;
    _pickerOpen = true;
  }

  void endPicker() {
    _pickerOpen = false;
    _pickerNavigator = null;
    _anchorRoute = null;
  }

  /// Synchronizes the RAM-only [HududSession] with the current [StudentState].
  ///
  /// - Ineligible state: clears session, closes any open picker route, retires
  ///   the old session, and resets state to empty.
  /// - Different account ID: clears + closes + retires old account's session
  ///   and creates a brand-new [HududSession] for the new verified UZ adult.
  /// - Same eligible account ID: preserves the existing [HududSession] across
  ///   Profile opens/closes and profile refreshes.
  void syncWithStudent(
    StudentState studentState, {
    bool? isGuestModeActive,
    bool? isAccountSignedIn,
    bool? isProfilePending,
    DateTime? now,
  }) {
    final eligible = isHududEligible(
      studentState: studentState,
      isGuestModeActive: isGuestModeActive,
      isAccountSignedIn: isAccountSignedIn,
      isProfilePending: isProfilePending,
      now: now,
    );

    if (!eligible) {
      revokeAndClose();
      return;
    }

    final nextOwnerId = studentState.student!.id;
    if (state.ownerAccountId == nextOwnerId && state.session != null) {
      return;
    }

    final oldSession = _clearAndCloseOpenPicker();
    final hudud = HududSession();
    state = HududSessionState(
      ownerAccountId: nextOwnerId,
      session: hudud,
    );
    if (oldSession != null) {
      _retireSession(oldSession);
    }
  }

  /// Immediately clears any selection, closes open hudud picker routes via the
  /// root navigator, and retires the active [HududSession].
  void revokeAndClose() {
    if (state.session == null && !_pickerOpen) {
      return;
    }
    final oldSession = _clearAndCloseOpenPicker();
    if (mounted) {
      state = const HududSessionState();
    }
    if (oldSession != null) {
      _retireSession(oldSession);
    }
  }

  HududSession? _clearAndCloseOpenPicker() {
    final current = state.session;
    // 1. Clear first to invalidate any in-flight async picker result.
    current?.clear();

    // 2. Pop any open HududPage / _ChoiceSheet routes above the anchor route.
    final nav = _pickerNavigator;
    final anchor = _anchorRoute;
    final shouldPop = _pickerOpen &&
        nav != null &&
        nav.mounted &&
        anchor != null &&
        anchor.isActive &&
        !anchor.isCurrent;
    _pickerOpen = false;
    _pickerNavigator = null;
    _anchorRoute = null;

    if (shouldPop) {
      nav.popUntil((route) => identical(route, anchor));
    }

    return current;
  }

  void _retireSession(HududSession oldSession) {
    if (_mountedHosts <= 0) {
      oldSession.dispose();
      return;
    }
    // Wait until the current frame rebuilds HududProfileSection so
    // ListenableBuilder detaches before dispose().
    _pendingDispose.add(oldSession);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _flushPendingDispose();
    });
  }

  void _flushPendingDispose() {
    if (_pendingDispose.isEmpty) return;
    final toDispose = List<HududSession>.from(_pendingDispose);
    _pendingDispose.clear();
    for (final s in toDispose) {
      s.dispose();
    }
  }

  @override
  void dispose() {
    final current = _clearAndCloseOpenPicker();
    if (current != null) {
      current.dispose();
    }
    _flushPendingDispose();
    super.dispose();
  }
}

final hududSessionProvider =
    StateNotifierProvider<HududSessionController, HududSessionState>((ref) {
  final controller = HududSessionController();
  controller.syncWithStudent(ref.read(studentProvider));
  ref.listen<StudentState>(studentProvider, (_, next) {
    controller.syncWithStudent(next);
  });
  return controller;
});

/// Single Profile entry point for the optional UZ "Hududim" picker.
///
/// Renders nothing ([SizedBox.shrink]) unless the active session belongs to a
/// verified UZ 18+ signed-in adult account. Opens [HududSession.edit] on the
/// root navigator so the full-screen picker renders above the floating bottom
/// navigation shell while keeping all [HududSession] invariants intact.
class HududProfileSection extends ConsumerStatefulWidget {
  const HududProfileSection({
    super.key,
    this.topSpacing = 16,
    this.allowCustomName = true,
  });

  final double topSpacing;
  final bool allowCustomName;

  @override
  ConsumerState<HududProfileSection> createState() =>
      _HududProfileSectionState();
}

class _HududProfileSectionState extends ConsumerState<HududProfileSection> {
  HududSessionController? _controller;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(hududSessionProvider.notifier);
    _controller?.attachHost();
  }

  @override
  void dispose() {
    _controller?.detachHost();
    super.dispose();
  }

  Future<void> _openPicker(BuildContext context, HududSession hudud) async {
    final controller = ref.read(hududSessionProvider.notifier);
    if (!controller.isActiveSession(hudud)) return;
    final rootNav = Navigator.of(context, rootNavigator: true);
    controller.beginPicker(rootNav);
    try {
      await hudud.edit(
        rootNav.context,
        allowCustomName: widget.allowCustomName,
      );
    } finally {
      controller.endPicker();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hududState = ref.watch(hududSessionProvider);
    final hudud = hududState.session;
    if (!hududState.isEligible || hudud == null) {
      return const SizedBox.shrink();
    }

    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const purple = Color(0xff6843e9);

    return Column(
      key: const Key('profile_hudud_section'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.topSpacing > 0) SizedBox(height: widget.topSpacing),
        ListenableBuilder(
          listenable: hudud,
          builder: (ctx, _) {
            final value = hudud.choice;
            final theme = Theme.of(ctx);
            return Material(
              color: colors.card,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: colors.border, width: 1.2),
                borderRadius: BorderRadius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('open'),
                onTap: () => _openPicker(ctx, hudud),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 10, 16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2E2660)
                              : const Color(0xFFEEE9FF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.map_rounded,
                          color: isDark ? const Color(0xFFCFC2FF) : purple,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hududim',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: colors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              value?.label ?? 'O‘zbekiston · Ixtiyoriy',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.muted,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              value == null
                                  ? 'Hududni tanlash'
                                  : 'O‘zgartirish',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color:
                                    isDark ? const Color(0xFFCFC2FF) : purple,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (value == null)
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colors.inactive,
                        )
                      else
                        IconButton(
                          tooltip: 'Tanlovni o‘chirish',
                          onPressed: hudud.clear,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: colors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

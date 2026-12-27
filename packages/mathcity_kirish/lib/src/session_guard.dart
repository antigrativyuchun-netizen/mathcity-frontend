part of '../mathcity_kirish.dart';

/// A non-secret marker created by the host for ONE authenticated session.
/// Use a fresh instance on login, account change, or change of environment.
/// This object is never a credential or a substitute for server checks.
final class EntrySession {}

enum ProfileDecision {
  allowed,
  needsVerification,
  incomplete,
  restricted,
  pendingReview,
  throttled,
  noNetwork,
  unknown,
}

/// Only use [allowed] after confirming a fresh server response, matching
/// account, loaded profile, access rights and age eligibility. Use
/// [pendingReview] only if the current account really has an open request.
typedef ProfileCheck = Future<ProfileDecision> Function(EntrySession owner);

/// Single-use route decision. The host must invalidate on sign-out, revocation,
/// a new sign-in attempt or disposal. The server still enforces access.
final class EntrySessionGuard {
  EntrySessionGuard(this.current);
  final EntrySession? Function() current;
  int _generation = 0;
  EntrySession? _ready;

  void invalidate() {
    _generation++;
    _ready = null;
  }

  /// Call after a real successful sign-in with the marker for THAT attempt.
  /// An old attempt must not clear a newer session's decision.
  Future<LoginResult> resolve(EntrySession owner, ProfileCheck fetch) async {
    if (!identical(current(), owner)) return LoginResult.cancelled;
    invalidate();
    final turn = _generation;
    ProfileDecision decision;
    try {
      decision = await fetch(owner);
    } on TimeoutException {
      decision = ProfileDecision.noNetwork;
    } catch (_) {
      decision = ProfileDecision.unknown;
    }
    if (turn != _generation || !identical(current(), owner)) {
      return LoginResult.cancelled;
    }
    switch (decision) {
      case ProfileDecision.allowed:
        _ready = owner;
        return LoginResult.ready;
      case ProfileDecision.needsVerification:
        return LoginResult.needsVerification;
      case ProfileDecision.incomplete:
        return LoginResult.profileIncomplete;
      case ProfileDecision.restricted:
        return LoginResult.restricted;
      case ProfileDecision.pendingReview:
        return LoginResult.pendingReview;
      case ProfileDecision.throttled:
        return LoginResult.throttled;
      case ProfileDecision.noNetwork:
        return LoginResult.noNetwork;
      case ProfileDecision.unknown:
        return LoginResult.unavailable;
    }
  }

  /// Call synchronously just before replacing the login route. After consuming
  /// this decision there must be no more awaits before navigation.
  bool takeHome({required bool stillEligible}) {
    final decision = _ready;
    _ready = null;
    return decision != null && stillEligible && identical(current(), decision);
  }
}

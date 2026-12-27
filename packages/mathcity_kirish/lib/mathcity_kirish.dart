/// Flutter UI only. Actual account, age and session checks belong to the host.
library;

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
part 'src/scene.dart';
part 'src/widgets.dart';
part 'src/session_guard.dart';
part 'src/entry.dart';

/// Never set [allowed] by default. Call the existing neutral age check.
enum GateResult { allowed, cancelled, restricted, unavailable }

/// [ready] means both identity and access have already been verified by the host.
/// [pendingReview] is reserved for a real, existing review on this account.
enum LoginResult {
  ready,
  cancelled,
  invalidCredentials,
  noNetwork,
  unavailable,
  throttled,
  needsVerification,
  restricted,
  pendingReview,
  googleSetup,
  profileIncomplete,
}

/// Implement using the host's authoritative services, never by matching UI text.
/// Do not persist or log a password, identifier, ticket or access token here.
abstract class MathCityAccess {
  Future<GateResult> checkAge(BuildContext context);
  Future<LoginResult> google(BuildContext context);
  Future<LoginResult> password(
      BuildContext context, String login, String password);

  /// Re-check the active, eligible session, then enter Home via the host router.
  /// Return false if a state change prevents navigation.
  Future<bool> enterHome(BuildContext context);
  Future<void> guest(BuildContext context);
  Future<void> forgotPassword(BuildContext context);
  Future<void> support(BuildContext context);
  Future<void> privacy(BuildContext context);
  Future<void> terms(BuildContext context);
}

bool _registered = false;
void registerKirishLicense() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    final text =
        await rootBundle.loadString('packages/mathcity_kirish/assets/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Manrope'], text);
  });
}

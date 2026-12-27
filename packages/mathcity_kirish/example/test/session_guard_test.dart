import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_kirish/mathcity_kirish.dart';

void main() {
  late EntrySession owner;
  EntrySession? live;
  late EntrySessionGuard guard;
  setUp(() {
    owner = EntrySession();
    live = owner;
    guard = EntrySessionGuard(() => live);
  });
  test('An active session can open Home exactly once', () async {
    expect(guard.takeHome(stillEligible: true), isFalse);
    expect(await guard.resolve(owner, (_) async => ProfileDecision.allowed),
        LoginResult.ready);
    expect(guard.takeHome(stillEligible: true), isTrue);
    expect(guard.takeHome(stillEligible: true), isFalse);
  });
  test('Old profile and old review cannot override a different account',
      () async {
    for (final status in [
      ProfileDecision.pendingReview,
      ProfileDecision.allowed
    ]) {
      live = owner;
      final lateReply = Completer<ProfileDecision>();
      final previous = guard.resolve(owner, (_) => lateReply.future);
      final nextOwner = EntrySession();
      live = nextOwner;
      expect(
          await guard.resolve(nextOwner, (_) async => ProfileDecision.allowed),
          LoginResult.ready);
      lateReply.complete(status);
      expect(await previous, LoginResult.cancelled);
      expect(
          await guard.resolve(
              owner, (_) async => ProfileDecision.pendingReview),
          LoginResult.cancelled);
      expect(guard.takeHome(stillEligible: true), isTrue);
    }
  });
  test('Only the newest profile response is used after retry', () async {
    final lateReply = Completer<ProfileDecision>();
    final first = guard.resolve(owner, (_) => lateReply.future);
    expect(await guard.resolve(owner, (_) async => ProfileDecision.restricted),
        LoginResult.restricted);
    lateReply.complete(ProfileDecision.allowed);
    expect(await first, LoginResult.cancelled);
    expect(guard.takeHome(stillEligible: true), isFalse);
  });
  test('Logout, changed eligibility or abandoned operation prevents Home',
      () async {
    await guard.resolve(owner, (_) async => ProfileDecision.allowed);
    expect(guard.takeHome(stillEligible: false), isFalse);
    expect(guard.takeHome(stillEligible: true), isFalse);
    await guard.resolve(owner, (_) async => ProfileDecision.allowed);
    live = null;
    expect(guard.takeHome(stillEligible: true), isFalse);
    live = owner;
    final pending = guard.resolve(owner, (_) async => ProfileDecision.allowed);
    guard.invalidate();
    expect(await pending, LoginResult.cancelled);
    expect(guard.takeHome(stillEligible: true), isFalse);
  });
  test('Only an explicit review maps to pending. Errors never grant access',
      () async {
    for (final status
        in ProfileDecision.values.where((s) => s != ProfileDecision.allowed)) {
      final outcome = await guard.resolve(owner, (_) async => status);
      expect(outcome == LoginResult.pendingReview,
          status == ProfileDecision.pendingReview);
      expect(outcome, isNot(LoginResult.ready));
      expect(guard.takeHome(stillEligible: true), isFalse);
    }
    expect(await guard.resolve(owner, (_) async => throw TimeoutException('')),
        LoginResult.noNetwork);
    expect(
        await guard.resolve(owner, (_) async => throw StateError('redacted')),
        LoginResult.unavailable);
    expect(guard.takeHome(stillEligible: true), isFalse);
  });
}

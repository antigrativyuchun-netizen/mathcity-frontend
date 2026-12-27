import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_kirish/mathcity_kirish.dart';
import 'test_support.dart';

void main() {
  testWidgets(
      'Welcome guest, privacy and terms invoke their actual callbacks once',
      (t) async {
    final a = await start(t);
    for (final k in ['privacy', 'terms', 'guest']) {
      await press(t, k);
    }
    expect(a.calls, ['privacy', 'terms', 'guest']);
  });
  for (final gate in [
    GateResult.restricted,
    GateResult.cancelled,
    GateResult.unavailable
  ]) {
    testWidgets('No auth actions on $gate', (t) async {
      final a = await start(t);
      a.gate = gate;
      await press(t, 'start');
      expect(byName('google'), findsNothing);
      await press(t, 'guest');
      expect(a.calls, ['age', 'guest']);
    });
  }
  testWidgets(
      'Only an approved session can request Home after Google account selection',
      (t) async {
    final a = await start(t, login: true);
    a.result = LoginResult.ready;
    await press(t, 'google');
    expect(a.calls, ['age', 'google', 'home']);
    expect(find.textContaining('So‘rov'), findsNothing);
  });
  testWidgets('User cancellation creates no error, review or session',
      (t) async {
    final a = await start(t, login: true);
    await press(t, 'google');
    expect(a.calls, ['age', 'google']);
    expect(byName('notice'), findsNothing);
    expect(byName('id'), findsOneWidget);
  });
  testWidgets('A double tap submits only once and a stale result is ignored',
      (t) async {
    final a = await start(t, login: true);
    a.pending = Completer<LoginResult>();
    await t.tap(byName('google'));
    await t.pump();
    await t.tap(byName('google'));
    await t.pump();
    expect(a.calls, ['age', 'google']);
    await t.pumpWidget(const SizedBox());
    a.pending!.complete(LoginResult.ready);
    await t.pumpAndSettle();
    expect(a.calls, ['age', 'google']);
  });
  testWidgets('A genuine pending result offers support and the guest path',
      (t) async {
    final a = await start(t, login: true);
    a.result = LoginResult.pendingReview;
    await press(t, 'google');
    expect(find.textContaining('So‘rov ko‘rib'), findsOneWidget);
    await press(t, 'help');
    await press(t, 'guest');
    expect(a.calls, ['age', 'google', 'help', 'guest']);
    await press(t, 'back');
    expect(byName('start'), findsOneWidget);
  });
  testWidgets('Failure modes stay separate, no false tickets or home',
      (t) async {
    final a = await start(t, login: true);
    for (final result in [
      LoginResult.noNetwork,
      LoginResult.invalidCredentials,
      LoginResult.throttled,
      LoginResult.profileIncomplete,
      LoginResult.needsVerification,
      LoginResult.unavailable,
      LoginResult.googleSetup
    ]) {
      a.result = result;
      await press(t, 'google');
      expect(byName('notice'), findsOneWidget);
      expect(find.textContaining('So‘rov ko‘rib'), findsNothing);
      expect(a.calls.contains('home'), isFalse);
    }
    a.fail = true;
    await press(t, 'google');
    expect(find.textContaining('PRIVATE_TEST_SENTINEL'), findsNothing);
    a.fail = false;
    a.result = LoginResult.restricted;
    await press(t, 'google');
    expect(byName('google'), findsNothing);
  });
  for (final name in ['DemoUser', 'demo@example.invalid']) {
    testWidgets('Login preserves password bytes for $name', (t) async {
      final a = await start(t, login: true);
      await press(t, 'password');
      expect(a.calls, ['age']);
      await t.enterText(byName('id'), '  $name  ');
      await t.enterText(byName('pass'), '  Test! À  ');
      expect(t.widget<TextField>(byName('pass')).obscureText, isTrue);
      expect(t.widget<TextField>(byName('pass')).controller!.text.isNotEmpty,
          isTrue);
      a.result = LoginResult.ready;
      await press(t, 'password');
      expect(a.calls, ['age', 'password', 'home']);
      expect(a.unchangedSecret && a.trimmedName, isTrue);
      expect(t.widget<TextField>(byName('pass')).controller!.text, isEmpty);
    });
  }
  testWidgets(
      'Password hidden after 8s or backgrounding, recovery clears the field',
      (t) async {
    final a = await start(t, login: true);
    await t.enterText(byName('pass'), 'Test input');
    await press(t, 'eye');
    expect(t.widget<TextField>(byName('pass')).obscureText, isFalse);
    await t.pump(const Duration(seconds: 9));
    await t.pump();
    expect(t.widget<TextField>(byName('pass')).obscureText, isTrue);
    await press(t, 'eye');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    expect(t.widget<TextField>(byName('pass')).obscureText, isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await press(t, 'forgot');
    expect(a.calls.last, 'forgot');
    expect(t.widget<TextField>(byName('pass')).controller!.text, isEmpty);
  });
  testWidgets(
      'Network errors are not bad credentials; server revocation clears form',
      (t) async {
    final a = await start(t, login: true);
    await t.enterText(byName('id'), 'tester');
    await t.enterText(byName('pass'), '  Test! À  ');
    a.result = LoginResult.noNetwork;
    await press(t, 'password');
    expect(find.textContaining('Internetga'), findsOneWidget);
    a.result = LoginResult.invalidCredentials;
    await press(t, 'password');
    expect(find.textContaining('parolni tekshiring'), findsOneWidget);
    a.homeAvailable = false;
    a.result = LoginResult.ready;
    await press(t, 'password');
    expect(byName('start'), findsOneWidget);
  });
  for (final s in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 1.5),
    (const Size(640, 360), 1.0),
    (const Size(800, 1024), 1.0)
  ]) {
    testWidgets('Responsive layout and keyboard $s', (t) async {
      final a = await start(t, size: s.$1, scale: s.$2);
      await press(t, 'start');
      t.view.viewInsets = FakeViewPadding(bottom: s.$1.height * .38);
      await t.enterText(byName('id'), 'example');
      await t.pumpAndSettle();
      await t.enterText(byName('pass'), 'test');
      await t.pumpAndSettle();
      a.result = LoginResult.pendingReview;
      await press(t, 'password');
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      await press(t, 'help');
      expect(a.calls.last, 'help');
    });
  }
}

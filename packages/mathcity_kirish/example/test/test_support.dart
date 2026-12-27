import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_kirish/mathcity_kirish.dart';

/// Test doubles never ship inside lib/. No real credentials or sessions.
class FakeAccess implements MathCityAccess {
  GateResult gate = GateResult.allowed;
  LoginResult result = LoginResult.cancelled;
  Completer<LoginResult>? pending;
  final calls = <String>[];
  bool unchangedSecret = false;
  bool trimmedName = false;
  bool homeAvailable = true, fail = false;
  @override
  Future<GateResult> checkAge(BuildContext context) async {
    calls.add('age');
    return gate;
  }

  @override
  Future<LoginResult> google(BuildContext context) async {
    calls.add('google');
    if (fail) throw StateError('PRIVATE_TEST_SENTINEL');
    return pending == null ? result : await pending!.future;
  }

  @override
  Future<LoginResult> password(
      BuildContext context, String login, String password) async {
    calls.add('password');
    unchangedSecret = password == '  Test! À  ';
    trimmedName = login == 'DemoUser' || login == 'demo@example.invalid';
    return result;
  }

  @override
  Future<bool> enterHome(BuildContext context) async {
    calls.add('home');
    return homeAvailable;
  }

  @override
  Future<void> guest(BuildContext context) async {
    calls.add('guest');
  }

  @override
  Future<void> forgotPassword(BuildContext context) async {
    calls.add('forgot');
  }

  @override
  Future<void> privacy(BuildContext context) async {
    calls.add('privacy');
  }

  @override
  Future<void> terms(BuildContext context) async {
    calls.add('terms');
  }

  @override
  Future<void> support(BuildContext context) async {
    calls.add('help');
  }
}

Finder byName(String key) => find.byKey(ValueKey(key));
Future<void> press(WidgetTester t, String name) async {
  final f = byName(name);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void viewport(WidgetTester t, Size size) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(() {
    t.view.resetViewInsets();
    t.view.resetDevicePixelRatio();
    t.view.resetPhysicalSize();
  });
}

Future<FakeAccess> start(WidgetTester t,
    {Size size = const Size(390, 830),
    double scale = 1,
    bool login = false}) async {
  viewport(t, size);
  final access = FakeAccess();
  await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: MathCityEntry(access: access)));
  await t.pumpAndSettle();
  if (login) await press(t, 'start');
  return access;
}

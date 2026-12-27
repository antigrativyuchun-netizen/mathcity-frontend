import 'dart:io';
// Compatible with Flutter releases that predate material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hudud_demo/main.dart';
import 'package:mathcity_hudud/mathcity_hudud.dart';

final data = HududCatalog.parse(File('../assets/uz.json').readAsStringSync());
final sam = data.regions.firstWhere((r) => r.name == 'Samarqand viloyati');
final urg = sam.districts.firstWhere((d) => d.name == 'Urgut tumani');
final selected = HududChoice(sam, urg, urg.matchOrCreate('Ipak yoli'));

Finder key(String name) => find.byKey(ValueKey(name));
void size(WidgetTester t, Size s) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = s;
  addTearDown(() {
    t.view.resetViewInsets();
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });
}

Future<void> press(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> query(WidgetTester t, String s) async {
  await t.enterText(key('search'), s);
  await t.pumpAndSettle();
}

Future<void> pick(WidgetTester t, int index, String q, String label) async {
  await press(t, key('field$index'));
  await query(t, q);
  await press(t, find.text(label).last);
}

class Result {
  HududChoice? value;
  bool returned = false;
}

Future<Result> open(WidgetTester t,
    {Size screen = const Size(390, 844),
    double scale = 1,
    HududChoice? initial,
    bool manual = true}) async {
  size(t, screen);
  final result = Result();
  await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: Builder(
          builder: (context) => Scaffold(
              body: Center(
                  child: ElevatedButton(
                      key: const ValueKey('open'),
                      onPressed: () async {
                        result.value = await showHududPicker(context,
                            catalog: data,
                            initial: initial,
                            allowCustomName: manual);
                        result.returned = true;
                      },
                      child: const Text('Open')))))));
  await press(t, key('open'));
  return result;
}

void main() {
  testWidgets(
      'Package asset, licenses, registered font and demo work through a path dependency',
      (t) async {
    size(t, const Size(390, 844));
    final loaded = await t.runAsync(() async {
      for (final name in [
        'docs/Manrope-OFL.txt',
        'docs/UZ-DATA-LICENSE.txt',
        'assets/Manrope.ttf'
      ]) {
        final b = await rootBundle.load('packages/mathcity_hudud/$name');
        expect(b.lengthInBytes, greaterThan(500));
      }
      return HududCatalog.load();
    });
    expect(loaded?.regions.length, 14);
    await t.pumpWidget(const HududDemo());
    await press(t, key('open'));
    await pick(t, 0, 'Самарқанд', 'Samarqand viloyati');
    await pick(t, 1, 'Ургут', 'Urgut tumani');
    await pick(t, 2, 'Ipak yoli', 'Ipak yo‘li');
    await press(t, key('confirm'));
    expect(find.text(selected.label), findsOneWidget);
    await press(t, key('open'));
    expect(find.text('Ipak yo‘li'), findsOneWidget);
    await press(t, key('skip'));
    expect(find.text(selected.label), findsOneWidget);
    await press(t, find.byTooltip('Tanlovni o‘chirish'));
    expect(find.text(selected.label), findsNothing);
  });

  testWidgets('Clearing a signed-out session invalidates pending results',
      (t) async {
    size(t, const Size(390, 844));
    final session = HududSession();
    addTearDown(session.dispose);
    await t.runAsync(() => HududCatalog.load());
    await t.pumpWidget(
        MaterialApp(home: Scaffold(body: HududProfileTile(session: session))));
    await press(t, key('open'));
    await pick(t, 0, 'samarqand', 'Samarqand viloyati');
    await pick(t, 1, 'urgut', 'Urgut tumani');
    await pick(t, 2, 'ipak yo', 'Ipak yo‘li');
    session.clear();
    await press(t, key('confirm'));
    expect(session.choice, isNull);
    expect(find.text(selected.label), findsNothing);
  });
  testWidgets(
      'Parent changes invalidate dependents, disabled rows stay closed, reset and cancel',
      (t) async {
    final out = await open(t, initial: selected);
    await pick(t, 1, 'toyloq', 'Toyloq tumani');
    expect(find.text('Ipak yo‘li'), findsNothing);
    expect(t.widget<FilledButton>(key('confirm')).onPressed, isNull);
    await pick(t, 0, 'toshkent sh', 'Toshkent shahri');
    expect(find.text('Toyloq tumani'), findsNothing);
    await press(t, key('field2'));
    expect(key('search'), findsNothing);
    await press(t, find.byTooltip('Tanlovni tozalash'));
    expect(find.text('Toshkent shahri'), findsNothing);
    await press(t, key('skip'));
    expect(out.returned, isTrue);
    expect(out.value, isNull);
  });
  testWidgets('No matches, manual input validation and new name', (t) async {
    final out = await open(t, initial: selected);
    await press(t, key('field2'));
    await query(t, 'Sinov nomi');
    expect(find.text('Mos nom topilmadi'), findsOneWidget);
    await press(t, key('custom'));
    await query(t, 'Test 123456789');
    await press(t, find.text('Tanlash'));
    expect(find.textContaining('Uy yoki telefon'), findsOneWidget);
    await query(t, 'Sinov nomi');
    await press(t, find.text('Tanlash'));
    await press(t, key('confirm'));
    expect(out.value?.mahalla.name, 'Sinov nomi');
    expect(out.value?.mahalla.isCustom, isTrue);
  });
  testWidgets('Manual input can be disabled and is not restored', (t) async {
    await open(t,
        initial: HududChoice(sam, urg, urg.matchOrCreate('Sinov nomi')),
        manual: false);
    expect(find.text('Sinov nomi'), findsNothing);
    await press(t, key('field2'));
    await query(t, 'sinov nomi');
    expect(key('custom'), findsNothing);
    await press(t, find.byTooltip('Yopish'));
    await press(t, find.byTooltip('Orqaga'));
  });
  for (final config in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 1.5),
    (const Size(800, 1024), 1.0),
    (const Size(640, 360), 1.0)
  ]) {
    testWidgets(
        'Search, keyboard and selection at ${config.$1} scale ${config.$2}',
        (t) async {
      final out =
          await open(t, initial: selected, screen: config.$1, scale: config.$2);
      await press(t, key('field2'));
      await t.tap(key('search'));
      await t.pumpAndSettle();
      t.view.viewInsets =
          FakeViewPadding(bottom: (config.$1.height * .46).roundToDouble());
      await t.pumpAndSettle();
      expect(t.widget<TextField>(key('search')).focusNode!.hasFocus, isTrue);
      await query(t, 'Боғишамол');
      await press(t, find.text('Bog‘ishamol'));
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      await press(t, key('confirm'));
      expect(out.value?.mahalla.name, 'Bog‘ishamol');
    });
  }
}

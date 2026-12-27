import 'dart:io';
import 'dart:ui' as ui;
// Compatible with Flutter releases that predate material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_hudud/mathcity_hudud.dart';

void main() {
  final dest = Platform.environment['HUDUD_PREVIEW'];
  testWidgets('Create two rendered Flutter screens', (t) async {
    await t.runAsync(() async {
      for (final pair in [
        (
          'packages/mathcity_hudud/Manrope',
          'packages/mathcity_hudud/assets/Manrope.ttf'
        ),
        ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf')
      ]) {
        final loader = FontLoader(pair.$1)..addFont(rootBundle.load(pair.$2));
        await loader.load();
      }
    });
    t.view.physicalSize = const Size(390, 816);
    t.view.devicePixelRatio = 1;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
    final data =
        HududCatalog.parse(File('../assets/uz.json').readAsStringSync());
    final r = data.regions.firstWhere((r) => r.name == 'Samarqand viloyati');
    final d = r.districts.firstWhere((d) => d.name == 'Urgut tumani');
    final choice = HududChoice(r, d, d.matchOrCreate('Ipak yoli'));
    final boundary = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
        key: boundary,
        child: MaterialApp(
            theme: ThemeData(
                useMaterial3: true,
                fontFamily: 'packages/mathcity_hudud/Manrope'),
            debugShowCheckedModeBanner: false,
            home: HududPage(catalog: data, initial: choice))));
    await t.pumpAndSettle();
    Future<ui.Image> grab() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await t.runAsync(() => render.toImage(pixelRatio: 2)))!;
    }

    final mainScreen = await grab();
    await t.tap(find.byKey(const ValueKey('field2')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('search')), 'li');
    await t.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    final sheet = await grab();
    await t.runAsync(() async {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      const w = 1740, h = 1776;
      canvas.drawRect(
          const Rect.fromLTWH(0, 0, 1740, 1776),
          Paint()
            ..shader = ui.Gradient.linear(
                const Offset(20, 0), const Offset(1600, 1776), [
              const Color(0xffeeebfe),
              const Color(0xffe7e8ff),
              const Color(0xffd6e9f7)
            ], const [
              0.0,
              0.5,
              1.0
            ]));
      for (final pair in [(mainScreen, 66.0), (sheet, 894.0)]) {
        final rect = Rect.fromLTWH(pair.$2, 72, 780, 1632);
        final shape = RRect.fromRectAndRadius(rect, const Radius.circular(56));
        canvas.drawRRect(
            shape.shift(const Offset(0, 18)),
            Paint()
              ..color = const Color(0x2b514287)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
        canvas.save();
        canvas.clipRRect(shape);
        canvas.drawImage(pair.$1, rect.topLeft, Paint());
        canvas.restore();
        canvas.drawRRect(
            shape,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = const Color(0xddffffff));
      }
      final picture = rec.endRecording();
      final img = await picture.toImage(w, h);
      expect(img.width, w);
      expect(img.height, h);
      if (dest != null)
        File(dest).writeAsBytesSync(
            (await img.toByteData(format: ui.ImageByteFormat.png))!
                .buffer
                .asUint8List());
      mainScreen.dispose();
      sheet.dispose();
      img.dispose();
      picture.dispose();
    });
  });
}

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_kirish/mathcity_kirish.dart';
import 'test_support.dart';

void main() {
  testWidgets('Preview of both entry screens using only local assets',
      (t) async {
    viewport(t, const Size(390, 820));
    final access = FakeAccess();
    final key = GlobalKey();
    await t.runAsync(() async {
      final manrope = FontLoader('packages/mathcity_kirish/Manrope')
        ..addFont(
            rootBundle.load('packages/mathcity_kirish/assets/Manrope.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await manrope.load();
      await icons.load();
      final robotoFile = File(
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf');
      if (robotoFile.existsSync()) {
        final roboto = FontLoader('Roboto')
          ..addFont(
              Future.value(ByteData.sublistView(robotoFile.readAsBytesSync())));
        await roboto.load();
      }
    });
    await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
                useMaterial3: true,
                fontFamily: 'packages/mathcity_kirish/Manrope'),
            home: MathCityEntry(access: access))));
    await t.pumpAndSettle();
    Future<ui.Image> grab() async {
      final render =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await t.runAsync(() => render.toImage(pixelRatio: 2)))!;
    }

    final img1 = await grab();
    await t.runAsync(() => precacheImage(
        const AssetImage('assets/google_G.png', package: 'mathcity_kirish'),
        t.element(byName('start'))));
    await press(t, 'start');
    await t.pumpAndSettle();
    expect(byName('google'), findsOneWidget);
    final img2 = await grab();
    expect(img1.width, 780);
    expect(img2.height, 1640);
    await t.runAsync(() async {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      const w = 1740, h = 1784;
      canvas.drawRect(
          const Rect.fromLTWH(0, 0, 1740, 1784),
          Paint()
            ..shader = ui.Gradient.linear(
                const Offset(20, 0),
                const Offset(1680, 1760),
                [const Color(0xffe4defd), const Color(0xffd9e8fd)]));
      for (final p in [(img1, 66.0), (img2, 894.0)]) {
        final r = Rect.fromLTWH(p.$2, 72, 780, 1640);
        final shape = RRect.fromRectAndRadius(r, const Radius.circular(56));
        canvas.drawRRect(
            shape.shift(const Offset(0, 16)),
            Paint()
              ..color = const Color(0x2b514287)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
        canvas.save();
        canvas.clipRRect(shape);
        canvas.drawImage(p.$1, r.topLeft, Paint());
        canvas.restore();
        canvas.drawRRect(
            shape,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = const Color(0xddffffff));
      }
      final pic = rec.endRecording();
      final image = await pic.toImage(w, h);
      final dest = Platform.environment['KIRISH_PREVIEW'];
      if (dest != null)
        File(dest).writeAsBytesSync(
            (await image.toByteData(format: ui.ImageByteFormat.png))!
                .buffer
                .asUint8List());
      img1.dispose();
      img2.dispose();
      image.dispose();
      pic.dispose();
    });
  });
}

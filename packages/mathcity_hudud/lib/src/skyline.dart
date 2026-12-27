import 'dart:math' as math;
// Keep compatibility with Flutter versions that predate material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// A resolution-independent, decorative panorama. No geolocation is used.
class HududSky extends CustomPainter {
  const HududSky();
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.clipRect(Offset.zero & s);
    final scale = math.min(s.width / 390, s.height / 172);
    c.translate((s.width - 390 * scale) / 2, s.height - 172 * scale);
    c.scale(scale);
    final edge = (s.width / scale - 390) / 2 + 5;
    Paint ink(int color) => Paint()
      ..color = Color(color)
      ..isAntiAlias = true;
    void disk(double x, double y, double r, int co) =>
        c.drawCircle(Offset(x, y), r, ink(co));
    void box(double x, double y, double w, double h, int co, [double r = 0]) =>
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
            ink(co));
    void shape(Path path, int co) => c.drawPath(path, ink(co));
    void line(double x, double y, double a, double b, int col, double w) =>
        c.drawLine(
            Offset(x, y),
            Offset(a, b),
            ink(col)
              ..strokeWidth = w
              ..strokeCap = StrokeCap.round);
    void cloud(double x, double y, double k) {
      c.save();
      c.translate(x, y);
      c.scale(k);
      final path = Path()
        ..moveTo(-35, 5)
        ..quadraticBezierTo(-34, -5, -23, -4)
        ..cubicTo(-17, -23, 7, -22, 10, -6)
        ..quadraticBezierTo(23, -13, 29, 1)
        ..quadraticBezierTo(39, 0, 40, 5)
        ..close();
      shape(path, 0xcaffffff);
      c.restore();
    }

    void spark(double x, double y, double r, int co) {
      shape(
          Path()
            ..moveTo(x, y - r)
            ..quadraticBezierTo(x, y, x + r * .78, y)
            ..quadraticBezierTo(x, y, x, y + r)
            ..quadraticBezierTo(x, y, x - r * .78, y)
            ..quadraticBezierTo(x, y, x, y - r)
            ..close(),
          co);
    }

    disk(106, 63, 39, 0x44fff9d4);
    disk(106, 63, 30, 0xffffd58e);
    cloud(54, 43, 1.15);
    cloud(341, 28, .84);
    cloud(264, 56, .48);
    for (final pt in const [
      Offset(131, 27),
      Offset(147, 21),
      Offset(246, 34)
    ]) {
      c.drawPath(
          Path()
            ..moveTo(pt.dx - 5, pt.dy)
            ..relativeQuadraticBezierTo(3, -1, 5, 2)
            ..relativeQuadraticBezierTo(2, -4, 6, -4),
          ink(0xff726eb5)
            ..strokeWidth = 1.45
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round);
    }
    shape(
        Path()
          ..moveTo(-edge, 114)
          ..lineTo(0, 81)
          ..lineTo(17, 92)
          ..lineTo(70, 65)
          ..lineTo(145, 105)
          ..lineTo(183, 89)
          ..lineTo(232, 106)
          ..lineTo(282, 65)
          ..lineTo(334, 100)
          ..lineTo(404 + edge, 65)
          ..lineTo(404 + edge, 184)
          ..lineTo(-edge, 184)
          ..close(),
        0xffc4c7fa);
    shape(
        Path()
          ..moveTo(-edge, 108)
          ..quadraticBezierTo(60, 72, 156, 110)
          ..quadraticBezierTo(191, 126, 252, 105)
          ..quadraticBezierTo(349, 68, 393 + edge, 103)
          ..lineTo(393 + edge, 184)
          ..lineTo(-edge, 184)
          ..close(),
        0xff929be7);
    void arch(double x, double y, double w, double h, int color) {
      shape(
          Path()
            ..moveTo(x, y + h)
            ..lineTo(x, y + h * .36)
            ..quadraticBezierTo(x, y + h * .17, x + w / 2, y)
            ..quadraticBezierTo(x + w, y + h * .17, x + w, y + h * .36)
            ..lineTo(x + w, y + h)
            ..close(),
          color);
    }

    void tower(double x, double y, double scale) {
      c.save();
      c.translate(x, y);
      c.scale(scale);
      shape(
          Path()
            ..moveTo(-7, 21)
            ..lineTo(7, 21)
            ..lineTo(11, 114)
            ..lineTo(-11, 114)
            ..close(),
          0xfff5bc87);
      shape(
          Path()
            ..moveTo(1, 21)
            ..lineTo(7, 21)
            ..lineTo(11, 114)
            ..lineTo(3, 114)
            ..close(),
          0xffcd8073);
      for (int j = 0; j < 4; j++) {
        final y = 30.0 + 17 * j;
        box(-8 - j * .48, y, 16 + j * .96, 4, 0xff4274b2, 1);
        box(-8 - j * .48, y + 4, 16 + j * .96, 2, 0xffffdfa9);
        for (int i = -1; i <= 1; i++) {
          disk(i * 5.0, y + 2, 1, 0xff53ebd9);
        }
      }
      box(-10, 12, 20, 13, 0xffffd399);
      box(-11, 22, 22, 3, 0xff5f55bc, 1);
      for (int j = -1; j <= 1; j++) {
        arch(j * 6 - 2, 13, 4, 7, 0xff7657a1);
      }
      line(0, -8, 0, 7, 0xffd78d42, 1.8);
      disk(0, -7, 2.6, 0xffffb755);
      arch(-10, 0, 20, 12, 0xff2987b6);
      arch(-7, 0, 12, 12, 0xff35d1cf);
      box(-11, 10, 22, 3, 0xff4274b2, 1);
      c.restore();
    }

    void dome(double x, double y, double sc) {
      c.save();
      c.translate(x, y);
      c.scale(sc);
      box(-24, 35, 48, 27, 0xff297eca);
      line(0, -10, 0, 4, 0xffbd7752, 1.5);
      disk(0, -10, 3, 0xffffaf48);
      for (final k in [1.0, .82, .58, .28]) {
        final p = Path()
          ..moveTo(0, 0)
          ..cubicTo(-7 * k, 9, -42 * k, 15, -25 * k, 43)
          ..lineTo(25 * k, 43)
          ..cubicTo(42 * k, 15, 7 * k, 9, 0, 0)
          ..close();
        shape(
            p,
            k == 1
                ? 0xff3062b7
                : k == .82
                    ? 0xff1c9ac4
                    : k == .58
                        ? 0xff29cdd1
                        : 0xff60e2d8);
      }
      box(-27, 40, 54, 5, 0xff3754b5, 2);
      for (int j = -4; j <= 4; j++) {
        box(j * 5.0 - 1, 47, 2, 7, 0xff73e9db, 1);
      }
      box(-34, 56, 68, 35, 0xffffce99, 1);
      box(-35, 55, 70, 4, 0xff4a56b7, 1);
      for (int j = -2; j <= 2; j++) {
        arch(j * 13.0 - 4, 64, 8, 20, 0xff8264b6);
      }
      c.restore();
    }

    tower(53, 51, .85);
    tower(355, 47, .92);
    dome(308, 36, 1.12);
    dome(21, 89, .64);
    dome(115, 89, .6);
    void gate(double x, double y, double k) {
      c.save();
      c.translate(x, y);
      c.scale(k);
      box(-40, 20, 80, 46, 0xffffbf83);
      box(-40, 20, 80, 3, 0xff4950af);
      for (int j = -3; j <= 3; j++) {
        arch(j * 11.0 - 3.5, 29, 7, 21, 0xff8d62ac);
      }
      box(-21, 0, 42, 62, 0xff3e5bc4, 2);
      box(-18, 3, 36, 56, 0xff34cac7);
      box(-15, 6, 30, 51, 0xffffd697);
      arch(-13, 9, 26, 51, 0xff4064be);
      arch(-10, 15, 20, 48, 0xff573d9c);
      for (int j = 0; j < 7; j++) {
        for (final u in [-1, 1]) {
          disk(16.8 * u, 6 + j * 6.0, 1.15, 0xffe4fcff);
        }
      }
      c.restore();
    }

    gate(85, 92, .92);
    gate(266, 99, .84);
    void tree(double x, double y, double h, int co) {
      line(x, y - 7, x, y, 0xff61599b, 2);
      c.drawOval(
          Rect.fromCenter(
              center: Offset(x, y - h * .5 - 4), width: h * .46, height: h),
          ink(co));
      line(x, y - h * .68, x, y - 4, 0x5577f7d5, 1.7);
    }

    for (final t in const [
      Offset(11, 39),
      Offset(34, 27),
      Offset(59, 34),
      Offset(118, 23),
      Offset(136, 34),
      Offset(234, 27),
      Offset(293, 30),
      Offset(334, 41),
      Offset(372, 28)
    ]) {
      tree(t.dx, 144, t.dy, 0xff238e9e);
    }
    shape(
        Path()
          ..moveTo(-edge, 120)
          ..cubicTo(50, 115, 80, 153, 166, 133)
          ..quadraticBezierTo(239, 119, 303, 135)
          ..quadraticBezierTo(356, 108, 396 + edge, 125)
          ..lineTo(396 + edge, 178)
          ..lineTo(-edge, 178)
          ..close(),
        0xff63d2bc);
    shape(
        Path()
          ..moveTo(-edge, 143)
          ..quadraticBezierTo(40, 109, 162, 158)
          ..lineTo(193, 175)
          ..lineTo(-edge, 175)
          ..close(),
        0xff289da9);
    shape(
        Path()
          ..moveTo(221, 172)
          ..quadraticBezierTo(322, 115, 397 + edge, 141)
          ..lineTo(396 + edge, 179)
          ..close(),
        0xff248d9f);
    shape(
        Path()
          ..moveTo(114, 172)
          ..quadraticBezierTo(148, 155, 200, 146)
          ..quadraticBezierTo(254, 137, 181, 131)
          ..quadraticBezierTo(294, 137, 226, 151)
          ..quadraticBezierTo(178, 161, 177, 173)
          ..close(),
        0xffffebc0);
    for (final dx in [0.0, 376.0, 20.0, 350.0, 365.0, 40.0]) {
      disk(dx, 164, dx % 3 == 0 ? 25 : 18, 0xff6577c8);
      disk(dx + 5, 163, 15, 0xff7f92e1);
    }
    spark(149, 72, 8, 0xffffffff);
    spark(239, 92, 10, 0xfffffaff);
    spark(227, 17, 6, 0xff897ded);
    spark(156, 97, 5, 0xfffbfff7);
    c.drawOval(const Rect.fromLTWH(169, 122, 52, 10), ink(0x44223195));
    c.drawOval(const Rect.fromLTWH(178, 124, 34, 6), ink(0x554136a2));
    const pinBounds = Rect.fromLTWH(158, 26, 74, 95);
    final pin = Path()
      ..moveTo(195, 121)
      ..cubicTo(189, 121, 158, 83, 158, 63)
      ..arcToPoint(const Offset(232, 63), radius: const Radius.circular(37))
      ..cubicTo(232, 83, 201, 121, 195, 121)
      ..close();
    c.drawShadow(pin, const Color(0xff5539ad), 5, false);
    c.drawPath(
        pin,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xffb396ff),
                Color(0xff7654ff),
                Color(0xff5427d5)
              ]).createShader(pinBounds));
    c.drawPath(
        pin,
        ink(0xffffffff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6);
    disk(195, 63, 20, 0xffffffff);
    disk(195, 63, 10, 0xff663ce9);
    c.restore();
  }

  @override
  bool shouldRepaint(HududSky oldDelegate) => false;
}

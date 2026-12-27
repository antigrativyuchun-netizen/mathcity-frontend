part of '../mathcity_kirish.dart';

class _Logo extends CustomPainter {
  const _Logo();
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 36, s.height / 36);
    c.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0, 36, 36), const Radius.circular(11)),
        Paint()..color = _violet);
    c.drawPath(
        Path()
          ..moveTo(6, 12)
          ..lineTo(6, 25)
          ..quadraticBezierTo(11, 24, 17, 28)
          ..lineTo(17, 14)
          ..quadraticBezierTo(11, 10, 6, 12),
        Paint()..color = Colors.white);
    c.drawPath(
        Path()
          ..moveTo(30, 12)
          ..lineTo(30, 25)
          ..quadraticBezierTo(25, 24, 19, 28)
          ..lineTo(19, 14)
          ..quadraticBezierTo(25, 10, 30, 12),
        Paint()..color = const Color(0xffd8fbff));
    c.drawCircle(
        const Offset(18, 8.5), 2.6, Paint()..color = const Color(0xffffcf65));
    c.restore();
  }

  @override
  bool shouldRepaint(_Logo oldDelegate) => false;
}

class _CityBook extends CustomPainter {
  const _CityBook();
  @override
  void paint(Canvas c, Size s) {
    c.save();
    final scale = math.min(s.width / 354, s.height / 244);
    c.translate((s.width - 354 * scale) / 2, (s.height - 244 * scale) / 2);
    c.scale(scale);
    Paint ink(int v) => Paint()..color = Color(v);
    Paint gradient(double y, double h, int start, int end) => Paint()
      ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(start), Color(end)])
          .createShader(Rect.fromLTWH(0, y, 354, h));
    void oval(double x, double y, double w, double h, int color) => c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: h), ink(color));
    void box(double x, double y, double w, double h, double r, int color) =>
        c.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
            ink(color));
    void stroke(Path p, double width, int color) => c.drawPath(
        p,
        ink(color)
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke);
    void spark(double x, double y, double size, int color) => c.drawPath(
        Path()
          ..moveTo(x, y - size)
          ..quadraticBezierTo(x + 1, y - 1, x + size * .8, y)
          ..quadraticBezierTo(x + 1, y + 1, x, y + size)
          ..quadraticBezierTo(x - 1, y + 1, x - size * .8, y)
          ..quadraticBezierTo(x - 1, y - 1, x, y - size),
        ink(color));
    c.drawOval(const Rect.fromLTWH(55, 21, 248, 207),
        gradient(21, 210, 0xffccc4ff, 0xfff3eeff));
    oval(198, 115, 136, 136, 0x50fff8e6);
    c.drawCircle(
        const Offset(198, 115), 58, gradient(58, 114, 0xffffd568, 0xffffb897));
    for (final v in [
      (70.0, 89.0, 1.0),
      (254.0, 62.0, .69),
      (288.0, 135.0, .81)
    ]) {
      c.save();
      c.translate(v.$1, v.$2);
      c.scale(v.$3);
      c.drawPath(
          Path()
            ..moveTo(-40, 2)
            ..quadraticBezierTo(-39, -6, -26, -6)
            ..cubicTo(-17, -25, 4, -24, 11, -9)
            ..quadraticBezierTo(26, -15, 31, -3)
            ..quadraticBezierTo(38, -4, 42, 2)
            ..close(),
          ink(0xeaffffff));
      c.restore();
    }
    c.save();
    c.rotate(0);
    // The purple arc ties the floating arithmetic signs to the book.
    stroke(
        Path()
          ..moveTo(19, 154)
          ..cubicTo(2, 87, 92, 92, 140, 93)
          ..cubicTo(305, 97, 329, 144, 318, 167),
        1.6,
        0x7eae92ff);
    stroke(
        Path()
          ..moveTo(309, 86)
          ..cubicTo(347, 114, 245, 190, 47, 169),
        1.5,
        0xccffffff);
    c.restore();
    oval(177, 216, 242, 23, 0x206e4fd9);
    oval(177, 215, 181, 14, 0x24573bb9);
    for (int i = 0; i < 11; i++) {
      final x = 56 + i * 23.0;
      final h = 22.0 + (i * 17) % 40;
      box(x, 167 - h, 24, h, 3, i.isOdd ? 0xff9982ec : 0xffb298f2);
      for (int j = 0; j < 3; j++) {
        box(x + 5, 174 - h + j * 9, 4, 5, 1, 0xffffeac5);
        box(x + 15, 174 - h + j * 9, 4, 5, 1, 0xffeaeaff);
      }
    }
    void tower(double x, double y, double k) {
      c.save();
      c.translate(x, y);
      c.scale(k);
      c.drawPath(
          Path()
            ..moveTo(-10, 0)
            ..lineTo(-15, 96)
            ..lineTo(15, 96)
            ..lineTo(10, 0)
            ..close(),
          ink(0xfff7a462));
      for (int i = 0; i < 4; i++) {
        box(-11.0 - i, 17 + i * 19.0, 22 + 2.0 * i, 4, 1, 0xffa8565b);
        box(-11.0 - i, 21 + i * 19.0, 22 + 2.0 * i, 3, 1, 0xffffd28f);
      }
      box(-13, -14, 26, 18, 4, 0xffffcd86);
      for (int i = 0; i < 3; i++) box(-10 + 8.0 * i, -11, 4, 11, 2, 0xff604299);
      box(-16, 2, 32, 6, 2, 0xff6853c5);
      box(-15, -17, 30, 4, 1, 0xff6453c4);
      c.drawPath(
          Path()
            ..moveTo(-12, -17)
            ..quadraticBezierTo(-14, -25, 0, -36)
            ..quadraticBezierTo(14, -25, 12, -17)
            ..close(),
          ink(0xff22bebd));
      oval(0, -37, 5, 5, 0xfffca83c);
      c.restore();
    }

    tower(104, 102, .74);
    tower(250, 91, .84);
    box(130, 115, 95, 61, 5, 0xff6951db);
    box(142, 90, 70, 55, 3, 0xff4393d6);
    box(141, 100, 72, 8, 3, 0xffffd280);
    box(175, 31, 4, 30, 2, 0xff8757a9);
    oval(177, 31, 8, 8, 0xffffae38);
    final dome = Path()
      ..moveTo(142, 97)
      ..cubicTo(124, 73, 159, 60, 177, 41)
      ..cubicTo(195, 60, 230, 73, 212, 97)
      ..close();
    c.drawPath(dome, gradient(41, 54, 0xff5bebef, 0xff07939e));
    c.drawPath(
        Path()
          ..moveTo(177, 41)
          ..cubicTo(170, 65, 149, 68, 158, 97)
          ..lineTo(176, 97)
          ..close(),
        ink(0xff75f2e5));
    c.drawPath(
        Path()
          ..moveTo(177, 41)
          ..cubicTo(190, 59, 215, 72, 201, 97)
          ..lineTo(190, 97)
          ..quadraticBezierTo(196, 72, 177, 41),
        ink(0xaa066e9e));
    box(137, 95, 80, 7, 3, 0xff3956b6);
    box(143, 112, 68, 66, 4, 0xffffc474);
    box(148, 117, 58, 61, 2, 0xfffb9659);
    Path arch = Path()
      ..moveTo(156, 175)
      ..lineTo(156, 149)
      ..quadraticBezierTo(156, 136, 177, 124)
      ..quadraticBezierTo(198, 136, 198, 149)
      ..lineTo(198, 175)
      ..close();
    c.drawPath(arch, ink(0xff473aa0));
    stroke(arch, 3, 0xffffd599);
    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.translate(177, 0);
      c.scale(sign, 1);
      for (int i = 0; i < 4; i++) {
        oval(46 + i * 17, 164, 29, 39 + i * 4,
            i.isEven ? 0xff039b9d : 0xff36c4b6);
        oval(59 + i * 16, 176, 33, 38, i.isEven ? 0xff6cdcba : 0xff30bbb0);
      }
      // Layered paper and spine.
      c.drawPath(
          Path()
            ..moveTo(-2, 190)
            ..quadraticBezierTo(48, 157, 134, 165)
            ..lineTo(147, 195)
            ..quadraticBezierTo(82, 181, 6, 215)
            ..lineTo(-2, 215)
            ..close(),
          ink(0xff4827be));
      c.drawPath(
          Path()
            ..moveTo(0, 187)
            ..quadraticBezierTo(63, 164, 126, 158)
            ..lineTo(140, 189)
            ..quadraticBezierTo(56, 181, 0, 211)
            ..close(),
          ink(0xff9775ef));
      c.drawPath(
          Path()
            ..moveTo(0, 175)
            ..quadraticBezierTo(62, 144, 121, 154)
            ..lineTo(133, 183)
            ..quadraticBezierTo(75, 176, 0, 206)
            ..close(),
          ink(0xffc1aff8));
      c.drawPath(
          Path()
            ..moveTo(0, 175)
            ..quadraticBezierTo(45, 139, 116, 144)
            ..lineTo(128, 179)
            ..quadraticBezierTo(60, 172, 0, 202)
            ..close(),
          gradient(149, 57, 0xffffffff, 0xffe7ddff));
      stroke(
          Path()
            ..moveTo(15, 178)
            ..quadraticBezierTo(64, 152, 102, 155),
          2,
          0xffd6c9f5);
      stroke(
          Path()
            ..moveTo(18, 186)
            ..quadraticBezierTo(61, 164, 108, 164),
          2,
          0xffddd1f8);
      c.restore();
    }
    c.drawPath(
        Path()
          ..moveTo(218, 184)
          ..lineTo(233, 180)
          ..lineTo(244, 207)
          ..lineTo(233, 203)
          ..lineTo(226, 212)
          ..close(),
        ink(0xffff9969));
    void tile(double x, double y, double r, double size, int col, int op) {
      c.save();
      c.translate(x, y);
      c.rotate(r);
      c.scale(size);
      box(-22, -17, 44, 44, 13, 0x287244cd);
      box(-22, -22, 44, 44, 13, col);
      void bar() => box(-12, -2.4, 24, 4.8, 2.4, 0xffffffff);
      if (op == 0) {
        bar();
        c.rotate(math.pi / 2);
        bar();
      }
      if (op == 1) {
        bar();
        oval(0, -9, 6, 6, 0xffffffff);
        oval(0, 9, 6, 6, 0xffffffff);
      }
      if (op == 2) {
        c.rotate(math.pi / 4);
        bar();
        c.rotate(math.pi / 2);
        bar();
      }
      c.restore();
    }

    tile(59, 52, -.26, .98, 0xff7548f5, 0);
    tile(302, 96, .26, .94, 0xfffe9661, 1);
    tile(35, 142, -.15, .77, 0xff26c6bd, 2);
    spark(119, 37, 11, 0xfff8a626);
    spark(228, 30, 8, 0xff8468ee);
    spark(322, 158, 11, 0xff8157fc);
    spark(71, 120, 9, 0xffffffff);
    spark(267, 45, 7, 0xfffffcff);
    spark(17, 85, 6, 0xff9a81ed);
    oval(88, 15, 6, 6, 0xffb3abff);
    oval(326, 48, 8, 8, 0xffffc361);
    oval(24, 204, 6, 6, 0xffbcb1fa);
    c.restore();
  }

  @override
  bool shouldRepaint(_CityBook oldDelegate) => false;
}

/// Public MathCity AI rounded purple book emblem for entry screens.
class MathCityBrandMark extends StatelessWidget {
  const MathCityBrandMark({super.key, this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _Logo(),
    );
  }
}

/// Public MathCity AI Samarkand dome + open book + math badges vector hero.
class MathCityCityBookHero extends StatelessWidget {
  const MathCityCityBookHero({super.key, this.maxWidth = 310});
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: const AspectRatio(
        aspectRatio: 354 / 244,
        child: CustomPaint(painter: _CityBook()),
      ),
    );
  }
}

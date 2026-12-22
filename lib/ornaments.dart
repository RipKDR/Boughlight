import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'scene.dart';

const ivory = Color(0xfffff2d3);
const gold = Color(0xffffca6f);
const ink = Color(0xff142337);
const white = Color(0xffffffff);
Color blend(Color a, Color b, double t) => Color.lerp(a, b, t)!;
Color fade(Color a, double opacity) => a.withValues(alpha: opacity.clamp(0, 1));
Paint fill(Color c) => Paint()..color = c;
Paint pen(Color c, double width) => fill(c)
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;
List<double>? _stops(int count) => switch (count) {
  2 => null,
  3 => const [0, .5, 1],
  4 => const [0, 1 / 3, 2 / 3, 1],
  5 => const [0, .25, .5, .75, 1],
  _ => List.generate(count, (i) => i / (count - 1)),
};
Paint linear(Offset a, Offset b, List<Color> c) =>
    Paint()..shader = ui.Gradient.linear(a, b, c, _stops(c.length));
Paint radial(Offset a, double r, List<Color> c) =>
    Paint()..shader = ui.Gradient.radial(a, r, c, _stops(c.length));
void glow(Canvas c, Offset at, double r, Color color, double power) {
  if (power <= 0 || r <= 0) return;
  c.drawCircle(
    at,
    r,
    radial(at, r, [
      fade(color, power),
      fade(color, power * .26),
      fade(color, 0),
    ]),
  );
}

Path poly(List<double> xy) {
  final p = Path()..moveTo(xy.first, xy[1]);
  for (int i = 2; i < xy.length; i += 2) {
    p.lineTo(xy[i], xy[i + 1]);
  }
  return p..close();
}

Path starPath(double r, {int tips = 5, double inner = .45}) {
  final p = Path();
  for (int i = 0; i < tips * 2; i++) {
    final a = math.pi * i / tips - math.pi / 2;
    final v = r * (i.isEven ? 1 : inner);
    if (i == 0) {
      p.moveTo(0, -v);
    } else {
      p.lineTo(math.cos(a) * v, math.sin(a) * v);
    }
  }
  return p..close();
}

void star(
  Canvas c,
  Offset center,
  double r,
  Color color, {
  int tips = 4,
  double inner = .28,
}) {
  c.save();
  c.translate(center.dx, center.dy);
  c.drawPath(starPath(r, tips: tips, inner: inner), fill(color));
  c.restore();
}

void jewelStar(Canvas c, double r, Color color) {
  final p = starPath(r, inner: .5);
  c.drawPath(
    p,
    linear(Offset(-r, -r), Offset(r, r), [
      white,
      color,
      blend(color, ink, .48),
    ]),
  );
  for (int i = 0; i < 5; i++) {
    c.drawPath(
      poly([0, 0, 0, -r, r * .294, -r * .405]),
      fill(i == 0 || i == 4 ? ivory : blend(color, ivory, .45)),
    );
    c.rotate(math.pi * 2 / 5);
  }
  c.drawPath(p, pen(fade(ivory, .85), r * .036));
}

void flake(Canvas c, double r, Color color) {
  final paint = pen(color, r * .115);
  for (int i = 0; i < 6; i++) {
    c.drawLine(Offset.zero, Offset(0, -r), paint);
    c.drawPath(
      Path()
        ..moveTo(-r * .23, -r * .79)
        ..lineTo(0, -r * .55)
        ..lineTo(r * .23, -r * .79),
      paint,
    );
    c.rotate(math.pi / 3);
  }
  c.drawCircle(Offset.zero, r * .2, fill(white));
}

// Local space: centre (0,0), nominal radius 50. Used by the tray and wallpaper.
void drawCharm(
  Canvas c,
  Charm item,
  double radius, {
  ui.Image? picture,
  bool hanger = true,
}) {
  c.save();
  c.scale(radius / 50);
  c.rotate(item.angle);
  final col = Color(item.color),
      dark = blend(col, ink, .58),
      bright = blend(col, ivory, .7);
  final enamel = radial(const Offset(-19, -23), 77, [
    bright,
    col,
    blend(col, dark, .5),
    dark,
  ]);
  final metal = linear(const Offset(-15, 0), const Offset(15, 0), [
    const Color(0xff9d5627),
    gold,
    ivory,
    gold,
    const Color(0xffb97337),
  ]);
  void dot(double x, double y, double r, Color color) =>
      c.drawCircle(Offset(x, y), r, fill(color));
  void line(double x, double y, double x2, double y2, Color color, double w) =>
      c.drawLine(Offset(x, y), Offset(x2, y2), pen(color, w));
  void round(double x, double y, double w, double h, double r, Paint paint) =>
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        paint,
      );
  void face(double y, {double apart = 15}) {
    for (final x in [-apart, apart]) {
      dot(x, y, 5, ink);
      dot(x - 1.4, y - 1.5, 1.6, white);
      dot(x * 1.42, y + 7, 4, fade(const Color(0xfffe7180), .78));
    }
    c.drawPath(
      Path()
        ..moveTo(-6, y + 6)
        ..quadraticBezierTo(0, y + 13, 6, y + 6),
      pen(ink, 3.5),
    );
  }

  if (hanger) {
    line(0, -65, 0, -30, gold, 2.5);
    c.drawCircle(const Offset(0, -53), 7, pen(gold, 3));
    round(-12, -49, 24, 14, 3, metal);
  }
  switch (item.kind) {
    case Kind.globe:
    case Kind.stripe:
    case Kind.locket:
      c.drawCircle(Offset.zero, 45, enamel);
      if (item.kind == Kind.stripe) {
        c.save();
        c.clipPath(Path()..addOval(const Rect.fromLTRB(-45, -45, 45, 45)));
        for (int i = -2; i <= 2; i++) {
          final y = 22.0 * i;
          final path = Path()
            ..moveTo(-50, y + 6)
            ..cubicTo(-20, y + 27, 28, y + 2, 48, y - 19);
          c.drawPath(path, pen(ivory, 9));
          c.drawPath(path.shift(const Offset(0, 7)), pen(gold, 2));
        }
        c.restore();
      } else if (item.kind == Kind.locket) {
        c.drawCircle(Offset.zero, 39, metal);
        c.drawCircle(Offset.zero, 35.5, fill(dark));
        if (picture != null) {
          c.save();
          c.clipPath(Path()..addOval(const Rect.fromLTRB(-35, -35, 35, 35)));
          c.drawImageRect(
            picture,
            Rect.fromLTWH(
              0,
              0,
              picture.width.toDouble(),
              picture.height.toDouble(),
            ),
            const Rect.fromLTRB(-35, -35, 35, 35),
            Paint()..filterQuality = FilterQuality.medium,
          );
          c.restore();
        }
        if (item.text.isNotEmpty) {
          _initials(c, item.text, ivory, 61);
        } else if (picture == null) {
          star(c, Offset.zero, 24, gold);
        }
      } else {
        c.drawArc(
          const Rect.fromLTRB(-43, -41, 43, 42),
          .24,
          2.42,
          false,
          pen(fade(bright, .56), 2),
        );
        star(c, const Offset(13, 9), 8, fade(ivory, .75));
      }
      c.drawCircle(Offset.zero, 44.4, pen(fade(bright, .85), 1.3));
      c.drawArc(
        const Rect.fromLTRB(-35, -35, 35, 35),
        3.7,
        .66,
        false,
        pen(fade(white, .72), 5),
      );
      dot(-6, -34, 2, white);
    case Kind.star:
      jewelStar(c, 51, col);
    case Kind.snow:
      flake(c, 47, bright);
    case Kind.drop:
      final p = Path()
        ..moveTo(0, -46)
        ..cubicTo(6, -23, 35, -18, 33, 2)
        ..cubicTo(32, 23, 9, 25, 0, 51)
        ..cubicTo(-7, 26, -33, 22, -33, 2)
        ..cubicTo(-33, -17, -7, -24, 0, -46);
      c.drawPath(p, enamel);
      c.drawPath(p, pen(gold, 2.6));
      c.drawPath(
        Path()
          ..moveTo(-32, 1)
          ..quadraticBezierTo(0, 16, 32, 1),
        pen(ivory, 6),
      );
      dot(-12, -11, 5, white);
    case Kind.cane:
      c.rotate(.3);
      final p = Path()
        ..moveTo(10, 44)
        ..lineTo(10, -20)
        ..cubicTo(10, -52, -33, -52, -33, -19);
      c.drawPath(p, pen(const Color(0xffbc3940), 23));
      c.drawPath(p, pen(ivory, 19));
      for (int i = -2; i < 3; i++) {
        final y = 14.0 * i;
        line(4, y, 16, y + 6, col, 7);
      }
      line(-13, -47, -15, -34, col, 7);
      line(-38, -35, -26, -28, col, 7);
    case Kind.present:
      round(-38, -19, 76, 60, 6, enamel);
      round(-43, -26, 86, 18, 5, fill(col));
      line(-37, -8, 37, -8, fade(ink, .37), 4);
      round(-8, -26, 16, 67, 2, metal);
      for (final s in [-1.0, 1.0]) {
        c.drawPath(
          Path()
            ..moveTo(0, -25)
            ..cubicTo(28 * s, -69, 48 * s, -21, 0, -25),
          pen(gold, 7),
        );
      }
    case Kind.bell:
      dot(0, 34, 12, gold);
      c.drawPath(
        Path()
          ..moveTo(-42, 29)
          ..cubicTo(-17, 6, -43, -38, 0, -42)
          ..cubicTo(43, -38, 18, 4, 42, 29)
          ..quadraticBezierTo(0, 41, -42, 29),
        enamel,
      );
      c.drawPath(
        Path()
          ..moveTo(-36, 20)
          ..quadraticBezierTo(0, 28, 36, 20),
        pen(ivory, 5),
      );
      line(-14, -22, -20, 1, bright, 6);
    case Kind.bow:
      for (final s in [-1.0, 1.0]) {
        c.save();
        c.scale(s, 1);
        c.drawPath(poly([0, -6, 36, 43, 18, 38, 10, 50, -5, 3]), fill(dark));
        c.drawPath(
          Path()
            ..moveTo(0, -9)
            ..cubicTo(31, -53, 57, -46, 45, -6)
            ..cubicTo(41, 15, 30, 21, 0, -3),
          enamel,
        );
        line(7, -7, 33, -23, fade(bright, .75), 4);
        c.restore();
      }
      c.drawCircle(const Offset(0, -5), 13, metal);
    case Kind.heart:
      final p = Path()
        ..moveTo(0, 44)
        ..cubicTo(-9, 34, -67, -8, -36, -33)
        ..quadraticBezierTo(-16, -49, 0, -24)
        ..quadraticBezierTo(20, -49, 38, -31)
        ..cubicTo(66, -5, 12, 34, 0, 44);
      c.drawPath(p, enamel);
      c.drawPath(p, pen(bright, 2.5));
      line(-29, -20, -22, -25, ivory, 6);
    case Kind.ginger:
      const bread = Color(0xffbc683a);
      for (final s in [-1.0, 1.0]) {
        line(0, 9, 22 * s, 39, bread, 23);
        line(0, -5, 36 * s, -9, bread, 22);
        line(12 * s, 38, 24 * s, 30, ivory, 5);
        line(29 * s, -17, 29 * s, -3, ivory, 4);
      }
      dot(0, -27, 23, bread);
      face(-30, apart: 9);
      dot(0, 0, 5, col);
      dot(0, 14, 5, ivory);
    case Kind.lantern:
      glow(c, Offset.zero, 68, gold, .6);
      round(-28, -27, 56, 61, 8, enamel);
      round(
        -20,
        -18,
        40,
        43,
        3,
        radial(Offset.zero, 32, [white, gold, const Color(0xffed7424)]),
      );
      c.drawPath(poly([-37, -24, 0, -47, 37, -24]), metal);
      line(0, -22, 0, 29, dark, 4);
      round(-32, 32, 64, 8, 2, metal);
    case Kind.mushroom:
      round(-23, -8, 46, 53, 20, fill(ivory));
      face(15, apart: 10);
      c.drawPath(
        Path()
          ..moveTo(-47, 1)
          ..cubicTo(-45, -57, 37, -66, 48, 0)
          ..quadraticBezierTo(0, 17, -47, 1),
        enamel,
      );
      dot(-19, -16, 9, ivory);
      dot(9, -31, 7, ivory);
      dot(26, -10, 6, ivory);
    case Kind.moon:
      c.drawPath(
        Path()
          ..moveTo(15, -46)
          ..cubicTo(-65, -51, -55, 63, 11, 44)
          ..quadraticBezierTo(35, 38, 45, 14)
          ..cubicTo(-7, 41, -34, -29, 15, -46),
        enamel,
      );
      star(c, const Offset(23, -16), 16, ivory);
    case Kind.planet:
      c.rotate(-.36);
      c.drawOval(const Rect.fromLTRB(-55, -15, 55, 15), pen(gold, 7));
      c.drawCircle(Offset.zero, 36, enamel);
      c.drawArc(
        const Rect.fromLTRB(-55, -15, 55, 15),
        0,
        math.pi,
        false,
        pen(ivory, 7),
      );
      dot(-12, -18, 6, bright);
    case Kind.ufo:
      c.rotate(.17);
      c.drawCircle(const Offset(0, -10), 30, fill(const Color(0xff96ebda)));
      face(-17);
      c.drawOval(const Rect.fromLTRB(-51, -10, 51, 27), enamel);
      for (int i = -2; i <= 2; i++) {
        dot(18.0 * i, 10 - 1.8 * i * i, 5, gold);
      }
    case Kind.ghost:
      c.drawPath(
        Path()
          ..moveTo(-38, 40)
          ..lineTo(-38, -4)
          ..cubicTo(-38, -59, 39, -59, 39, -4)
          ..lineTo(39, 40)
          ..lineTo(20, 29)
          ..lineTo(0, 45)
          ..lineTo(-20, 30)
          ..close(),
        fill(bright),
      );
      face(-7);
    case Kind.pickle:
      c.rotate(.24);
      round(-25, -47, 50, 95, 24, fill(const Color(0xff78aa49)));
      line(-13, -31, -13, -20, const Color(0xffd9eb79), 5);
      face(-2, apart: 10);
      dot(-11, 23, 4, dark);
      dot(9, 34, 4, dark);
      dot(9, -20, 5, dark);
    case Kind.pizza:
      c.rotate(-.22);
      c.drawPath(poly([-43, -30, 44, -30, 5, 49]), fill(gold));
      c.drawPath(
        Path()
          ..moveTo(-41, -29)
          ..quadraticBezierTo(0, -44, 42, -29),
        pen(const Color(0xffbd692e), 16),
      );
      for (final p in [
        const Offset(-16, -14),
        const Offset(14, -11),
        const Offset(4, 13),
      ]) {
        c.drawCircle(p, 10, fill(const Color(0xffdf4935)));
      }
      star(c, const Offset(9, -16), 4, bright);
    case Kind.duck:
      c.drawOval(const Rect.fromLTRB(-44, -6, 43, 42), fill(gold));
      dot(-15, -18, 23, gold);
      dot(-20, -24, 5, ink);
      c.drawPath(
        poly([-34, -22, -55, -14, -31, -8]),
        fill(const Color(0xffef7626)),
      );
      c.drawOval(const Rect.fromLTRB(-3, 3, 35, 24), fill(col));
    case Kind.cat:
      for (final s in [-1.0, 1.0]) {
        c.drawPath(poly([s * 8, -21, s * 34, -45, s * 39, 4]), fill(col));
        c.drawPath(poly([s * 19, -21, s * 30, -34, s * 32, -11]), fill(bright));
      }
      c.drawOval(const Rect.fromLTRB(-42, -28, 42, 40), enamel);
      face(1);
      for (final s in [-1.0, 1.0]) {
        line(s * 23, 13, s * 46, 8, ivory, 3);
        line(s * 23, 18, s * 44, 22, ivory, 3);
      }
    case Kind.jelly:
      for (int i = -2; i < 3; i++) {
        final x = 15.0 * i;
        c.drawPath(
          Path()
            ..moveTo(x, 1)
            ..cubicTo(x - 17, 22, x + 19, 26, x, 46 - i * i * 4),
          pen(bright, 6),
        );
      }
      c.drawPath(
        Path()
          ..moveTo(-42, 8)
          ..cubicTo(-44, -61, 44, -61, 42, 8)
          ..quadraticBezierTo(0, 25, -42, 8),
        enamel,
      );
      face(-9);
    case Kind.eye:
      c.drawPath(
        Path()
          ..moveTo(-49, 0)
          ..quadraticBezierTo(0, -66, 49, 0)
          ..quadraticBezierTo(0, 66, -49, 0),
        fill(ivory),
      );
      dot(0, 0, 25, col);
      dot(0, 0, 13, ink);
      dot(-6, -8, 6, white);
    case Kind.record:
      dot(0, 0, 45, ink);
      for (final r in [25.0, 31.0, 37.0, 43.0]) {
        c.drawCircle(Offset.zero, r, pen(fade(white, .33), 1.7));
      }
      dot(0, 0, 19, col);
      dot(0, 0, 5, ivory);
      line(-30, -15, -14, -33, fade(ivory, .62), 5);
    case Kind.tear:
      final p = blownShape(Kind.tear);
      c.drawPath(p, enamel);
      c.drawPath(p, pen(fade(bright, .8), 1.5));
      line(-15, 0, -18, 17, fade(white, .7), 5);
    case Kind.onion:
      final p = blownShape(Kind.onion);
      c.drawPath(p, enamel);
      for (final x in [-24.0, 0.0, 24.0]) {
        c.drawPath(
          Path()
            ..moveTo(0, -42)
            ..cubicTo(x * .4, -22, x * 1.5, -8, x * 1.2, 10)
            ..quadraticBezierTo(x * .9, 30, 0, 40),
          pen(fade(bright, .5), 1.8),
        );
      }
      c.drawPath(p, pen(gold, 2.2));
      dot(0, 47, 6, gold);
      line(-25, -4, -27, 9, fade(white, .75), 5);
    case Kind.gem:
      final p = blownShape(Kind.gem);
      c.drawPath(p, fill(col));
      c.drawPath(poly([0, -44, -14, -10, -37, -6]), fill(bright));
      c.drawPath(
        poly([0, -44, 14, -10, -14, -10]),
        fill(blend(col, ivory, .45)),
      );
      c.drawPath(poly([0, -44, 37, -6, 14, -10]), fill(blend(col, dark, .2)));
      c.drawPath(
        poly([-37, -6, -14, -10, 0, 52]),
        fill(blend(col, ivory, .22)),
      );
      c.drawPath(poly([14, -10, 37, -6, 0, 52]), fill(dark));
      c.drawPath(p, pen(fade(ivory, .7), 1.8));
    case Kind.acorn:
      final p = blownShape(Kind.acorn);
      c.drawPath(p, enamel);
      line(-20, 2, -17, 20, fade(white, .65), 5);
      final cap = Path()
        ..moveTo(-40, -5)
        ..cubicTo(-40, -46, 40, -46, 40, -5)
        ..quadraticBezierTo(0, 9, -40, -5)
        ..close();
      c.drawPath(cap, metal);
      c.save();
      c.clipPath(cap);
      for (int i = -4; i <= 4; i++) {
        line(
          i * 12.0,
          -44,
          i * 12.0 + 26,
          8,
          fade(const Color(0xff7c431f), .5),
          2,
        );
        line(
          i * 12.0,
          -44,
          i * 12.0 - 26,
          8,
          fade(const Color(0xff7c431f), .5),
          2,
        );
      }
      c.restore();
    case Kind.horse:
      // Dala horse: one confident silhouette and kurbits painting.
      final body = Path()
        ..moveTo(-29, -46)
        ..quadraticBezierTo(-18, -52, -8, -40)
        ..quadraticBezierTo(-2, -22, 14, -20)
        ..quadraticBezierTo(38, -22, 42, -2)
        ..lineTo(42, 46)
        ..lineTo(24, 46)
        ..lineTo(21, 23)
        ..quadraticBezierTo(4, 17, -11, 24)
        ..lineTo(-13, 46)
        ..lineTo(-31, 46)
        ..quadraticBezierTo(-33, 8, -29, -9)
        ..quadraticBezierTo(-39, -5, -46, -12)
        ..quadraticBezierTo(-48, -22, -40, -29)
        ..close();
      c.drawPath(body, enamel);
      c.drawPath(
        Path()
          ..moveTo(-22, -45)
          ..quadraticBezierTo(-6, -32, -7, -12),
        pen(ivory, 6),
      );
      c.drawPath(
        Path()
          ..moveTo(-28, 1)
          ..quadraticBezierTo(-16, 12, 0, -9),
        pen(gold, 4),
      );
      c.drawPath(
        Path()
          ..moveTo(3, -19)
          ..quadraticBezierTo(8, 6, 24, 5)
          ..quadraticBezierTo(33, 0, 29, -18),
        pen(ivory, 4.5),
      );
      for (final s in [-1.0, 1.0]) {
        c.drawOval(
          Rect.fromCenter(center: Offset(16 + s * 7, -7), width: 7, height: 12),
          fill(gold),
        );
      }
      dot(16, -8, 3.4, ivory);
      line(-30, 37, -14, 37, ivory, 4);
      line(24, 37, 41, 37, ivory, 4);
      line(41, -5, 47, 16, ivory, 5);
      dot(-32, -28, 3.4, ink);
      line(-45, -18, -35, -15, gold, 2.6);
    case Kind.robin:
      c.drawPath(
        poly([22, 8, 53, 22, 47, 32, 20, 26]),
        fill(const Color(0xff5e4437)),
      );
      c.drawPath(
        Path()
          ..moveTo(-28, -24)
          ..cubicTo(-22, -50, 16, -48, 20, -18)
          ..cubicTo(40, -4, 34, 40, 0, 41)
          ..cubicTo(-34, 41, -40, 4, -28, -24)
          ..close(),
        radial(const Offset(4, -26), 78, const [
          Color(0xffa57b5c),
          Color(0xff7d5a45),
          Color(0xff4c362e),
        ]),
      );
      c.drawPath(
        Path()
          ..moveTo(-28, -23)
          ..cubicTo(-12, -30, 2, -18, 4, 4)
          ..cubicTo(4, 24, -8, 36, -20, 32)
          ..cubicTo(-37, 20, -36, -4, -28, -23)
          ..close(),
        enamel,
      );
      c.drawPath(
        Path()
          ..moveTo(7, -5)
          ..cubicTo(26, -8, 38, 8, 40, 23)
          ..quadraticBezierTo(16, 24, 7, -5),
        fill(const Color(0xff5e4437)),
      );
      line(14, 3, 30, 17, const Color(0xffa57b5c), 3);
      c.drawPath(poly([-28, -26, -46, -18, -27, -15]), fill(gold));
      dot(-14, -28, 5, ink);
      dot(-15.6, -30, 1.8, white);
      line(-5, 40, -7, 50, const Color(0xffc98542), 3.4);
      line(8, 39, 9, 50, const Color(0xffc98542), 3.4);
    case Kind.mitten:
      final palm = Path()
        ..moveTo(-27, 22)
        ..lineTo(-29, -10)
        ..cubicTo(-29, -52, 21, -52, 21, -10)
        ..lineTo(21, -7)
        ..cubicTo(28, -26, 49, -18, 43, 0)
        ..cubicTo(38, 13, 28, 18, 21, 24)
        ..close();
      c.drawPath(palm, enamel);
      c.save();
      c.clipPath(palm);
      for (int i = -4; i < 5; i++) {
        final x = i * 10.0 - 4;
        c.drawPath(poly([x, -16, x + 5, -10, x, -4, x - 5, -10]), fill(ivory));
        line(x - 5, 5, x, 10, gold, 3);
        line(x, 10, x + 5, 5, gold, 3);
        dot(x, -26, 2.2, ivory);
      }
      c.restore();
      round(-33, 21, 59, 24, 8, fill(ivory));
      for (int i = 0; i < 7; i++) {
        line(
          -26 + i * 7.6,
          26,
          -26 + i * 7.6,
          40,
          const Color(0xffd6bf98),
          2.4,
        );
      }
    case Kind.orange:
      dot(0, 0, 45, const Color(0xffb95a1c));
      dot(0, 0, 42, const Color(0xfff18c2f));
      dot(0, 0, 37.5, const Color(0xffffe2b0));
      for (int i = 0; i < 9; i++) {
        c.save();
        c.rotate(i * math.pi * 2 / 9);
        c.drawPath(
          Path()
            ..moveTo(0, -4)
            ..lineTo(-10.6, -29)
            ..quadraticBezierTo(0, -39, 10.6, -29)
            ..close(),
          linear(const Offset(0, -36), const Offset(0, -2), const [
            Color(0xfff27d22),
            Color(0xffffbb54),
          ]),
        );
        line(-3, -26, -1, -17, fade(white, .5), 2);
        c.restore();
      }
      star(c, Offset.zero, 9, const Color(0xff7c431f), tips: 8, inner: .5);
    case Kind.soldier:
      round(-15, -48, 30, 27, 5, fill(ink));
      line(-17, -23, 17, -23, gold, 4);
      dot(0, -36, 4.6, gold);
      round(-15, -21, 30, 23, 6, fill(const Color(0xffffd5ae)));
      for (final s in [-1.0, 1.0]) {
        dot(7 * s, -14, 2.4, ink);
        dot(10 * s, -7, 3, const Color(0xfff08c84));
      }
      c.drawPath(poly([-13, -5, 13, -5, 8, 11, 0, 15, -8, 11]), fill(ivory));
      round(-6, -5, 12, 5, 1, fill(const Color(0xffa33b39)));
      line(-23, 6, -24, 22, blend(col, ink, .3), 9);
      line(23, 6, 24, 22, blend(col, ink, .3), 9);
      round(-19, 2, 38, 27, 4, enamel);
      c.drawPath(poly([-11, 1, 11, 1, 7, 12, 0, 17, -7, 12]), fill(ivory));
      dot(0, 21, 2.4, gold);
      dot(0, 27, 2.4, gold);
      for (final s in [-1.0, 1.0]) {
        line(15 * s, 4, 23 * s, 4, gold, 6);
      }
      line(-19, 30, 19, 30, gold, 4);
      round(-16, 32, 13, 17, 2, fill(ink));
      round(3, 32, 13, 17, 2, fill(ink));
    case Kind.fox:
      // Curled asleep, tail over nose.
      const rust = Color(0xffd9702f), umber = Color(0xff8e3f1f);
      c.drawOval(
        const Rect.fromLTRB(-46, -20, 46, 42),
        radial(const Offset(-12, -22), 84, const [
          Color(0xfff6a15c),
          rust,
          umber,
        ]),
      );
      c.drawPath(
        Path()
          ..moveTo(43, 2)
          ..cubicTo(48, 46, -8, 52, -31, 35)
          ..cubicTo(-14, 32, 6, 32, 15, 12)
          ..close(),
        fill(umber),
      );
      c.drawPath(
        Path()
          ..moveTo(-34, 34)
          ..cubicTo(-20, 28, -10, 28, -3, 31)
          ..cubicTo(-9, 44, -22, 43, -34, 34),
        fill(ivory),
      );
      c.drawPath(poly([-41, -3, -39, -32, -20, -19]), fill(rust));
      c.drawPath(poly([-2, -18, 11, -36, 17, -8]), fill(rust));
      c.drawPath(poly([-37, -9, -36, -24, -25, -17]), fill(umber));
      c.drawPath(poly([3, -18, 10, -28, 13, -13]), fill(umber));
      c.drawPath(
        Path()
          ..moveTo(-42, -8)
          ..quadraticBezierTo(-12, -30, 18, -10)
          ..quadraticBezierTo(8, 16, -15, 23)
          ..quadraticBezierTo(-38, 14, -42, -8),
        fill(const Color(0xfff18b45)),
      );
      c.drawPath(
        Path()
          ..moveTo(-39, 1)
          ..quadraticBezierTo(-22, 1, -14, 9)
          ..quadraticBezierTo(-4, 1, 14, 0)
          ..quadraticBezierTo(4, 17, -15, 23)
          ..quadraticBezierTo(-33, 15, -39, 1),
        fill(ivory),
      );
      for (final x in [-27.0, 2.0]) {
        c.drawArc(
          Rect.fromCenter(center: Offset(x, -3), width: 11, height: 9),
          .2,
          math.pi - .4,
          false,
          pen(ink, 2.8),
        );
      }
      dot(-15, 18, 4, ink);
      dot(-31, 27, 4, col);
    case Kind.pinecone:
      final cone = Path()
        ..moveTo(0, -43)
        ..cubicTo(43, -36, 40, 26, 0, 50)
        ..cubicTo(-40, 26, -43, -36, 0, -43);
      c.drawPath(cone, fill(const Color(0xff4b2b1f)));
      c.save();
      c.clipPath(cone);
      for (int row = 7; row >= 0; row--) {
        final y = -36 + row * 12.0;
        for (int i = -3; i <= 3; i++) {
          final x = i * 15.0 + (row.isEven ? 0 : 7.5);
          final scale = Path()
            ..moveTo(x - 9, y - 5)
            ..quadraticBezierTo(x - 8, y + 11, x, y + 14)
            ..quadraticBezierTo(x + 8, y + 11, x + 9, y - 5)
            ..close();
          c.drawPath(
            scale,
            fill(
              blend(
                const Color(0xffb0743f),
                const Color(0xff5d3521),
                (x.abs() / 40).clamp(0, 1),
              ),
            ),
          );
          line(x - 5, y + 10, x + 5, y + 10, fade(ivory, .8), 2.6);
        }
      }
      c.restore();
      for (final s in [-1.0, 1.0]) {
        for (int i = 0; i < 4; i++) {
          line(
            0,
            -42,
            s * (31 - i * 4),
            -44 + i * 10,
            blend(const Color(0xff2b7a5d), ivory, i * .08),
            4,
          );
        }
      }
      dot(-6, -42, 6, col);
      dot(6, -40, 6, blend(col, ink, .2));
    case Kind.cocoa:
      c.drawOval(const Rect.fromLTRB(14, -10, 50, 26), pen(dark, 10));
      c.drawOval(const Rect.fromLTRB(14, -10, 50, 26), pen(col, 7));
      c.drawPath(
        Path()
          ..moveTo(-39, -16)
          ..lineTo(30, -16)
          ..lineTo(26, 32)
          ..quadraticBezierTo(24, 43, 10, 43)
          ..lineTo(-19, 43)
          ..quadraticBezierTo(-33, 43, -35, 32)
          ..close(),
        enamel,
      );
      c.drawOval(const Rect.fromLTRB(-39, -25, 30, -7), fill(bright));
      c.drawOval(
        const Rect.fromLTRB(-34, -23, 25, -9),
        fill(const Color(0xff5b3022)),
      );
      for (final (x, y, turn) in const [
        (-22.0, -23.0, .2),
        (-3.0, -27.0, -.25),
        (12.0, -21.0, .35),
      ]) {
        c.save();
        c.translate(x, y);
        c.rotate(turn);
        round(-9, -7, 18, 14, 4, fill(white));
        round(-9, 2, 18, 5, 3, fill(const Color(0xffe8d5d0)));
        c.restore();
      }
      star(c, const Offset(-5, 15), 14, ivory, tips: 6, inner: .5);
      line(-29, -3, -27, 22, fade(white, .55), 4);
  }
  if (item.kind.blown) _paintGlass(c, item, dark);
  c.restore();
}

void _initials(Canvas c, String value, Color color, double fit) {
  final text = TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        color: color,
        fontSize: 40,
        fontFamily: 'Fraunces',
        fontWeight: FontWeight.w600,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final factor = math.min(1.0, fit / math.max(1.0, text.width));
  c.save();
  c.scale(factor);
  text.paint(c, Offset(-text.width / 2, -text.height / 2));
  c.restore();
  text.dispose();
}

// The part of a glass ornament that takes paint.
Path blownShape(Kind kind) => switch (kind) {
  Kind.drop =>
    Path()
      ..moveTo(0, -46)
      ..cubicTo(6, -23, 35, -18, 33, 2)
      ..cubicTo(32, 23, 9, 25, 0, 51)
      ..cubicTo(-7, 26, -33, 22, -33, 2)
      ..cubicTo(-33, -17, -7, -24, 0, -46),
  Kind.heart =>
    Path()
      ..moveTo(0, 44)
      ..cubicTo(-9, 34, -67, -8, -36, -33)
      ..quadraticBezierTo(-16, -49, 0, -24)
      ..quadraticBezierTo(20, -49, 38, -31)
      ..cubicTo(66, -5, 12, 34, 0, 44),
  Kind.bell =>
    Path()
      ..moveTo(-42, 29)
      ..cubicTo(-17, 6, -43, -38, 0, -42)
      ..cubicTo(43, -38, 18, 4, 42, 29)
      ..quadraticBezierTo(0, 41, -42, 29),
  Kind.tear =>
    Path()
      ..moveTo(0, -46)
      ..cubicTo(8, -20, 38, -6, 36, 18)
      ..cubicTo(34, 40, 16, 50, 0, 50)
      ..cubicTo(-16, 50, -34, 40, -36, 18)
      ..cubicTo(-38, -6, -8, -20, 0, -46),
  Kind.onion =>
    Path()
      ..moveTo(0, -44)
      ..cubicTo(6, -24, 47, -18, 43, 8)
      ..cubicTo(40, 28, 16, 33, 0, 48)
      ..cubicTo(-16, 33, -40, 28, -43, 8)
      ..cubicTo(-47, -18, -6, -24, 0, -44),
  Kind.gem => poly([0, -44, 37, -6, 0, 52, -37, -6]),
  Kind.acorn =>
    Path()
      ..moveTo(-34, -8)
      ..cubicTo(-36, 26, -14, 38, 0, 52)
      ..cubicTo(14, 38, 36, 26, 34, -8)
      ..close(),
  _ => Path()..addOval(const Rect.fromLTRB(-45, -45, 45, 45)),
};

void _paintGlass(Canvas c, Charm item, Color dark) {
  final paint = Color(item.accent);
  if (item.pattern != Pattern.plain) {
    final shape = blownShape(item.kind);
    c.save();
    c.clipPath(shape);
    switch (item.pattern) {
      case Pattern.plain:
        break;
      case Pattern.candy:
        for (double x = -110; x < 110; x += 24) {
          c.drawPath(
            Path()
              ..moveTo(x, 56)
              ..quadraticBezierTo(x + 18, 8, x + 58, -56),
            pen(paint, 10)..strokeCap = StrokeCap.butt,
          );
        }
      case Pattern.dots:
        for (int row = -3; row <= 3; row++) {
          for (int i = -3; i <= 3; i++) {
            final at = Offset(i * 19 + (row.isEven ? 0 : 9.5), row * 16.0);
            c.drawCircle(at, 5.4 - at.distance * .035, fill(paint));
          }
        }
      case Pattern.zigzag:
        for (int row = -2; row <= 2; row++) {
          final p = Path()..moveTo(-60, row * 21.0);
          for (int i = 1; i <= 10; i++) {
            p.lineTo(-60 + i * 12.0, row * 21.0 + (i.isOdd ? 11 : 0));
          }
          c.drawPath(p, pen(row.isEven ? paint : gold, 5));
        }
      case Pattern.stars:
        for (final (x, y, r) in const [
          (-20.0, -12.0, 10.0),
          (12.0, -24.0, 7.0),
          (24.0, 4.0, 11.0),
          (-4.0, 12.0, 8.0),
          (-30.0, 18.0, 7.0),
          (12.0, 32.0, 9.0),
          (-13.0, 37.0, 5.0),
          (-4.0, -31.0, 5.0),
          (36.0, -14.0, 5.0),
        ]) {
          star(c, Offset(x, y), r, paint, inner: .3);
        }
      case Pattern.check:
        for (double v = -54; v < 60; v += 24) {
          c.drawRect(Rect.fromLTWH(v, -60, 12, 120), fill(fade(paint, .55)));
          c.drawRect(Rect.fromLTWH(-60, v, 120, 12), fill(fade(paint, .55)));
        }
      case Pattern.sprig:
        for (final (x, y, turn) in const [
          (-17.0, 25.0, -.35),
          (18.0, 28.0, .45),
          (2.0, 2.0, .08),
        ]) {
          c.save();
          c.translate(x, y);
          c.rotate(turn);
          c.drawLine(Offset.zero, const Offset(0, -34), pen(paint, 2.6));
          for (int i = 0; i < 3; i++) {
            for (final s in [-1.0, 1.0]) {
              c.save();
              c.translate(0, -7.0 - i * 10);
              c.rotate(s * .95);
              c.drawOval(const Rect.fromLTRB(-3.6, -14, 3.6, -1), fill(paint));
              c.restore();
            }
          }
          c.drawCircle(const Offset(0, -37), 4, fill(gold));
          c.restore();
        }
      case Pattern.nordic:
        c.drawRect(const Rect.fromLTRB(-60, -15, 60, 17), fill(paint));
        for (int i = -3; i <= 3; i++) {
          final x = i * 17.0;
          c.drawPath(
            poly([x, -11, x + 7.5, 1, x, 13, x - 7.5, 1]),
            fill(Color(item.color)),
          );
          c.drawCircle(Offset(x + 8.5, -9), 2, fill(Color(item.color)));
          c.drawCircle(Offset(x + 8.5, 11), 2, fill(Color(item.color)));
          for (final y in [-23.0, 25.0]) {
            c.drawPath(
              poly([x - 5, y + 4, x, y - 4, x + 5, y + 4]),
              fill(paint),
            );
          }
          c.drawCircle(Offset(x, -33), 2.4, fill(paint));
          c.drawCircle(Offset(x, 36), 2.4, fill(paint));
        }
      case Pattern.frost:
        final cap = Path()
          ..moveTo(-60, -60)
          ..lineTo(-60, -10);
        for (int i = 0; i < 7; i++) {
          final x = -60 + i * 17.2, drop = i.isEven ? 26.0 : 12.0;
          cap.cubicTo(x + 1, -8 + drop, x + 16, -8 + drop, x + 17.2, -10);
        }
        cap
          ..lineTo(60, -60)
          ..close();
        c.drawPath(cap.shift(const Offset(0, 4)), fill(fade(dark, .5)));
        c.drawPath(cap, fill(paint));
        for (final (x, y) in const [
          (-20.0, 25.0),
          (4.0, 20.0),
          (22.0, 28.0),
          (-7.0, 38.0),
        ]) {
          c.drawCircle(Offset(x, y), 2.6, fill(paint));
        }
    }
    // Curvature and gloss go back over the paint so it still reads as glass.
    c.drawPath(
      shape,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(-13, -15),
          66,
          [fade(white, .2), fade(white, 0), fade(dark, .74)],
          const [0, .42, 1],
        ),
    );
    c.restore();
    c.drawPath(shape, pen(fade(ivory, .55), 1.5));
    c.drawArc(
      const Rect.fromLTRB(-31, -30, 31, 34),
      3.7,
      .62,
      false,
      pen(fade(white, .78), 4.6),
    );
  }
  if (item.text.isEmpty) return;
  if (item.pattern == Pattern.plain && item.kind != Kind.drop) {
    c.save();
    c.translate(0, item.kind == Kind.acorn ? 18 : 4);
    if (item.kind == Kind.acorn) c.scale(.66);
    _initials(c, item.text, paint, 60);
    c.restore();
  } else {
    // Patterned glass gets a small enamel plate so initials stay readable.
    const plate = Rect.fromLTRB(-33, -14, 33, 24);
    c.drawOval(plate, fill(dark));
    c.drawOval(plate, pen(gold, 2.4));
    c.save();
    c.translate(0, 5);
    c.scale(.72);
    _initials(c, item.text, ivory, 66);
    c.restore();
  }
}

class CharmIcon extends CustomPainter {
  const CharmIcon(this.charm, {this.picture});
  final Charm charm;
  final ui.Image? picture;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height * .53);
    drawCharm(canvas, charm, size.shortestSide * .42, picture: picture);
  }

  @override
  bool shouldRepaint(CharmIcon old) =>
      old.charm != charm || old.picture != picture;
}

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
          final text = TextPainter(
            text: TextSpan(
              text: item.text,
              style: const TextStyle(
                color: ivory,
                fontSize: 40,
                fontFamily: 'Fraunces',
                fontWeight: FontWeight.w600,
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          final factor = math.min(1.0, 61 / math.max(1.0, text.width));
          c.save();
          c.scale(factor);
          text.paint(c, Offset(-text.width / 2, -text.height / 2));
          c.restore();
          text.dispose();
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
  }
  c.restore();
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

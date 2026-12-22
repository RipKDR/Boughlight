import 'dart:math' as math;
import 'dart:ui' hide Scene;

import 'ornaments.dart';
import 'scene.dart';

// Worlds that need more than hills. Same space as landscape.dart: the scene is
// always 1,000 units tall and as wide as the wallpaper asks for.

Path _roll(double width, double y, double lift, double phase) {
  final p = Path()..moveTo(-5, 1100);
  for (double x = -5; x <= width + 40; x += 24) {
    p.lineTo(
      x,
      y +
          lift * math.sin(phase + x * .0062) +
          lift * .5 * math.cos(phase * 2.3 + x * .013),
    );
  }
  return p
    ..lineTo(width + 42, 1100)
    ..close();
}

// ------------------------------------------------------------------ Rooftops

void town(Canvas c, double width, math.Random r, Sky sky) {
  final top = Color(sky.zenith), mid = Color(sky.mid), rim = Color(sky.rim);
  for (int layer = 0; layer < 3; layer++) {
    final base = 700.0 + layer * 96;
    final wall = blend(
      blend(mid, rim, .34 - layer * .17),
      top,
      .2 + layer * .26,
    );
    c.drawRect(
      Rect.fromLTWH(0, base - 330, width, 330),
      linear(Offset(0, base - 330), Offset(0, base), [
        fade(rim, 0),
        fade(rim, .34 - layer * .1),
      ]),
    );
    if (layer == 0) {
      _spire(c, width * .16, base + 10, 330, wall, rim);
      _spire(c, width * .9, base + 10, 268, wall, rim);
    }
    final scale = 1 + layer * .5;
    for (double x = -40 - r.nextDouble() * 40; x < width + 40;) {
      final w = (50 + r.nextDouble() * 34) * scale;
      final h = (92 + r.nextDouble() * 86) * scale;
      _townhouse(c, x, base, w, h, wall, rim, r, layer);
      x += w + (r.nextInt(4) == 0 ? 9 * scale : -1);
    }
  }
  for (int i = 0; i < 2; i++) {
    final y = 868.0 + i * 62;
    c.drawPath(
      _roll(width, y, 11, 1.1 + i * 2),
      linear(Offset(0, y - 15), Offset(0, y + 130), [
        blend(const Color(0xffb7c6e4), rim, i == 0 ? .16 : .04),
        blend(mid, top, .3),
      ]),
    );
  }
  // Lamps pool warm light on the square.
  final gap = math.max(150.0, width * .2);
  for (double x = width * .5 - gap * 1.18; x > -30; x -= gap * 1.05) {
    _lamp(c, x, 938, 214, top);
  }
  for (double x = width * .5 + gap * 1.18; x < width + 30; x += gap * 1.05) {
    _lamp(c, x, 938, 214, top);
  }
}

void _townhouse(
  Canvas c,
  double x,
  double base,
  double w,
  double h,
  Color wall,
  Color rim,
  math.Random r,
  int layer,
) {
  final tint = blend(
    wall,
    const [Color(0xff8c3f3d), Color(0xff2f5d6d), Color(0xffa0713e)][r.nextInt(
      3,
    )],
    .1 + layer * .09,
  );
  final y = base - h;
  final gable = w * (.42 + r.nextDouble() * .3);
  final style = r.nextInt(3);
  final roof = Path()..moveTo(x - 3, y + 1);
  if (style == 0) {
    roof
      ..lineTo(x + w / 2, y - gable)
      ..lineTo(x + w + 3, y + 1);
  } else if (style == 1) {
    // Stepped gable.
    final step = w / 8;
    for (int i = 0; i < 4; i++) {
      roof
        ..lineTo(x + step * i, y - gable * (i + 1) / 4)
        ..lineTo(x + step * (i + 1), y - gable * (i + 1) / 4);
    }
    for (int i = 3; i >= 0; i--) {
      roof
        ..lineTo(x + w - step * (i + 1) + step * .02, y - gable * (i + 1) / 4)
        ..lineTo(x + w - step * i, y - gable * (i + 1) / 4);
    }
    roof.lineTo(x + w + 3, y + 1);
  } else {
    // Bell gable.
    roof
      ..cubicTo(x + w * .2, y, x + w * .2, y - gable, x + w / 2, y - gable)
      ..cubicTo(x + w * .8, y - gable, x + w * .8, y, x + w + 3, y + 1);
  }
  final chimney = x + w * (r.nextBool() ? .16 : .72);
  c.drawRect(
    Rect.fromLTWH(chimney, y - gable * .86, w * .13, gable * .9),
    fill(blend(tint, ink, .3)),
  );
  c.drawRect(
    Rect.fromLTWH(chimney - 2, y - gable * .86 - 3, w * .13 + 4, 6),
    fill(blend(ivory, wall, .24)),
  );
  if (r.nextInt(3) == 0) {
    final smoke = Path()..moveTo(chimney + w * .06, y - gable * .9);
    smoke.cubicTo(
      chimney - w * .3,
      y - gable - w * .5,
      chimney + w * .5,
      y - gable - w * .7,
      chimney + w * .1,
      y - gable - w * 1.25,
    );
    c.drawPath(smoke, pen(fade(ivory, .1), w * .13));
    c.drawPath(smoke, pen(fade(ivory, .08), w * .07));
  }
  c.drawRect(
    Rect.fromLTWH(x, y, w, h + 60),
    linear(Offset(x, y), Offset(x + w, y), [tint, blend(tint, ink, .26)]),
  );
  c.drawPath(roof..close(), fill(blend(tint, ink, .16)));
  c.drawPath(
    roof,
    pen(blend(ivory, wall, .18 + (2 - layer) * .14), 3.4 + layer * 1.7),
  );
  final columns = math.max(2, (w / (25 + layer * 9)).floor());
  final cell = w / columns;
  final ww = cell * .46, wh = cell * .66;
  for (double wy = y + cell * .26; wy < base - wh * .4; wy += cell * 1.13) {
    for (int k = 0; k < columns; k++) {
      final on = r.nextDouble() < .62;
      final rect = Rect.fromLTWH(x + cell * (k + .27), wy, ww, wh);
      if (on) {
        glow(c, rect.center, ww * 1.8, gold, .2 + layer * .1);
        c.drawRect(
          rect,
          linear(rect.topLeft, rect.bottomLeft, [
            const Color(0xffffe6a6),
            r.nextInt(4) == 0
                ? const Color(0xffff9d5a)
                : const Color(0xffffc161),
          ]),
        );
      } else {
        c.drawRect(rect, fill(blend(tint, ink, .55)));
      }
      if (layer > 0) {
        c.drawLine(
          rect.topCenter,
          rect.bottomCenter,
          pen(blend(tint, ink, .4), 1.2 + layer * .6),
        );
        c.drawLine(
          rect.centerLeft,
          rect.centerRight,
          pen(blend(tint, ink, .4), 1.2 + layer * .6),
        );
        c.drawLine(
          rect.bottomLeft + const Offset(-2, 2),
          rect.bottomRight + const Offset(2, 2),
          pen(blend(ivory, wall, .22), 2.2 + layer),
        );
      }
    }
  }
}

void _spire(Canvas c, double x, double base, double h, Color wall, Color rim) {
  final dark = blend(wall, ink, .14);
  final w = h * .19;
  c.drawRect(
    Rect.fromLTRB(x - w / 2, base - h * .68, x + w / 2, base),
    fill(dark),
  );
  c.drawPath(
    poly([
      x - w * .66,
      base - h * .66,
      x - w * .2,
      base - h * .84,
      x,
      base - h * 1.22,
      x + w * .2,
      base - h * .84,
      x + w * .66,
      base - h * .66,
    ]),
    fill(blend(dark, ink, .2)),
  );
  c.drawPath(
    Path()
      ..moveTo(x - w * .66, base - h * .66)
      ..lineTo(x - w * .2, base - h * .84)
      ..lineTo(x, base - h * 1.22),
    pen(fade(ivory, .55), 3),
  );
  final clock = Offset(x, base - h * .52);
  glow(c, clock, w * .9, gold, .4);
  c.drawCircle(clock, w * .27, fill(const Color(0xffffe3a3)));
  c.drawLine(clock, clock - Offset(0, w * .2), pen(dark, 2.6));
  c.drawLine(clock, clock + Offset(w * .09, -w * .11), pen(dark, 2.6));
  star(c, Offset(x, base - h * 1.25), 9, gold);
}

void _lamp(Canvas c, double x, double y, double h, Color dark) {
  final iron = blend(dark, ink, .5);
  c.save();
  c.translate(x, y);
  c.save();
  c.scale(1, .2);
  glow(c, Offset.zero, 118, const Color(0xffffc26b), .62);
  c.restore();
  c.drawLine(Offset.zero, Offset(0, -h + 26), pen(iron, 6.5));
  c.drawLine(const Offset(-10, 0), const Offset(10, 0), pen(iron, 9));
  c.drawLine(Offset(-13, -h + 52), Offset(13, -h + 52), pen(iron, 4));
  glow(c, Offset(0, -h + 6), 104, const Color(0xffffc26b), .72);
  c.drawPath(
    poly([-10, -h + 28, -16, -h - 8, 16, -h - 8, 10, -h + 28]),
    linear(Offset(0, -h - 8), Offset(0, -h + 28), [
      white,
      const Color(0xffffc968),
    ]),
  );
  c.drawPath(poly([-20, -h - 8, 0, -h - 29, 20, -h - 8]), fill(iron));
  c.drawPath(
    Path()
      ..moveTo(-20, -h - 9)
      ..lineTo(0, -h - 30)
      ..lineTo(20, -h - 9),
    pen(ivory, 5),
  );
  c.restore();
}

// --------------------------------------------------------------- Sugar hills

void sugarHills(Canvas c, double width, math.Random r, Sky sky) {
  const scoops = [
    (Color(0xffd98fc4), Color(0xffa978c9)),
    (Color(0xfff6b4c4), Color(0xffd985b4)),
    (Color(0xffbfe6d6), Color(0xff83bfc0)),
  ];
  for (int layer = 0; layer < 3; layer++) {
    final base = 700.0 + layer * 78;
    final (light, shade) = scoops[layer];
    for (double x = -90 + layer * 55.0; x < width + 150;) {
      final w = 118 + r.nextDouble() * 88;
      final h = w * (.92 + r.nextDouble() * .5);
      final p = Path()
        ..moveTo(x - w, base + 130)
        ..cubicTo(
          x - w,
          base - h * .82,
          x + w,
          base - h * .82,
          x + w,
          base + 130,
        )
        ..close();
      final peak = base + 130 - (h * .82 + 130) * .75;
      c.drawPath(
        p,
        radial(Offset(x - w * .3, peak + w * .2), w * 1.7, [
          blend(light, white, .5),
          light,
          shade,
        ]),
      );
      // Poured icing, then a scatter of sprinkles.
      c.save();
      c.clipPath(p);
      final pour = Path()..moveTo(x - w, peak - 40);
      pour.lineTo(x - w, peak + 44);
      const n = 6;
      for (int i = 0; i < n; i++) {
        final a = x - w + i * w * 2 / n, b = a + w * 2 / n;
        final drop = 34 + r.nextDouble() * 48;
        pour.cubicTo(a, peak + 52 + drop, b, peak + 52 + drop, b, peak + 50);
      }
      pour
        ..lineTo(x + w, peak - 40)
        ..close();
      c.drawPath(pour.shift(const Offset(0, 6)), fill(fade(shade, .6)));
      c.drawPath(pour, fill(fade(const Color(0xfffff6ec), .93 - layer * .04)));
      for (int i = 0; i < 24; i++) {
        final at = Offset(
          x + (r.nextDouble() - .5) * w * 1.5,
          peak + r.nextDouble() * 66,
        );
        final a = r.nextDouble() * math.pi;
        c.drawLine(
          at,
          at + Offset.fromDirection(a, 7),
          pen(
            const [
              Color(0xffec5a7c),
              Color(0xff5cc2ae),
              Color(0xffffb84d),
              Color(0xff9a7ce0),
            ][i % 4],
            3.2,
          ),
        );
      }
      c.restore();
      x += w * (1.28 + r.nextDouble() * .4);
    }
    if (layer > 0) {
      final count = (width / (layer == 1 ? 150 : 190)).ceil();
      for (int i = 0; i <= count; i++) {
        final x = i * width / count + (r.nextDouble() - .5) * 46;
        // Leave a clearing for the centrepiece.
        if ((x - width / 2).abs() < math.min(210, width * .27)) continue;
        final h = 116 + r.nextDouble() * 118 + layer * 34;
        if (i.isEven) {
          _lollipop(c, Offset(x, base + 128), h, i ~/ 2 % 3);
        } else {
          _canePost(c, Offset(x, base + 128), h * .74, i % 4 == 1);
        }
      }
    }
  }
  final ground = _roll(width, 900, 13, .4);
  c.drawPath(ground.shift(const Offset(0, -12)), fill(const Color(0xfffff3ea)));
  c.drawPath(
    ground,
    linear(const Offset(0, 890), const Offset(0, 1000), const [
      Color(0xfffce3e6),
      Color(0xffd9a3c9),
    ]),
  );
  for (double x = 14; x < width; x += 29 + r.nextDouble() * 34) {
    final near = 940 + r.nextDouble() * 50;
    final color = const [
      Color(0xffec5a7c),
      Color(0xff5cc2ae),
      Color(0xffffb84d),
      Color(0xff9a7ce0),
      Color(0xfffff6ec),
    ][r.nextInt(5)];
    c.drawOval(
      Rect.fromCenter(center: Offset(x, near + 7), width: 23, height: 8),
      fill(fade(const Color(0xff7d4a86), .3)),
    );
    c.drawCircle(
      Offset(x, near),
      7.5,
      radial(Offset(x - 3, near - 3), 11, [
        white,
        color,
        blend(color, ink, .22),
      ]),
    );
  }
}

void _lollipop(Canvas c, Offset foot, double h, int variety) {
  final head = foot - Offset(0, h);
  final r = h * .24;
  c.drawLine(foot, head, pen(const Color(0xffd98aa8), 11));
  c.drawLine(foot, head, pen(const Color(0xfffff4ea), 7.5));
  final (a, b) = const [
    (Color(0xffef5b80), Color(0xfffff1e4)),
    (Color(0xff52bda9), Color(0xfffdf6d8)),
    (Color(0xff9478dd), Color(0xffffc4d6)),
  ][variety];
  c.save();
  c.translate(head.dx, head.dy);
  c.drawCircle(Offset(0, r * .1), r * 1.05, fill(fade(ink, .16)));
  c.drawCircle(Offset.zero, r, fill(b));
  c.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)));
  // Six pinwheel blades twist into the centre.
  for (int i = 0; i < 6; i++) {
    c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..cubicTo(r * .5, -r * .1, r * .7, -r * .6, r * .5, -r * 1.2)
        ..lineTo(r * 1.35, -r * .5)
        ..cubicTo(r * .9, -r * .1, r * .5, r * .16, 0, 0),
      fill(a),
    );
    c.rotate(math.pi / 3);
  }
  c.drawCircle(Offset.zero, r, pen(fade(ink, .13), r * .16));
  c.drawArc(
    Rect.fromCircle(center: Offset.zero, radius: r * .74),
    3.6,
    1,
    false,
    pen(fade(white, .72), r * .1),
  );
  c.restore();
}

void _canePost(Canvas c, Offset foot, double h, bool flip) {
  c.save();
  c.translate(foot.dx, foot.dy);
  if (flip) c.scale(-1, 1);
  final w = h * .1;
  final p = Path()
    ..moveTo(0, 0)
    ..lineTo(0, -h * .76)
    ..cubicTo(0, -h * 1.06, h * .32, -h * 1.06, h * .32, -h * .72);
  c.drawPath(p, pen(const Color(0xffc4536f), w * 1.3));
  c.drawPath(p, pen(const Color(0xfffff6ec), w));
  for (final m in p.computeMetrics()) {
    for (double d = w; d < m.length; d += w * 2) {
      final t = m.getTangentForOffset(d)!;
      final n = Offset(-t.vector.dy, t.vector.dx) * w * .44;
      c.drawLine(
        t.position - n + t.vector * w * .32,
        t.position + n - t.vector * w * .32,
        pen(const Color(0xffec5a7c), w * .52)..strokeCap = StrokeCap.butt,
      );
    }
  }
  c.restore();
}

// ------------------------------------------------------------------ Fireside

void parlour(Canvas c, double width, math.Random r, Sky sky) {
  final top = Color(sky.zenith), wall = Color(sky.mid);
  final mid = width / 2;
  c.drawRect(
    Rect.fromLTWH(0, 0, width, 860),
    linear(Offset.zero, const Offset(0, 860), [
      top,
      wall,
      blend(wall, top, .25),
    ]),
  );
  // Block-printed wallpaper: a quiet repeat of sprigs and stars.
  for (int row = 0; row < 9; row++) {
    for (
      double x = mid % 74 - 74 + (row.isEven ? 0 : 37);
      x < width + 40;
      x += 74
    ) {
      final y = 38 + row * 74.0;
      final leaf = fade(const Color(0xffc9a565), .17);
      c.drawPath(
        Path()
          ..moveTo(x, y + 19)
          ..quadraticBezierTo(x + 2, y, x, y - 19),
        pen(leaf, 2),
      );
      for (final s in [-1.0, 1.0]) {
        for (final k in [-8.0, 4.0]) {
          c.drawOval(
            Rect.fromCenter(
              center: Offset(x + s * 8, y + k),
              width: 11,
              height: 6,
            ),
            fill(leaf),
          );
        }
      }
      star(c, Offset(x + 37, y), 4.5, leaf);
    }
  }
  final half = math.min(228.0, width * .37);
  _window(c, mid, half, r);
  // Panelling below the rail.
  const rail = 664.0;
  final wood = blend(wall, top, .42);
  c.drawRect(
    Rect.fromLTRB(0, rail, width, 862),
    linear(const Offset(0, rail), const Offset(0, 862), [
      blend(wood, ivory, .06),
      blend(wood, ink, .3),
    ]),
  );
  c.drawRect(
    Rect.fromLTRB(0, rail - 9, width, rail + 5),
    fill(blend(wood, ivory, .2)),
  );
  for (double x = mid - 60 - 128 * 9; x < width; x += 128) {
    final box = Rect.fromLTWH(x + 11, rail + 31, 98, 124);
    if (box.right < 0) continue;
    c.drawRect(box, pen(fade(ivory, .13), 3));
    c.drawRect(box.deflate(9), fill(fade(ink, .16)));
  }
  c.drawRect(Rect.fromLTRB(0, 846, width, 864), fill(blend(wood, ivory, .14)));
  // Floorboards meet at the horizon behind the rug.
  c.drawRect(
    Rect.fromLTRB(0, 862, width, 1000),
    linear(const Offset(0, 862), const Offset(0, 1000), const [
      Color(0xff4a2b20),
      Color(0xff7a4a30),
    ]),
  );
  for (int i = -14; i <= 14; i++) {
    c.drawLine(
      Offset(mid + i * width * .052, 862),
      Offset(mid + i * width * .1, 1002),
      pen(fade(const Color(0xff24130f), .62), 2.4),
    );
  }
  final rug = math.min(width * .46, 430.0);
  for (final (k, color) in const [
    (1.0, Color(0xffd9ab62)),
    (.965, Color(0xff7e2733)),
    (.84, Color(0xffe3c38b)),
    (.81, Color(0xff9c3340)),
  ]) {
    c.drawOval(
      Rect.fromCenter(
        center: Offset(mid, 947),
        width: rug * 2 * k,
        height: 88 * k,
      ),
      fill(color),
    );
  }
  if (width > 1120) {
    _fireplace(c, mid - math.min(560, width * .345), r);
    _bookcase(c, mid + math.min(560, width * .345), r);
  } else {
    // Narrow walls get sconces, so a phone keeps the candlelight.
    for (final s in [-1.0, 1.0]) {
      _sconce(c, Offset(mid + s * (half + (width / 2 - half) * .52), 430));
    }
  }
  glow(
    c,
    Offset(mid, 620),
    math.max(420, width * .4),
    const Color(0xffffae52),
    .16,
  );
}

void _window(Canvas c, double x, double half, math.Random r) {
  Path arch(double g) => Path()
    ..moveTo(x - half - g, 640 + g)
    ..lineTo(x - half - g, 300)
    ..cubicTo(
      x - half - g,
      300 - half * 1.32 - g * 1.3,
      x + half + g,
      300 - half * 1.32 - g * 1.3,
      x + half + g,
      300,
    )
    ..lineTo(x + half + g, 640 + g)
    ..close();
  c.drawPath(arch(24), fill(const Color(0xff0b1a17)));
  c.drawPath(arch(19), fill(const Color(0xffd9b67c)));
  c.drawPath(arch(8), fill(const Color(0xff8a5a34)));
  c.save();
  c.clipPath(arch(0));
  c.drawRect(
    Rect.fromLTRB(x - half, 40, x + half, 640),
    linear(const Offset(0, 60), const Offset(0, 640), const [
      Color(0xff0a1b3a),
      Color(0xff2f5580),
      Color(0xff9bb3cd),
    ]),
  );
  for (int i = 0; i < 90; i++) {
    c.drawCircle(
      Offset(x + (r.nextDouble() * 2 - 1) * half, 60 + r.nextDouble() * 560),
      .8 + r.nextDouble() * 2.7,
      fill(fade(white, .3 + r.nextDouble() * .6)),
    );
  }
  glow(c, Offset(x + half * .52, 210), 120, ivory, .5);
  c.drawCircle(Offset(x + half * .52, 210), 31, fill(const Color(0xfffff0cf)));
  for (int layer = 0; layer < 2; layer++) {
    for (
      double tx = x - half - 10;
      tx < x + half + 20;
      tx += 25 + r.nextDouble() * 15
    ) {
      final h = 62 + r.nextDouble() * 74 + layer * 28;
      c.drawPath(
        poly([
          tx - h * .24,
          610.0 + layer * 22,
          tx,
          610 - h,
          tx + h * .24,
          610.0 + layer * 22,
        ]),
        fill(layer == 0 ? const Color(0xff4d7298) : const Color(0xff1c3c57)),
      );
    }
  }
  c.drawPath(
    Path()
      ..moveTo(x - half, 640)
      ..lineTo(x - half, 588)
      ..quadraticBezierTo(x, 620, x + half, 580)
      ..lineTo(x + half, 640)
      ..close(),
    fill(const Color(0xffdfe9f2)),
  );
  c.restore();
  const bar = Color(0xffd9b67c);
  for (final k in [-.34, .34]) {
    c.drawLine(
      Offset(x + half * k, 58 + half * .02),
      Offset(x + half * k, 640),
      pen(bar, 6),
    );
  }
  for (final y in [300.0, 470.0]) {
    c.drawLine(Offset(x - half, y), Offset(x + half, y), pen(bar, 6));
  }
  // Curtains, tied back.
  for (final s in [-1.0, 1.0]) {
    c.save();
    c.translate(x + s * (half + 30), 0);
    c.scale(s, 1);
    final cloth = Path()
      ..moveTo(-74, 70)
      ..lineTo(52, 70)
      ..lineTo(46, 690)
      ..lineTo(0, 690)
      ..cubicTo(8, 560, 8, 520, 4, 478)
      ..cubicTo(-10, 340, -66, 240, -74, 70)
      ..close();
    c.drawPath(
      cloth,
      linear(const Offset(-74, 0), const Offset(52, 0), const [
        Color(0xff541a26),
        Color(0xffa93847),
        Color(0xff7a2432),
        Color(0xffa93847),
        Color(0xff4b1722),
      ]),
    );
    c.save();
    c.clipPath(cloth);
    for (int i = 0; i < 5; i++) {
      c.drawPath(
        Path()
          ..moveTo(-54 + i * 24.0, 70)
          ..cubicTo(-40 + i * 21.0, 250, 6 + i * 9.0, 360, 11 + i * 8.0, 700),
        pen(fade(ink, .26), 6),
      );
    }
    c.drawLine(const Offset(-4, 484), const Offset(56, 470), pen(gold, 11));
    c.restore();
    c.restore();
  }
  c.drawLine(
    Offset(x - half - 96, 68),
    Offset(x + half + 96, 68),
    pen(const Color(0xff9c6a35), 15),
  );
  c.drawLine(
    Offset(x - half - 96, 65),
    Offset(x + half + 96, 65),
    pen(const Color(0xffe8c07c), 5),
  );
  for (final s in [-1.0, 1.0]) {
    c.drawCircle(Offset(x + s * (half + 98), 67), 15, fill(gold));
  }
}

void _sconce(Canvas c, Offset at) {
  glow(c, at - const Offset(0, 46), 150, const Color(0xffffb75a), .55);
  c.drawOval(
    Rect.fromCenter(center: at + const Offset(0, 22), width: 24, height: 52),
    fill(const Color(0xffb27835)),
  );
  c.drawLine(at + const Offset(0, 18), at + const Offset(0, -4), pen(gold, 7));
  c.drawLine(
    at + const Offset(-15, -4),
    at + const Offset(15, -4),
    pen(gold, 8),
  );
  c.drawRect(
    Rect.fromLTWH(at.dx - 8, at.dy - 50, 16, 46),
    fill(const Color(0xfffff0d2)),
  );
  c.drawOval(
    Rect.fromCenter(center: at - const Offset(0, 66), width: 13, height: 31),
    fill(const Color(0xffffcf69)),
  );
}

void _fireplace(Canvas c, double x, math.Random r) {
  c.save();
  c.translate(x, 0);
  const stone = Color(0xffe5d3b4), shade = Color(0xffa88b66);
  c.drawRect(
    const Rect.fromLTRB(-104, 0, 104, 540),
    linear(const Offset(-104, 0), const Offset(104, 0), const [
      Color(0xff153029),
      Color(0xff2a564b),
      Color(0xff153029),
    ]),
  );
  // A round looking-glass over the mantel.
  c.drawCircle(const Offset(0, 330), 92, fill(const Color(0xffc18d43)));
  c.drawCircle(
    const Offset(0, 330),
    80,
    linear(const Offset(-60, 260), const Offset(60, 410), const [
      Color(0xffb9d0cb),
      Color(0xff42675f),
      Color(0xffd6b176),
    ]),
  );
  c.drawPath(
    poly([-50, 300, -6, 256, 14, 262, -44, 326]),
    fill(fade(white, .3)),
  );
  c.drawRect(
    const Rect.fromLTRB(-168, 560, 168, 876),
    linear(const Offset(-168, 0), const Offset(168, 0), const [
      stone,
      Color(0xfff6ead2),
      shade,
    ]),
  );
  final hearth = Path()
    ..moveTo(-104, 876)
    ..lineTo(-104, 704)
    ..quadraticBezierTo(0, 606, 104, 704)
    ..lineTo(104, 876)
    ..close();
  c.drawPath(hearth, fill(const Color(0xff1c0f10)));
  c.save();
  c.clipPath(hearth);
  glow(c, const Offset(0, 838), 156, const Color(0xffff7a2c), 1);
  for (final (dx, h, color) in const [
    (-42.0, 104.0, Color(0xffff6a2a)),
    (44.0, 92.0, Color(0xffff6a2a)),
    (0.0, 146.0, Color(0xffff8a2e)),
    (-20.0, 92.0, Color(0xffffc04c)),
    (24.0, 78.0, Color(0xffffc04c)),
    (0.0, 64.0, Color(0xfffff0b8)),
  ]) {
    c.drawPath(
      Path()
        ..moveTo(dx, 856 - h)
        ..cubicTo(dx + h * .4, 856 - h * .4, dx + h * .22, 856, dx, 858)
        ..cubicTo(dx - h * .28, 856, dx - h * .3, 856 - h * .42, dx, 856 - h),
      fill(color),
    );
  }
  for (final (a, b) in const [
    (Offset(-72, 866), Offset(58, 848)),
    (Offset(70, 868), Offset(-52, 852)),
  ]) {
    c.drawLine(a, b, pen(const Color(0xff4d2a1d), 21));
    c.drawLine(a, b, pen(const Color(0xffb2572c), 5));
  }
  c.restore();
  c.drawPath(hearth, pen(shade, 7));
  c.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTRB(-192, 536, 192, 566),
      const Radius.circular(5),
    ),
    linear(const Offset(0, 536), const Offset(0, 566), const [
      Color(0xfffff4de),
      shade,
    ]),
  );
  // Fir swag, stockings and candles on the mantel.
  for (int i = 0; i < 92; i++) {
    final t = i / 91;
    final at = Offset(
      -184 + 368 * t,
      548 + math.sin(t * math.pi * 3).abs() * 38,
    );
    c.drawLine(
      at,
      at + Offset.fromDirection(r.nextDouble() * 3.1, 21),
      pen(blend(const Color(0xff1e6757), ivory, r.nextDouble() * .3), 5),
    );
  }
  for (int i = 0; i < 13; i++) {
    final t = i / 12;
    final at = Offset(
      -178 + 356 * t,
      556 + math.sin(t * math.pi * 3).abs() * 36,
    );
    glow(c, at, 19, gold, .8);
    c.drawCircle(at, 4.2, fill(ivory));
  }
  for (final (dx, color) in const [
    (-138.0, Color(0xffb8323f)),
    (138.0, Color(0xff2f7a68)),
  ]) {
    c.save();
    c.translate(dx, 592);
    c.drawPath(
      Path()
        ..moveTo(-19, 0)
        ..lineTo(19, 0)
        ..lineTo(17, 62)
        ..cubicTo(38, 74, 42, 100, 18, 102)
        ..cubicTo(-12, 104, -22, 88, -19, 62)
        ..close(),
      fill(color),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-25, -8, 25, 15),
        const Radius.circular(7),
      ),
      fill(ivory),
    );
    star(c, const Offset(0, 45), 12, gold, tips: 5, inner: .45);
    c.restore();
  }
  for (final dx in [-150.0, -118.0, 124.0, 156.0]) {
    final h = dx.abs() > 140 ? 62.0 : 42.0;
    c.drawRect(
      Rect.fromLTWH(dx - 9, 536 - h, 18, h),
      fill(const Color(0xfffbe6c0)),
    );
    glow(c, Offset(dx, 520 - h), 58, gold, .55);
    c.drawOval(
      Rect.fromCenter(center: Offset(dx, 522 - h), width: 11, height: 27),
      fill(const Color(0xffffc55f)),
    );
  }
  c.save();
  c.translate(0, 900);
  c.scale(1, .28);
  glow(c, Offset.zero, 300, const Color(0xffff8f3b), .5);
  c.restore();
  c.restore();
}

void _bookcase(Canvas c, double x, math.Random r) {
  c.save();
  c.translate(x, 0);
  const wood = Color(0xff5b3523);
  c.drawRect(
    const Rect.fromLTRB(-160, 150, 160, 878),
    fill(const Color(0xff2b1711)),
  );
  for (int shelf = 0; shelf < 5; shelf++) {
    final foot = 288 + shelf * 140.0;
    for (double bx = -140; bx < 128;) {
      final w = 13 + r.nextDouble() * 17;
      final h = 74 + r.nextDouble() * 38;
      final gap = r.nextInt(8) == 0;
      if (!gap) {
        final color = const [
          Color(0xff8c2f39),
          Color(0xff2c5a52),
          Color(0xffb07c3b),
          Color(0xff34506b),
          Color(0xffd8c39c),
          Color(0xff5d3a55),
        ][r.nextInt(6)];
        c.drawRect(
          Rect.fromLTWH(bx, foot - h, w, h),
          linear(Offset(bx, 0), Offset(bx + w, 0), [
            color,
            blend(color, ink, .42),
          ]),
        );
        c.drawRect(
          Rect.fromLTWH(bx + 2, foot - h * .8, w - 4, 4),
          fill(fade(gold, .7)),
        );
      }
      bx += w + (gap ? 20 : 1.5);
    }
    if (shelf == 1 || shelf == 3) {
      c.save();
      c.translate(shelf == 1 ? 92 : -92, foot - 40);
      c.drawRect(
        const Rect.fromLTRB(-40, -74, 40, 40),
        fill(const Color(0xff2b1711)),
      );
      drawCharm(
        c,
        Charm(shelf == 1 ? Kind.lantern : Kind.horse, 0, 0, 0xffc33a49),
        44,
        hanger: false,
      );
      c.restore();
    }
    c.drawRect(Rect.fromLTRB(-160, foot, 160, foot + 13), fill(wood));
    c.drawRect(
      Rect.fromLTRB(-160, foot, 160, foot + 3),
      fill(const Color(0xffa36a43)),
    );
  }
  for (final s in [-1.0, 1.0]) {
    c.drawRect(
      Rect.fromLTWH(s < 0 ? -172 : 158, 146, 14, 732),
      linear(
        Offset(s < 0 ? -172 : 158, 0),
        Offset(s < 0 ? -158 : 172, 0),
        const [Color(0xff8d5a39), wood],
      ),
    );
  }
  c.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTRB(-184, 128, 184, 156),
      const Radius.circular(4),
    ),
    fill(const Color(0xff7d4c30)),
  );
  c.restore();
}

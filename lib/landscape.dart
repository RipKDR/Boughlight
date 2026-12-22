import 'dart:math' as math;
import 'dart:ui' hide Scene;

import 'ornaments.dart';
import 'scene.dart';
import 'worlds.dart';

// Height-normalised landscapes extend to the edges of a desktop or phone.
void landscape(Canvas c, Size size, Scene scene) {
  final sky = scene.sky;
  final top = Color(sky.zenith), mid = Color(sky.mid), rim = Color(sky.rim);
  if (!size.width.isFinite ||
      !size.height.isFinite ||
      size.width <= 0 ||
      size.height <= 0) {
    return;
  }
  final width = 1000 * size.width / size.height;
  // Extreme or vanishing panes get a quiet sky instead of millions of geometry steps.
  if (size.width < 24 || size.height < 24 || width > 5000 || !width.isFinite) {
    c.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [top, mid, rim, mid],
          [0, .44, .74, 1],
        ),
    );
    return;
  }
  final rand = math.Random(scene.seed);
  c.save();
  c.scale(size.height / 1000);
  c.clipRect(Rect.fromLTWH(0, 0, width, 1000));
  c.drawRect(
    Rect.fromLTWH(0, 0, width, 1000),
    Paint()
      ..shader = Gradient.linear(
        Offset.zero,
        const Offset(0, 1000),
        [top, mid, rim, mid],
        [0, .44, .74, 1],
      ),
  );
  if (sky == Sky.parlour) {
    parlour(c, width, rand, sky);
    _vignette(c, width);
    c.restore();
    return;
  }
  final cold = sky != Sky.desert && sky != Sky.tide;
  if (sky == Sky.aurora || sky == Sky.cosmos || sky == Sky.tide) {
    final light = sky == Sky.aurora
        ? const Color(0xff50ffb5)
        : sky == Sky.tide
        ? const Color(0xffaafcf0)
        : const Color(0xffd47ef9);
    for (int i = 0; i < 3; i++) {
      final path = Path();
      for (double x = -8; x < width + 16; x += 9) {
        final y =
            235 +
            math.sin(x * .007 + i * 1.42) * 66 +
            math.cos(x * .004 + i) * 78 +
            i * 77;
        path.lineTo(x, y);
        if (sky != Sky.cosmos) {
          c.drawLine(
            Offset(x, y),
            Offset(x + 120, y - 350),
            linear(Offset(x, y), Offset(x + 120, y - 350), [
              fade(light, rand.nextDouble() * .09),
              fade(light, 0),
            ])..strokeWidth = 13,
          );
        }
      }
      path.lineTo(width + 25, -100);
      path.lineTo(-10, -100);
      path.close();
      c.drawPath(
        path,
        linear(const Offset(0, 0), Offset(0, 440 + i * 34.0), [
          fade(light, 0),
          fade(light, .28),
        ]),
      );
    }
  }
  for (int i = 0; i < width * .19; i++) {
    final p = Offset(rand.nextDouble() * width, rand.nextDouble() * 735);
    final s = rand.nextDouble();
    if (i % 15 == 0) {
      glow(c, p, s * 18 + 6, ivory, .27);
      star(c, p, s * 6 + 2, ivory);
    } else {
      c.drawCircle(p, .35 + s * 1.55, fill(fade(white, .12 + s * .74)));
    }
  }
  if (sky != Sky.tide && sky != Sky.noir && sky != Sky.aurora) {
    final moon = switch (sky) {
      Sky.desert => Offset(width * .22, 476),
      Sky.dusk => Offset(width * .21, 278),
      Sky.dawn => Offset(width * .73, 354),
      _ => Offset(width * .803, 178 + math.min(64.0, width * .025)),
    };
    final r =
        math.min(57.0, width * .072) *
        (sky == Sky.desert
            ? 2.45
            : sky == Sky.dawn
            ? .68
            : 1.0);
    glow(c, moon, r * 3.6, ivory, .36);
    if (sky == Sky.dusk) {
      c.save();
      c.translate(moon.dx, moon.dy);
      drawCharm(c, const Charm(Kind.moon, 0, 0, 0xffffd898), r, hanger: false);
      c.restore();
    } else if (sky == Sky.cosmos) {
      c.save();
      c.translate(moon.dx, moon.dy);
      c.rotate(-.3);
      drawCharm(
        c,
        const Charm(Kind.planet, 0, 0, 0xffbd90ff),
        r * 1.56,
        hanger: false,
      );
      c.restore();
    } else {
      c.drawCircle(
        moon,
        r,
        radial(moon - Offset(r * .34, r * .38), r * 1.5, [
          white,
          ivory,
          blend(gold, rim, .42),
        ]),
      );
      for (int i = 0; i < 11; i++) {
        final point =
            moon +
            Offset.fromDirection(
              rand.nextDouble() * 6.28,
              r * rand.nextDouble() * .8,
            );
        c.drawCircle(
          point,
          r * (.04 + rand.nextDouble() * .12),
          fill(fade(mid, .08)),
        );
      }
    }
  }
  if (sky == Sky.noir) {
    for (int i = 0; i < 60; i++) {
      final center = Offset(
        width * rand.nextDouble(),
        1000 * rand.nextDouble(),
      );
      final r = rand.nextDouble() * 42 + 7;
      glow(c, center, r * 1.4, gold, .09);
      c.drawCircle(center, r, fill(fade(gold, .035)));
    }
  }
  if (sky == Sky.town || sky == Sky.sugar) {
    if (sky == Sky.town) {
      town(c, width, rand, sky);
    } else {
      sugarHills(c, width, rand, sky);
    }
    _vignette(c, width);
    c.restore();
    return;
  }
  // Distant facets and a haze band, with the settlement tucked between them.
  for (int layer = 0; layer < 3; layer++) {
    final base = 647.0 + layer * 83;
    final mountain = blend(mid, top, .18 + .22 * layer);
    if (sky == Sky.desert || sky == Sky.tide || sky == Sky.dusk) {
      final p = Path()..moveTo(-1, 1001);
      for (double x = -160; x < width + 192; x += 148) {
        final h = 91 + rand.nextDouble() * 117;
        if (sky == Sky.desert) {
          p
            ..lineTo(x, base)
            ..lineTo(x + 22, base - h * .53)
            ..lineTo(x + 41, base - h * .53)
            ..lineTo(x + 56, base - h)
            ..lineTo(x + 105, base - h - 9)
            ..lineTo(x + 111, base - h * .45)
            ..lineTo(x + 148, base);
        } else {
          p.quadraticBezierTo(x + 40, base - h, x + 148, base - 28);
          if (sky == Sky.tide) {
            _kelp(c, x, base, 1.32 * h, mountain);
          }
        }
      }
      p
        ..lineTo(width + 200, 1001)
        ..close();
      c.drawPath(
        p,
        linear(Offset(0, base - 200), Offset(0, base + 100), [
          mountain,
          blend(mountain, top, .54),
        ]),
      );
      continue;
    }
    final face = blend(mountain, rim, .27 - .07 * layer);
    for (double x = -330; x < width + 340;) {
      final h = 60 + rand.nextDouble() * 169;
      final w = h * (.96 + rand.nextDouble() * .83);
      final y = base - h;
      c.drawPath(
        poly([x - w, base, x, y, x + w, base, x + w, 1000, x - w, 1000]),
        linear(Offset(x, y), Offset(x, base + 30), [mountain, face]),
      );
      c.drawPath(
        poly([
          x,
          y,
          x + w,
          base,
          x + w * .4,
          base,
          x + w * .08,
          y + h * .32,
          x - w * .025,
          y + h * .21,
        ]),
        fill(fade(top, .32)),
      );
      if (cold && sky != Sky.noir && sky != Sky.cosmos) {
        c.drawPath(
          poly([
            x - w * .29,
            y + h * .29,
            x,
            y,
            x + w * .35,
            y + h * .35,
            x + w * .135,
            y + h * .23,
            x + w * .08,
            y + h * .29,
            x - w * .01,
            y + h * .12,
            x - w * .18,
            y + h * .31,
            x - w * .15,
            y + h * .21,
          ]),
          fill(fade(ivory, .27 + layer * .06)),
        );
      }
      x += w * .99;
    }
    c.drawRect(
      Rect.fromLTWH(0, base - 160, width, 160),
      linear(Offset(0, base - 160), Offset(0, base), [
        fade(rim, 0),
        fade(rim, .28 - layer * .07),
      ]),
    );
    if (layer < 2 && sky != Sky.tide && sky != Sky.desert) {
      for (double x = -24; x < width + 60; x += rand.nextDouble() * 29 + 9) {
        _spruce(
          c,
          x,
          base + 35,
          38 + rand.nextDouble() * 113,
          blend(mid, top, .36 + layer * .22),
        );
      }
    }
  }
  if (sky == Sky.village || sky == Sky.dawn) {
    for (final (x, y, w) in [
      (.115, 766.0, 66.0),
      (.197, 757.0, 39.0),
      (.795, 755.0, 48.0),
      (.87, 766.0, 76.0),
      (.95, 758.0, 34.0),
    ]) {
      _cottage(c, x * width, y, math.min(w, width * .101), top, mid);
    }
  }
  for (int layer = 0; layer < 3; layer++) {
    final y = 741 + layer * 83.0;
    final path = Path()..moveTo(-5, 1100);
    for (double x = -5; x <= width + 40; x += 28) {
      path.lineTo(
        x,
        y +
            22 * math.sin(layer * 1.5 + 6 * x / width) +
            34 * math.cos(1.9 * layer + x * .008),
      );
    }
    path.lineTo(width + 42, 1100);
    path.close();
    final snow =
        sky == Sky.desert ||
            sky == Sky.noir ||
            sky == Sky.tide ||
            sky == Sky.cosmos
        ? blend(mid, top, .36 + layer * .23)
        : blend(mid, ivory, .6 - layer * .14);
    c.drawPath(
      path,
      linear(Offset(0, y - 35), Offset(0, y + 143), [
        snow,
        blend(top, snow, .42),
      ]),
    );
    if (layer == 1) {
      for (final side in [0.0, width]) {
        for (int i = 0; i < (width / 52).ceil(); i++) {
          final distance = rand.nextDouble() * width * .236;
          final x = side == 0 ? distance : side - distance;
          final h =
              (1 - distance / (width * .26)) * (rand.nextDouble() * 262 + 87) +
              39;
          final treeColor = blend(top, mid, rand.nextDouble() * .33);
          if (sky == Sky.desert) {
            _agave(c, x, 920, h * .48, treeColor);
          } else if (sky == Sky.tide) {
            _kelp(c, x, 931, h, treeColor);
          } else {
            _spruce(c, x, 953, h, treeColor);
          }
        }
      }
    }
  }
  for (int i = 0; i < width * .09; i++) {
    final p = Offset(rand.nextDouble() * width, 920 + rand.nextDouble() * 80);
    c.drawOval(
      Rect.fromCenter(
        center: p,
        width: rand.nextDouble() * 13,
        height: rand.nextDouble() * 3,
      ),
      fill(fade(ivory, .23)),
    );
  }
  _vignette(c, width);
  c.restore();
}

void _vignette(Canvas c, double width) {
  c.drawRect(
    Rect.fromLTWH(0, 0, width, 1000),
    Paint()
      ..shader = Gradient.radial(
        Offset(width / 2, 460),
        math.sqrt(width * width + 1000000) * .55,
        [fade(ink, 0), fade(ink, 0), fade(const Color(0xff000921), .43)],
        [0, .53, 1],
      ),
  );
}

void _spruce(Canvas c, double x, double y, double height, Color color) {
  final path = Path()..moveTo(x, y - height);
  for (final sign in [-1.0, 1.0]) {
    for (int i = 1; i < 7; i++) {
      final w = height * (.031 + i * .036) * sign;
      final base = y - height * (.92 - i * .15);
      path.lineTo(x + w, base);
      if (i != 6) path.lineTo(x + w * .47, base - height * .047);
    }
    path.lineTo(x, y);
    path.close();
    path.moveTo(x, y - height);
  }
  c.drawPath(path, fill(color));
}

void _agave(Canvas c, double x, double y, double h, Color color) {
  for (int i = -3; i < 4; i++) {
    c.drawPath(
      poly([
        x - h * .08,
        y,
        x + h * i * .21,
        y - h + math.pow(i, 2) * h * .07,
        x + h * .08,
        y,
      ]),
      fill(color),
    );
  }
}

void _kelp(Canvas c, double x, double y, double h, Color color) {
  c.drawPath(
    Path()
      ..moveTo(x, y)
      ..cubicTo(x + 72, y - h * .44, x - 50, y - h * .55, x + 30, y - h)
      ..cubicTo(x - 10, y - h * .51, x + 92, y - h * .59, x + 20, y),
    fill(color),
  );
}

void _cottage(Canvas c, double x, double y, double w, Color dark, Color mid) {
  c.save();
  c.translate(x, y);
  c.scale(w / 100);
  c.drawRect(const Rect.fromLTWH(-53, -72, 106, 77), fill(dark));
  c.drawRect(const Rect.fromLTWH(24, -113, 14, 38), fill(dark));
  c.drawPath(poly([-63, -66, 0, -123, 63, -66]), fill(dark));
  c.drawPath(
    Path()
      ..moveTo(-64, -65)
      ..lineTo(0, -123)
      ..lineTo(63, -66),
    pen(blend(mid, ivory, .66), 9),
  );
  for (final dx in [-29.0, 26.0]) {
    glow(c, Offset(dx, -41), 64, gold, .57);
    c.drawRect(Rect.fromLTWH(dx - 11, -55, 22, 28), fill(gold));
    c.drawLine(Offset(dx, -54), Offset(dx, -28), pen(dark, 3));
    c.drawLine(Offset(dx - 10, -41), Offset(dx + 11, -41), pen(dark, 3));
  }
  c.restore();
}

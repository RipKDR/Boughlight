import 'dart:math' as math;
import 'dart:ui' hide Scene;

import 'ornaments.dart';
import 'scene.dart';
import 'showpieces.dart';

// A tree is 760 by 1,000 in local coordinates, with its centreline at x=0.
class TreeFrame {
  TreeFrame(Size size, Scene scene) {
    scale =
        math.min(size.height * .957, size.width / .81) * scene.height / 1000;
    origin = Offset(
      size.width / 2 + scene.shift * (size.width / 2 - 389 * scale),
      size.height * (size.aspectRatio < .68 ? .92 : .965) - 1000 * scale,
    );
  }
  late final double scale;
  late final Offset origin;
  void enter(Canvas c) {
    c.translate(origin.dx, origin.dy);
    c.scale(scale);
  }

  Offset screen(Charm item) => origin + local(item) * scale;
  static Offset local(Charm item) => Offset((item.x - .5) * 760, item.y * 1000);
  Offset fraction(Offset screen) {
    final p = (screen - origin) / scale;
    return Offset(p.dx / 760 + .5, p.dy / 1000);
  }

  static double radius(Charm item) => 38 * item.scale;
  int? hit(List<Charm> items, Offset tap) {
    int? result;
    double best = double.infinity;
    for (int i = items.length - 1; i >= 0; i--) {
      final distance = (screen(items[i]) - tap).distance;
      if (distance <= math.max(22.0, scale * radius(items[i]) * 1.18) &&
          distance < best) {
        best = distance;
        result = i;
      }
    }
    return result;
  }
}

void drawTree(Canvas c, Scene scene) {
  final tone = Color(scene.foliage);
  final deep = blend(tone, ink, .66);
  final shine = blend(tone, ivory, .42);
  final r = math.Random(scene.seed);
  const ground = Rect.fromLTRB(-358, 911, 358, 1002);
  c.save();
  c.translate(0, 960);
  c.scale(1, .18);
  glow(c, Offset.zero, 376, Color(scene.lights.colors.first), .37 * scene.glow);
  c.scale(1, .56);
  glow(c, Offset.zero, ground.width * .5, ink, .89);
  c.restore();
  if (scene.tree == Tree.orbit) {
    c.save();
    c.translate(0, 547);
    c.scale(.16, 1);
    glow(c, Offset.zero, 510, shine, .67);
    c.restore();
    c.drawOval(
      const Rect.fromLTRB(-205, 936, 205, 967),
      pen(fade(shine, .6), 4),
    );
  } else if (scene.tree == Tree.coral) {
    c.drawPath(
      Path()
        ..moveTo(0, 957)
        ..cubicTo(-60, 681, 39, 394, 0, 71),
      pen(tone, 32),
    );
    for (int k = 0; k < 11; k++) {
      final w = r.nextDouble() * 60 + 20;
      final center = Offset(k * 40 - 200.0, 963 + r.nextDouble() * 9);
      c.drawOval(
        Rect.fromCenter(center: center, width: w * 2, height: w * .9),
        radial(center - Offset(9, w * .34), w, [shine, deep, ink]),
      );
    }
  } else if (scene.tree.index < Tree.manor.index) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-37, 738, 37, 966),
        const Radius.circular(12),
      ),
      linear(const Offset(-37, 0), const Offset(37, 0), [
        const Color(0xff533537),
        const Color(0xffa06743),
        const Color(0xff392939),
      ]),
    );
  }
  switch (scene.tree) {
    case Tree.fir:
    case Tree.frost:
      _pine(c, tone, scene.tree == Tree.frost, r);
    case Tree.ribbon:
      // A single strand: back turns first, then gold-edged front turns.
      Offset silk(double turns, double edge) {
        final angle = turns * math.pi * 2;
        final radius = 44 + turns * 45.5;
        return Offset(
          radius * math.sin(angle),
          65 +
              turns * 121 +
              math.cos(angle) * radius * .112 +
              edge * (44 + turns * 9),
        );
      }
      for (final front in [false, true]) {
        for (int turn = 0; turn <= 6; turn++) {
          final start = turn + (front ? -.25 : .25);
          final points = [
            for (int k = 0; k <= 44; k++) math.max(0.0, start + k / 88),
          ];
          final band = Path()
            ..addPolygon([
              for (final v in points) silk(v, 0),
              for (final v in points.reversed) silk(v, 1),
            ], true);
          final w = 44 + turn * 45.5;
          c.drawPath(
            band,
            linear(
              Offset(-w, 0),
              Offset(w, 0),
              front
                  ? [deep, tone, shine, tone, deep]
                  : [tone, deep, blend(deep, ink, .66), deep, tone],
            ),
          );
          for (final edge in [.035, .94]) {
            c.drawPath(
              Path()
                ..addPolygon([for (final v in points) silk(v, edge)], false),
              pen(fade(gold, front ? .89 : .39), front ? 3 : 2),
            );
          }
        }
      }
    case Tree.orbit:
      for (int i = 0; i < 8; i++) {
        final w = 64 + i * 40.0;
        final y = 141 + 104.0 * i;
        c.save();
        c.translate(0, y);
        c.rotate((i.isEven ? 1 : -1) * .18);
        final rect = Rect.fromLTRB(-w, -.245 * w, w, .245 * w);
        c.drawOval(rect, pen(fade(shine, .28), 27));
        c.drawOval(rect, pen(tone, 10));
        c.drawOval(rect, pen(ivory, 2.4));
        final a = i * 4.3;
        final p = Offset(w * math.cos(a), .245 * w * math.sin(a));
        glow(c, p, 61, gold, .7);
        c.drawCircle(
          p,
          9 + 2.1 * i,
          radial(p - const Offset(6, 6), 16 + i * 2.4, [ivory, gold, deep]),
        );
        for (int k = 0; k < 23; k++) {
          final t = k / 23 * math.pi * 2;
          c.drawCircle(
            Offset(w * math.cos(t), w * .245 * math.sin(t)),
            k % 3 == 0 ? 4 : 2,
            fill(shine),
          );
        }
        c.restore();
      }
      for (int i = 0; i < 42; i++) {
        final y = r.nextDouble() * 820 + 100;
        star(
          c,
          Offset((r.nextDouble() - .5) * .69 * y, y),
          r.nextDouble() * 10 + 3,
          ivory,
        );
      }
    case Tree.paper:
    case Tree.crystal:
      final gem = scene.tree == Tree.crystal;
      for (int i = 5; i >= 0; i--) {
        final w = 106 + 51.0 * i;
        final y = 56 + i * 106.0;
        final base = y + 224 + i * 16.0;
        for (final sign in [-1.0, 1.0]) {
          c.save();
          c.scale(sign, 1);
          c.drawPath(
            poly([0, y, w, base - 32, 0, base + 32]),
            linear(
              Offset(0, y),
              Offset(w, base),
              sign == 1 ? [tone, deep] : [shine, tone],
            ),
          );
          c.drawPath(
            poly([0, y, w * .36, base - 54, w, base - 32]),
            fill(fade(sign == 1 ? shine : ivory, gem ? .36 : .17)),
          );
          c.drawPath(
            poly([0, base + 32, w * .36, base - 54, w, base - 32]),
            fill(fade(deep, .59)),
          );
          if (gem) {
            c.drawPath(
              poly([
                w * .2,
                y + 20,
                w * .68,
                y + 81,
                w,
                base - 32,
                w * .36,
                base - 54,
              ]),
              fill(fade(shine, .63)),
            );
            c.drawPath(
              poly([w * .2, y + 20, w * .36, base - 54, 0, base + 32]),
              fill(fade(white, .31)),
            );
            c.drawPath(
              poly([0, y, w, base - 32, 0, base + 32]),
              pen(fade(white, .46), 3),
            );
          } else {
            c.drawLine(
              Offset(0, base + 32),
              Offset(w, base - 32),
              pen(fade(ivory, .6), 3),
            );
          }
          c.restore();
        }
      }
    case Tree.cactus:
      void limb(Path p, double w) {
        c.drawPath(p, pen(deep, w + 6));
        c.drawPath(p, pen(tone, w));
        c.drawPath(p.shift(Offset(-w * .2, 0)), pen(fade(shine, .8), w * .22));
        c.drawPath(p.shift(Offset(w * .22, 0)), pen(fade(deep, .45), w * .22));
        for (final m in p.computeMetrics()) {
          for (double d = 15; d < m.length; d += 54) {
            final t = m.getTangentForOffset(d)!;
            for (final n in [-1, 0, 1]) {
              final at =
                  t.position +
                  Offset(-t.vector.dy, t.vector.dx) * (w * .32 * n);
              star(c, at, 7, ivory, tips: 5);
            }
          }
        }
      }
      for (int i = 0; i < 3; i++) {
        for (final s in [-1.0, 1.0]) {
          final w = s * (127 + i * 85.0 + r.nextDouble() * 17);
          final y = 415 + i * 222.0;
          limb(
            Path()
              ..moveTo(0, y)
              ..cubicTo(w * .86, y, w, y, w, y - 126)
              ..lineTo(w, y - 192 + s * 26),
            82 + i * 10.0,
          );
        }
      }
      limb(
        Path()
          ..moveTo(0, 912)
          ..lineTo(0, 132),
        136,
      );
      for (final p in [
        const Offset(-297, 635),
        const Offset(217, 456),
        const Offset(127, 243),
      ]) {
        c.save();
        c.translate(p.dx, p.dy);
        for (int i = 0; i < 6; i++) {
          c.drawOval(
            const Rect.fromLTRB(-12, -40, 12, 0),
            fill(const Color(0xffff657d)),
          );
          c.rotate(math.pi / 3);
        }
        c.drawCircle(Offset.zero, 11, fill(gold));
        c.restore();
      }
    case Tree.coral:
      for (int i = 0; i < 8; i++) {
        final y = 100 + i * 106.0;
        final w = 48 + i * 42.0;
        for (final sign in [-1.0, 1.0]) {
          c.save();
          c.scale(sign, 1);
          for (int j = 0; j < 3; j++) {
            final dx = w * (.24 + .32 * j + r.nextDouble() * .12);
            final dy = y + r.nextDouble() * 80;
            final p = Path()
              ..moveTo(0, y + 120)
              ..cubicTo(dx * .4, y + 72, dx + 30, y + 154, dx, dy - 42);
            final thickness = 13 + r.nextDouble() * 11;
            c.drawPath(p, pen(deep, thickness + 4));
            c.drawPath(p, pen(tone, thickness));
            c.drawPath(p.shift(const Offset(-3, -2)), pen(shine, 6));
            c.drawCircle(Offset(dx, dy - 42), thickness * .65, fill(shine));
            c.drawPath(
              Path()
                ..moveTo(dx, dy + 26)
                ..quadraticBezierTo(dx + 35, dy + 8, dx + 33, dy - 18),
              pen(tone, 13),
            );
          }
          c.restore();
        }
      }
    case Tree.manor:
      drawManor(c, tone, scene.lights.colors, r);
    case Tree.balloon:
      drawBalloon(c, tone, scene.lights.colors);
    case Tree.stag:
      drawStag(c, tone, r);
    case Tree.candles:
      drawCandelabra(c, tone, r);
  }
  switch (scene.tree) {
    case Tree.orbit || Tree.coral || Tree.manor || Tree.balloon:
      break;
    case Tree.stag:
      // Parcels flank the coat instead of hiding it.
      for (final (dx, i) in [(-74.0, 0), (74.0, 1)]) {
        c.save();
        c.translate(dx, 0);
        _gifts(c, scene.lights.colors, half: i);
        c.restore();
      }
    default:
      _gifts(c, scene.lights.colors);
  }
}

void _pine(Canvas c, Color tone, bool snowy, math.Random r) {
  final dark = blend(tone, const Color(0xff021523), .72);
  final hilite = blend(tone, const Color(0xff84e9bf), .33);
  c.drawPath(
    Path()
      ..moveTo(0, 65)
      ..quadraticBezierTo(-101, 493, -312, 840)
      ..quadraticBezierTo(0, 967, 312, 840)
      ..quadraticBezierTo(96, 493, 0, 65),
    fill(dark),
  );
  // Drooping boughs are built from asymmetric fans, back to front.
  for (int level = 8; level >= 0; level--) {
    final y = 65.0 + level * 80;
    final w = 73.0 + level * 35.0;
    final h = 173 + level * 8.6;
    final body = Path()
      ..moveTo(0, y - 7)
      ..quadraticBezierTo(-w * .34, y + h * .58, -w, y + h * .8)
      ..quadraticBezierTo(0, y + h * 1.24, w, y + h * .8)
      ..quadraticBezierTo(w * .38, y + h * .55, 0, y - 7);
    c.drawPath(body, linear(Offset(0, y), Offset(0, y + h), [tone, dark]));
    for (int fan = 5; fan >= 0; fan--) {
      for (final sign in [-1.0, 1.0]) {
        if (fan == 0 && sign == 1) continue;
        final t = fan / 5;
        final dx =
            sign * (w * t * (.945 + .10 * r.nextDouble()) + 5 * r.nextDouble());
        final bottom = y + h * (1 - .25 * t * t) + r.nextDouble() * 16;
        final begin = Offset(dx * .23, y + 13 + h * (.15 - .05 * t));
        final end = Offset(dx, bottom);
        final control = Offset(dx * .54, bottom - 18 - 54 * r.nextDouble());
        final width = w * .152 + 18;
        final shade = blend(tone, hilite, .16 + r.nextDouble() * .67);
        final leaf = Path()
          ..moveTo(begin.dx, begin.dy)
          ..quadraticBezierTo(
            control.dx - sign * width,
            control.dy + width * .3,
            end.dx - sign * width * .37,
            end.dy + 13,
          )
          ..lineTo(end.dx - sign * width * .32, end.dy - 1)
          ..lineTo(end.dx, end.dy + 7)
          ..quadraticBezierTo(
            control.dx + sign * width * .46,
            control.dy - 23,
            begin.dx,
            begin.dy,
          );
        c.drawPath(leaf, linear(begin, end, [dark, tone, shade]));
        c.drawPath(
          Path()
            ..moveTo(begin.dx, begin.dy)
            ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy),
          pen(fade(hilite, .46), 2.8),
        );
        for (int k = 2; k <= 9; k++) {
          final u = k / 10;
          final center =
              begin * ((1 - u) * (1 - u)) +
              control * (2 * u * (1 - u)) +
              end * (u * u);
          final v = (end - begin);
          final dir = v / v.distance;
          final across = Offset(-dir.dy, dir.dx);
          for (final s in [-1, 1]) {
            final span =
                width * (.16 + .18 * r.nextDouble()) * math.sin(math.pi * u);
            final tip =
                center + dir * (13 + 17 * r.nextDouble()) + across * (s * span);
            final twig = poly([
              center.dx,
              center.dy,
              tip.dx,
              tip.dy,
              center.dx + dir.dx * 18,
              center.dy + dir.dy * 18,
            ]);
            c.drawPath(
              twig,
              fill(fade(s == sign ? dark : hilite, .25 + .5 * r.nextDouble())),
            );
          }
        }
        if (snowy || r.nextDouble() < .42) {
          final snow = Path()
            ..moveTo(dx * .48, bottom - h * .38)
            ..quadraticBezierTo(dx * .84, bottom + 5, dx + sign * 8, bottom - 7)
            ..quadraticBezierTo(
              dx - sign * width * .18,
              bottom + 20,
              dx - sign * width * .52,
              bottom - 2,
            )
            ..quadraticBezierTo(
              dx * .6,
              bottom - 11,
              dx * .48,
              bottom - h * .38,
            );
          c.drawPath(
            snow,
            linear(
              Offset(dx, bottom - 52),
              Offset(dx, bottom + 10),
              snowy
                  ? [const Color(0xff6692af), const Color(0xfff3fcff)]
                  : [fade(tone, .08), fade(const Color(0xffb3dcd9), .7)],
            ),
          );
        }
      }
    }
  }
}

void _gifts(Canvas c, List<int> colors, {int? half}) {
  for (final (i, (x, y, w, h, col)) in [
    (-173.0, 966.0, 106.0, 92.0, const Color(0xffad3741)),
    (-247.0, 978.0, 83.0, 60.0, Color(colors.last)),
    (99.0, 968.0, 118.0, 68.0, Color(colors.first)),
    (196.0, 979.0, 72.0, 95.0, const Color(0xffc4434d)),
  ].indexed) {
    if (half != null && i ~/ 2 != half) continue;
    c.save();
    c.translate(x, y);
    c.save();
    c.scale(1, .16);
    glow(c, Offset.zero, w * .9, ink, .84);
    c.restore();
    c.drawRect(
      Rect.fromLTWH(-w / 2, -h, w, h),
      linear(Offset(-w / 2, 0), Offset(w / 2, 0), [blend(col, ink, .38), col]),
    );
    c.drawPath(
      poly([w * .29, 0, w * .29, -h, w / 2, -h, w / 2, 0]),
      fill(fade(ink, .24)),
    );
    c.drawRect(
      Rect.fromLTWH(-w / 2 - 4, -h, w + 8, h * .22),
      fill(blend(col, white, .12)),
    );
    c.drawRect(Rect.fromLTWH(-w * .14, -h, w * .17, h), fill(ivory));
    for (final s in [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(0, -h)
          ..cubicTo(29 * s, -h - 55, 49 * s, -h - 4, 0, -h),
        pen(gold, 7),
      );
    }
    c.restore();
  }
}

// Where the topper sits. The stag carries its star between the antlers.
Offset crown(Tree tree) => Offset(0, switch (tree) {
  Tree.stag => 262,
  Tree.balloon => 44,
  Tree.candles => 112,
  _ => 63,
});

void drawTop(Canvas c, Topper topper, Color color, [Tree tree = Tree.fir]) {
  if (topper == Topper.none) return;
  c.save();
  final at = crown(tree);
  c.translate(at.dx, at.dy);
  if (tree == Tree.candles) c.scale(.62);
  glow(c, Offset.zero, 158, color, .59);
  switch (topper) {
    case Topper.star:
      for (int i = 0; i < 10; i++) {
        c.rotate(math.pi / 5);
        c.drawLine(
          const Offset(0, -61),
          const Offset(0, -87),
          pen(fade(color, .48), 2),
        );
      }
      jewelStar(c, 62, color);
    case Topper.snow:
      flake(c, 53, ivory);
    case Topper.planet:
    case Topper.moon:
    case Topper.bow:
      final k = switch (topper) {
        Topper.planet => Kind.planet,
        Topper.moon => Kind.moon,
        _ => Kind.bow,
      };
      drawCharm(
        c,
        Charm(k, .5, 0, topper == Topper.bow ? 0xffed465a : color.toARGB32()),
        63,
        hanger: false,
      );
    case Topper.none:
      break;
  }
  c.restore();
}

// Six light strings, each fitted to its centrepiece.
Offset bulb(int row, double t, [Tree tree = Tree.fir]) {
  switch (tree) {
    case Tree.balloon:
      final a = (2 * t - 1) * math.pi / 2;
      final lat = -.98 + row * .37;
      final w = 306 * math.cos(lat);
      return Offset(
        w * math.sin(a),
        350 + 298 * math.sin(lat) + w * .13 * math.cos(a),
      );
    case Tree.stag:
      if (row < 3) {
        // One string climbs an antler, crosses the brow and climbs the other.
        final side = t < .5 ? -1.0 : 1.0;
        final u = (t - .5).abs() * 2;
        final reach = 330 - row * 34.0;
        return Offset(
          side * (18 + reach * math.pow(u, .82)),
          508 - row * 12 - (300 + row * 58) * math.pow(u, 1.9).toDouble(),
        );
      }
      final k = row - 3;
      final w = 128 + k * 47.0;
      return Offset(
        w * (2 * t - 1),
        772 + k * 62 + math.sin(t * math.pi) * (64 + k * 9),
      );
    case Tree.manor:
      final (y, w) = const [
        (236.0, 92.0),
        (318.0, 146.0),
        (430.0, 160.0),
        (512.0, 222.0),
        (640.0, 236.0),
        (722.0, 302.0),
      ][row];
      return Offset(
        w * (2 * t - 1),
        y + (.5 + .5 * math.cos(t * math.pi * (row.isEven ? 4 : 6))) * -17 + 14,
      );
    default:
      final w = 43 + row * 44.5;
      final y = 164 + row * 127.0;
      return Offset(
        w * (2 * t - 1),
        y +
            math.sin(t * math.pi) * (29 + row * 7 + math.sin(row * 3.9) * 11) +
            ((row % 2 == 0 ? 1 : -1) * (t - .5)) * 37,
      );
  }
}

void drawWire(Canvas c, Scene scene) {
  if (scene.garland == Garland.none) return;
  for (int row = 0; row < 6; row++) {
    final p = Path();
    for (int i = 0; i <= 40; i++) {
      final a = bulb(row, i / 40, scene.tree);
      if (i == 0) {
        p.moveTo(a.dx, a.dy);
      } else {
        p.lineTo(a.dx, a.dy);
      }
      if (scene.garland == Garland.pearl && i.isEven) {
        c.drawCircle(a, 3 + row * .72, fill(ivory));
      }
    }
    if (scene.garland == Garland.bow) {
      c.drawPath(p, pen(const Color(0xffa92c44), 14));
      c.drawPath(p, pen(gold, 2.5));
    } else {
      c.drawPath(p, pen(fade(gold, .42), 2.3));
    }
    if (scene.glow > 0) {
      final count = 7 + row * 3;
      for (int i = 0; i < count; i++) {
        final pos = bulb(row, i / (count - 1), scene.tree);
        final color = Color(
          scene.lights.colors[(row + i) % scene.lights.colors.length],
        );
        glow(c, pos, 39, color, .36 * scene.glow);
        c.drawCircle(pos, 4.5, fill(fade(color, .5 + .5 * scene.glow)));
      }
    }
  }
}

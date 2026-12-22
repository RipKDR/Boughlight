import 'dart:math' as math;
import 'dart:ui' hide Scene;

import 'landscape.dart';
import 'ornaments.dart';
import 'scene.dart';
import 'showpieces.dart';
import 'trees.dart';

void baseLayer(Canvas c, Size size, Scene scene) {
  if (!_visible(size)) return;
  landscape(c, size, scene);
  treeLayer(c, size, scene);
}

// Kept apart from the landscape so the two can drift against each other.
void treeLayer(Canvas c, Size size, Scene scene) {
  if (!_visible(size)) return;
  c.save();
  TreeFrame(size, scene).enter(c);
  glow(
    c,
    const Offset(0, 550),
    505,
    Color(scene.lights.colors.first),
    .11 * scene.glow,
  );
  drawTree(c, scene);
  drawWire(c, scene);
  drawTop(c, scene.topper, Color(scene.lights.colors.first), scene.tree);
  c.restore();
}

void keepsakes(Canvas c, Size size, Scene scene, Map<String, Image> photos) {
  if (!_visible(size)) return;
  c.save();
  TreeFrame(size, scene).enter(c);
  for (final item in scene.charms) {
    final p = TreeFrame.local(item);
    final radius = TreeFrame.radius(item);
    c.save();
    c.translate(p.dx, p.dy);
    glow(
      c,
      Offset(3, radius * .32),
      radius * 1.46,
      const Color(0xff010818),
      .68,
    );
    final hangs =
        scene.tree != Tree.orbit &&
        scene.tree != Tree.balloon &&
        scene.tree != Tree.manor &&
        !(scene.tree == Tree.coral && item.kind == Kind.jelly);
    if (hangs) {
      final anchor = Offset(p.dx * -.034, -radius * 1.57);
      c.drawLine(anchor, Offset(0, -radius * .72), pen(fade(gold, .88), 2.3));
      c.drawCircle(anchor, 3.6, fill(ivory));
    }
    drawCharm(c, item, radius, picture: photos[item.image], hanger: hangs);
    c.restore();
  }
  c.restore();
}

// Low-cost overlay. Nothing below rebuilds widgets or regenerates tree geometry.
void atmosphere(Canvas c, Size size, Scene scene, double seconds) {
  if (!_visible(size)) return;
  final t = seconds * scene.speed;
  final light = scene.lights.colors;
  if (scene.glow > 0) {
    c.save();
    TreeFrame(size, scene).enter(c);
    if (scene.garland != Garland.none) {
      for (int row = 0; row < 6; row++) {
        final count = 7 + row * 3;
        for (int i = 0; i < count; i++) {
          final col = Color(light[(row + i) % light.length]);
          final a = bulb(row, i / (count - 1), scene.tree);
          final phase = i * 2.23 + row * 5.28 + t * (2 + row * .42);
          final power = scene.glow * (.72 + .28 * math.sin(phase));
          glow(c, a, 11 + power * 14, col, power * .92);
          c.drawCircle(a, 3.2 + power * 2.1, fill(fade(ivory, power)));
          if (power > .84) {
            star(c, a, (power - .84) * 114, ivory, inner: .13);
          }
        }
      }
    }
    for (final line in scene.trails) {
      if (line.length > 1) {
        c.drawPath(
          Path()..addPolygon(line, false),
          pen(fade(gold, .67 * scene.glow), 2.7),
        );
      }
      for (final (index, p) in line.indexed) {
        final color = Color(light[index % light.length]);
        final shine =
            (.74 + .26 * math.cos(index * .52 - t * 3.4)) * scene.glow;
        glow(c, p, 31, color, shine);
        c.drawCircle(p, 7.8, fill(fade(color, .47 + .53 * shine)));
        c.drawCircle(p, 4.6, fill(fade(white, shine)));
        if (shine > .83) star(c, p, 15, ivory, inner: .11);
      }
    }
    if (scene.tree == Tree.candles) {
      for (final (i, at) in wicks.indexed) {
        final p = .5 + .5 * math.sin(t * (5.2 + i % 5 * .7) + i * 2.4);
        glow(c, at, 52 + p * 22, const Color(0xffffb75a), .4 * scene.glow);
        flame(c, at, .96 + p * .2);
      }
    } else if (scene.tree == Tree.balloon) {
      final p = .5 + .5 * math.sin(t * 2.6) * math.sin(t * 1.1 + 1);
      glow(
        c,
        const Offset(0, 742),
        70 + p * 74,
        const Color(0xffffa03c),
        .72 * scene.glow,
      );
    }
    if (scene.topper != Topper.none) {
      final crest = crown(scene.tree);
      final p = .5 + .5 * math.sin(t * 2.1);
      glow(c, crest, 85 + p * 44, Color(light.first), scene.glow * .31);
      star(c, crest, 15 + p * 24, fade(white, scene.glow * .77), inner: .13);
    }
    c.restore();
  }
  if (scene.weather == Weather.clear || scene.amount == 0) return;
  final w = 1000 * size.width / size.height;
  final r = math.Random(scene.seed + 3);
  final count = (scene.amount * math.min(420.0, 100 + w * .23)).round();
  c.save();
  c.scale(size.height / 1000);
  for (int i = 0; i < count; i++) {
    final depth = r.nextDouble();
    final x = r.nextDouble() * w;
    final y = r.nextDouble() * 1100;
    final speed = 18 + depth * 57;
    final drift = math.sin(i * 1.3 + t * (.41 + depth * .27)) * 32;
    final radius = 1.1 + depth * depth * 4.2;
    final p = Offset(
      (x + drift + t * 6) % (w + 24) - 12,
      (y + t * speed) % 1070 - 35,
    );
    final a = .32 + .49 * depth;
    switch (scene.weather) {
      case Weather.snow:
        if (i % 14 == 0) {
          glow(c, p, radius * 3, white, .35);
        }
        if (i % 21 == 0) {
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(t * .48 + i);
          flake(c, radius * 1.65, fade(white, a));
          c.restore();
        } else {
          c.drawCircle(p, radius * .71, fill(fade(white, a)));
        }
      case Weather.petals:
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(t * 1.4 * i.sign + i);
        c.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: radius * 3,
            height: radius * (.4 + math.sin(i + t).abs()),
          ),
          fill(fade(const Color(0xffffc1be), a)),
        );
        c.restore();
      case Weather.spark:
        final point = Offset(x + drift, (y - t * speed * .36) % 1060 - 30);
        final b = .55 + .44 * math.sin(t * 1.8 + i * 1.93);
        glow(c, point, radius * 4, gold, b * .46);
        c.drawCircle(point, radius * .61, fill(fade(gold, b)));
      case Weather.bubbles:
        final point = Offset(x + drift, (y - t * speed) % 1090 - 45);
        c.drawCircle(point, radius * 2.6, pen(fade(white, a * .6), 1.2));
        c.drawCircle(
          point - Offset(radius, radius),
          radius * .5,
          fill(fade(white, a)),
        );
      case Weather.stars:
        if (i % 23 == 0) {
          final f = (t * .15 + depth * 9) % 1;
          final point = Offset(x + w * .6 - f * w * 1.6, -100 + f * 1100);
          final start = point + const Offset(78, -87);
          c.drawLine(
            start,
            point,
            linear(start, point, [fade(white, 0), fade(ivory, .9)])
              ..strokeWidth = 2.3,
          );
          glow(c, point, 12, ivory, .69);
        } else {
          star(
            c,
            Offset(x, y),
            radius * 1.34,
            fade(white, .48 + .39 * math.sin(t * 1.5 + i)),
            inner: .2,
          );
        }
      case Weather.clear:
        break;
    }
  }
  c.restore();
}

bool _visible(Size size) =>
    size.width.isFinite &&
    size.height.isFinite &&
    size.width > 0 &&
    size.height > 0;
void paintScene(
  Canvas c,
  Size size,
  Scene scene,
  Map<String, Image> images, {
  double seconds = 0,
}) {
  if (!_visible(size)) return;
  c.save();
  c.clipRect(Offset.zero & size);
  baseLayer(c, size, scene);
  keepsakes(c, size, scene, images);
  atmosphere(c, size, scene, seconds);
  c.restore();
}

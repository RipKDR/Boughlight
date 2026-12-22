import 'dart:math' as math;
import 'dart:ui' hide Scene;

import 'ornaments.dart';
import 'scene.dart';

// Centrepieces that are not trees. Same local space as trees.dart:
// 760 by 1,000 with the centreline at x=0 and the ground near y=966.

const _bread = Color(0xffb9693a),
    _crust = Color(0xff7c3f2a),
    _icing = Color(0xfffff6e6);

// A limb that thins along its length: antlers, candelabra arms, branches.
void taper(Canvas c, Path path, double from, double to, Paint paint) {
  for (final m in path.computeMetrics()) {
    final left = <Offset>[], right = <Offset>[];
    const steps = 30;
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final at = m.getTangentForOffset(m.length * t);
      if (at == null) continue;
      final w = (from + (to - from) * t) / 2;
      final n = Offset(-at.vector.dy, at.vector.dx) * w;
      left.add(at.position + n);
      right.add(at.position - n);
    }
    c.drawPath(Path()..addPolygon([...left, ...right.reversed], true), paint);
    c.drawCircle((left.first + right.first) / 2, from / 2, paint);
    c.drawCircle((left.last + right.last) / 2, to / 2, paint);
  }
}

void _mirror(Canvas c, void Function(double side) draw) {
  for (final side in [-1.0, 1.0]) {
    c.save();
    c.scale(side, 1);
    draw(side);
    c.restore();
  }
}

// ---------------------------------------------------------------- Sugar house

void drawManor(Canvas c, Color tone, List<int> lights, math.Random r) {
  // Wider storeys first, so every roof overhangs the wall below it.
  const floors = [
    (wall: 236.0, top: 700.0, foot: 958.0),
    (wall: 164.0, top: 492.0, foot: 606.0),
    (wall: 92.0, top: 300.0, foot: 402.0),
  ];
  const roofs = [
    (from: 190.0, to: 300.0, top: 588.0, foot: 712.0),
    (from: 112.0, to: 220.0, top: 386.0, foot: 504.0),
    (from: 3.0, to: 146.0, top: 74.0, foot: 312.0),
  ];
  for (int i = 0; i < 3; i++) {
    final f = floors[i], roof = roofs[i];
    final wall = Rect.fromLTRB(-f.wall, f.top - 30, f.wall, f.foot);
    c.drawRect(
      wall,
      linear(wall.topLeft, wall.topRight, [
        blend(_crust, ink, .18),
        _bread,
        const Color(0xffcf8148),
        _bread,
        blend(_crust, ink, .3),
      ]),
    );
    // Crumb and a soft shadow under the eaves.
    for (int k = 0; k < 46 - i * 12; k++) {
      c.drawCircle(
        Offset(
          (r.nextDouble() * 2 - 1) * (f.wall - 6),
          f.top + r.nextDouble() * (f.foot - f.top),
        ),
        1 + r.nextDouble() * 2.3,
        fill(fade(k.isEven ? _crust : const Color(0xffe6a468), .5)),
      );
    }
    c.drawRect(
      Rect.fromLTRB(-f.wall, f.top, f.wall, f.top + 46),
      linear(Offset(0, f.top), Offset(0, f.top + 46), [
        fade(ink, .6),
        fade(ink, 0),
      ]),
    );
    // Piped edge and candy-cane corner posts.
    for (final side in [-1.0, 1.0]) {
      final x = side * (f.wall - 6);
      c.drawLine(Offset(x, f.top), Offset(x, f.foot - 4), pen(_crust, 21));
      c.drawLine(Offset(x, f.top), Offset(x, f.foot - 4), pen(_icing, 16));
      c.save();
      c.clipRect(Rect.fromLTRB(x - 8, f.top, x + 8, f.foot + 3));
      for (double y = f.top - 10; y < f.foot + 20; y += 25) {
        c.drawLine(
          Offset(x - 14, y + 9),
          Offset(x + 14, y - 9),
          pen(const Color(0xffd13c50), 9),
        );
      }
      c.restore();
    }
    if (i == 0) {
      _candyDoor(c, tone, lights);
      _mirror(c, (_) {
        _sugarWindow(c, const Offset(148, 842), 66, 96, tone);
      });
    } else if (i == 1) {
      _mirror(c, (_) => _sugarWindow(c, const Offset(96, 562), 46, 62, tone));
      _sugarWindow(c, const Offset(0, 558), 56, 74, tone);
    } else {
      glow(c, const Offset(0, 358), 92, gold, .55);
      c.drawCircle(const Offset(0, 358), 32, fill(_icing));
      c.drawCircle(
        const Offset(0, 358),
        25,
        radial(const Offset(0, 364), 32, [
          white,
          gold,
          const Color(0xfff08f35),
        ]),
      );
      c.drawLine(const Offset(-25, 358), const Offset(25, 358), pen(_icing, 5));
      c.drawLine(const Offset(0, 333), const Offset(0, 383), pen(_icing, 5));
    }
    _sugarRoof(c, roof.from, roof.to, roof.top, roof.foot, tone, r);
  }
  // Gumdrop hedge along the base, frosted ground line.
  for (int i = 0; i < 9; i++) {
    final x = -300 + i * 75.0;
    if (x.abs() < 40) continue;
    final color = Color(lights[i % lights.length]);
    final g = Path()
      ..moveTo(x - 27, 966)
      ..cubicTo(x - 28, 905, x + 28, 905, x + 27, 966)
      ..close();
    c.drawPath(
      g,
      radial(Offset(x - 9, 930), 46, [
        blend(color, white, .65),
        color,
        blend(color, ink, .4),
      ]),
    );
    for (int k = 0; k < 9; k++) {
      c.drawCircle(
        Offset(x - 17 + r.nextDouble() * 34, 929 + r.nextDouble() * 31),
        1.6,
        fill(fade(white, .8)),
      );
    }
  }
}

void _sugarRoof(
  Canvas c,
  double from,
  double to,
  double top,
  double foot,
  Color tone,
  math.Random r,
) {
  final deep = blend(tone, const Color(0xff5a1f3c), .42),
      shine = blend(tone, white, .42);
  final h = foot - top;
  double half(double t) => from + (to - from) * (t * .55 + t * t * .45);
  final body = Path()..moveTo(-from, top);
  for (int i = 0; i <= 16; i++) {
    body.lineTo(half(i / 16), top + h * i / 16);
  }
  for (int i = 16; i >= 0; i--) {
    body.lineTo(-half(i / 16), top + h * i / 16);
  }
  body.close();
  c.drawPath(
    body,
    linear(Offset(-to, 0), Offset(to, 0), [deep, tone, shine, tone, deep]),
  );
  // Scalloped sugar tiles, each row offset by half a tile.
  c.save();
  c.clipPath(body);
  final rows = (h / 27).round();
  for (int row = rows; row >= 0; row--) {
    final y = top + row * h / rows;
    for (double x = -to - 40 + (row.isEven ? 0 : 17); x < to + 40; x += 34) {
      final light = (1 - (x / to).abs()).clamp(0.0, 1.0);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 35, height: 48),
        fill(
          light < .5
              ? blend(deep, tone, .3 + light * 1.4)
              : blend(tone, shine, (light - .5) * 1.1 + r.nextDouble() * .16),
        ),
      );
      c.drawArc(
        Rect.fromCenter(center: Offset(x, y), width: 35, height: 48),
        .3,
        math.pi - .6,
        false,
        pen(fade(deep, .62), 2.6),
      );
    }
  }
  c.restore();
  // Royal icing: a snow cap that drips over the eave.
  final ice = Path()..moveTo(-to - 9, foot - 13);
  final n = math.max(6, (to / 19).round() * 2);
  final step = (to * 2 + 18) / n;
  ice.quadraticBezierTo(0, foot - 26, to + 9, foot - 13);
  for (int i = n; i > 0; i--) {
    final x = -to - 9 + i * step;
    final drop = 13 + r.nextDouble() * 24;
    ice.cubicTo(
      x + 2,
      foot + drop * 1.35,
      x - step - 2,
      foot + drop * 1.35,
      x - step,
      foot - 1,
    );
  }
  ice.close();
  c.drawPath(ice.shift(const Offset(0, 7)), fill(fade(ink, .28)));
  c.drawPath(
    ice,
    linear(Offset(0, foot - 22), Offset(0, foot + 34), [
      white,
      _icing,
      const Color(0xffdcc9d2),
    ]),
  );
  for (int i = 0; i < n; i += 2) {
    final x = -to + 6 + i * (to * 2 - 12) / (n - 1);
    c.drawCircle(
      Offset(x, foot - 11),
      6.5,
      radial(Offset(x - 2, foot - 13), 9, [
        white,
        i % 4 == 0 ? const Color(0xffe0485f) : gold,
      ]),
    );
  }
  if (from < 20) return;
  c.drawLine(Offset(-from, top + 3), Offset(from, top + 3), pen(_icing, 11));
}

void _sugarWindow(Canvas c, Offset at, double w, double h, Color tone) {
  c.save();
  c.translate(at.dx, at.dy);
  glow(c, Offset.zero, h * 1.15, gold, .5);
  Path arch(double grow) => Path()
    ..moveTo(-w / 2 - grow, h / 2 + grow)
    ..lineTo(-w / 2 - grow, -h * .12)
    ..cubicTo(
      -w / 2 - grow,
      -h * .62 - grow,
      w / 2 + grow,
      -h * .62 - grow,
      w / 2 + grow,
      -h * .12,
    )
    ..lineTo(w / 2 + grow, h / 2 + grow)
    ..close();
  c.drawPath(arch(8), fill(_icing));
  c.drawPath(
    arch(0),
    radial(Offset(0, h * .24), h, [
      white,
      gold,
      const Color(0xffec7c30),
      const Color(0xff9c3b2c),
    ]),
  );
  c.drawLine(Offset(0, -h * .47), Offset(0, h / 2), pen(_icing, 5));
  c.drawLine(Offset(-w / 2, 0), Offset(w / 2, 0), pen(_icing, 5));
  c.drawLine(
    Offset(-w / 2 - 10, h / 2 + 9),
    Offset(w / 2 + 10, h / 2 + 9),
    pen(_icing, 13),
  );
  for (final x in [-.32, 0.0, .32]) {
    c.drawCircle(
      Offset(x * w, h / 2 + 4),
      7,
      fill(x == 0 ? const Color(0xffe0485f) : tone),
    );
  }
  c.restore();
}

void _candyDoor(Canvas c, Color tone, List<int> lights) {
  glow(c, const Offset(0, 850), 160, gold, .4);
  Path arch(double g) => Path()
    ..moveTo(-52 - g, 966)
    ..lineTo(-52 - g, 838)
    ..cubicTo(-52 - g, 752 - g, 52 + g, 752 - g, 52 + g, 838)
    ..lineTo(52 + g, 966)
    ..close();
  c.drawPath(arch(16), fill(_icing));
  for (int i = 0; i <= 12; i++) {
    final a = math.pi + i / 12 * math.pi;
    final p = i == 0 || i == 12
        ? Offset(i == 0 ? -61 : 61, 868)
        : Offset(math.cos(a) * 60, 836 + math.sin(a) * 62);
    c.drawCircle(p, 7, fill(Color(lights[i % lights.length])));
  }
  c.drawPath(
    arch(0),
    linear(const Offset(-52, 0), const Offset(52, 0), [
      blend(tone, ink, .55),
      tone,
      blend(tone, ink, .4),
    ]),
  );
  c.drawPath(arch(-10), pen(fade(ivory, .55), 3));
  c.drawCircle(const Offset(0, 846), 25, pen(const Color(0xff2f7a55), 12));
  for (int i = 0; i < 6; i++) {
    c.drawCircle(
      const Offset(0, 846) + Offset.fromDirection(i * math.pi / 3, 25),
      3.6,
      fill(const Color(0xffe0485f)),
    );
  }
  c.drawCircle(const Offset(34, 902), 6, fill(gold));
  c.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTRB(-76, 955, 76, 975),
      const Radius.circular(8),
    ),
    fill(_icing),
  );
}

// -------------------------------------------------------------- Night balloon

double _skin(double y) {
  if (y < 350) {
    final k = (350 - y) / 300;
    return 312 * math.sqrt(math.max(0, 1 - k * k));
  }
  return 46 + 266 * math.cos(((y - 350) / 350).clamp(0, 1) * math.pi / 2);
}

Offset _onSkin(double angle, double y) {
  final w = _skin(y);
  return Offset(w * math.sin(angle), y + w * .085 * math.cos(angle));
}

void drawBalloon(Canvas c, Color tone, List<int> lights) {
  final deep = blend(tone, ink, .56), shine = blend(tone, ivory, .5);
  // Rigging runs behind the basket and in front of nothing.
  for (final x in [-1.0, -.36, .36, 1.0]) {
    c.drawLine(
      Offset(44 * x, 700),
      Offset(70 * x, 812),
      pen(fade(gold, .8), 3),
    );
  }
  const gores = 9;
  final silhouette = Path()..moveTo(-46, 700);
  for (double y = 700; y >= 50; y -= 10) {
    silhouette.lineTo(-_skin(y), y);
  }
  for (double y = 50; y <= 700; y += 10) {
    silhouette.lineTo(_skin(y), y);
  }
  for (double a = 1.57; a >= -1.57; a -= .2) {
    final p = _onSkin(a, 700);
    silhouette.lineTo(p.dx, p.dy);
  }
  silhouette.close();
  c.drawPath(silhouette, fill(deep));
  for (int i = 0; i < gores; i++) {
    final a = -math.pi / 2 + math.pi * i / gores;
    final b = a + math.pi / gores;
    final panel = <Offset>[
      for (double y = 50; y <= 700; y += 13) _onSkin(a, y),
      for (double y = 700; y >= 50; y -= 13) _onSkin(b, y),
    ];
    final cloth = i.isEven ? tone : const Color(0xfff3e2c2);
    c.drawPath(Path()..addPolygon(panel, true), fill(cloth));
    // Each gore bellies out: dark seam, bright crest.
    final m = (a + b) / 2;
    c.drawPath(
      Path()..addPolygon([
        for (double y = 50; y <= 700; y += 13) _onSkin(m + .06, y),
        for (double y = 700; y >= 50; y -= 13) _onSkin(b, y),
      ], true),
      fill(fade(ink, .1)),
    );
    c.drawPath(
      Path()..addPolygon([
        for (double y = 84; y <= 640; y += 13) _onSkin(m, y),
      ], false),
      pen(fade(white, .15), 9),
    );
    c.drawPath(
      Path()..addPolygon([
        for (double y = 50; y <= 700; y += 13) _onSkin(a, y),
      ], false),
      pen(fade(gold, .62), 2.4),
    );
  }
  Path belt(double top, double foot) => Path()
    ..addPolygon([
      for (double a = -1.571; a <= 1.58; a += .1) _onSkin(a, top),
      for (double a = 1.571; a >= -1.58; a -= .1) _onSkin(a, foot),
    ], true);
  // A painted frieze, Montgolfier style.
  c.drawPath(belt(300, 402), fill(blend(deep, ink, .3)));
  for (final y in [300.0, 402.0]) {
    c.drawPath(
      Path()..addPolygon([
        for (double a = -1.571; a <= 1.58; a += .1) _onSkin(a, y),
      ], false),
      pen(gold, 6),
    );
  }
  for (int i = 0; i < 9; i++) {
    final a = -math.pi / 2 + math.pi * (i + .5) / 9;
    final p = _onSkin(a, 351);
    c.save();
    c.translate(p.dx, p.dy);
    c.scale(math.max(.2, math.cos(a)), 1);
    if (i.isEven) {
      jewelStar(c, 28, gold);
    } else {
      c.drawPath(poly([0, -28, 20, 0, 0, 28, -20, 0]), fill(shine));
      c.drawPath(poly([0, -15, 10, 0, 0, 15, -10, 0]), fill(deep));
    }
    c.restore();
  }
  // Bunting swags under the frieze.
  for (int i = 0; i < 9; i++) {
    final a = -math.pi / 2 + math.pi * i / 9, b = a + math.pi / 9;
    final from = _onSkin(a, 408), to = _onSkin(b, 408);
    final low = _onSkin((a + b) / 2, 498);
    c.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(low.dx, low.dy, to.dx, to.dy)
        ..close(),
      fill(i.isEven ? const Color(0xfff7e8cb) : tone),
    );
    c.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(low.dx, low.dy, to.dx, to.dy),
      pen(gold, 4),
    );
    c.drawCircle(from, 6, fill(gold));
  }
  // Light rolls off the round, then the burner glows up the throat.
  c.save();
  c.clipPath(silhouette);
  c.drawPath(
    silhouette,
    Paint()
      ..shader = Gradient.radial(
        const Offset(-86, 236),
        470,
        [fade(white, .3), fade(white, 0), fade(ink, .5)],
        [0, .42, 1],
      ),
  );
  c.save();
  c.scale(1, 1.5);
  glow(c, const Offset(0, 470), 205, const Color(0xffffb54d), .74);
  c.restore();
  c.restore();
  for (double a = -1.4; a <= 1.4; a += .35) {
    final p = _onSkin(a, 700);
    c.drawLine(p, p + const Offset(0, 19), pen(tone, 15));
  }
  glow(c, const Offset(0, 752), 78, const Color(0xffff9d3a), .85);
  c.drawPath(
    Path()
      ..moveTo(0, 706)
      ..cubicTo(28, 752, 17, 786, 0, 788)
      ..cubicTo(-17, 786, -28, 752, 0, 706),
    linear(const Offset(0, 706), const Offset(0, 788), [
      const Color(0xffffe8ab),
      gold,
      const Color(0xffff7a35),
    ]),
  );
  // Wicker basket, packed for the long haul.
  for (final (x, h, color) in [
    (-37.0, 48.0, const Color(0xffb8323f)),
    (4.0, 66.0, Color(lights.first)),
    (43.0, 42.0, const Color(0xff2f7a68)),
  ]) {
    c.drawRect(
      Rect.fromLTWH(x - 20, 826 - h, 40, h),
      linear(Offset(x - 20, 0), Offset(x + 20, 0), [
        blend(color, ink, .35),
        color,
      ]),
    );
    c.drawRect(Rect.fromLTWH(x - 4, 826 - h, 8, h), fill(ivory));
    for (final s in [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(x, 826 - h)
          ..cubicTo(x + 15 * s, 797 - h, x + 27 * s, 822 - h, x, 826 - h),
        pen(gold, 5),
      );
    }
  }
  final basket = Path()
    ..moveTo(-79, 814)
    ..lineTo(79, 814)
    ..quadraticBezierTo(72, 886, 58, 914)
    ..quadraticBezierTo(0, 928, -58, 914)
    ..quadraticBezierTo(-72, 886, -79, 814)
    ..close();
  c.drawPath(
    basket,
    linear(const Offset(-79, 0), const Offset(79, 0), [
      const Color(0xff5c3222),
      const Color(0xffc3834a),
      const Color(0xff6d3c27),
    ]),
  );
  c.save();
  c.clipPath(basket);
  for (double y = 822; y < 925; y += 13) {
    for (double x = -84 + ((y ~/ 13).isEven ? 0 : 11); x < 90; x += 22) {
      c.drawLine(
        Offset(x, y),
        Offset(x + 13, y + 3),
        pen(fade(const Color(0xffe9b478), .62), 5),
      );
    }
  }
  c.restore();
  for (int i = 0; i < 27; i++) {
    final x = -84 + i * 6.5;
    c.drawLine(
      Offset(x, 817),
      Offset(x + (i.isEven ? 9 : -8), 803 + (i % 3) * 13),
      pen(blend(const Color(0xff1e6757), ivory, i.isEven ? .06 : .24), 6),
    );
  }
  for (final x in [-58.0, -19.0, 21.0, 60.0]) {
    c.drawCircle(Offset(x, 818), 6, fill(const Color(0xffe0485f)));
  }
  for (final x in [-83.0, 83.0]) {
    c.drawLine(Offset(x, 822), Offset(x, 852), pen(gold, 3));
    c.drawOval(
      Rect.fromCenter(center: Offset(x, 868), width: 23, height: 36),
      linear(Offset(x - 12, 0), Offset(x + 12, 0), [shine, tone, deep]),
    );
  }
}

// ------------------------------------------------------------- Evergreen stag

Path antlerBeam() => Path()
  ..moveTo(30, 520)
  ..cubicTo(44, 418, 128, 470, 214, 392)
  ..cubicTo(292, 322, 322, 214, 262, 96);

void drawStag(Canvas c, Color tone, math.Random r) {
  final deep = blend(tone, ink, .66), shine = blend(tone, ivory, .36);
  const horn = Color(0xffe9cfa0), hornDark = Color(0xff8b5c3b);
  _mirror(c, (_) {
    final beam = antlerBeam();
    final tines = [
      (_curve(52, 466, 36, 408, 74, 356), 21.0),
      (_curve(124, 440, 96, 360, 122, 262), 23.0),
      (_curve(204, 398, 178, 312, 196, 192), 24.0),
      (_curve(268, 326, 338, 318, 366, 240), 21.0),
      (_curve(292, 226, 352, 196, 352, 122), 17.0),
      (_curve(290, 186, 250, 146, 206, 132), 13.0),
    ];
    for (final (back, color, extra) in [
      (true, blend(hornDark, ink, .45), 9.0),
      (false, horn, 0.0),
    ]) {
      final shader = back
          ? fill(color)
          : linear(const Offset(40, 520), const Offset(300, 110), [
              hornDark,
              const Color(0xffcf9f68),
              horn,
              ivory,
            ]);
      for (final (tine, w) in tines) {
        taper(c, tine, w + extra, 3 + extra, shader);
      }
      taper(c, beam, 39 + extra, 8 + extra, shader);
    }
    for (final (tine, w) in tines) {
      taper(
        c,
        tine.shift(Offset(-w * .16, 0)),
        w * .26,
        1,
        fill(fade(white, .42)),
      );
    }
    taper(c, beam.shift(const Offset(-5, -5)), 9, 2, fill(fade(white, .4)));
    // Moss and berries have settled in the forks.
    for (final p in [
      const Offset(52, 470),
      const Offset(126, 444),
      const Offset(207, 398),
      const Offset(272, 326),
    ]) {
      for (int i = 0; i < 9; i++) {
        final end = p + Offset.fromDirection(-3.3 + i * .46, 19 + (i % 3) * 7);
        taper(
          c,
          Path()
            ..moveTo(p.dx, p.dy)
            ..lineTo(end.dx, end.dy),
          10,
          2,
          fill(blend(tone, i.isEven ? ivory : ink, .18)),
        );
      }
      c.drawCircle(p + const Offset(-5, 1), 6, fill(const Color(0xffd13c50)));
      c.drawCircle(p + const Offset(8, 4), 5, fill(const Color(0xffb02b40)));
    }
  });
  // The coat is the forest: overlapping boughs from the ground to the throat.
  final chest = Path()
    ..moveTo(-74, 660)
    ..cubicTo(-150, 744, -226, 850, -262, 970)
    ..lineTo(262, 970)
    ..cubicTo(226, 850, 150, 744, 74, 660)
    ..close();
  c.drawPath(
    chest,
    linear(const Offset(0, 640), const Offset(0, 970), [
      deep,
      blend(deep, ink, .4),
    ]),
  );
  for (int row = 8; row >= 0; row--) {
    final y = 676 + row * 31.0;
    final half = 58 + row * 24.0;
    final n = 5 + row;
    for (int i = 0; i < n; i++) {
      final u = n == 1 ? 0.0 : i / (n - 1) * 2 - 1;
      final x = u * half + (r.nextDouble() - .5) * 9;
      final len = 72 + r.nextDouble() * 24;
      final lean = u * .5 + (r.nextDouble() - .5) * .14;
      final shade = blend(
        deep,
        blend(tone, shine, .35),
        (.32 + (1 - u.abs()) * .4 + r.nextDouble() * .26).clamp(0, 1),
      );
      _bough(c, Offset(x, y - 34), len, lean, shade, blend(shade, ivory, .3));
    }
  }
  // Ears sit behind the brow.
  _mirror(c, (_) {
    final ear = Path()
      ..moveTo(47, 540)
      ..cubicTo(92, 470, 162, 474, 196, 504)
      ..cubicTo(178, 566, 110, 590, 54, 580)
      ..close();
    c.drawPath(ear, fill(const Color(0xff5a3223)));
    c.drawPath(
      Path()
        ..moveTo(66, 548)
        ..cubicTo(104, 498, 150, 494, 178, 509)
        ..cubicTo(160, 548, 112, 566, 66, 562)
        ..close(),
      linear(const Offset(60, 0), const Offset(180, 0), [
        const Color(0xff8a4f3c),
        const Color(0xffe8b594),
      ]),
    );
  });
  final head = Path()
    ..moveTo(0, 492)
    ..cubicTo(52, 490, 82, 530, 74, 590)
    ..cubicTo(68, 634, 54, 664, 46, 706)
    ..cubicTo(42, 752, 24, 772, 0, 772)
    ..cubicTo(-24, 772, -42, 752, -46, 706)
    ..cubicTo(-54, 664, -68, 634, -74, 590)
    ..cubicTo(-82, 530, -52, 490, 0, 492)
    ..close();
  c.drawPath(
    head.shift(const Offset(0, 9)),
    fill(fade(const Color(0xff07141a), .5)),
  );
  c.drawPath(
    head,
    linear(const Offset(-78, 520), const Offset(78, 600), [
      const Color(0xffc68450),
      const Color(0xffa8653c),
      const Color(0xff6b3d29),
    ]),
  );
  // Facets keep it kin to the prism and origami trees.
  c.drawPath(
    poly([0, 492, 34, 566, 24, 690, 0, 716, -24, 690, -34, 566]),
    linear(const Offset(0, 492), const Offset(0, 716), [
      const Color(0xffe2a568),
      const Color(0xffc07c4a),
    ]),
  );
  c.drawPath(poly([0, 492, 34, 566, 0, 610]), fill(fade(white, .12)));
  c.drawPath(
    Path()
      ..moveTo(-45, 700)
      ..cubicTo(-28, 676, 28, 676, 45, 700)
      ..cubicTo(46, 752, 24, 772, 0, 772)
      ..cubicTo(-24, 772, -46, 752, -45, 700),
    linear(const Offset(0, 684), const Offset(0, 772), [
      const Color(0xfff6dfb9),
      const Color(0xffcfa277),
    ]),
  );
  c.drawPath(
    Path()
      ..moveTo(-26, 698)
      ..cubicTo(-16, 684, 16, 684, 26, 698)
      ..cubicTo(24, 722, 8, 730, 0, 732)
      ..cubicTo(-8, 730, -24, 722, -26, 698),
    fill(const Color(0xff2a1a1c)),
  );
  c.drawOval(const Rect.fromLTRB(-13, 694, 5, 702), fill(fade(white, .4)));
  c.drawPath(
    Path()
      ..moveTo(0, 732)
      ..lineTo(0, 744)
      ..moveTo(-17, 750)
      ..quadraticBezierTo(0, 740, 17, 750),
    pen(const Color(0xff5a3223), 3.4),
  );
  _mirror(c, (side) {
    c.drawPath(
      Path()
        ..moveTo(34, 590)
        ..cubicTo(42, 570, 66, 570, 70, 588)
        ..cubicTo(62, 604, 42, 606, 34, 590),
      fill(const Color(0xff1b1318)),
    );
    c.drawCircle(Offset(side > 0 ? 49 : 56, 583), 4.4, fill(white));
    c.drawPath(
      Path()
        ..moveTo(32, 578)
        ..quadraticBezierTo(50, 560, 74, 574),
      pen(const Color(0xff5a3223), 5),
    );
  });
  for (final (x, y, s) in [
    (0.0, 535.0, 5.0),
    (-13.0, 551.0, 3.6),
    (13.0, 551.0, 3.6),
    (0.0, 566.0, 3.4),
  ]) {
    c.drawCircle(Offset(x, y), s, fill(fade(ivory, .85)));
  }
  // Ribbon and brass bell at the throat.
  c.drawPath(
    Path()
      ..moveTo(-104, 776)
      ..cubicTo(-60, 826, 60, 826, 104, 776),
    pen(const Color(0xff7d2230), 25),
  );
  c.drawPath(
    Path()
      ..moveTo(-104, 772)
      ..cubicTo(-60, 821, 60, 821, 104, 772),
    pen(const Color(0xffc33a49), 17),
  );
  c.save();
  c.translate(0, 846);
  drawCharm(c, const Charm(Kind.bell, 0, 0, 0xffffc258), 36, hanger: false);
  c.restore();
}

Path _curve(double a, double b, double x, double y, double p, double q) =>
    Path()
      ..moveTo(a, b)
      ..quadraticBezierTo(x, y, p, q);

void _bough(
  Canvas c,
  Offset at,
  double len,
  double lean,
  Color color,
  Color rib,
) {
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(-lean);
  final leaf = Path()..moveTo(-9, 0);
  const n = 5;
  for (int i = 0; i < n; i++) {
    final t = (i + 1) / n;
    final w = len * .27 * math.sin(math.pi * (.2 + t * .62));
    leaf
      ..lineTo(-w, len * t * .92)
      ..lineTo(-w * .55, len * t * .88);
  }
  leaf.lineTo(0, len * 1.08);
  for (int i = n - 1; i >= 0; i--) {
    final t = (i + 1) / n;
    final w = len * .27 * math.sin(math.pi * (.2 + t * .62));
    leaf
      ..lineTo(w * .55, len * t * .88)
      ..lineTo(w, len * t * .92);
  }
  leaf
    ..lineTo(9, 0)
    ..close();
  c.drawPath(leaf.shift(const Offset(3, 6)), fill(fade(ink, .3)));
  c.drawPath(leaf, fill(color));
  c.drawLine(Offset.zero, Offset(0, len * .92), pen(fade(rib, .7), 2.4));
  for (int i = 1; i < 5; i++) {
    final y = len * i * .18;
    for (final s in [-1, 1]) {
      c.drawLine(
        Offset(0, y),
        Offset(s * len * .13, y + len * .12),
        pen(fade(rib, .42), 1.8),
      );
    }
  }
  c.restore();
}

// ---------------------------------------------------------------- Candelabra

// Wick tips, shared by the still drawing and the flame shimmer above it.
final List<Offset> wicks = [
  for (int i = 0; i < 5; i++)
    for (final (reach, drop) in [(1.0, 0.0), (.52, 26.0)])
      if (i > 0 || reach == 1)
        for (final s in [-1.0, 1.0])
          Offset(s * (92 + i * 59.0) * reach, 222 + i * 137.0 + drop),
];

void drawCandelabra(Canvas c, Color tone, math.Random r) {
  const brass = Color(0xffd79a45), dark = Color(0xff6c3d1f);
  final metal = linear(const Offset(-330, 0), const Offset(330, 0), [
    dark,
    brass,
    const Color(0xfffbe0a0),
    brass,
    dark,
  ]);
  Paint rod(double w) =>
      linear(Offset(-w, 0), Offset(w, 0), [dark, gold, ivory, brass, dark]);
  // Three-footed base.
  _mirror(c, (_) {
    taper(
      c,
      Path()
        ..moveTo(0, 906)
        ..cubicTo(70, 912, 96, 930, 142, 962),
      30,
      17,
      metal,
    );
    c.drawCircle(const Offset(144, 960), 15, metal);
  });
  c.drawRect(const Rect.fromLTRB(-9, 150, 9, 925), rod(9));
  for (final (y, w, h) in [
    (912.0, 58.0, 44.0),
    (872.0, 30.0, 34.0),
    (228.0, 22.0, 26.0),
  ]) {
    c.drawOval(
      Rect.fromCenter(center: Offset(0, y), width: w * 2, height: h),
      rod(w),
    );
  }
  for (int i = 4; i >= 0; i--) {
    final w = 92 + i * 59.0;
    final cup = 268 + i * 137.0;
    final joint = cup + 48;
    // Back pair first so the wide front arms read clearly.
    for (final (reach, drop) in [(.52, 26.0), (1.0, 0.0)]) {
      if (i == 0 && reach != 1) continue;
      _mirror(c, (_) {
        final x = w * reach, y = cup + drop;
        final arm = Path()
          ..moveTo(0, joint - 12)
          ..cubicTo(x * .34, joint + 46, x * 1.02, joint + 42, x, y + 6);
        taper(c, arm, 17, 8, fill(blend(dark, ink, .35)));
        taper(c, arm.shift(const Offset(0, -3)), 13, 6, metal);
        taper(c, arm.shift(const Offset(0, -6)), 4, 2, fill(fade(ivory, .55)));
        c.drawCircle(Offset(x * .5, joint + 27), 6, fill(gold));
        // Crystal drops catch the flames.
        for (int k = 0; k < 3; k++) {
          final dx = x + (k - 1) * 15.0;
          final len = k == 1 ? 32.0 : 20.0;
          c.drawLine(
            Offset(dx, y + 8),
            Offset(dx, y + 8 + len),
            pen(fade(ivory, .5), 1.6),
          );
          c.drawPath(
            poly([
              dx,
              y + len,
              dx + 5,
              y + len + 11,
              dx,
              y + len + 23,
              dx - 5,
              y + len + 11,
            ]),
            linear(Offset(dx - 5, 0), Offset(dx + 5, 0), [
              white,
              const Color(0xffb8e0e2),
            ]),
          );
        }
      });
    }
    c.drawOval(
      Rect.fromCenter(
        center: Offset(0, joint - 12),
        width: 62 + i * 5,
        height: 38,
      ),
      rod(33),
    );
    // A collar of fresh greenery hides each joint.
    for (int k = 0; k < 15 + i * 3; k++) {
      final a = math.pi * 2 * k / (15 + i * 3);
      final start = Offset(math.cos(a) * 14, joint - 14 + math.sin(a) * 7);
      final end =
          start +
          Offset(
            math.cos(a) * (40 + i * 8 + r.nextDouble() * 12),
            math.sin(a) * 26 + 13,
          );
      taper(
        c,
        Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(end.dx * .7, start.dy - 6, end.dx, end.dy),
        11,
        2,
        fill(blend(tone, k.isEven ? ink : ivory, k.isEven ? .3 : .2)),
      );
    }
    for (final x in [-17.0, 3.0, 20.0]) {
      c.drawCircle(
        Offset(x, joint - 7 + (x == 3 ? 7 : 0)),
        6,
        radial(Offset(x - 2, joint - 9), 9, [
          const Color(0xffff8d8d),
          const Color(0xffc22d42),
        ]),
      );
    }
  }
  for (final wick in wicks) {
    final x = wick.dx, foot = wick.dy + 48;
    glow(c, wick, 74, const Color(0xffffb75a), .5);
    c.drawPath(
      Path()
        ..moveTo(x - 25, foot - 3)
        ..quadraticBezierTo(x, foot + 23, x + 25, foot - 3)
        ..close(),
      linear(Offset(x - 25, 0), Offset(x + 25, 0), [dark, gold, dark]),
    );
    c.drawRect(
      Rect.fromLTRB(x - 9, wick.dy + 12, x + 9, foot),
      linear(Offset(x - 9, 0), Offset(x + 9, 0), [
        const Color(0xffe9cfa4),
        white,
        const Color(0xffd9b586),
      ]),
    );
    c.drawPath(
      Path()
        ..moveTo(x - 9, wick.dy + 11)
        ..quadraticBezierTo(x - 8, wick.dy + 32, x - 4, wick.dy + 20)
        ..quadraticBezierTo(x + 1, wick.dy + 16, x + 9, wick.dy + 12)
        ..close(),
      fill(white),
    );
    flame(c, wick, 1);
  }
}

void flame(Canvas c, Offset at, double size) {
  c.save();
  c.translate(at.dx, at.dy + 12);
  c.scale(size);
  c.drawPath(
    Path()
      ..moveTo(0, -36)
      ..cubicTo(11, -17, 10, 0, 0, 1)
      ..cubicTo(-10, 0, -11, -17, 0, -36),
    linear(const Offset(0, -36), Offset.zero, [
      const Color(0xffffe39a),
      const Color(0xffffb13d),
      const Color(0xffff7b2e),
    ]),
  );
  c.drawOval(const Rect.fromLTRB(-4, -16, 4, -1), fill(fade(white, .92)));
  c.restore();
}

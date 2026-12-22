import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' hide Scene;

import 'package:boughlight/art.dart';
import 'package:boughlight/pictures.dart';
import 'package:boughlight/scene.dart';
import 'package:boughlight/trees.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> raster(int w, int h, void Function(Canvas) paint) async {
  final out = await rasterize(w, h, paint);
  try {
    return await bytesFor(out);
  } finally {
    out.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'original looks render in portrait and desktop; time changes motion only',
    () async {
      final dir = await Directory('build/previews').create(recursive: true);
      final bytes = await raster(1440, 540 * (presets.length / 4).ceil(), (c) {
        for (final (i, s) in presets.indexed) {
          c.save();
          c.translate((i % 4) * 360.0, (i ~/ 4) * 540.0);
          paintScene(c, const Size(360, 540), s, {});
          c.restore();
        }
      });
      expect(bytes.length, greaterThan(12000));
      await File('${dir.path}/collection.png').writeAsBytes(bytes);
      final desktop = await raster(
        1600,
        900,
        (c) => paintScene(c, const Size(1600, 900), presets.first, {}),
      );
      await File('${dir.path}/first-snow.png').writeAsBytes(desktop);
      Future<Uint8List> frame(double t, Scene s) => raster(
        240,
        420,
        (c) => paintScene(c, const Size(240, 420), s, {}, seconds: t),
      );
      final initial = await frame(0, presets.first);
      expect(initial, orderedEquals(await frame(0, presets.first)));
      expect(initial, isNot(orderedEquals(await frame(2, presets.first))));
      expect(
        initial,
        orderedEquals(await frame(2, presets.first.copy(speed: 0))),
      );
    },
  );
  test('zero, one-pixel and ultrathin canvases stay bounded', () async {
    for (final size in [
      Size.zero,
      const Size(1280, 0),
      const Size(0, 1280),
      const Size(1280, 1),
      const Size(1280, 74),
      const Size(1, 1280),
    ]) {
      final recorder = PictureRecorder();
      expect(
        () => paintScene(Canvas(recorder), size, presets.first, {}),
        returnsNormally,
      );
      recorder.endRecording().dispose();
    }
    final png = await raster(
      1280,
      74,
      (c) => paintScene(c, const Size(1280, 74), presets.first, {}),
    );
    expect(png.length, greaterThan(200));
  });
  test('tree coordinates round trip at different aspect ratios', () {
    for (final size in [
      const Size(360, 800),
      const Size(1280, 720),
      const Size(2560, 1080),
    ]) {
      for (final shift in [-1.0, 0.0, 1.0]) {
        final s = presets.first.copy(shift: shift);
        final f = TreeFrame(size, s);
        for (final (i, charm) in s.charms.indexed) {
          final p = f.screen(charm);
          final fraction = f.fraction(p);
          expect((Offset.zero & size).contains(p), isTrue);
          expect(f.hit(s.charms, p), i);
          expect(fraction.dx, closeTo(charm.x, 1e-8));
          expect(fraction.dy, closeTo(charm.y, 1e-8));
        }
      }
    }
  });
}

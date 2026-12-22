// Optional release artwork. Requires ffmpeg on PATH. Uses the actual app renderer.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boughlight/art.dart';
import 'package:boughlight/export.dart';
import 'package:boughlight/pictures.dart';
import 'package:boughlight/scene.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render real wallpaper pack and motion reel', () async {
    final dir = await Directory('dist/Wallpapers').create(recursive: true);
    const w = 720, h = 1280, rate = 24;
    const size = ui.Size(720, 1280);
    final reel = await Process.start('ffmpeg', [
      '-y',
      '-loglevel',
      'error',
      '-f',
      'rawvideo',
      '-pixel_format',
      'rgba',
      '-video_size',
      '${w}x$h',
      '-framerate',
      '$rate',
      '-i',
      'pipe:0',
      '-an',
      '-vcodec',
      'libx264',
      '-pix_fmt',
      'yuv420p',
      '-preset',
      'veryfast',
      '-crf',
      '16',
      '-movflags',
      '+faststart',
      'dist/Boughlight-motion.mp4',
    ]);
    final errors = reel.stderr.transform(utf8.decoder).join();
    final output = reel.stdout.drain<void>();
    try {
      for (final (index, s) in presets.indexed) {
        final png = await renderPng(s, FrameSize.phone);
        final file = File('${dir.path}/${index + 1} - ${s.name}.png');
        await file.writeAsBytes(png, flush: true);
        expect(await file.length(), png.length);
        final still = await rasterize(w, h, (c) {
          baseLayer(c, size, s);
          keepsakes(c, size, s, {});
        });
        try {
          for (int i = 0; i < rate * 3; i++) {
            final frame = await rasterize(w, h, (c) {
              c.drawImage(still, ui.Offset.zero, ui.Paint());
              atmosphere(c, size, s, i / rate);
            });
            try {
              reel.stdin.add(
                await bytesFor(frame, format: ui.ImageByteFormat.rawRgba),
              );
              await reel.stdin.flush();
            } finally {
              frame.dispose();
            }
          }
        } finally {
          still.dispose();
        }
        stdout.writeln('Rendered ${s.name}');
      }
    } finally {
      await reel.stdin.close();
      await output;
    }
    expect(await reel.exitCode, 0, reason: await errors);
  }, timeout: const Timeout(Duration(minutes: 6)));
}

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'scene.dart';

Future<Uint8List> bytesFor(
  ui.Image image, {
  ui.ImageByteFormat format = ui.ImageByteFormat.png,
}) async {
  final bytes = await image.toByteData(format: format);
  if (bytes == null) throw const FormatException('Could not encode image.');
  return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
}

Future<ui.Image> rasterize(
  int width,
  int height,
  void Function(ui.Canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  final c = ui.Canvas(recorder);
  draw(c);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(width, height);
  } finally {
    picture.dispose();
  }
}

ui.TargetImageSize _photoSize(int w, int h) {
  if (w <= 0 || h <= 0 || w * h > 50000000 || math.max(w, h) > 16000) {
    throw const FormatException('Choose a smaller photo.');
  }
  final factor = math.min(
    1.0,
    math.min(640 / math.min(w, h), 2048 / math.max(w, h)),
  );
  return ui.TargetImageSize(
    width: math.max(1, (w * factor).round()),
    height: math.max(1, (h * factor).round()),
  );
}

Future<ui.Image> decodeImage(Uint8List bytes, {bool locket = false}) async {
  // WebKit may lack OffscreenCanvas. Avoid Flutter web's codec resizer;
  // draw to a bounded picture instead. Native can downsample while decoding.
  final codec = locket || kIsWeb
      ? await ui.instantiateImageCodec(bytes)
      : await ui.instantiateImageCodecWithSize(
          await ui.ImmutableBuffer.fromUint8List(bytes),
          getTargetSize: _photoSize,
        );
  try {
    final image = (await codec.getNextFrame()).image;
    if (locket &&
        (image.width != portraitSize || image.height != portraitSize)) {
      image.dispose();
      throw const FormatException('Unexpected locket size');
    }
    if (!kIsWeb || locket) return image;
    try {
      final target = _photoSize(image.width, image.height);
      final w = target.width!, h = target.height!;
      return await rasterize(
        w,
        h,
        (c) => c.drawImageRect(
          image,
          ui.Rect.fromLTWH(
            0,
            0,
            image.width.toDouble(),
            image.height.toDouble(),
          ),
          ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
          ui.Paint()..filterQuality = ui.FilterQuality.medium,
        ),
      );
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<ui.Image?> choosePhoto() async {
  const group = XTypeGroup(
    label: 'Photo',
    extensions: ['jpg', 'jpeg', 'png', 'webp'],
    mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
    uniformTypeIdentifiers: [
      'public.jpeg',
      'public.png',
      'org.webmproject.webp',
    ],
  );
  final file = await openFile(acceptedTypeGroups: const [group]);
  if (file == null) return null;
  if (await file.length() > 16 * 1024 * 1024) {
    throw const FormatException('Choose a photo smaller than 16 MB.');
  }
  return decodeImage(await file.readAsBytes());
}

Future<Map<String, ui.Image>> loadPictures(Scene scene) async {
  final images = <String, ui.Image>{};
  try {
    for (final key in scene.images) {
      images[key] = await decodeImage(base64Decode(key), locket: true);
    }
    return images;
  } catch (_) {
    disposePictures(images);
    rethrow;
  }
}

void disposePictures(Map<String, ui.Image> images) {
  for (final image in images.values) {
    image.dispose();
  }
}

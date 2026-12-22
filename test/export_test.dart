import 'dart:convert';
import 'dart:ui' as ui;

import 'package:boughlight/export.dart';
import 'package:boughlight/pictures.dart';
import 'package:boughlight/platform.dart';
import 'package:boughlight/scene.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'metadata-free locket roundtrip, reuse and unbranded HD export',
    () async {
      final crop = await rasterize(
        portraitSize,
        portraitSize,
        (c) => c.drawColor(const ui.Color(0xffc81b1f), ui.BlendMode.src),
      );
      final data = base64Encode(await bytesFor(crop));
      crop.dispose();
      final item = Charm(Kind.locket, .4, .43, swatches.first, image: data);
      final raw = presets.first.add(item).add(item.copy(x: .62)).encode();
      expect((jsonDecode(raw)['pictures'] as List).length, 1);
      final scene = Scene.decode(raw);
      final png = await renderPng(scene, FrameSize.classic);
      final header = ByteData.sublistView(png);
      expect(header.getUint32(0), 0x89504e47);
      expect(header.getUint32(16), 1080);
      expect(header.getUint32(20), 1920);
    },
  );
  test('Live Photo bridge streams RGBA in order; failure cancels', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    bool fail = false;
    messenger.setMockMethodCallHandler(wallpaperChannel, (call) async {
      calls.add(call.method);
      if (call.method == 'liveStart') {
        expect(call.arguments['stillIndex'], 1);
      }
      if (call.method == 'liveFrame') {
        expect((call.arguments as Uint8List).length, 108 * 192 * 4);
        if (fail) throw PlatformException(code: 'io');
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(wallpaperChannel, null),
    );
    Future<void> run() => makeLivePhoto(
      presets.first,
      progress: (_) {},
      cancelled: () => false,
      width: 108,
      height: 192,
      frames: 3,
    );
    await run();
    expect(calls, [
      'liveStart',
      'liveFrame',
      'liveFrame',
      'liveFrame',
      'liveFinish',
    ]);
    fail = true;
    calls.clear();
    await expectLater(run(), throwsA(isA<PlatformException>()));
    expect(calls, ['liveStart', 'liveFrame', 'liveCancel']);
  });
}

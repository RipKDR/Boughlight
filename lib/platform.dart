import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'scene.dart';
import 'stage.dart';
import 'png_native.dart'
    if (dart.library.js_interop) 'storage_web.dart'
    as output;

const wallpaperChannel = MethodChannel('studio.boughlight/wallpaper');
bool get isWindows =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
bool get isAndroid =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
bool get isIphone => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
Future<String> savePng(Uint8List bytes) => output.downloadPng(bytes);
Future<void> applyWallpaper(Scene scene) =>
    wallpaperChannel.invokeMethod<void>('apply', scene.encode());

class Wallpaper extends StatefulWidget {
  const Wallpaper({super.key});
  @override
  State<Wallpaper> createState() => _WallpaperState();
}

class _WallpaperState extends State<Wallpaper> {
  Scene? _scene;
  int _revision = 0;
  @override
  void initState() {
    super.initState();
    wallpaperChannel.setMethodCallHandler((call) async {
      if (call.method == 'update') {
        _revision++;
        _receive(call.arguments);
      }
    });
    _load();
  }

  Future<void> _load() async {
    final before = _revision;
    try {
      final raw = await wallpaperChannel.invokeMethod<String>('current');
      if (before == _revision) _receive(raw);
    } on PlatformException {
      if (before == _revision) _receive(null);
    } on MissingPluginException {
      _receive(null);
    }
  }

  void _receive(Object? raw) {
    if (!mounted) return;
    Scene next;
    try {
      next = raw is String ? Scene.decode(raw) : presets.first;
    } on FormatException {
      next = _scene ?? presets.first;
    }
    setState(() => _scene = next);
  }

  @override
  void dispose() {
    wallpaperChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: _scene == null
        ? const ColoredBox(color: Color(0xff07182b))
        : Stage(_scene!, wallpaper: true),
  );
}

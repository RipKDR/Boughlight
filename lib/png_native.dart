import 'package:flutter/services.dart';

Future<String> downloadPng(Uint8List bytes) async {
  const channel = MethodChannel('studio.boughlight/wallpaper');
  final path = await channel.invokeMethod<String>('savePng', bytes);
  if (path == null || path.isEmpty) {
    throw const FormatException('No save location was returned.');
  }
  return path;
}

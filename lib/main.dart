import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'home.dart';
import 'platform.dart';
import 'storage.dart';
import 'style.dart';

@pragma('vm:entry-point')
void wallpaperMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Wallpaper());
}

Future<void> main(List<String> args) async {
  if (args.contains('--wallpaper')) {
    wallpaperMain();
    return;
  }
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final name in ['Fraunces', 'DM-Sans']) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/fonts/$name-OFL.txt'));
    }
  });
  runApp(Boughlight(await Editor.open()));
}

class Boughlight extends StatelessWidget {
  const Boughlight(this.editor, {super.key});
  final Editor editor;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Boughlight',
    debugShowCheckedModeBanner: false,
    theme: boughTheme(),
    // Trays and stamp rows slide under a mouse as well as a finger.
    scrollBehavior: const MaterialScrollBehavior().copyWith(
      dragDevices: PointerDeviceKind.values.toSet(),
    ),
    home: Home(editor),
  );
}

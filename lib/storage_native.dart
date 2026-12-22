import 'dart:io';

import 'package:path_provider/path_provider.dart';

class StudioConflict implements Exception {
  const StudioConflict();
}

Future<File> _slot(bool backup) async {
  final root = await getApplicationSupportDirectory();
  return File('${root.path}/studio${backup ? '.previous' : ''}.json');
}

Future<String?> readStudio(bool backup) async {
  final file = await _slot(backup);
  if (!await file.exists()) return null;
  if (await file.length() > 48 * 1024 * 1024) {
    throw const FormatException('Studio file too large');
  }
  return file.readAsString();
}

Future<void> writeStudio(String value, {required bool rotate}) async {
  final file = await _slot(false);
  await file.parent.create(recursive: true);
  final pending = File('${file.path}.new');
  await pending.writeAsString(value, flush: true);
  if (await file.exists()) {
    final backup = rotate
        ? (await _slot(true)).path
        : '${file.path}.${DateTime.now().microsecondsSinceEpoch}.unreadable';
    await file.rename(backup);
  }
  await pending.rename(file.path);
}

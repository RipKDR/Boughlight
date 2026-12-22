import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const _key = 'boughlight.studio.1';

class StudioConflict implements Exception {
  const StudioConflict();
}

// Per-tab baseline. Another tab's newer snapshot must never be silently replaced.
String? _seen;
Future<String?> readStudio(bool backup) async {
  if (backup) return null;
  _seen = web.window.localStorage.getItem(_key);
  return _seen;
}

Future<void> writeStudio(String value, {required bool rotate}) async {
  final store = web.window.localStorage;
  if (store.getItem(_key) != _seen) throw const StudioConflict();
  if (!rotate) {
    final old = store.getItem(_key);
    if (old != null) {
      store.setItem(
        '$_key.unreadable.${DateTime.now().millisecondsSinceEpoch}',
        old,
      );
    }
  }
  store.setItem(_key, value);
  _seen = value;
}

Future<String> downloadPng(Uint8List bytes) async {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = 'Boughlight-${DateTime.now().millisecondsSinceEpoch}.png';
  web.document.body!.append(a);
  a.click();
  a.remove();
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return 'PNG ready. Check Downloads or save the image to Photos.';
}

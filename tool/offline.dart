import 'dart:convert';
import 'dart:io';

// Run once after flutter build web --release --no-web-resources-cdn.
void main() {
  final root = Directory('build/web');
  if (!File('${root.path}/canvaskit/canvaskit.wasm').existsSync()) {
    throw StateError(
      'Build with --no-web-resources-cdn before packaging offline.',
    );
  }
  final paths = ['./'];
  for (final file in root.listSync(recursive: true).whereType<File>()) {
    final name = file.path
        .substring(root.path.length + 1)
        .replaceAll('\\', '/');
    if (name.startsWith('.') ||
        name == 'offline.js' ||
        name.endsWith('.symbols') ||
        name.endsWith('.map') ||
        name.contains('skwasm')) {
      continue;
    }
    paths.add(name);
  }
  paths.sort();
  final version = DateTime.now().toUtc().millisecondsSinceEpoch;
  File('${root.path}/offline.js').writeAsStringSync('''
const prefix = 'boughlight:' + self.registration.scope + ':';
const version = prefix + '$version';
const files = ${jsonEncode(paths)};
const allowed = new Set(files.map(path => new URL(path, self.registration.scope).href));
self.addEventListener('install', event => event.waitUntil((async () => {
  const cache = await caches.open(version);
  await cache.addAll(files.map(path => new Request(path, {cache: 'reload'})));
  await self.skipWaiting();
})()));
self.addEventListener('activate', event => event.waitUntil((async () => {
  for (const key of await caches.keys()) {
    if (key.startsWith(prefix) && key !== version) await caches.delete(key);
  }
  await self.clients.claim();
})()));
self.addEventListener('fetch', event => {
  if (event.request.method !== 'GET') return;
  const url = new URL(event.request.url);
  url.search = '';
  if (!allowed.has(url.href)) return;
  event.respondWith((async () => {
    const cached = await (await caches.open(version)).match(url.href);
    return cached || fetch(event.request);
  })());
});
''');
  stdout.writeln('Prepared ${paths.length} local web resources.');
}
